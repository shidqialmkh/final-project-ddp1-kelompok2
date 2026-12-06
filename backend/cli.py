"""
PINOT Pure-Python Command Line Financial Suite (Kelompok 2 — DDP 1)

Allows running PINOT's complete financial engine directly in Python without UI:
- `python3 -m backend.cli report`        -> Full monthly financial & forecast report
- `python3 -m backend.cli ledger`        -> Grouped transaction history with filters
- `python3 -m backend.cli add ...`       -> Record income or expense from CLI
- `python3 -m backend.cli parse-qris ..` -> Extract structured draft from receipt text
- `python3 -m backend.cli budget ...`    -> Update monthly budget limit
- `python3 -m backend.cli export-csv`    -> Export sanitized CSV file
"""

from __future__ import annotations

import argparse
from datetime import datetime
from pathlib import Path
import sys
from typing import Sequence

from backend.analytics_engine import format_rupiah
from backend.cashflow_api import (
    DEFAULT_DB_PATH,
    CashFlowRepository,
    parse_qris_receipt_text,
)
from backend.insights_engine import (
    build_pro_insights_report,
    compute_weekly_streak,
    render_ascii_bar_chart,
    simulate_what_if,
)


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="python3 -m backend.cli",
        description="PINOT Smart Personal Expense Tracker — Pure Python Engine CLI",
    )
    parser.add_argument(
        "--db",
        default=str(DEFAULT_DB_PATH),
        help="Path to SQLite database file (defaults to backend/pinot_cashflow.sqlite3)",
    )

    sub = parser.add_subparsers(dest="command")

    rep = sub.add_parser("report", help="Print monthly financial summary, forecast & insight")
    rep.add_argument("--year", type=int, default=datetime.now().year)
    rep.add_argument("--month", type=int, default=datetime.now().month)

    led = sub.add_parser("ledger", help="Search and list grouped cash flow ledger")
    led.add_argument("--year", type=int, default=datetime.now().year)
    led.add_argument("--month", type=int, default=datetime.now().month)
    led.add_argument("--type", choices=["all", "income", "expense"], default="all")
    led.add_argument("--category", default=None)
    led.add_argument("--query", default="")

    add_p = sub.add_parser("add", help="Add a new income or expense transaction")
    add_p.add_argument("--title", required=True, help="Merchant or income title")
    add_p.add_argument("--amount", type=int, required=True, help="Positive integer Rupiah")
    add_p.add_argument("--type", choices=["income", "expense"], default="expense")
    add_p.add_argument("--category", default="dining")
    add_p.add_argument("--method", default="QRIS")
    add_p.add_argument("--note", default="")

    qris_p = sub.add_parser("parse-qris", help="Parse raw QRIS receipt text into draft")
    qris_p.add_argument("text", help="Receipt string, e.g. 'QRIS Kopi Tuku Rp 31.000 berhasil'")
    qris_p.add_argument(
        "--save",
        action="store_true",
        help="Immediately save the parsed QRIS transaction into SQLite",
    )

    bud_p = sub.add_parser("budget", help="Set monthly spending budget limit in Rupiah")
    bud_p.add_argument("limit_rp", type=int, help="Monthly budget limit (integer Rupiah)")

    csv_p = sub.add_parser("export-csv", help="Export transactions to a CSV file")
    csv_p.add_argument(
        "--out",
        default="pinot_transactions_export.csv",
        help="Output CSV file path",
    )

    streak_p = sub.add_parser("streak", help="Show 7-day smart spend streak & no-spend days")
    streak_p.add_argument("--days", type=int, default=7)

    whatif_p = sub.add_parser("what-if", help="Run What-If daily savings simulator")
    whatif_p.add_argument("--cut", type=int, default=25000, help="Daily expense cut in Rupiah")
    whatif_p.add_argument("--year", type=int, default=datetime.now().year)
    whatif_p.add_argument("--month", type=int, default=datetime.now().month)

    ins_p = sub.add_parser("insights", help="Show recurring expenses, anomalies, 50/30/20 & chart")
    ins_p.add_argument("--year", type=int, default=datetime.now().year)
    ins_p.add_argument("--month", type=int, default=datetime.now().month)

    goals_p = sub.add_parser("goals", help="List, add, or top-up savings goals")
    goals_p.add_argument("--add", default=None, help="New goal title")
    goals_p.add_argument("--target", type=int, default=0, help="Target amount in Rupiah")
    goals_p.add_argument("--saved", type=int, default=0, help="Initial saved amount in Rupiah")

    return parser


def run_cli(argv: Sequence[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    repo = CashFlowRepository(args.db, seed_if_empty=True)

    cmd = args.command or "report"

    if cmd == "report":
        year = getattr(args, "year", datetime.now().year)
        month = getattr(args, "month", datetime.now().month)
        print(repo.export_monthly_report_text(year, month))
        return 0

    if cmd == "ledger":
        result = repo.query_ledger(
            year=args.year,
            month=args.month,
            tx_type=args.type,
            category_id=args.category,
            query=args.query,
        )
        print(f"PINOT Cash Flow Ledger ({result['count']} matching transactions)")
        print("-" * 58)
        if not result["sections"]:
            print("No matching transactions found.")
            return 0
        for section in result["sections"]:
            net_str = format_rupiah(section["day_net_rp"], signed=True)
            print(f"\n[{section['date_label']}]  Net: {net_str}")
            for tx in section["items"]:
                amt_str = format_rupiah(tx["amount_rp"], tx_type=tx["type"])
                qris_tag = " [QRIS-Auto]" if tx["is_auto_scanned"] else ""
                print(
                    f"  • {tx['title']:<26} {amt_str:>15}  "
                    f"({tx['category_id']} · {tx['payment_method']}){qris_tag}"
                )
        return 0

    if cmd == "add":
        saved = repo.upsert_transaction(
            {
                "title": args.title,
                "amount_rp": args.amount,
                "type": args.type,
                "category_id": args.category,
                "payment_method": args.method,
                "note": args.note,
            }
        )
        print(
            f"Saved {saved['type']}: {saved['title']} "
            f"({format_rupiah(saved['amount_rp'], tx_type=saved['type'])})"
        )
        return 0

    if cmd == "parse-qris":
        draft = parse_qris_receipt_text(args.text)
        print("Parsed QRIS Receipt Draft:")
        print(f"  Merchant   : {draft['title']}")
        print(f"  Amount     : {format_rupiah(draft['amount_rp'])}")
        print(f"  Category   : {draft['category_id']} (confidence {int(draft['confidence'] * 100)}%)")
        print(f"  Method     : {draft['payment_method']}")
        if args.save:
            saved = repo.upsert_transaction({**draft, "is_auto_scanned": True})
            print(f"  -> Saved to SQLite with ID {saved['id']}")
        return 0

    if cmd == "budget":
        limit_val = repo.set_monthly_budget(args.limit_rp)
        print(f"Updated monthly budget limit to {format_rupiah(limit_val)}")
        return 0

    if cmd == "export-csv":
        out_path = Path(args.out)
        out_path.write_text(repo.export_csv(), encoding="utf-8")
        print(f"Exported CSV report to {out_path.resolve()}")
        return 0

    if cmd == "streak":
        now = datetime.now()
        bundle = repo.compute_analytics_bundle(now.year, now.month)
        streak = compute_weekly_streak(
            repo.list_transactions(),
            safe_daily_limit_rp=int(bundle["forecast"].get("safe_daily_spend_rp", 0) or 0),
            monthly_budget_rp=repo.get_monthly_budget(),
            window_days=args.days,
        )
        print(
            f"PINOT Smart Spend Streak: {streak['current_streak_days']} day(s) "
            f"(No-Spend: {streak['no_spend_days']}, Limit: {format_rupiah(streak['effective_daily_limit_rp'])}/day)"
        )
        chart = render_ascii_bar_chart(
            [(f"{d['weekday']} {d['date'][5:]}", d["spent_rp"]) for d in streak["days"]],
            title="Daily Spending Window",
        )
        print(chart)
        return 0

    if cmd == "what-if":
        bundle = repo.compute_analytics_bundle(args.year, args.month)
        sim = simulate_what_if(
            projected_expense_rp=int(bundle["forecast"].get("projected_expense_rp", 0) or 0),
            daily_cut_rp=args.cut,
            remaining_days=int(bundle["forecast"].get("remaining_days", 1) or 1),
            current_health_score=int(bundle["forecast"].get("health_score", 70) or 70),
            monthly_budget_rp=repo.get_monthly_budget(),
            savings_goals=repo.list_savings_goals(),
        )
        print(f"PINOT What-If Simulator (Cut {format_rupiah(sim['daily_cut_rp'])}/day)")
        print("-" * 58)
        print(f"  Projected Expense  : {format_rupiah(sim['base_projected_expense_rp'])} -> {format_rupiah(sim['simulated_projected_expense_rp'])}")
        print(f"  Extra Monthly Save : +{format_rupiah(sim['extra_monthly_saved_rp'])} ({sim['remaining_days']} days left)")
        print(f"  Annualized Savings : +{format_rupiah(sim['annualized_savings_rp'])} / year")
        print(f"  Health Score Boost : {sim['base_health_score']} -> {sim['simulated_health_score']} (+{sim['health_score_delta']})")
        if sim["goal_projections"]:
            print("  Savings Goal ETAs  :")
            for g in sim["goal_projections"]:
                print(
                    f"    • {g['title']}: {g['days_to_complete']} days "
                    f"(est. {g['estimated_completion_date']})"
                )
        return 0

    if cmd == "insights":
        bundle = repo.compute_analytics_bundle(args.year, args.month)
        report = build_pro_insights_report(
            all_transactions=repo.list_transactions(),
            summary=bundle["summary"],
            forecast=bundle["forecast"],
            savings_goals=repo.list_savings_goals(),
            year=args.year,
            month=args.month,
        )
        print(f"PINOT Behavioral Insights — {args.year}-{args.month:02d}")
        print("=" * 58)
        print(report["summary_text"])
        breakdown = bundle["summary"].get("category_breakdown", [])
        if breakdown:
            print()
            print(
                render_ascii_bar_chart(
                    [(item["category_id"], item["amount_rp"]) for item in breakdown],
                    title="Category Spending Breakdown",
                )
            )
        buckets = report["budget_allocation_50_30_20"]["buckets"]
        print("\n50/30/20 Budget Allocation:")
        for key in ("needs", "wants", "savings"):
            b = buckets[key]
            print(
                f"  • {key.capitalize():<8}: {b['actual_percent']:>3}% "
                f"(target {b['target_percent']}%) — {format_rupiah(b['actual_rp'])} [{b['status']}]"
            )
        if report["recurring_expenses"]:
            print("\nTop Recurring Habits:")
            for rec in report["recurring_expenses"][:5]:
                print(
                    f"  • {rec['title']:<22} {rec['occurrences']}x ({rec['cadence']}) · "
                    f"est. {format_rupiah(rec['estimated_monthly_rp'])}/mo"
                )
        return 0

    if cmd == "goals":
        if args.add and args.target > 0:
            saved_goal = repo.upsert_savings_goal(
                {
                    "title": args.add,
                    "target_rp": args.target,
                    "saved_rp": max(0, args.saved),
                }
            )
            print(
                f"Saved goal '{saved_goal['title']}' "
                f"({format_rupiah(saved_goal['saved_rp'])} / {format_rupiah(saved_goal['target_rp'])})"
            )
        goals = repo.list_savings_goals()
        if not goals:
            print("No savings goals found.")
            return 0
        print(f"PINOT Savings Goals ({len(goals)}):")
        for g in goals:
            pct = round((g["saved_rp"] / g["target_rp"]) * 100) if g["target_rp"] > 0 else 0
            print(
                f"  • {g['title']:<24} {pct:>3}%  "
                f"({format_rupiah(g['saved_rp'])} / {format_rupiah(g['target_rp'])})"
            )
        return 0

    parser.print_help()
    return 1


if __name__ == "__main__":
    sys.exit(run_cli())
