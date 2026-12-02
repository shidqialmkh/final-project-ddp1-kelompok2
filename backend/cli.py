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

    parser.print_help()
    return 1


if __name__ == "__main__":
    sys.exit(run_cli())
