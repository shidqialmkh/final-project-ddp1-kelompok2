from datetime import datetime
import json
from pathlib import Path
import tempfile
import threading
import unittest
from urllib.request import Request, urlopen

from backend.analytics_engine import (
    compute_spending_forecast,
    compute_trend_bars,
    format_compact_rupiah,
    format_rupiah,
)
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

        with self.assertRaises(ValueError):
            self.repo.login_account("nadia@ui.ac.id", "password_salah")

        reset_req = self.repo.request_password_reset("nadia@ui.ac.id")
        self.assertTrue(reset_req["registered"])
        code = reset_req["reset_code"]
        self.assertEqual(len(code), 6)

        self.repo.confirm_password_reset("nadia@ui.ac.id", code, "passwordbaru99")
        logged_after_reset = self.repo.login_account("nadia@ui.ac.id", "passwordbaru99")
        self.assertEqual(logged_after_reset["email"], "nadia@ui.ac.id")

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
            with urlopen(f"{base}/api/health") as resp:
                health = json.loads(resp.read().decode("utf-8"))
                self.assertEqual(health["status"], "ok")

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
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            with urlopen(post_req) as resp:
                self.assertEqual(resp.status, 201)

            with urlopen(f"{base}/api/bootstrap?year=2026&month=12&period=weekly") as resp:
                boot = json.loads(resp.read().decode("utf-8"))
                self.assertEqual(boot["engine"], "python-sqlite3")
                self.assertEqual(len(boot["transactions"]), 1)
                self.assertEqual(
                    boot["analytics"]["summary"]["monthly_expense_rp"],
                    42_000,
                )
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
        self.assertEqual(len(self.repo.list_transactions()), 2)


if __name__ == "__main__":
    unittest.main()
