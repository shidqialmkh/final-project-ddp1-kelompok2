"""
PINOT Cash Flow & Analytics Backend Engine (Kelompok 2 — DDP 1)

Pure Python standard-library REST API using sqlite3, http.server, json, and csv.
Stores nominal Rupiah strictly as positive integers (no floating-point rounding bugs).
"""

from __future__ import annotations

from contextlib import closing
import csv
import io
import json
import os
import re
import sqlite3
from datetime import datetime
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import parse_qs, urlparse

DEFAULT_DB_PATH = Path(__file__).resolve().parent / "pinot_cashflow.sqlite3"

CATEGORY_KEYWORDS: dict[str, list[str]] = {
    "dining": ["kopi", "coffee", "cafe", "grabfood", "gofood", "resto", "makan", "bakery", "tea"],
    "transport": ["mrt", "transjakarta", "krl", "gojek", "grab", "parkir", "tol", "bensin", "pertamina"],
    "shopping": ["indomaret", "alfamart", "superindo", "gramedia", "tokopedia", "shopee", "minimarket"],
    "bills": ["pln", "listrik", "wifi", "internet", "pulsa", "pdam", "token", "laundry", "kost"],
    "entertainment": ["xxi", "cinema", "cgv", "spotify", "netflix", "game", "tiket"],
}


def sanitize_csv_cell(value: Any) -> str:
    """Prevent spreadsheet formula injection (=, +, -, @) when exporting CSV."""
    text = str(value if value is not None else "").strip()
    if text and text[0] in ("=", "+", "-", "@"):
        return f"'{text}"
    return text


def parse_qris_receipt_text(raw_text: str) -> dict[str, Any]:
    """Extract merchant title, integer Rupiah amount, and suggested category from receipt text."""
    cleaned = raw_text.strip()
    if not cleaned:
        raise ValueError("Receipt text cannot be empty.")

    # Prefer numbers preceded by Rp / IDR / Total, otherwise pick the largest plausible nominal
    rp_matches = re.findall(
        r"(?:rp|idr|total|bayar|nominal)\s*[:.]?\s*(\d[\d.,]*)",
        cleaned,
        flags=re.IGNORECASE,
    )
    candidates = rp_matches or re.findall(r"\b(\d[\d.,]{2,})\b", cleaned)

    parsed_amounts: list[int] = []
    for token in candidates:
        # Remove thousands separators (. or ,) and trailing ,00 decimals
        normalized = re.sub(r"[.,]00$", "", token)
        digits = re.sub(r"[^0-9]", "", normalized)
        if digits:
            val = int(digits)
            if 500 <= val <= 500_000_000:
                parsed_amounts.append(val)

    amount_rp = max(parsed_amounts) if parsed_amounts else 25000

    # Clean title candidate
    title = re.sub(r"(?:rp|idr)\s*[:.]?\s*[\d.,]+", "", cleaned, flags=re.IGNORECASE)
    title = re.sub(
        r"\b(qris|pembayaran|berhasil|sukses|transaksi|ref|tanggal|total)\b",
        "",
        title,
        flags=re.IGNORECASE,
    )
    title = re.sub(r"\s+", " ", title).strip(" -·:,.")
    if not title:
        title = "Scanned QRIS Merchant"
    title = title[:80]

    lower_blob = cleaned.lower()
    suggested_category = "dining"
    for cat_id, keywords in CATEGORY_KEYWORDS.items():
        if any(kw in lower_blob for kw in keywords):
            suggested_category = cat_id
            break

    return {
        "title": title,
        "amount_rp": amount_rp,
        "category_id": suggested_category,
        "payment_method": "QRIS",
    }


class CashFlowRepository:
    """SQLite-backed storage and financial summary calculator for PINOT."""

    def __init__(self, db_path: str | Path = DEFAULT_DB_PATH) -> None:
        self.db_path = str(db_path)
        self._init_schema()

    def _connect(self) -> Any:
        conn = sqlite3.connect(self.db_path)
        conn.row_factory = sqlite3.Row
        return closing(conn)

    def _init_schema(self) -> None:
        with self._connect() as conn:
            conn.execute(
                """
                CREATE TABLE IF NOT EXISTS settings (
                    key TEXT PRIMARY KEY,
                    value TEXT NOT NULL
                )
                """
            )
            conn.execute(
                """
                CREATE TABLE IF NOT EXISTS transactions (
                    id TEXT PRIMARY KEY,
                    title TEXT NOT NULL,
                    amount_rp INTEGER NOT NULL CHECK (amount_rp > 0),
                    tx_type TEXT NOT NULL CHECK (tx_type IN ('income', 'expense')),
                    category_id TEXT NOT NULL,
                    tx_date TEXT NOT NULL,
                    payment_method TEXT NOT NULL DEFAULT 'QRIS',
                    note TEXT NOT NULL DEFAULT '',
                    is_auto_scanned INTEGER NOT NULL DEFAULT 0
                )
                """
            )
            conn.execute(
                "INSERT OR IGNORE INTO settings (key, value) VALUES ('monthly_budget_rp', '2500000')"
            )
            conn.commit()

    def get_monthly_budget(self) -> int:
        with self._connect() as conn:
            row = conn.execute(
                "SELECT value FROM settings WHERE key = 'monthly_budget_rp'"
            ).fetchone()
            return int(row["value"]) if row else 2500000

    def set_monthly_budget(self, limit_rp: int) -> int:
        if limit_rp < 0:
            raise ValueError("Monthly budget cannot be negative.")
        with self._connect() as conn:
            conn.execute(
                "INSERT INTO settings (key, value) VALUES ('monthly_budget_rp', ?) "
                "ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                (str(int(limit_rp)),),
            )
            conn.commit()
        return int(limit_rp)

    def list_transactions(
        self, year: int | None = None, month: int | None = None
    ) -> list[dict[str, Any]]:
        query = "SELECT * FROM transactions"
        params: list[Any] = []
        if year is not None and month is not None:
            prefix = f"{year:04d}-{month:02d}"
            query += " WHERE substr(tx_date, 1, 7) = ?"
            params.append(prefix)
        query += " ORDER BY tx_date DESC"

        with self._connect() as conn:
            rows = conn.execute(query, params).fetchall()
            return [self._row_to_dict(r) for r in rows]

    def upsert_transaction(self, payload: dict[str, Any]) -> dict[str, Any]:
        tx_id = str(payload.get("id") or f"tx_{int(datetime.now().timestamp() * 1000000)}")
        title = str(payload.get("title") or "").strip()
        if not title:
            raise ValueError("Transaction title cannot be empty.")

        amount_rp = int(payload.get("amount_rp", 0))
        if amount_rp <= 0:
            raise ValueError("Amount (amount_rp) must be a positive integer.")

        tx_type = str(payload.get("type") or payload.get("tx_type") or "expense").lower()
        if tx_type not in ("income", "expense"):
            raise ValueError("Transaction type must be 'income' or 'expense'.")

        category_id = str(payload.get("category_id") or "dining").strip()
        tx_date = str(payload.get("date") or payload.get("tx_date") or datetime.now().isoformat())
        payment_method = str(payload.get("payment_method") or "QRIS").strip()
        note = str(payload.get("note") or "").strip()
        is_auto_scanned = 1 if payload.get("is_auto_scanned") else 0

        with self._connect() as conn:
            conn.execute(
                """
                INSERT INTO transactions (
                    id, title, amount_rp, tx_type, category_id,
                    tx_date, payment_method, note, is_auto_scanned
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET
                    title = excluded.title,
                    amount_rp = excluded.amount_rp,
                    tx_type = excluded.tx_type,
                    category_id = excluded.category_id,
                    tx_date = excluded.tx_date,
                    payment_method = excluded.payment_method,
                    note = excluded.note,
                    is_auto_scanned = excluded.is_auto_scanned
                """,
                (
                    tx_id,
                    title,
                    amount_rp,
                    tx_type,
                    category_id,
                    tx_date,
                    payment_method,
                    note,
                    is_auto_scanned,
                ),
            )
            conn.commit()
            row = conn.execute(
                "SELECT * FROM transactions WHERE id = ?", (tx_id,)
            ).fetchone()
            return self._row_to_dict(row)

    def delete_transaction(self, tx_id: str) -> bool:
        with self._connect() as conn:
            cur = conn.execute("DELETE FROM transactions WHERE id = ?", (tx_id,))
            conn.commit()
            return cur.rowcount > 0

    def compute_monthly_summary(self, year: int, month: int) -> dict[str, Any]:
        all_txs = self.list_transactions()
        month_txs = self.list_transactions(year=year, month=month)

        total_balance_rp = sum(
            t["amount_rp"] if t["type"] == "income" else -t["amount_rp"]
            for t in all_txs
        )
        monthly_income_rp = sum(
            t["amount_rp"] for t in month_txs if t["type"] == "income"
        )
        monthly_expense_rp = sum(
            t["amount_rp"] for t in month_txs if t["type"] == "expense"
        )
        net_cashflow_rp = monthly_income_rp - monthly_expense_rp

        budget_rp = self.get_monthly_budget()
        usage_pct = round((monthly_expense_rp * 100) / budget_rp) if budget_rp > 0 else 0

        cat_totals: dict[str, int] = {}
        for t in month_txs:
            if t["type"] == "expense":
                cid = t["category_id"]
                cat_totals[cid] = cat_totals.get(cid, 0) + t["amount_rp"]

        breakdown = [
            {
                "category_id": cid,
                "amount_rp": amt,
                "percentage": round((amt * 100.0) / monthly_expense_rp, 1)
                if monthly_expense_rp > 0
                else 0.0,
            }
            for cid, amt in sorted(cat_totals.items(), key=lambda kv: kv[1], reverse=True)
        ]

        return {
            "year": year,
            "month": month,
            "total_balance_rp": total_balance_rp,
            "monthly_income_rp": monthly_income_rp,
            "monthly_expense_rp": monthly_expense_rp,
            "net_cashflow_rp": net_cashflow_rp,
            "monthly_budget": {
                "limit_rp": budget_rp,
                "spent_rp": monthly_expense_rp,
                "remaining_rp": budget_rp - monthly_expense_rp,
                "usage_percent": usage_pct,
                "is_warning": 80 <= usage_pct <= 100 if budget_rp > 0 else False,
                "is_over_budget": usage_pct > 100 if budget_rp > 0 else False,
            },
            "category_breakdown": breakdown,
        }

    def export_csv(self) -> str:
        txs = self.list_transactions()
        output = io.StringIO()
        writer = csv.writer(output)
        writer.writerow(
            [
                "id",
                "date",
                "type",
                "title",
                "category_id",
                "amount_rp",
                "payment_method",
                "is_qris_scanned",
                "note",
            ]
        )
        for t in txs:
            writer.writerow(
                [
                    sanitize_csv_cell(t["id"]),
                    sanitize_csv_cell(t["date"]),
                    sanitize_csv_cell(t["type"]),
                    sanitize_csv_cell(t["title"]),
                    sanitize_csv_cell(t["category_id"]),
                    t["amount_rp"],
                    sanitize_csv_cell(t["payment_method"]),
                    "yes" if t["is_auto_scanned"] else "no",
                    sanitize_csv_cell(t["note"]),
                ]
            )
        return output.getvalue()

    @staticmethod
    def _row_to_dict(row: sqlite3.Row) -> dict[str, Any]:
        return {
            "id": row["id"],
            "title": row["title"],
            "amount_rp": int(row["amount_rp"]),
            "type": row["tx_type"],
            "category_id": row["category_id"],
            "date": row["tx_date"],
            "payment_method": row["payment_method"],
            "note": row["note"],
            "is_auto_scanned": bool(row["is_auto_scanned"]),
        }


def make_handler(repo: CashFlowRepository) -> type[BaseHTTPRequestHandler]:
    class PinotApiHandler(BaseHTTPRequestHandler):
        def _send_cors(self) -> None:
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header(
                "Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS"
            )
            self.send_header("Access-Control-Allow-Headers", "Content-Type")

        def _send_json(self, status: int, data: Any) -> None:
            body = json.dumps(data, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self._send_cors()
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def _read_json(self) -> dict[str, Any]:
            length = int(self.headers.get("Content-Length", "0"))
            raw = self.rfile.read(length).decode("utf-8") if length > 0 else "{}"
            return json.loads(raw or "{}")

        def do_OPTIONS(self) -> None:  # noqa: N802
            self.send_response(HTTPStatus.NO_CONTENT)
            self._send_cors()
            self.end_headers()

        def do_GET(self) -> None:  # noqa: N802
            parsed = urlparse(self.path)
            qs = parse_qs(parsed.query)

            if parsed.path == "/api/health":
                self._send_json(HTTPStatus.OK, {"status": "ok", "service": "pinot-python-api"})
                return

            if parsed.path == "/api/transactions":
                year = int(qs["year"][0]) if "year" in qs else None
                month = int(qs["month"][0]) if "month" in qs else None
                items = repo.list_transactions(year=year, month=month)
                self._send_json(
                    HTTPStatus.OK,
                    {
                        "monthly_budget_rp": repo.get_monthly_budget(),
                        "items": items,
                    },
                )
                return

            if parsed.path == "/api/summary":
                now = datetime.now()
                year = int(qs.get("year", [str(now.year)])[0])
                month = int(qs.get("month", [str(now.month)])[0])
                self._send_json(HTTPStatus.OK, repo.compute_monthly_summary(year, month))
                return

            if parsed.path == "/api/export.csv":
                csv_data = repo.export_csv().encode("utf-8")
                self.send_response(HTTPStatus.OK)
                self._send_cors()
                self.send_header("Content-Type", "text/csv; charset=utf-8")
                self.send_header(
                    "Content-Disposition", 'attachment; filename="pinot_transactions.csv"'
                )
                self.send_header("Content-Length", str(len(csv_data)))
                self.end_headers()
                self.wfile.write(csv_data)
                return

            self._send_json(HTTPStatus.NOT_FOUND, {"error": "Endpoint not found"})

        def do_POST(self) -> None:  # noqa: N802
            parsed = urlparse(self.path)
            try:
                body = self._read_json()
                if parsed.path == "/api/transactions":
                    saved = repo.upsert_transaction(body)
                    self._send_json(HTTPStatus.CREATED, saved)
                    return
                if parsed.path == "/api/budget":
                    limit_rp = repo.set_monthly_budget(int(body.get("limit_rp", 0)))
                    self._send_json(HTTPStatus.OK, {"monthly_budget_rp": limit_rp})
                    return
                if parsed.path == "/api/parse-qris":
                    draft = parse_qris_receipt_text(str(body.get("text", "")))
                    self._send_json(HTTPStatus.OK, draft)
                    return
                self._send_json(HTTPStatus.NOT_FOUND, {"error": "Endpoint not found"})
            except ValueError as exc:
                self._send_json(HTTPStatus.BAD_REQUEST, {"error": str(exc)})

        def do_PUT(self) -> None:  # noqa: N802
            parsed = urlparse(self.path)
            if parsed.path.startswith("/api/transactions/"):
                tx_id = parsed.path.rsplit("/", 1)[-1]
                try:
                    body = self._read_json()
                    body["id"] = tx_id
                    saved = repo.upsert_transaction(body)
                    self._send_json(HTTPStatus.OK, saved)
                except ValueError as exc:
                    self._send_json(HTTPStatus.BAD_REQUEST, {"error": str(exc)})
                return
            self._send_json(HTTPStatus.NOT_FOUND, {"error": "Endpoint not found"})

        def do_DELETE(self) -> None:  # noqa: N802
            parsed = urlparse(self.path)
            if parsed.path.startswith("/api/transactions/"):
                tx_id = parsed.path.rsplit("/", 1)[-1]
                deleted = repo.delete_transaction(tx_id)
                self._send_json(HTTPStatus.OK, {"deleted": deleted, "id": tx_id})
                return
            self._send_json(HTTPStatus.NOT_FOUND, {"error": "Endpoint not found"})

        def log_message(self, fmt: str, *args: Any) -> None:
            # Keep server logs clean without printing sensitive user notes or tokens
            return

    return PinotApiHandler


def run_server(host: str = "127.0.0.1", port: int = 8050) -> None:
    repo = CashFlowRepository(DEFAULT_DB_PATH)
    server = ThreadingHTTPServer((host, port), make_handler(repo))
    print(f"PINOT Python API running on http://{host}:{port}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nShutting down PINOT Python API.")
    finally:
        server.server_close()


if __name__ == "__main__":
    port_env = int(os.environ.get("PINOT_API_PORT", "8050"))
    run_server(port=port_env)
