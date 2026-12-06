import tempfile
import unittest
from pathlib import Path

from app import app
from backend import auth_routes
from backend.cashflow_api import CashFlowRepository


class FlaskBootstrapRouteTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp_dir = tempfile.TemporaryDirectory()
        self.previous_repository = auth_routes.auth_repository
        auth_routes.auth_repository = CashFlowRepository(
            Path(self.tmp_dir.name) / "pinot_test.sqlite3"
        )
        self.client = app.test_client()

    def tearDown(self) -> None:
        auth_routes.auth_repository = self.previous_repository
        self.tmp_dir.cleanup()

    def _register_and_get_token(self) -> str:
        response = self.client.post(
            "/api/auth/register",
            json={
                "full_name": "Bootstrap Test User",
                "email": "bootstrap@example.test",
                "password": "bootstrap-test-password",
            },
        )
        self.assertEqual(response.status_code, 201)
        return response.get_json()["token"]

    def test_bootstrap_accepts_valid_auth_session_and_returns_flutter_payload(self) -> None:
        token = self._register_and_get_token()

        response = self.client.get(
            "/api/bootstrap?year=2026&month=12&period=weekly",
            headers={"Authorization": f"Bearer {token}"},
        )

        self.assertEqual(response.status_code, 200)
        payload = response.get_json()
        self.assertTrue(
            {
                "user_name",
                "monthly_budget_rp",
                "alert_thresholds",
                "preferences",
                "categories",
                "transactions",
                "analytics",
            }.issubset(payload)
        )
        self.assertEqual(payload["user_name"], "Bootstrap Test User")
        self.assertIsInstance(payload["alert_thresholds"], list)
        self.assertIsInstance(payload["preferences"], dict)
        self.assertTrue(payload["preferences"]["budget_alerts_enabled"])
        self.assertFalse(payload["preferences"]["transaction_reminders_enabled"])
        self.assertIsInstance(payload["categories"], list)
        self.assertIsInstance(payload["transactions"], list)
        self.assertIsInstance(payload["analytics"], dict)

    def test_bootstrap_rejects_missing_bearer_token(self) -> None:
        response = self.client.get("/api/bootstrap?year=2026&month=12")

        self.assertEqual(response.status_code, 401)
        self.assertFalse(response.get_json()["success"])

    def test_bootstrap_rejects_invalid_bearer_token(self) -> None:
        response = self.client.get(
            "/api/bootstrap?year=2026&month=12",
            headers={"Authorization": "Bearer invalid-test-token"},
        )

        self.assertEqual(response.status_code, 401)
        self.assertFalse(response.get_json()["success"])

    def test_profile_requires_a_valid_bearer_token(self) -> None:
        response = self.client.get("/api/profile")

        self.assertEqual(response.status_code, 401)
        self.assertFalse(response.get_json()["success"])

    def test_profile_update_persists_authenticated_user_details(self) -> None:
        token = self._register_and_get_token()
        headers = {"Authorization": f"Bearer {token}"}

        response = self.client.put(
            "/api/profile",
            headers=headers,
            json={
                "full_name": "Updated Test User",
                "email": "updated@example.test",
            },
        )

        self.assertEqual(response.status_code, 200)
        updated_user = response.get_json()["user"]
        self.assertEqual(updated_user["full_name"], "Updated Test User")
        self.assertEqual(updated_user["email"], "updated@example.test")
        self.assertTrue(updated_user["id"])
        stored = self.client.get("/api/profile", headers=headers).get_json()["user"]
        self.assertEqual(stored["full_name"], "Updated Test User")
        self.assertEqual(stored["email"], "updated@example.test")

    def test_profile_update_is_bound_to_bearer_user_and_enforces_unique_email(self) -> None:
        first_token = self._register_and_get_token()
        second_response = self.client.post(
            "/api/auth/register",
            json={
                "full_name": "Second Test User",
                "email": "second@example.test",
                "password": "second-test-password",
            },
        )
        self.assertEqual(second_response.status_code, 201)
        second_token = second_response.get_json()["token"]

        forbidden_update = self.client.put(
            "/api/profile",
            headers={"Authorization": f"Bearer {first_token}"},
            json={
                "user_id": second_response.get_json()["user"]["id"],
                "full_name": "Should Not Apply",
                "email": "attacker@example.test",
            },
        )
        self.assertEqual(forbidden_update.status_code, 400)

        duplicate_email = self.client.put(
            "/api/profile",
            headers={"Authorization": f"Bearer {first_token}"},
            json={
                "full_name": "Updated First User",
                "email": "second@example.test",
            },
        )
        self.assertEqual(duplicate_email.status_code, 400)

        first_profile = self.client.get(
            "/api/profile",
            headers={"Authorization": f"Bearer {first_token}"},
        ).get_json()["user"]
        second_profile = self.client.get(
            "/api/profile",
            headers={"Authorization": f"Bearer {second_token}"},
        ).get_json()["user"]
        self.assertEqual(first_profile["full_name"], "Bootstrap Test User")
        self.assertEqual(first_profile["email"], "bootstrap@example.test")
        self.assertEqual(second_profile["full_name"], "Second Test User")
        self.assertEqual(second_profile["email"], "second@example.test")

    def test_profile_supports_browser_preflight(self) -> None:
        response = self.client.options(
            "/api/profile",
            headers={
                "Origin": "http://localhost:3000",
                "Access-Control-Request-Method": "PUT",
                "Access-Control-Request-Headers": "authorization,content-type",
            },
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            response.headers["Access-Control-Allow-Origin"], "*"
        )
        self.assertIn(
            "Authorization",
            response.headers["Access-Control-Allow-Headers"],
        )

    def test_profile_update_rejects_invalid_name_and_email(self) -> None:
        token = self._register_and_get_token()
        response = self.client.put(
            "/api/profile",
            headers={"Authorization": f"Bearer {token}"},
            json={"full_name": " ", "email": "not-an-email"},
        )

        self.assertEqual(response.status_code, 400)

    def test_profile_preferences_and_alert_thresholds_persist_for_account(self) -> None:
        token = self._register_and_get_token()
        headers = {"Authorization": f"Bearer {token}"}

        updated = self.client.post(
            "/api/profile",
            headers=headers,
            json={
                "alert_thresholds": [50, 90],
                "preferences": {
                    "budget_alerts_enabled": False,
                    "transaction_reminders_enabled": True,
                },
            },
        )

        self.assertEqual(updated.status_code, 200)
        payload = updated.get_json()
        self.assertEqual(payload["alert_thresholds"], [50, 90])
        self.assertFalse(payload["preferences"]["budget_alerts_enabled"])
        self.assertTrue(payload["preferences"]["transaction_reminders_enabled"])

        bootstrap = self.client.get(
            "/api/bootstrap?year=2026&month=12",
            headers=headers,
        )
        self.assertEqual(bootstrap.status_code, 200)
        persisted = bootstrap.get_json()
        self.assertEqual(persisted["alert_thresholds"], [50, 90])
        self.assertFalse(persisted["preferences"]["budget_alerts_enabled"])
        self.assertTrue(
            persisted["preferences"]["transaction_reminders_enabled"]
        )


if __name__ == "__main__":
    unittest.main()
