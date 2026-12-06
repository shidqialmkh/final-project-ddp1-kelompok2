"""
Comprehensive Pure-Python Unit Tests for PINOT Behavioral Insights Engine & CLI
Kelompok 2 — Dasar-Dasar Pemrograman 1 (DDP 1)
"""

from __future__ import annotations

from datetime import date, timedelta
import io
from contextlib import redirect_stdout
from pathlib import Path
import tempfile
import unittest

from backend.cli import run_cli
from backend.insights_engine import (
    build_pro_insights_report,
    compute_budget_allocation_plan,
    compute_weekly_streak,
    detect_recurring_expenses,
    detect_spending_anomalies,
    render_ascii_bar_chart,
    simulate_what_if,
)
from backend.sound_synth import SOUND_PRESETS, export_all_presets, synthesize_wav_bytes


class TestInsightsEngine(unittest.TestCase):
    def test_weekly_streak_and_no_spend_days(self) -> None:
        ref = date(2026, 12, 6)
        txs = [
            # 3 days ago: over limit (150k > 100k) -> breaks earlier streak
            {"type": "expense", "amount_rp": 150_000, "date": (ref - timedelta(days=3)).isoformat()},
            # 2 days ago: under limit (40k <= 100k)
            {"type": "expense", "amount_rp": 40_000, "date": (ref - timedelta(days=2)).isoformat()},
            # yesterday: no-spend day (0)
            # today: under limit (25k <= 100k)
            {"type": "expense", "amount_rp": 25_000, "date": ref.isoformat()},
            # income should be ignored
            {"type": "income", "amount_rp": 2_000_000, "date": ref.isoformat()},
        ]

        res = compute_weekly_streak(
            txs,
            safe_daily_limit_rp=100_000,
            reference_date=ref,
            window_days=7,
        )
        self.assertEqual(res["current_streak_days"], 3)
        self.assertEqual(res["longest_streak_days"], 3)
        self.assertEqual(res["no_spend_days"], 4)
        self.assertEqual(res["total_window_spent_rp"], 215_000)
        self.assertEqual(len(res["days"]), 7)

    def test_what_if_simulator_with_goals(self) -> None:
        sim = simulate_what_if(
            projected_expense_rp=3_000_000,
            daily_cut_rp=25_000,
            remaining_days=20,
            current_health_score=72,
            monthly_budget_rp=2_800_000,
            savings_goals=[
                {"id": "g1", "title": "Laptop Baru", "target_rp": 1_000_000, "saved_rp": 250_000},
                {"id": "g2", "title": "Completed Goal", "target_rp": 500_000, "saved_rp": 500_000},
            ],
        )
        self.assertEqual(sim["extra_monthly_saved_rp"], 500_000)
        self.assertEqual(sim["simulated_projected_expense_rp"], 2_500_000)
        self.assertTrue(sim["within_budget_after_cut"])
        self.assertGreater(sim["simulated_health_score"], 72)
        self.assertEqual(len(sim["goal_projections"]), 1)
        self.assertEqual(sim["goal_projections"][0]["days_to_complete"], 30)

    def test_detect_recurring_expenses(self) -> None:
        txs = [
            {"type": "expense", "title": "Kopi Kenangan", "amount_rp": 28_000, "category_id": "dining", "date": "2026-12-01"},
            {"type": "expense", "title": "Kopi Kenangan!", "amount_rp": 32_000, "category_id": "dining", "date": "2026-12-03"},
            {"type": "expense", "title": "Kopi Kenangan", "amount_rp": 30_000, "category_id": "dining", "date": "2026-12-05"},
            {"type": "expense", "title": "Spotify", "amount_rp": 55_000, "category_id": "entertainment", "date": "2026-11-01"},
            {"type": "expense", "title": "Spotify", "amount_rp": 55_000, "category_id": "entertainment", "date": "2026-12-01"},
            {"type": "expense", "title": "One-off Bookstore", "amount_rp": 120_000, "category_id": "education", "date": "2026-12-02"},
        ]
        recurring = detect_recurring_expenses(txs)
        self.assertEqual(len(recurring), 2)
        self.assertEqual(recurring[0]["merchant_key"], "kopi kenangan")
        self.assertEqual(recurring[0]["occurrences"], 3)
        self.assertEqual(recurring[0]["cadence"], "frequent")
        self.assertEqual(recurring[1]["merchant_key"], "spotify")
        self.assertEqual(recurring[1]["cadence"], "monthly")

    def test_detect_spending_anomalies(self) -> None:
        txs = [
            {"type": "expense", "category_id": "dining", "amount_rp": 400_000, "date": "2026-10-12"},
            {"type": "expense", "category_id": "dining", "amount_rp": 420_000, "date": "2026-11-12"},
            # December dining spikes to 820k (~2x average)
            {"type": "expense", "category_id": "dining", "amount_rp": 820_000, "date": "2026-12-05"},
            # Transport stays stable
            {"type": "expense", "category_id": "transport", "amount_rp": 200_000, "date": "2026-11-10"},
            {"type": "expense", "category_id": "transport", "amount_rp": 210_000, "date": "2026-12-05"},
        ]
        anomalies = detect_spending_anomalies(txs, year=2026, month=12)
        self.assertEqual(len(anomalies), 1)
        self.assertEqual(anomalies[0]["category_id"], "dining")
        self.assertEqual(anomalies[0]["severity"], "high")
        self.assertGreaterEqual(anomalies[0]["percent_above_baseline"], 95)

    def test_budget_allocation_50_30_20(self) -> None:
        plan = compute_budget_allocation_plan(
            monthly_income_rp=5_000_000,
            monthly_expense_rp=3_500_000,
            category_breakdown=[
                {"category_id": "bills", "amount_rp": 1_500_000},
                {"category_id": "transport", "amount_rp": 500_000},
                {"category_id": "dining", "amount_rp": 1_500_000},
            ],
            total_saved_in_goals_rp=5_250_000,
        )
        self.assertEqual(plan["buckets"]["needs"]["actual_rp"], 2_000_000)
        self.assertEqual(plan["buckets"]["needs"]["status"], "on_track")
        self.assertEqual(plan["buckets"]["wants"]["actual_rp"], 1_500_000)
        self.assertEqual(plan["buckets"]["savings"]["actual_rp"], 1_500_000)
        self.assertEqual(plan["buckets"]["savings"]["status"], "on_track")
        self.assertEqual(plan["emergency_fund"]["coverage_percent"], 50)

    def test_ascii_bar_chart_and_pro_report(self) -> None:
        chart = render_ascii_bar_chart(
            [("dining", 450_000), ("transport", 150_000)],
            title="Test Chart",
        )
        self.assertIn("Test Chart", chart)
        self.assertIn("dining", chart)
        self.assertIn("█", chart)

        report = build_pro_insights_report(
            all_transactions=[],
            summary={"monthly_income_rp": 3_000_000, "monthly_expense_rp": 1_000_000, "monthly_budget": {"limit_rp": 2_000_000}, "category_breakdown": []},
            forecast={"safe_daily_spend_rp": 50_000, "projected_expense_rp": 1_500_000, "remaining_days": 15, "health_score": 82},
            savings_goals=[],
            year=2026,
            month=12,
        )
        self.assertIn("weekly_streak", report)
        self.assertIn("what_if_sample", report)
        self.assertIn("budget_allocation_50_30_20", report)

    def test_cli_new_commands_execute_cleanly(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            db_path = str(Path(tmp) / "cli_test.sqlite3")
            for argv in (
                ["--db", db_path, "streak", "--days", "7"],
                ["--db", db_path, "what-if", "--cut", "25000"],
                ["--db", db_path, "insights"],
                ["--db", db_path, "goals", "--add", "Dana Darurat", "--target", "1000000", "--saved", "200000"],
            ):
                buf = io.StringIO()
                with redirect_stdout(buf):
                    code = run_cli(argv)
                self.assertEqual(code, 0, f"CLI failed for {argv}: {buf.getvalue()}")
                self.assertTrue(len(buf.getvalue().strip()) > 0)

    def test_procedural_sound_synthesizer(self) -> None:
        for preset in SOUND_PRESETS:
            wav_bytes = synthesize_wav_bytes(preset)
            self.assertTrue(wav_bytes.startswith(b"RIFF"))
            self.assertIn(b"WAVE", wav_bytes[:16])
            self.assertGreater(len(wav_bytes), 44)

        with tempfile.TemporaryDirectory() as tmp:
            written = export_all_presets(tmp)
            self.assertEqual(len(written), len(SOUND_PRESETS))
            for path in written:
                self.assertTrue(path.exists())

    def test_qris_parser_handles_ocr_typos_and_ignores_year_2026(self) -> None:
        from backend.qris_parser import parse_qris_receipt_text

        ocr_samples = [
            "Pembayaran QRIS\nQR CITITRANS APPS - JAKARTA SELATAN\nRpl75.000\n26 Nov 2026 • 12:39:15",
            "Pembayaran QRIS\nQR CITITRANS APPS - JAKARTA SELATAN\nRp 175 . 000\n26 Nov 2026 • 12:39:15",
            "Pembayaran QRIS\nQR CITITRANS APPS - JAKARTA SELATAN\nRp175.OOO\n26 Nov 2026 • 12:39:15",
        ]
        for sample in ocr_samples:
            parsed = parse_qris_receipt_text(sample)
            self.assertEqual(parsed["amount_rp"], 175_000, f"Failed for: {sample}")
            self.assertEqual(parsed["category_id"], "transport")

        from backend.qris_parser import extract_rupiah_candidates

        date_only = "Pembayaran QRIS\nQR CITITRANS APPS\n26 Nov 2026 • 12:39:15"
        self.assertEqual(extract_rupiah_candidates(date_only), [])


if __name__ == "__main__":
    unittest.main()
