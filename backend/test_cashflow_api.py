import tempfile
import unittest
from pathlib import Path

from backend.cashflow_api import (
    CashFlowRepository,
    parse_qris_receipt_text,
    sanitize_csv_cell,
)


class PinotCashFlowBackendTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp_dir = tempfile.TemporaryDirectory()
        self.db_path = Path(self.tmp_dir.name) / "test_pinot.sqlite3"
        self.repo = CashFlowRepository(self.db_path)

    def tearDown(self) -> None:
        self.tmp_dir.cleanup()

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

    def test_qris_receipt_parser(self) -> None:
        draft = parse_qris_receipt_text("QRIS Kopi Kenangan Total Rp 38.000 berhasil")
        self.assertEqual(draft["amount_rp"], 38_000)
        self.assertEqual(draft["category_id"], "dining")
        self.assertIn("Kopi Kenangan", draft["title"])

        transit = parse_qris_receipt_text("Pembayaran MRT Jakarta IDR 14.000 sukses")
        self.assertEqual(transit["amount_rp"], 14_000)
        self.assertEqual(transit["category_id"], "transport")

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


if __name__ == "__main__":
    unittest.main()
