"""Tests for Settings-page backend features: change password, delete account,
and custom-category rename/delete."""

import json
from pathlib import Path
import tempfile
import threading
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from backend.cashflow_api import (
    CashFlowRepository,
    PinotHTTPServer,
    make_handler,
    user_repository_for,
)


class AccountSettingsRepoTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.db_path = Path(self.tmp.name) / "main.sqlite3"
        self.repo = CashFlowRepository(self.db_path)
        self.user = self.repo.register_account(
            "Test User", "test@example.com", "oldpassword1"
        )
        self.token_a = self.repo.create_login_session(self.user["id"])
        self.token_b = self.repo.create_login_session(self.user["id"])

    def tearDown(self) -> None:
        self.tmp.cleanup()

    # ---- change password -------------------------------------------------
    def test_change_password_validations(self) -> None:
        uid = self.user["id"]
        with self.assertRaisesRegex(ValueError, "Current password is incorrect"):
            self.repo.change_account_password(uid, "wrong-password", "newpassword1")
        with self.assertRaisesRegex(ValueError, "at least 8"):
            self.repo.change_account_password(uid, "oldpassword1", "short")
        with self.assertRaisesRegex(ValueError, "different"):
            self.repo.change_account_password(uid, "oldpassword1", "oldpassword1")

    def test_change_password_keeps_own_session_and_revokes_others(self) -> None:
        self.repo.change_account_password(
            self.user["id"], "oldpassword1", "newpassword1", keep_token=self.token_a
        )
        self.assertIsNotNone(self.repo.get_session_user(self.token_a))
        self.assertIsNone(self.repo.get_session_user(self.token_b))
        with self.assertRaises(ValueError):
            self.repo.login_account(
                "test@example.com", "oldpassword1", auto_provision_demo=False
            )
        again = self.repo.login_account(
            "test@example.com", "newpassword1", auto_provision_demo=False
        )
        self.assertEqual(again["id"], self.user["id"])

    # ---- delete account --------------------------------------------------
    def test_delete_account_requires_password_and_removes_everything(self) -> None:
        user_repo = user_repository_for(self.repo, self.user)
        data_file = Path(user_repo.db_path)
        self.assertTrue(data_file.exists())

        with self.assertRaisesRegex(ValueError, "Password is incorrect"):
            self.repo.delete_account(self.user["id"], "wrong-password")
        self.assertTrue(data_file.exists())
        self.assertIsNotNone(self.repo.get_session_user(self.token_a))

        result = self.repo.delete_account(self.user["id"], "oldpassword1")
        self.assertTrue(result["deleted"])
        self.assertFalse(data_file.exists())
        self.assertIsNone(self.repo.get_session_user(self.token_a))
        self.assertIsNone(self.repo.get_session_user(self.token_b))
        with self.assertRaises(ValueError):
            self.repo.login_account(
                "test@example.com", "oldpassword1", auto_provision_demo=False
            )
        # The email can be registered again after deletion.
        self.repo.register_account("Again", "test@example.com", "anotherpass1")

    # ---- categories ------------------------------------------------------
    def _make_custom(self, repo: CashFlowRepository, cat_id: str, name: str, kind: str):
        return repo.add_category({"id": cat_id, "name": name, "type": kind})

    def test_rename_custom_category(self) -> None:
        repo = self.repo
        self._make_custom(repo, "custom_a", "Coffee", "expense")
        self._make_custom(repo, "custom_b", "Books", "expense")

        renamed = repo.update_custom_category("custom_a", {"name": "  Cafe  "})
        self.assertEqual(renamed["name"], "Cafe")
        self.assertIn("Cafe", [c["name"] for c in repo.list_categories()])

        with self.assertRaisesRegex(ValueError, "empty"):
            repo.update_custom_category("custom_a", {"name": "   "})
        with self.assertRaisesRegex(ValueError, "already exists"):
            repo.update_custom_category("custom_b", {"name": "cafe"})
        with self.assertRaisesRegex(ValueError, "Built-in"):
            repo.update_custom_category("dining", {"name": "Food"})
        self.assertIsNone(repo.update_custom_category("nope", {"name": "X"}))

    def test_delete_custom_category_moves_transactions(self) -> None:
        repo = self.repo
        self._make_custom(repo, "custom_a", "Coffee", "expense")
        repo.upsert_transaction(
            {
                "id": "tx1",
                "title": "Latte",
                "amount_rp": 30_000,
                "type": "expense",
                "category_id": "custom_a",
                "date": "2026-12-05T10:00:00",
            }
        )

        with self.assertRaisesRegex(ValueError, "Choose a category"):
            repo.delete_custom_category("custom_a")
        with self.assertRaisesRegex(ValueError, "same type"):
            repo.delete_custom_category("custom_a", "allowance")
        with self.assertRaisesRegex(ValueError, "not found"):
            repo.delete_custom_category("custom_a", "missing")
        with self.assertRaisesRegex(ValueError, "Built-in"):
            repo.delete_custom_category("dining", "transport")

        result = repo.delete_custom_category("custom_a", "dining")
        self.assertEqual(result["moved_transactions"], 1)
        self.assertEqual(result["reassigned_to"], "dining")
        self.assertNotIn("custom_a", [c["id"] for c in repo.list_categories()])
        moved = [t for t in repo.list_transactions() if t["id"] == "tx1"][0]
        self.assertEqual(moved["category_id"], "dining")
        self.assertIsNone(repo.delete_custom_category("custom_a", "dining"))

    def test_delete_unused_custom_category_needs_no_target(self) -> None:
        self._make_custom(self.repo, "custom_x", "Hobby", "expense")
        result = self.repo.delete_custom_category("custom_x")
        self.assertEqual(result["moved_transactions"], 0)
        self.assertIsNone(result["reassigned_to"])


class AccountSettingsHttpTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.repo = CashFlowRepository(Path(self.tmp.name) / "main.sqlite3")
        self.server = PinotHTTPServer(("127.0.0.1", 0), make_handler(self.repo))
        self.base = f"http://127.0.0.1:{self.server.server_address[1]}"
        threading.Thread(target=self.server.serve_forever, daemon=True).start()

    def tearDown(self) -> None:
        self.server.shutdown()
        self.server.server_close()
        self.tmp.cleanup()

    def call(self, method: str, path: str, payload=None, token=None):
        headers = {"Content-Type": "application/json"}
        if token:
            headers["Authorization"] = f"Bearer {token}"
        data = json.dumps(payload).encode("utf-8") if payload is not None else None
        req = Request(f"{self.base}{path}", data=data, headers=headers, method=method)
        try:
            with urlopen(req) as resp:
                return resp.status, json.loads(resp.read().decode("utf-8"))
        except HTTPError as exc:
            body = json.loads(exc.read().decode("utf-8"))
            exc.close()
            return exc.code, body

    def test_endpoints_require_a_session(self) -> None:
        for method, path, payload in (
            ("POST", "/api/auth/change-password", {}),
            ("POST", "/api/auth/delete-account", {}),
            ("PUT", "/api/categories/custom_a", {"name": "X"}),
            ("DELETE", "/api/categories/custom_a", None),
        ):
            status, _ = self.call(method, path, payload)
            self.assertEqual(status, 401, f"{method} {path}")

    def test_full_settings_flow(self) -> None:
        status, reg = self.call(
            "POST",
            "/api/auth/register",
            {"full_name": "Flow User", "email": "flow@example.com", "password": "firstpass12"},
        )
        self.assertEqual(status, 201)
        token = reg["token"]

        # Change password: wrong current -> 400, then success.
        status, body = self.call(
            "POST",
            "/api/auth/change-password",
            {"current_password": "nope-nope", "new_password": "secondpass12"},
            token,
        )
        self.assertEqual((status, body["error"]), (400, "Current password is incorrect."))
        status, _ = self.call(
            "POST",
            "/api/auth/change-password",
            {"current_password": "firstpass12", "new_password": "secondpass12"},
            token,
        )
        self.assertEqual(status, 200)
        status, _ = self.call("GET", "/api/profile", None, token)
        self.assertEqual(status, 200)  # own session stays valid

        # Categories over HTTP.
        status, _ = self.call(
            "POST", "/api/categories", {"id": "custom_t", "name": "Tea", "type": "expense"}, token
        )
        self.assertEqual(status, 201)
        status, body = self.call("PUT", "/api/categories/custom_t", {"name": "Green Tea"}, token)
        self.assertEqual((status, body["name"]), (200, "Green Tea"))
        status, _ = self.call("PUT", "/api/categories/dining", {"name": "Food"}, token)
        self.assertEqual(status, 400)
        status, _ = self.call("PUT", "/api/categories/missing", {"name": "Food"}, token)
        self.assertEqual(status, 404)
        status, body = self.call("DELETE", "/api/categories/custom_t", None, token)
        self.assertEqual((status, body["deleted"]), (200, True))
        status, _ = self.call("DELETE", "/api/categories/custom_t", None, token)
        self.assertEqual(status, 404)

        # Delete account: wrong password -> 400, correct -> 200, session dead.
        status, _ = self.call(
            "POST", "/api/auth/delete-account", {"password": "wrongwrong"}, token
        )
        self.assertEqual(status, 400)
        status, body = self.call(
            "POST", "/api/auth/delete-account", {"password": "secondpass12"}, token
        )
        self.assertEqual((status, body["deleted"]), (200, True))
        status, _ = self.call("GET", "/api/profile", None, token)
        self.assertEqual(status, 401)
        status, _ = self.call(
            "POST", "/api/auth/login", {"email": "flow@example.com", "password": "secondpass12"}
        )
        self.assertEqual(status, 401)


if __name__ == "__main__":
    unittest.main()
