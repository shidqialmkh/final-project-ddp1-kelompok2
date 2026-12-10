from datetime import datetime, timedelta
import hashlib
import json
import os
from pathlib import Path
import sqlite3
import tempfile
import threading
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from backend.analytics_engine import (
    compute_spending_forecast,
    compute_trend_bars,
    format_compact_rupiah,
    format_rupiah,
)
from backend.auth_engine import PBKDF2_ITERATIONS, init_auth_tables
from backend.cashflow_api import (
    CashFlowRepository,
    PinotHTTPServer,
    make_handler,
    parse_qris_receipt_text,
    sanitize_csv_cell,
)
from backend.cli import run_cli


class PinotCashFlowBackendTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp_dir = tempfile.TemporaryDirectory()
        self.db_path = Path(self.tmp_dir.name) / "test_pinot.sqlite3"
        self.repo = CashFlowRepository(self.db_path)

    def tearDown(self) -> None:
        self.tmp_dir.cleanup()

    def test_auth_schema_migrates_legacy_reset_table(self) -> None:
        legacy_db = Path(self.tmp_dir.name) / "legacy_auth.sqlite3"
        connection = sqlite3.connect(legacy_db)
        try:
            with connection:
                connection.execute(
                    """CREATE TABLE password_resets (
                        token TEXT PRIMARY KEY,
                        email TEXT NOT NULL,
                        expires_at TEXT NOT NULL,
                        used INTEGER NOT NULL DEFAULT 0
                    )"""
                )
                connection.execute(
                    "INSERT INTO password_resets (token, email, expires_at) VALUES (?, ?, ?)",
                    ("legacy-hash", "old@example.com", "2026-12-05T12:00:00"),
                )
                init_auth_tables(connection)
                columns = {
                    row[1]
                    for row in connection.execute("PRAGMA table_info(password_resets)")
                }
                self.assertIn("salt", columns)
                self.assertEqual(
                    connection.execute(
                        "SELECT email, token FROM password_resets"
                    ).fetchone(),
                    ("old@example.com", "legacy-hash"),
                )
        finally:
            connection.close()

    def test_rupiah_formatting_helpers(self) -> None:
        self.assertEqual(format_rupiah(38_000), "Rp 38.000")
        self.assertEqual(format_rupiah(2_500_000, tx_type="income"), "+Rp 2.500.000")
        self.assertEqual(format_rupiah(45_000, tx_type="expense"), "-Rp 45.000")
        self.assertEqual(format_rupiah(-120_000, signed=True), "-Rp 120.000")
        self.assertEqual(format_compact_rupiah(2_500_000), "Rp 2.5M")
        self.assertEqual(format_compact_rupiah(38_000), "Rp 38k")

    def test_crud_and_monthly_summary_calculation(self) -> None:
        self.repo.set_monthly_budget(1_000_000)

        self.repo.upsert_transaction(
            {
                "id": "tx_inc_1",
                "title": "Monthly Allowance",
                "amount_rp": 2_500_000,
                "type": "income",
                "category_id": "allowance",
                "date": "2026-12-01T09:00:00",
                "payment_method": "Bank Transfer",
            }
        )
        self.repo.upsert_transaction(
            {
                "id": "tx_exp_1",
                "title": "Kopi Kenangan",
                "amount_rp": 850_000,
                "type": "expense",
                "category_id": "dining",
                "date": "2026-12-02T10:15:00",
                "payment_method": "QRIS",
                "is_auto_scanned": True,
            }
        )

        summary = self.repo.compute_monthly_summary(2026, 12)
        self.assertEqual(summary["total_balance_rp"], 1_650_000)
        self.assertEqual(summary["monthly_income_rp"], 2_500_000)
        self.assertEqual(summary["monthly_expense_rp"], 850_000)
        self.assertEqual(summary["net_cashflow_rp"], 1_650_000)
        self.assertEqual(summary["monthly_budget"]["usage_percent"], 85)
        self.assertTrue(summary["monthly_budget"]["is_warning"])
        self.assertFalse(summary["monthly_budget"]["is_over_budget"])
        self.assertEqual(summary["category_breakdown"][0]["category_id"], "dining")
        self.assertIn("forecast", summary)
        self.assertIn("insight", summary)

        deleted = self.repo.delete_transaction("tx_exp_1")
        self.assertTrue(deleted)
        summary_after = self.repo.compute_monthly_summary(2026, 12)
        self.assertEqual(summary_after["monthly_expense_rp"], 0)

    def test_rejects_invalid_nominal(self) -> None:
        with self.assertRaises(ValueError):
            self.repo.upsert_transaction(
                {
                    "title": "Invalid Zero",
                    "amount_rp": 0,
                    "type": "expense",
                    "category_id": "dining",
                }
            )

    def test_authentication_and_password_reset_flow(self) -> None:
        user = self.repo.register_account(
            "Nadia Kusuma",
            "nadia@ui.ac.id",
            "amanbanget123",
        )
        self.assertEqual(user["email"], "nadia@ui.ac.id")
        self.assertEqual(self.repo.get_user_name(), "Nadia Kusuma")

        logged_in = self.repo.login_account("nadia@ui.ac.id", "amanbanget123")
        self.assertEqual(logged_in["full_name"], "Nadia Kusuma")
        session_token = self.repo.create_login_session(str(user["id"]))
        self.assertEqual(
            self.repo.get_session_user(session_token)["email"], "nadia@ui.ac.id"
        )
        with self.repo._connect() as connection:
            stored_session = connection.execute(
                "SELECT token_hash, expires_at, created_at FROM auth_sessions WHERE user_id = ?",
                (user["id"],),
            ).fetchone()
        stored_session_hash = stored_session["token_hash"]
        self.assertEqual(
            stored_session_hash, hashlib.sha256(session_token.encode()).hexdigest()
        )
        self.assertNotEqual(stored_session_hash, session_token)
        self.assertEqual(
            datetime.fromisoformat(stored_session["expires_at"])
            - datetime.fromisoformat(stored_session["created_at"]),
            timedelta(days=30),
        )

        expired_session = self.repo.create_login_session(str(user["id"]))
        with self.repo._connect() as connection:
            connection.execute(
                "UPDATE auth_sessions SET expires_at = ? WHERE token_hash = ?",
                (
                    "2000-01-01T00:00:00",
                    hashlib.sha256(expired_session.encode()).hexdigest(),
                ),
            )
            connection.commit()
        self.assertIsNone(self.repo.get_session_user(expired_session))

        with self.assertRaises(ValueError):
            self.repo.login_account("nadia@ui.ac.id", "password_salah")

        unavailable = self.repo.request_password_reset("nadia@ui.ac.id")
        unavailable_unknown = self.repo.request_password_reset("missing@example.com")
        self.assertFalse(unavailable["recovery_available"])
        self.assertEqual(unavailable["message"], unavailable_unknown["message"])
        self.assertNotIn("reset_code", unavailable)

        reset_req = self.repo.request_password_reset(
            "nadia@ui.ac.id", expose_code=True
        )
        self.assertTrue(reset_req["recovery_available"])
        code = reset_req["reset_code"]
        self.assertEqual(len(code), 6)
        with self.repo._connect() as connection:
            stored = connection.execute(
                "SELECT token, salt FROM password_resets WHERE email = ?",
                ("nadia@ui.ac.id",),
            ).fetchone()["token"]
            salt = connection.execute(
                "SELECT salt FROM password_resets WHERE email = ?",
                ("nadia@ui.ac.id",),
            ).fetchone()["salt"]
        self.assertEqual(
            stored,
            hashlib.pbkdf2_hmac(
                "sha256", code.encode("utf-8"), bytes.fromhex(salt), PBKDF2_ITERATIONS
            ).hex(),
        )
        self.assertNotEqual(stored, code)

        with self.assertRaisesRegex(ValueError, "Invalid or already used"):
            self.repo.confirm_password_reset(
                "nadia@ui.ac.id", "000000", "passwordbaru99"
            )

        replacement = self.repo.request_password_reset(
            "nadia@ui.ac.id", expose_code=True
        )["reset_code"]
        with self.assertRaisesRegex(ValueError, "Invalid or already used"):
            self.repo.confirm_password_reset(
                "nadia@ui.ac.id", code, "passwordbaru99"
            )
        with self.repo._connect() as connection:
            connection.execute(
                "UPDATE password_resets SET expires_at = ? WHERE email = ? AND used = 0",
                ("2000-01-01T00:00:00", "nadia@ui.ac.id"),
            )
            connection.commit()
        with self.assertRaisesRegex(ValueError, "expired"):
            self.repo.confirm_password_reset(
                "nadia@ui.ac.id", replacement, "passwordbaru99"
            )

        valid_code = self.repo.request_password_reset(
            "nadia@ui.ac.id", expose_code=True
        )["reset_code"]

        self.repo.confirm_password_reset("nadia@ui.ac.id", valid_code, "passwordbaru99")
        self.assertIsNone(self.repo.get_session_user(session_token))
        with self.assertRaisesRegex(ValueError, "Invalid or already used"):
            self.repo.confirm_password_reset(
                "nadia@ui.ac.id", valid_code, "passwordlainnya99"
            )
        logged_after_reset = self.repo.login_account("nadia@ui.ac.id", "passwordbaru99")
        self.assertEqual(logged_after_reset["email"], "nadia@ui.ac.id")

        unknown_reset = self.repo.request_password_reset(
            "missing@example.com", expose_code=True
        )
        self.assertFalse(unknown_reset["recovery_available"])
        self.assertNotIn("reset_code", unknown_reset)
        with self.assertRaises(ValueError):
            self.repo.confirm_password_reset(
                "missing@example.com", "123456", "passwordbaru99"
            )

    def test_trend_bars_and_forecast_engine(self) -> None:
        ref_now = datetime(2026, 12, 10, 14, 0)
        txs = [
            {
                "id": "t1",
                "title": "Lunch",
                "amount_rp": 100_000,
                "type": "expense",
                "category_id": "dining",
                "date": "2026-12-09T12:00:00",
            },
            {
                "id": "t2",
                "title": "MRT",
                "amount_rp": 50_000,
                "type": "expense",
                "category_id": "transport",
                "date": "2026-12-10T08:00:00",
            },
        ]
        daily = compute_trend_bars(txs, 2026, 12, period="daily", reference_now=ref_now)
        weekly = compute_trend_bars(txs, 2026, 12, period="weekly", reference_now=ref_now)
        monthly = compute_trend_bars(txs, 2026, 12, period="monthly", reference_now=ref_now)

        self.assertEqual(len(daily), 7)
        self.assertEqual(daily[-1]["expense_rp"], 50_000)
        self.assertEqual(len(weekly), 4)
        self.assertEqual(weekly[1]["expense_rp"], 150_000)
        self.assertEqual(len(monthly), 6)
        self.assertEqual(monthly[-1]["expense_rp"], 150_000)

        forecast = compute_spending_forecast(
            monthly_expense_rp=500_000,
            monthly_income_rp=3_000_000,
            budget_limit_rp=2_000_000,
            year=2026,
            month=12,
            reference_now=ref_now,
        )
        self.assertEqual(forecast["daily_average_rp"], 50_000)
        self.assertEqual(forecast["projected_expense_rp"], 1_550_000)
        self.assertFalse(forecast["will_exceed_budget"])
        self.assertGreaterEqual(forecast["health_score"], 80)

    def test_ledger_filtering_and_grouping(self) -> None:
        self.repo.upsert_transaction(
            {
                "id": "l1",
                "title": "Fore Coffee",
                "amount_rp": 34_000,
                "type": "expense",
                "category_id": "dining",
                "date": "2026-12-02T09:00:00",
                "payment_method": "QRIS",
            }
        )
        self.repo.upsert_transaction(
            {
                "id": "l2",
                "title": "PLN Token",
                "amount_rp": 200_000,
                "type": "expense",
                "category_id": "bills",
                "date": "2026-12-01T15:00:00",
                "payment_method": "E-Wallet",
            }
        )
        res = self.repo.query_ledger(
            year=2026,
            month=12,
            query="fore",
            reference_now=datetime(2026, 12, 2, 16, 0),
        )
        self.assertEqual(res["count"], 1)
        self.assertTrue(res["sections"][0]["date_label"].startswith("Today"))

    def test_qris_receipt_parser(self) -> None:
        draft = parse_qris_receipt_text("QRIS Kopi Kenangan Total Rp 38.000 berhasil")
        self.assertEqual(draft["amount_rp"], 38_000)
        self.assertEqual(draft["category_id"], "dining")
        self.assertIn("Kopi Kenangan", draft["title"])

        transit = parse_qris_receipt_text("Pembayaran MRT Jakarta IDR 14.000 sukses")
        self.assertEqual(transit["amount_rp"], 14_000)
        self.assertEqual(transit["category_id"], "transport")

        utility = parse_qris_receipt_text("Token PLN Listrik Sebesar Rp 102.500,00")
        self.assertEqual(utility["amount_rp"], 102_500)
        self.assertEqual(utility["category_id"], "bills")

    def test_csv_formula_sanitization_and_export(self) -> None:
        self.assertEqual(sanitize_csv_cell("=SUM(A1:A2)"), "'=SUM(A1:A2)")
        self.repo.upsert_transaction(
            {
                "id": "tx_csv_1",
                "title": "=MaliciousMerchant",
                "amount_rp": 25_000,
                "type": "expense",
                "category_id": "shopping",
                "date": "2026-12-01T12:00:00",
            }
        )
        csv_text = self.repo.export_csv()
        self.assertIn("'=MaliciousMerchant", csv_text)

    def test_http_api_endpoints_and_cli(self) -> None:
        server = PinotHTTPServer(("127.0.0.1", 0), make_handler(self.repo))
        port = server.server_address[1]
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            base = f"http://127.0.0.1:{port}"

            def post_json(path: str, payload: dict, token: str | None = None):
                headers = {"Content-Type": "application/json"}
                if token is not None:
                    headers["Authorization"] = f"Bearer {token}"
                request = Request(
                    f"{base}{path}",
                    data=json.dumps(payload).encode("utf-8"),
                    headers=headers,
                    method="POST",
                )
                with urlopen(request) as response:
                    return json.loads(response.read().decode("utf-8"))

            def put_json(path: str, payload: dict, token: str | None = None):
                headers = {"Content-Type": "application/json"}
                if token is not None:
                    headers["Authorization"] = f"Bearer {token}"
                request = Request(
                    f"{base}{path}",
                    data=json.dumps(payload).encode("utf-8"),
                    headers=headers,
                    method="PUT",
                )
                with urlopen(request) as response:
                    return json.loads(response.read().decode("utf-8"))

            with urlopen(f"{base}/api/health") as resp:
                health = json.loads(resp.read().decode("utf-8"))
                self.assertEqual(health["status"], "ok")

            auth_req = Request(
                f"{base}/api/auth/register",
                data=json.dumps(
                    {
                        "full_name": "API User One",
                        "email": "api-one@example.com",
                        "password": "securepassword1",
                    }
                ).encode("utf-8"),
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            with urlopen(auth_req) as resp:
                auth_data = json.loads(resp.read().decode("utf-8"))
            login_errors = []
            for credentials in (
                {"email": "unknown@example.com", "password": "securepassword1"},
                {"email": "api-one@example.com", "password": "wrongpassword1"},
            ):
                request = Request(
                    f"{base}/api/auth/login",
                    data=json.dumps(credentials).encode("utf-8"),
                    headers={"Content-Type": "application/json"},
                    method="POST",
                )
                with self.assertRaises(HTTPError) as denied_login:
                    urlopen(request)
                login_errors.append(
                    (denied_login.exception.code, json.loads(denied_login.exception.read())["error"])
                )
                denied_login.exception.close()
            self.assertEqual(login_errors[0], login_errors[1])
            self.assertEqual(login_errors[0][0], 401)
            token = post_json(
                "/api/auth/login",
                {"email": "api-one@example.com", "password": "securepassword1"},
            )["token"]

            with self.assertRaises(HTTPError) as denied:
                urlopen(f"{base}/api/bootstrap?year=2026&month=12&period=weekly")
            denied.exception.close()

            post_req = Request(
                f"{base}/api/transactions",
                data=json.dumps(
                    {
                        "id": "http_tx_1",
                        "title": "Indomaret Kampus",
                        "amount_rp": 42_000,
                        "type": "expense",
                        "category_id": "shopping",
                        "date": "2026-12-02T11:00:00",
                    }
                ).encode("utf-8"),
                headers={
                    "Content-Type": "application/json",
                    "Authorization": f"Bearer {token}",
                },
                method="POST",
            )
            with urlopen(post_req) as resp:
                self.assertEqual(resp.status, 201)

            post_json(
                "/api/categories",
                {"id": "private_a", "name": "Private A", "type": "expense"},
                token,
            )
            post_json(
                "/api/profile",
                {"user_name": "User A", "monthly_budget_rp": 900_000},
                token,
            )
            updated_settings = put_json(
                "/api/profile",
                {
                    "user_name": "Updated User A",
                    "preferences": {"sound_enabled": False},
                    "alert_thresholds": [50, 90],
                },
                token,
            )
            self.assertEqual(updated_settings["user_name"], "Updated User A")
            self.assertFalse(updated_settings["preferences"]["sound_enabled"])
            self.assertEqual(updated_settings["alert_thresholds"], [50, 90])

            bootstrap_req = Request(
                f"{base}/api/bootstrap?year=2026&month=12&period=weekly",
                headers={"Authorization": f"Bearer {token}"},
            )
            with urlopen(bootstrap_req) as resp:
                boot = json.loads(resp.read().decode("utf-8"))
                self.assertEqual(boot["engine"], "python-sqlite3")
                self.assertEqual(len(boot["transactions"]), 1)
                self.assertEqual(
                    boot["analytics"]["summary"]["monthly_expense_rp"],
                    42_000,
                )

            second_auth_req = Request(
                f"{base}/api/auth/register",
                data=json.dumps(
                    {
                        "full_name": "API User Two",
                        "email": "api-two@example.com",
                        "password": "securepassword2",
                    }
                ).encode("utf-8"),
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            with urlopen(second_auth_req) as resp:
                json.loads(resp.read().decode("utf-8"))
            second_token = post_json(
                "/api/auth/login",
                {"email": "api-two@example.com", "password": "securepassword2"},
            )["token"]
            second_bootstrap_req = Request(
                f"{base}/api/bootstrap?year=2026&month=12&period=weekly",
                headers={"Authorization": f"Bearer {second_token}"},
            )
            with urlopen(second_bootstrap_req) as resp:
                second_boot = json.loads(resp.read().decode("utf-8"))
                self.assertEqual(second_boot["transactions"], [])
                self.assertEqual(
                    second_boot["analytics"]["summary"]["monthly_expense_rp"], 0
                )
                self.assertNotIn(
                    "private_a", [category["id"] for category in second_boot["categories"]]
                )
            second_profile_req = Request(
                f"{base}/api/profile",
                headers={"Authorization": f"Bearer {second_token}"},
            )
            with urlopen(second_profile_req) as resp:
                second_profile = json.loads(resp.read().decode("utf-8"))
                self.assertEqual(second_profile["user_name"], "API User Two")
                self.assertEqual(second_profile["monthly_budget_rp"], 2_500_000)
            second_summary_req = Request(
                f"{base}/api/summary?year=2026&month=12",
                headers={"Authorization": f"Bearer {second_token}"},
            )
            with urlopen(second_summary_req) as resp:
                self.assertEqual(
                    json.loads(resp.read().decode("utf-8"))["net_cashflow_rp"], 0
                )

            default_recovery = post_json(
                "/api/auth/forgot-password", {"email": "api-one@example.com"}
            )
            self.assertNotIn("reset_code", default_recovery)
            with patch.dict(os.environ, {"PINOT_DEMO_RECOVERY_CODES": "1"}):
                demo_code = post_json(
                    "/api/auth/forgot-password", {"email": "api-one@example.com"}
                )["reset_code"]
            self.assertEqual(len(demo_code), 6)
            wrong_reset_req = Request(
                f"{base}/api/auth/reset-password",
                data=json.dumps({
                    "email": "api-one@example.com",
                    "token": "000000",
                    "new_password": "passwordnew99",
                }).encode("utf-8"),
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            with self.assertRaises(HTTPError) as wrong_code:
                urlopen(wrong_reset_req)
            self.assertEqual(wrong_code.exception.code, 400)
            wrong_code.exception.close()

            with patch.dict(os.environ, {"PINOT_DEMO_RECOVERY_CODES": "1"}):
                expired_code = post_json(
                    "/api/auth/forgot-password", {"email": "api-one@example.com"}
                )["reset_code"]
            with self.repo._connect() as connection:
                connection.execute(
                    "UPDATE password_resets SET expires_at = ? WHERE email = ? AND used = 0",
                    ("2000-01-01T00:00:00", "api-one@example.com"),
                )
                connection.commit()
            expired_reset_req = Request(
                f"{base}/api/auth/reset-password",
                data=json.dumps({
                    "email": "api-one@example.com",
                    "token": expired_code,
                    "new_password": "passwordnew99",
                }).encode("utf-8"),
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            with self.assertRaises(HTTPError) as expired:
                urlopen(expired_reset_req)
            self.assertEqual(expired.exception.code, 400)
            expired.exception.close()

            with patch.dict(os.environ, {"PINOT_DEMO_RECOVERY_CODES": "1"}):
                valid_code = post_json(
                    "/api/auth/forgot-password", {"email": "api-one@example.com"}
                )["reset_code"]
            reset_result = post_json(
                "/api/auth/reset-password",
                {
                    "email": "api-one@example.com",
                    "token": valid_code,
                    "new_password": "passwordnew99",
                },
            )
            self.assertTrue(reset_result["password_updated"])
            with self.assertRaises(HTTPError) as invalidated_by_reset:
                urlopen(bootstrap_req)
            invalidated_by_reset.exception.close()

            token = post_json(
                "/api/auth/login",
                {"email": "api-one@example.com", "password": "passwordnew99"},
            )["token"]
            bootstrap_req = Request(
                f"{base}/api/bootstrap?year=2026&month=12&period=weekly",
                headers={"Authorization": f"Bearer {token}"},
            )
            with urlopen(second_bootstrap_req) as resp:
                self.assertEqual(
                    json.loads(resp.read().decode("utf-8"))["transactions"], []
                )

            updated_account = put_json(
                "/api/profile",
                {
                    "full_name": "Updated API User One",
                    "email": "api-one-updated@example.com",
                },
                token,
            )
            self.assertEqual(
                updated_account["user"]["full_name"], "Updated API User One"
            )
            self.assertEqual(
                updated_account["user"]["email"], "api-one-updated@example.com"
            )

            logout_req = Request(
                f"{base}/api/auth/logout",
                headers={"Authorization": f"Bearer {token}"},
                method="POST",
            )
            with urlopen(logout_req) as resp:
                self.assertEqual(resp.status, 200)
            with self.assertRaises(HTTPError) as denied_after_logout:
                urlopen(bootstrap_req)
            denied_after_logout.exception.close()
        finally:
            server.shutdown()
            server.server_close()

        exit_code = run_cli(
            [
                "--db",
                str(self.db_path),
                "parse-qris",
                "QRIS Fore Coffee Rp 34.000 berhasil",
                "--save",
            ]
        )
        self.assertEqual(exit_code, 0)
        self.assertTrue(
            any(
                "Fore Coffee" in tx["title"]
                for tx in self.repo.list_transactions()
            )
        )

    def test_all_financial_http_endpoints_reject_missing_tokens(self) -> None:
        server = PinotHTTPServer(("127.0.0.1", 0), make_handler(self.repo))
        port = server.server_address[1]
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            base = f"http://127.0.0.1:{port}"
            with urlopen(f"{base}/api/health") as health_response:
                self.assertEqual(
                    json.loads(health_response.read().decode())["status"], "ok"
                )
            protected = [
                ("GET", "/api/bootstrap"),
                ("GET", "/api/profile"),
                ("GET", "/api/categories"),
                ("GET", "/api/transactions"),
                ("GET", "/api/summary"),
                ("GET", "/api/analytics"),
                ("GET", "/api/export.csv"),
                ("GET", "/api/report.txt"),
                ("POST", "/api/profile"),
                ("POST", "/api/categories"),
                ("POST", "/api/transactions"),
                ("POST", "/api/budget"),
                ("POST", "/api/parse-qris"),
                ("POST", "/api/scan-receipt"),
                ("PUT", "/api/transactions/no-such-id"),
                ("DELETE", "/api/transactions/no-such-id"),
            ]
            for method, path in protected:
                with self.subTest(method=method, path=path):
                    body = b"{}" if method in ("POST", "PUT") else None
                    request = Request(
                        f"{base}{path}",
                        data=body,
                        headers={"Content-Type": "application/json"},
                        method=method,
                    )
                    with self.assertRaises(HTTPError) as denied:
                        urlopen(request)
                    self.assertEqual(denied.exception.code, 401)
                    denied.exception.close()
        finally:
            server.shutdown()
            server.server_close()

    def test_multiline_transfer_receipt_parser_and_ocr_endpoint(self) -> None:
        raw_multiline = (
            "18:35 5G\n"
            "m-Transfer\n"
            "TRANSAKSI BERHASIL\n"
            "Tanggal: 05/12/2026 18:34:12\n"
            "Penerima\n"
            "FORE COFFEE SENOPATI\n"
            "Biaya Admin: Rp 0\n"
            "Total Transaksi: Rp 38.500,00\n"
            "Saldo Akhir: Rp 4.500.000\n"
            "Metode: BCA Transfer\n"
            "No. Referensi: 992837461029\n"
        )
        parsed = parse_qris_receipt_text(raw_multiline)
        self.assertEqual(parsed["title"], "FORE COFFEE SENOPATI")
        self.assertEqual(parsed["amount_rp"], 38_500)
        self.assertEqual(parsed["category_id"], "dining")
        self.assertEqual(parsed["payment_method"], "Bank Transfer")

        # Personal bank transfer without food/shop keywords -> 'transfer' (NOT 'dining' or false 'air' match)
        personal_tf = parse_qris_receipt_text(
            "m-Transfer\nBERHASIL\nPenerima: FAJAR KHAIRUL\nBank Tujuan: BCA\nNominal: Rp 150.000\nBiaya Admin: Rp 0"
        )
        self.assertEqual(personal_tf["title"], "FAJAR KHAIRUL")
        self.assertEqual(personal_tf["amount_rp"], 150_000)
        self.assertEqual(personal_tf["category_id"], "transfer")
        self.assertLess(personal_tf["confidence"], 0.58)

        # Personal bank transfer WITH Berita/Catatan -> classifies according to Berita!
        noted_tf = parse_qris_receipt_text(
            "Transfer Berhasil\nPenerima: MUHAMMAD RIZKY\nNominal: Rp 450.000\nBerita: bayar listrik kos"
        )
        self.assertEqual(noted_tf["category_id"], "bills")
        self.assertEqual(noted_tf["note"], "bayar listrik kos")

        # Physical paper shopping receipt ("Struk Kasir") with Subtotal, PPN, Grand Total, Tunai, Kembalian
        physical_struk = parse_qris_receipt_text(
            "PT. INDOMARCO PRISMATAMA\n"
            "JL. MARGONDA RAYA NO. 12 DEPOK\n"
            "05/12/2026 19:05 KASIR: RINA\n"
            "ROTI SARI ROTI 12.000\n"
            "SABUN MANDI 28.500\n"
            "SUBTOTAL 40.500\n"
            "PPN 11% 4.455\n"
            "TOTAL BELANJA 44.955\n"
            "TUNAI 100.000\n"
            "KEMBALI 55.045\n"
            "TERIMA KASIH\n"
        )
        self.assertEqual(physical_struk["title"], "Indomaret")
        self.assertEqual(physical_struk["amount_rp"], 44_955)
        self.assertEqual(physical_struk["category_id"], "shopping")
        self.assertEqual(physical_struk["payment_method"], "Cash")

        try:
            import base64
            import io
            from PIL import Image, ImageDraw
        except ImportError:
            return

        img = Image.new("RGB", (680, 340), "white")
        draw = ImageDraw.Draw(img)
        draw.text((30, 30), "PEMBAYARAN QRIS BERHASIL", fill="black")
        draw.text((30, 80), "Merchant: INDOMARET POINT DEPOK", fill="black")
        draw.text((30, 130), "Total Bayar: Rp 54.000", fill="black")
        draw.text((30, 180), "Metode: GoPay QRIS", fill="black")
        buf = io.BytesIO()
        img.save(buf, format="PNG")
        b64_png = base64.b64encode(buf.getvalue()).decode("ascii")

        server = PinotHTTPServer(("127.0.0.1", 0), make_handler(self.repo))
        port = server.server_address[1]
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            base = f"http://127.0.0.1:{port}"
            reg_req = Request(
                f"{base}/api/auth/register",
                data=json.dumps(
                    {
                        "full_name": "Shidqi Tester",
                        "email": "shidqi@pinot.app",
                        "password": "password123",
                    }
                ).encode("utf-8"),
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            with urlopen(reg_req) as reg_res:
                token = json.loads(reg_res.read().decode())["token"]

            scan_req = Request(
                f"{base}/api/scan-receipt",
                data=json.dumps(
                    {
                        "filename": "struk_indomaret.png",
                        "image_base64": b64_png,
                        "auto_save": True,
                    }
                ).encode("utf-8"),
                headers={
                    "Content-Type": "application/json",
                    "Authorization": f"Bearer {token}",
                },
                method="POST",
            )
            with urlopen(scan_req) as scan_res:
                scan_payload = json.loads(scan_res.read().decode())
                self.assertEqual(scan_payload["draft"]["amount_rp"], 54_000)
                self.assertEqual(scan_payload["draft"]["category_id"], "shopping")
                self.assertIn("saved_transaction", scan_payload)
                self.assertEqual(
                    scan_payload["saved_transaction"]["amount_rp"], 54_000
                )
                self.assertEqual(
                    scan_payload["saved_transaction"]["type"], "expense"
                )
        finally:
            server.shutdown()
            server.server_close()

    def test_cross_month_recap_and_xlsx_export(self) -> None:
        import io
        import zipfile

        self.repo.upsert_transaction(
            {
                "id": "tx_nov_inc",
                "title": "Nov Salary",
                "amount_rp": 3_000_000,
                "type": "income",
                "category_id": "allowance",
                "date": "2026-11-02T09:00:00",
                "payment_method": "Bank Transfer",
            }
        )
        self.repo.upsert_transaction(
            {
                "id": "tx_nov_exp",
                "title": "Nov Dining",
                "amount_rp": 1_000_000,
                "type": "expense",
                "category_id": "dining",
                "date": "2026-11-15T12:00:00",
                "payment_method": "QRIS",
            }
        )
        self.repo.upsert_transaction(
            {
                "id": "tx_dec_inc",
                "title": "Dec Salary",
                "amount_rp": 4_500_000,
                "type": "income",
                "category_id": "allowance",
                "date": "2026-12-01T09:00:00",
                "payment_method": "Bank Transfer",
            }
        )
        self.repo.upsert_transaction(
            {
                "id": "tx_dec_exp",
                "title": "=SUM(A1:A2)",
                "amount_rp": 500_000,
                "type": "expense",
                "category_id": "dining",
                "date": "2026-12-04T12:00:00",
                "payment_method": "QRIS",
            }
        )

        bundle = self.repo.compute_analytics_bundle(2026, 12, period="weekly")
        recap = bundle["cross_month_recap"]
        self.assertEqual(len(recap["months"]), 6)
        self.assertEqual(recap["months"][-1]["full_label"], "Dec 2026")
        self.assertEqual(recap["months"][-2]["full_label"], "Nov 2026")
        comp = recap["comparison"]
        self.assertEqual(comp["income_delta_rp"], 1_500_000)
        self.assertEqual(comp["income_delta_percent"], 50.0)
        self.assertEqual(comp["expense_delta_rp"], -500_000)
        self.assertEqual(comp["expense_delta_percent"], -50.0)

        xlsx_bytes = self.repo.export_xlsx(year=2026, month=12)
        self.assertTrue(xlsx_bytes.startswith(b"PK"))
        with zipfile.ZipFile(io.BytesIO(xlsx_bytes), "r") as zf:
            names = set(zf.namelist())
            self.assertIn("xl/workbook.xml", names)
            self.assertIn("xl/worksheets/sheet1.xml", names)
            self.assertIn("xl/worksheets/sheet2.xml", names)
            sheet1_xml = zf.read("xl/worksheets/sheet1.xml").decode("utf-8")
            # Formula injection must be neutralized with leading apostrophe
            self.assertIn("'=SUM(A1:A2)", sheet1_xml)
            self.assertIn("500000", sheet1_xml)
            sheet2_xml = zf.read("xl/worksheets/sheet2.xml").decode("utf-8")
            self.assertIn("Dec 2026", sheet2_xml)
            self.assertIn("Nov 2026", sheet2_xml)

    def test_savings_goals_table_crud_and_legacy_migration(self) -> None:
        created = self.repo.upsert_savings_goal(
            {
                "id": "goal_laptop",
                "title": "Laptop Baru",
                "target_rp": 10_000_000,
                "saved_rp": 1_500_000,
                "color_hex": "#2563EB",
            }
        )
        self.assertEqual(created["id"], "goal_laptop")
        self.assertEqual(created["saved_rp"], 1_500_000)

        contributed = self.repo.contribute_savings_goal("goal_laptop", 500_000)
        self.assertIsNotNone(contributed)
        self.assertEqual(contributed["saved_rp"], 2_000_000)
        self.assertIsNone(self.repo.contribute_savings_goal("missing_goal", 100_000))

        boot = self.repo.build_bootstrap_payload(2026, 12)
        self.assertEqual(len(boot["savings_goals"]), 1)
        self.assertEqual(boot["savings_goals"][0]["saved_rp"], 2_000_000)

        self.assertTrue(self.repo.delete_savings_goal("goal_laptop"))
        self.assertEqual(self.repo.list_savings_goals(), [])

        # Verify automatic migration from legacy settings.user_preferences JSON
        legacy_db = Path(self.tmp_dir.name) / "legacy_goals.sqlite3"
        legacy_repo = CashFlowRepository(legacy_db)
        legacy_repo.update_preferences(
            {
                "savings_goals": [
                    {
                        "id": "goal_old_1",
                        "title": "Dana Darurat",
                        "target_rp": 5_000_000,
                        "saved_rp": 750_000,
                        "color_hex": "#16A34A",
                    }
                ]
            }
        )
        reopened = CashFlowRepository(legacy_db)
        migrated = reopened.list_savings_goals()
        self.assertEqual(len(migrated), 1)
        self.assertEqual(migrated[0]["id"], "goal_old_1")
        self.assertEqual(migrated[0]["title"], "Dana Darurat")
        self.assertEqual(migrated[0]["saved_rp"], 750_000)

    def test_chunked_transfer_encoding_register(self) -> None:
        import http.client

        server = PinotHTTPServer(("127.0.0.1", 0), make_handler(self.repo))
        port = server.server_address[1]
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        try:
            payload = json.dumps(
                {
                    "full_name": "Chunked User",
                    "email": "chunked@pinot.app",
                    "password": "password123",
                }
            ).encode("utf-8")
            part1, part2 = payload[:24], payload[24:]
            chunked_body = (
                f"{len(part1):x}\r\n".encode("ascii")
                + part1
                + b"\r\n"
                + f"{len(part2):x}\r\n".encode("ascii")
                + part2
                + b"\r\n0\r\n\r\n"
            )
            conn = http.client.HTTPConnection("127.0.0.1", port, timeout=5)
            conn.putrequest("POST", "/api/auth/register")
            conn.putheader("Content-Type", "application/json")
            conn.putheader("Transfer-Encoding", "chunked")
            conn.endheaders()
            conn.send(chunked_body)
            resp = conn.getresponse()
            data = json.loads(resp.read().decode("utf-8"))
            conn.close()

            self.assertEqual(resp.status, 201)
            self.assertEqual(data["user"]["full_name"], "Chunked User")
            self.assertEqual(data["user"]["email"], "chunked@pinot.app")
            self.assertTrue(data["token"])
        finally:
            server.shutdown()
            server.server_close()

    def test_resolve_db_path_env_precedence(self):
        from unittest.mock import patch
        from backend.cashflow_api import DEFAULT_DB_PATH, resolve_db_path

        with patch.dict("os.environ", {}, clear=True):
            self.assertEqual(resolve_db_path(), DEFAULT_DB_PATH)

        with patch.dict(
            "os.environ",
            {"RAILWAY_VOLUME_MOUNT_PATH": "/data"},
            clear=True,
        ):
            self.assertEqual(resolve_db_path(), Path("/data/pinot_cashflow.sqlite3"))

        with patch.dict(
            "os.environ",
            {
                "RAILWAY_VOLUME_MOUNT_PATH": "/railway",
                "PINOT_DATA_DIR": "/custom/dir",
            },
            clear=True,
        ):
            self.assertEqual(
                resolve_db_path(), Path("/custom/dir/pinot_cashflow.sqlite3")
            )

        with patch.dict(
            "os.environ",
            {
                "RAILWAY_VOLUME_MOUNT_PATH": "/railway",
                "PINOT_DATA_DIR": "/custom/dir",
                "PINOT_DB_PATH": "/explicit/pinot.sqlite3",
            },
            clear=True,
        ):
            self.assertEqual(resolve_db_path(), Path("/explicit/pinot.sqlite3"))


if __name__ == "__main__":
    unittest.main()
