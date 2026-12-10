"""
PINOT Cash Flow, Auth & Analytics Backend Engine (Kelompok 2 — DDP 1)

Primary Python engine for PINOT built strictly on the Python standard library
(`sqlite3`, `http.server`, `hashlib`, `json`, `csv`, `calendar`, `re`).
Stores nominal Rupiah strictly as positive integers (no floating-point rounding bugs)
and serves calculation, forecasting, authentication, QRIS parsing, and persistence
to the Flutter thin UI and Python CLI.
"""

from __future__ import annotations

from contextlib import closing
import csv
from datetime import datetime, timedelta
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import io
import json
import os
from pathlib import Path
import socketserver
import sqlite3
import threading
from typing import Any
from urllib.parse import parse_qs, unquote, urlparse
from xml.sax.saxutils import escape as xml_escape
import zipfile

try:
    from backend.analytics_engine import (
        DEFAULT_CATEGORIES,
        compute_cross_month_recap,
        compute_spending_forecast,
        compute_trend_bars,
        filter_and_group_ledger,
        format_compact_rupiah,
        format_rupiah,
        generate_smart_insight,
        render_monthly_text_report,
        shift_year_month,
    )
    from backend.auth_engine import (
        authenticate_user,
        change_user_password,
        create_password_reset_token,
        create_session,
        delete_user_account,
        init_auth_tables,
        register_user,
        resolve_session,
        revoke_session,
        reset_password_with_token,
        validate_email,
    )
    from backend.ocr_engine import (
        _ensure_macos_ocr_binary,
        decode_base64_payload,
        extract_text_from_receipt_bytes,
    )
    from backend.insights_engine import (
        build_pro_insights_report,
        compute_weekly_streak,
        simulate_what_if,
    )
    from backend.qris_parser import CATEGORY_KEYWORDS, parse_qris_receipt_text
except ImportError:
    from analytics_engine import (  # type: ignore[no-redef]
        DEFAULT_CATEGORIES,
        compute_cross_month_recap,
        compute_spending_forecast,
        compute_trend_bars,
        filter_and_group_ledger,
        format_compact_rupiah,
        format_rupiah,
        generate_smart_insight,
        render_monthly_text_report,
        shift_year_month,
    )
    from auth_engine import (  # type: ignore[no-redef]
        authenticate_user,
        change_user_password,
        create_password_reset_token,
        create_session,
        delete_user_account,
        init_auth_tables,
        register_user,
        resolve_session,
        revoke_session,
        reset_password_with_token,
        validate_email,
    )
    from ocr_engine import (  # type: ignore[no-redef]
        _ensure_macos_ocr_binary,
        decode_base64_payload,
        extract_text_from_receipt_bytes,
    )
    from insights_engine import (  # type: ignore[no-redef]
        build_pro_insights_report,
        compute_weekly_streak,
        simulate_what_if,
    )
    from qris_parser import (  # type: ignore[no-redef]
        CATEGORY_KEYWORDS,
        parse_qris_receipt_text,
    )

DEFAULT_DB_PATH = Path(__file__).resolve().parent / "pinot_cashflow.sqlite3"


def resolve_db_path() -> Path:
    """Resolve the SQLite database path from environment variables or default."""
    explicit_db = os.environ.get("PINOT_DB_PATH", "").strip()
    if explicit_db:
        return Path(explicit_db)
    data_dir = (
        os.environ.get("PINOT_DATA_DIR", "").strip()
        or os.environ.get("RAILWAY_VOLUME_MOUNT_PATH", "").strip()
    )
    if data_dir:
        return Path(data_dir) / "pinot_cashflow.sqlite3"
    return DEFAULT_DB_PATH


__all__ = [
    "CATEGORY_KEYWORDS",
    "CashFlowRepository",
    "DEFAULT_DB_PATH",
    "PinotHTTPServer",
    "format_compact_rupiah",
    "format_rupiah",
    "make_handler",
    "parse_qris_receipt_text",
    "resolve_db_path",
    "run_server",
    "sanitize_csv_cell",
]


def sanitize_csv_cell(value: Any) -> str:
    """Prevent spreadsheet formula injection (=, +, -, @) when exporting CSV."""
    text = str(value if value is not None else "").strip()
    if text and text[0] in ("=", "+", "-", "@"):
        return f"'{text}"
    return text


def _xlsx_col_letter(col_idx: int) -> str:
    """Convert 1-based column index to Excel column letters (1->A, 27->AA)."""
    result = ""
    n = col_idx
    while n > 0:
        n, rem = divmod(n - 1, 26)
        result = chr(65 + rem) + result
    return result


def _build_xlsx_sheet_xml(
    rows: list[list[Any]],
    *,
    col_widths: list[int] | None = None,
    bold_last_row: bool = False,
) -> str:
    """Render a minimal OpenXML worksheet XML with styled header and integer formatting."""
    parts = [
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>',
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">',
    ]
    if col_widths:
        parts.append("<cols>")
        for idx, width in enumerate(col_widths, start=1):
            parts.append(
                f'<col min="{idx}" max="{idx}" width="{width}" customWidth="1"/>'
            )
        parts.append("</cols>")

    parts.append("<sheetData>")
    total_rows = len(rows)
    for r_idx, row in enumerate(rows, start=1):
        is_header = r_idx == 1
        is_total = bold_last_row and r_idx == total_rows and total_rows > 1
        parts.append(f'<row r="{r_idx}">')
        for c_idx, val in enumerate(row, start=1):
            ref = f"{_xlsx_col_letter(c_idx)}{r_idx}"
            if isinstance(val, bool):
                text = "Yes" if val else "No"
                style = ' s="1"' if is_header else (' s="4"' if is_total else "")
                parts.append(
                    f'<c r="{ref}" t="inlineStr"{style}><is><t>{xml_escape(text)}</t></is></c>'
                )
            elif isinstance(val, (int, float)) and not is_header:
                style = ' s="3"' if is_total else ' s="2"'
                parts.append(f'<c r="{ref}"{style}><v>{val}</v></c>')
            else:
                safe_text = sanitize_csv_cell(val) if not is_header else str(val)
                style = ' s="1"' if is_header else (' s="4"' if is_total else "")
                parts.append(
                    f'<c r="{ref}" t="inlineStr"{style}><is><t>{xml_escape(safe_text)}</t></is></c>'
                )
        parts.append("</row>")
    parts.append("</sheetData>")
    parts.append("</worksheet>")
    return "".join(parts)


def build_xlsx_workbook(
    sheets: list[tuple[str, list[list[Any]], list[int] | None, bool]],
) -> bytes:
    """Build a valid multi-sheet Excel (.xlsx) workbook using only the Python stdlib."""
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        sheet_overrides = "".join(
            f'<Override PartName="/xl/worksheets/sheet{i}.xml" '
            'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
            for i in range(1, len(sheets) + 1)
        )
        zf.writestr(
            "[Content_Types].xml",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
            '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
            '<Default Extension="xml" ContentType="application/xml"/>'
            '<Override PartName="/xl/workbook.xml" '
            'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
            '<Override PartName="/xl/styles.xml" '
            'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
            f"{sheet_overrides}"
            "</Types>",
        )
        zf.writestr(
            "_rels/.rels",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" '
            'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
            'Target="xl/workbook.xml"/>'
            "</Relationships>",
        )

        wb_sheets = "".join(
            f'<sheet name="{xml_escape(name[:31])}" sheetId="{i}" r:id="rId{i}"/>'
            for i, (name, _, _, _) in enumerate(sheets, start=1)
        )
        zf.writestr(
            "xl/workbook.xml",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
            'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
            f"<sheets>{wb_sheets}</sheets>"
            "</workbook>",
        )

        wb_rels = "".join(
            f'<Relationship Id="rId{i}" '
            'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" '
            f'Target="worksheets/sheet{i}.xml"/>'
            for i in range(1, len(sheets) + 1)
        )
        styles_rid = len(sheets) + 1
        zf.writestr(
            "xl/_rels/workbook.xml.rels",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            f"{wb_rels}"
            f'<Relationship Id="rId{styles_rid}" '
            'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" '
            'Target="styles.xml"/>'
            "</Relationships>",
        )

        # Style 0: Normal | 1: Blue bold header | 2: Number #,##0 | 3: Bold #,##0 | 4: Bold text
        zf.writestr(
            "xl/styles.xml",
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
            '<fonts count="3">'
            '<font><sz val="11"/><name val="Calibri"/></font>'
            '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>'
            '<font><b/><sz val="11"/><color rgb="FF0F172A"/><name val="Calibri"/></font>'
            "</fonts>"
            '<fills count="3">'
            '<fill><patternFill patternType="none"/></fill>'
            '<fill><patternFill patternType="gray125"/></fill>'
            '<fill><patternFill patternType="solid"><fgColor rgb="FF2563EB"/><bgColor indexed="64"/></patternFill></fill>'
            "</fills>"
            '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
            '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
            '<cellXfs count="5">'
            '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
            '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/>'
            '<xf numFmtId="3" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
            '<xf numFmtId="3" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1" applyNumberFormat="1"/>'
            '<xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
            "</cellXfs>"
            "</styleSheet>",
        )

        for i, (_, rows, widths, bold_last) in enumerate(sheets, start=1):
            zf.writestr(
                f"xl/worksheets/sheet{i}.xml",
                _build_xlsx_sheet_xml(
                    rows, col_widths=widths, bold_last_row=bold_last
                ),
            )
    return buf.getvalue()


def build_synthetic_seed_transactions(now: datetime | None = None) -> list[dict[str, Any]]:
    """Build deterministic synthetic demo transactions in Python for first-run seeding."""
    base_now = now or datetime.now()

    def days_ago(offset: int, hour: int = 12, minute: int = 0) -> str:
        target = base_now - timedelta(days=offset)
        return datetime(target.year, target.month, target.day, hour, minute).isoformat()

    prev_year, prev_month = shift_year_month(base_now.year, base_now.month, -1)

    return [
        {
            "id": "tx_1",
            "title": "Kopi Kenangan",
            "amount_rp": 38_000,
            "type": "expense",
            "category_id": "dining",
            "date": days_ago(0, 9, 42),
            "payment_method": "QRIS",
            "note": "Iced Kopi Kenangan Mantan",
            "is_auto_scanned": True,
        },
        {
            "id": "tx_2",
            "title": "MRT Jakarta",
            "amount_rp": 14_000,
            "type": "expense",
            "category_id": "transport",
            "date": days_ago(0, 8, 15),
            "payment_method": "QRIS",
            "note": "Lebak Bulus - Bundaran HI",
            "is_auto_scanned": False,
        },
        {
            "id": "tx_3",
            "title": "Monthly Allowance",
            "amount_rp": 3_500_000,
            "type": "income",
            "category_id": "allowance",
            "date": days_ago(1, 10, 0),
            "payment_method": "Bank Transfer",
            "note": "Monthly living allowance",
            "is_auto_scanned": False,
        },
        {
            "id": "tx_4",
            "title": "Superindo Groceries",
            "amount_rp": 245_000,
            "type": "expense",
            "category_id": "shopping",
            "date": days_ago(1, 19, 20),
            "payment_method": "QRIS",
            "note": "Weekly fruits, milk & snacks",
            "is_auto_scanned": True,
        },
        {
            "id": "tx_5",
            "title": "PLN Electricity & Wi-Fi",
            "amount_rp": 420_000,
            "type": "expense",
            "category_id": "bills",
            "date": days_ago(2, 14, 10),
            "payment_method": "E-Wallet",
            "note": "Prepaid electricity token + internet share",
            "is_auto_scanned": False,
        },
        {
            "id": "tx_6",
            "title": "UI Design Freelance",
            "amount_rp": 1_250_000,
            "type": "income",
            "category_id": "freelance",
            "date": days_ago(3, 16, 45),
            "payment_method": "Bank Transfer",
            "note": "Landing page mockup project",
            "is_auto_scanned": False,
        },
        {
            "id": "tx_7",
            "title": "GrabFood Makan Siang",
            "amount_rp": 56_000,
            "type": "expense",
            "category_id": "dining",
            "date": days_ago(3, 12, 30),
            "payment_method": "E-Wallet",
            "note": "Lunch with study group",
            "is_auto_scanned": False,
        },
        {
            "id": "tx_8",
            "title": "Gramedia Campus Store",
            "amount_rp": 185_000,
            "type": "expense",
            "category_id": "shopping",
            "date": days_ago(5, 15, 0),
            "payment_method": "QRIS",
            "note": "Notebook & stationery",
            "is_auto_scanned": False,
        },
        {
            "id": "tx_9",
            "title": "Cinema XXI",
            "amount_rp": 65_000,
            "type": "expense",
            "category_id": "entertainment",
            "date": days_ago(6, 20, 0),
            "payment_method": "QRIS",
            "note": "Weekend movie ticket",
            "is_auto_scanned": False,
        },
        {
            "id": "tx_10",
            "title": "Previous Month Allowance",
            "amount_rp": 3_500_000,
            "type": "income",
            "category_id": "allowance",
            "date": datetime(prev_year, prev_month, 2, 9, 0).isoformat(),
            "payment_method": "Bank Transfer",
            "note": "",
            "is_auto_scanned": False,
        },
        {
            "id": "tx_11",
            "title": "Kost Utilities & Laundry",
            "amount_rp": 580_000,
            "type": "expense",
            "category_id": "bills",
            "date": datetime(prev_year, prev_month, 10, 18, 0).isoformat(),
            "payment_method": "Bank Transfer",
            "note": "",
            "is_auto_scanned": False,
        },
        {
            "id": "tx_12",
            "title": "Campus Canteen & Coffee",
            "amount_rp": 890_000,
            "type": "expense",
            "category_id": "dining",
            "date": datetime(prev_year, prev_month, 18, 13, 0).isoformat(),
            "payment_method": "QRIS",
            "note": "",
            "is_auto_scanned": False,
        },
        {
            "id": "tx_13",
            "title": "Commuter Line & Ride-hail",
            "amount_rp": 340_000,
            "type": "expense",
            "category_id": "transport",
            "date": datetime(prev_year, prev_month, 24, 8, 30).isoformat(),
            "payment_method": "E-Wallet",
            "note": "",
            "is_auto_scanned": False,
        },
    ]


class CashFlowRepository:
    """SQLite-backed storage, authentication, and financial summary engine for PINOT."""

    def __init__(
        self,
        db_path: str | Path = DEFAULT_DB_PATH,
        *,
        seed_if_empty: bool = False,
    ) -> None:
        self.db_path = str(db_path)
        if self.db_path != ":memory:":
            Path(self.db_path).parent.mkdir(parents=True, exist_ok=True)
        self._init_schema()
        if seed_if_empty:
            self.seed_demo_data_if_empty()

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
                CREATE TABLE IF NOT EXISTS categories (
                    id TEXT PRIMARY KEY,
                    name TEXT NOT NULL,
                    tx_type TEXT NOT NULL CHECK (tx_type IN ('income', 'expense')),
                    color_hex TEXT NOT NULL DEFAULT '#2563EB',
                    is_custom INTEGER NOT NULL DEFAULT 1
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
                """
                CREATE TABLE IF NOT EXISTS savings_goals (
                    id TEXT PRIMARY KEY,
                    title TEXT NOT NULL,
                    target_rp INTEGER NOT NULL CHECK (target_rp > 0),
                    saved_rp INTEGER NOT NULL DEFAULT 0 CHECK (saved_rp >= 0),
                    color_hex TEXT NOT NULL DEFAULT '#2563EB',
                    created_at TEXT NOT NULL
                )
                """
            )
            init_auth_tables(conn)
            self._migrate_legacy_savings_goals(conn)
            conn.execute(
                "INSERT OR IGNORE INTO settings (key, value) VALUES ('monthly_budget_rp', '2500000')"
            )
            conn.execute(
                "INSERT OR IGNORE INTO settings (key, value) VALUES ('user_name', 'Nadia Kusuma')"
            )
            for cat in DEFAULT_CATEGORIES:
                conn.execute(
                    """
                    INSERT OR IGNORE INTO categories (id, name, tx_type, color_hex, is_custom)
                    VALUES (?, ?, ?, ?, 0)
                    """,
                    (cat["id"], cat["name"], cat["type"], cat["color_hex"]),
                )
            conn.commit()

    @staticmethod
    def _migrate_legacy_savings_goals(conn: sqlite3.Connection) -> None:
        """One-time migration of legacy savings_goals stored in settings.user_preferences."""
        existing_cnt = conn.execute(
            "SELECT COUNT(*) AS cnt FROM savings_goals"
        ).fetchone()["cnt"]
        if int(existing_cnt) > 0:
            return
        row = conn.execute(
            "SELECT value FROM settings WHERE key = 'user_preferences'"
        ).fetchone()
        if not row:
            return
        try:
            prefs = json.loads(row["value"])
        except (ValueError, TypeError):
            return
        if not isinstance(prefs, dict):
            return
        legacy_goals = prefs.get("savings_goals")
        if not isinstance(legacy_goals, list) or not legacy_goals:
            return
        now_iso = datetime.now().isoformat()
        for idx, g in enumerate(legacy_goals):
            if not isinstance(g, dict):
                continue
            title = str(g.get("title", "")).strip()
            target_rp = int(g.get("target_rp", 0) or 0)
            saved_rp = max(0, int(g.get("saved_rp", 0) or 0))
            if not title or target_rp <= 0:
                continue
            goal_id = str(
                g.get("id") or f"goal_migrated_{idx}_{int(datetime.now().timestamp() * 1000000)}"
            ).strip()
            color_hex = str(g.get("color_hex") or "#2563EB").strip() or "#2563EB"
            conn.execute(
                """
                INSERT OR IGNORE INTO savings_goals (id, title, target_rp, saved_rp, color_hex, created_at)
                VALUES (?, ?, ?, ?, ?, ?)
                """,
                (goal_id, title, target_rp, saved_rp, color_hex, now_iso),
            )

    def seed_demo_data_if_empty(self) -> bool:
        """Populate synthetic transactions in SQLite once if database has never been seeded."""
        with self._connect() as conn:
            already_seeded = conn.execute(
                "SELECT value FROM settings WHERE key = 'demo_seeded'"
            ).fetchone()
            tx_count = conn.execute("SELECT COUNT(*) AS cnt FROM transactions").fetchone()["cnt"]
            if already_seeded is not None or int(tx_count) > 0:
                return False
            conn.execute(
                "INSERT OR REPLACE INTO settings (key, value) VALUES ('demo_seeded', '1')"
            )
            conn.commit()

        for item in build_synthetic_seed_transactions():
            self.upsert_transaction(item)
        return True

    # ------------------------------------------------------------------
    # Profile & Settings
    # ------------------------------------------------------------------
    def get_user_name(self) -> str:
        with self._connect() as conn:
            row = conn.execute(
                "SELECT value FROM settings WHERE key = 'user_name'"
            ).fetchone()
            return str(row["value"]) if row else "Nadia Kusuma"

    def set_user_name(self, name: str) -> str:
        cleaned = name.strip()
        if not cleaned:
            raise ValueError("User name cannot be empty.")
        with self._connect() as conn:
            conn.execute(
                "INSERT INTO settings (key, value) VALUES ('user_name', ?) "
                "ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                (cleaned,),
            )
            conn.commit()
        return cleaned

    def get_monthly_budget(self) -> int:
        with self._connect() as conn:
            row = conn.execute(
                "SELECT value FROM settings WHERE key = 'monthly_budget_rp'"
            ).fetchone()
            return int(row["value"]) if row else 2_500_000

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

    def get_alert_thresholds(self) -> list[int]:
        with self._connect() as conn:
            row = conn.execute(
                "SELECT value FROM settings WHERE key = 'alert_thresholds'"
            ).fetchone()
            if not row:
                return [50, 75, 90, 100]
            try:
                parsed = json.loads(row["value"])
                if isinstance(parsed, list):
                    valid = sorted(
                        {
                            int(x)
                            for x in parsed
                            if isinstance(x, (int, float)) and 1 <= int(x) <= 200
                        }
                    )
                    return valid
            except (ValueError, TypeError):
                pass
            return [50, 75, 90, 100]

    def set_alert_thresholds(self, thresholds: list[int]) -> list[int]:
        cleaned = sorted(
            {
                int(x)
                for x in thresholds
                if isinstance(x, (int, float)) and 1 <= int(x) <= 200
            }
        )
        with self._connect() as conn:
            conn.execute(
                "INSERT INTO settings (key, value) VALUES ('alert_thresholds', ?) "
                "ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                (json.dumps(cleaned),),
            )
            conn.commit()
        return cleaned

    def get_preferences(self) -> dict[str, Any]:
        defaults: dict[str, Any] = {
            "theme_mode": "system",
            "language": "en",
            "sound_enabled": True,
            "budget_alerts_enabled": True,
            "transaction_reminders_enabled": False,
            "hide_balance": False,
            "onboarding_completed": False,
            "last_budget_confirmed_month": "",
            "savings_goals": [],
        }
        with self._connect() as conn:
            row = conn.execute(
                "SELECT value FROM settings WHERE key = 'user_preferences'"
            ).fetchone()
            if not row:
                return defaults
            try:
                parsed = json.loads(row["value"])
                if isinstance(parsed, dict):
                    defaults.update(parsed)
            except (ValueError, TypeError):
                pass
            return defaults

    def update_preferences(self, patch: dict[str, Any]) -> dict[str, Any]:
        current = self.get_preferences()
        if "theme_mode" in patch and patch["theme_mode"] in ("system", "light", "dark"):
            current["theme_mode"] = patch["theme_mode"]
        if "language" in patch and patch["language"] in ("en", "id"):
            current["language"] = patch["language"]
        if "sound_enabled" in patch:
            current["sound_enabled"] = bool(patch["sound_enabled"])
        if "budget_alerts_enabled" in patch:
            current["budget_alerts_enabled"] = bool(
                patch["budget_alerts_enabled"]
            )
        if "transaction_reminders_enabled" in patch:
            current["transaction_reminders_enabled"] = bool(
                patch["transaction_reminders_enabled"]
            )
        if "hide_balance" in patch:
            current["hide_balance"] = bool(patch["hide_balance"])
        if "onboarding_completed" in patch:
            current["onboarding_completed"] = bool(patch["onboarding_completed"])
        if "last_budget_confirmed_month" in patch:
            raw_m = str(patch["last_budget_confirmed_month"] or "").strip()
            if len(raw_m) <= 7:
                current["last_budget_confirmed_month"] = raw_m
        if "savings_goals" in patch and isinstance(patch["savings_goals"], list):
            sanitized_goals = []
            for g in patch["savings_goals"]:
                if not isinstance(g, dict):
                    continue
                title = str(g.get("title", "")).strip()
                target = int(g.get("target_rp", 0) or 0)
                saved = max(0, int(g.get("saved_rp", 0) or 0))
                if title and target > 0:
                    sanitized_goals.append(
                        {
                            "id": str(g.get("id", "")),
                            "title": title,
                            "target_rp": target,
                            "saved_rp": saved,
                            "color_hex": str(g.get("color_hex", "#2563EB")),
                        }
                    )
            current["savings_goals"] = sanitized_goals

        with self._connect() as conn:
            conn.execute(
                "INSERT INTO settings (key, value) VALUES ('user_preferences', ?) "
                "ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                (json.dumps(current, ensure_ascii=False),),
            )
            conn.commit()
        return current

    # ------------------------------------------------------------------
    # Authentication (delegated to auth_engine)
    # ------------------------------------------------------------------
    def register_account(self, full_name: str, email: str, password: str) -> dict[str, Any]:
        with self._connect() as conn:
            user = register_user(conn, full_name, email, password)
            conn.execute(
                "INSERT INTO settings (key, value) VALUES ('user_name', ?) "
                "ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                (user["full_name"],),
            )
            conn.commit()
            return user

    def login_account(
        self,
        email: str,
        password: str,
        *,
        auto_provision_demo: bool = True,
    ) -> dict[str, Any]:
        with self._connect() as conn:
            user = authenticate_user(
                conn,
                email,
                password,
                auto_provision_demo=auto_provision_demo,
            )
            conn.execute(
                "INSERT INTO settings (key, value) VALUES ('user_name', ?) "
                "ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                (user["full_name"],),
            )
            conn.commit()
            return user

    def request_password_reset(
        self, email: str, *, expose_code: bool | None = None
    ) -> dict[str, Any]:
        if expose_code is None:
            expose_code = os.environ.get("PINOT_DEMO_RECOVERY_CODES") == "1"
        with self._connect() as conn:
            res = create_password_reset_token(conn, email, expose_code=expose_code)
            conn.commit()
            return res

    def confirm_password_reset(self, email: str, token: str, new_password: str) -> dict[str, Any]:
        with self._connect() as conn:
            res = reset_password_with_token(conn, email, token, new_password)
            conn.commit()
            return res

    def create_login_session(self, user_id: str) -> str:
        with self._connect() as conn:
            token = create_session(conn, user_id)
            conn.commit()
            return token

    def get_session_user(self, token: str) -> dict[str, Any] | None:
        with self._connect() as conn:
            user = resolve_session(conn, token)
            conn.commit()
            return user

    def logout_session(self, token: str) -> bool:
        with self._connect() as conn:
            revoked = revoke_session(conn, token)
            conn.commit()
            return revoked

    def change_account_password(
        self,
        user_id: str,
        current_password: str,
        new_password: str,
        *,
        keep_token: str = "",
    ) -> dict[str, Any]:
        with self._connect() as conn:
            res = change_user_password(
                conn, user_id, current_password, new_password, keep_token=keep_token
            )
            conn.commit()
            return res

    def delete_account(self, user_id: str, password: str) -> dict[str, Any]:
        """Delete the account and its per-account data file after a password check."""
        with self._connect() as conn:
            res = delete_user_account(conn, user_id, password)
            conn.commit()
        user_db_dir = Path(self.db_path).parent / "user_data"
        for suffix in ("", "-wal", "-shm", "-journal"):
            (user_db_dir / f"{user_id}.sqlite3{suffix}").unlink(missing_ok=True)
        return res

    def update_account_profile(
        self, user_id: str, full_name: str, email: str
    ) -> dict[str, Any]:
        clean_name = full_name.strip()
        if not clean_name:
            raise ValueError("Full name cannot be empty.")
        clean_email = validate_email(email)

        with self._connect() as conn:
            try:
                cursor = conn.execute(
                    "UPDATE users SET full_name = ?, email = ? WHERE id = ?",
                    (clean_name, clean_email, user_id),
                )
                if cursor.rowcount != 1:
                    raise ValueError("Account was not found.")
                conn.commit()
            except sqlite3.IntegrityError as exc:
                raise ValueError(
                    "Email is already registered. Please use another email."
                ) from exc

            row = conn.execute(
                "SELECT id, full_name, email, created_at FROM users WHERE id = ?",
                (user_id,),
            ).fetchone()
            return dict(row)

    # ------------------------------------------------------------------
    # Categories
    # ------------------------------------------------------------------
    def list_categories(self) -> list[dict[str, Any]]:
        with self._connect() as conn:
            rows = conn.execute(
                "SELECT id, name, tx_type, color_hex, is_custom FROM categories ORDER BY is_custom ASC, rowid ASC"
            ).fetchall()
            return [
                {
                    "id": r["id"],
                    "name": r["name"],
                    "type": r["tx_type"],
                    "color_hex": r["color_hex"],
                    "is_custom": bool(r["is_custom"]),
                }
                for r in rows
            ]

    def add_category(self, payload: dict[str, Any]) -> dict[str, Any]:
        name = str(payload.get("name") or "").strip()
        if not name:
            raise ValueError("Category name cannot be empty.")
        tx_type = str(payload.get("type") or payload.get("tx_type") or "expense").lower()
        if tx_type not in ("income", "expense"):
            raise ValueError("Category type must be 'income' or 'expense'.")
        cat_id = str(payload.get("id") or f"custom_{int(datetime.now().timestamp() * 1000000)}")
        color_hex = str(payload.get("color_hex") or "#2563EB").strip()

        with self._connect() as conn:
            conn.execute(
                """
                INSERT INTO categories (id, name, tx_type, color_hex, is_custom)
                VALUES (?, ?, ?, ?, 1)
                ON CONFLICT(id) DO UPDATE SET
                    name = excluded.name,
                    tx_type = excluded.tx_type,
                    color_hex = excluded.color_hex
                """,
                (cat_id, name, tx_type, color_hex),
            )
            conn.commit()
        return {
            "id": cat_id,
            "name": name,
            "type": tx_type,
            "color_hex": color_hex,
            "is_custom": True,
        }

    def update_custom_category(
        self, cat_id: str, payload: dict[str, Any]
    ) -> dict[str, Any] | None:
        """Rename (and optionally recolor) a custom category. None if not found."""
        name = str(payload.get("name") or "").strip()
        if not name:
            raise ValueError("Category name cannot be empty.")
        if len(name) > 40:
            raise ValueError("Category name must be 40 characters or fewer.")
        with self._connect() as conn:
            row = conn.execute(
                "SELECT id, tx_type, color_hex, is_custom FROM categories WHERE id = ?",
                (cat_id,),
            ).fetchone()
            if row is None:
                return None
            if not row["is_custom"]:
                raise ValueError("Built-in categories cannot be renamed.")
            duplicate = conn.execute(
                "SELECT 1 FROM categories WHERE lower(name) = lower(?) AND tx_type = ? AND id != ?",
                (name, row["tx_type"], cat_id),
            ).fetchone()
            if duplicate is not None:
                raise ValueError("A category with this name already exists.")
            color_hex = str(payload.get("color_hex") or row["color_hex"]).strip()
            conn.execute(
                "UPDATE categories SET name = ?, color_hex = ? WHERE id = ?",
                (name, color_hex, cat_id),
            )
            conn.commit()
        return {
            "id": cat_id,
            "name": name,
            "type": row["tx_type"],
            "color_hex": color_hex,
            "is_custom": True,
        }

    def delete_custom_category(
        self, cat_id: str, reassign_to: str | None = None
    ) -> dict[str, Any] | None:
        """Delete a custom category, moving its transactions to `reassign_to`.

        Returns None when the category does not exist. Built-in categories
        cannot be deleted. If transactions use the category, `reassign_to`
        must name a different category of the same type.
        """
        with self._connect() as conn:
            row = conn.execute(
                "SELECT id, tx_type, is_custom FROM categories WHERE id = ?",
                (cat_id,),
            ).fetchone()
            if row is None:
                return None
            if not row["is_custom"]:
                raise ValueError("Built-in categories cannot be deleted.")
            in_use = int(
                conn.execute(
                    "SELECT COUNT(*) AS cnt FROM transactions WHERE category_id = ?",
                    (cat_id,),
                ).fetchone()["cnt"]
            )
            if in_use:
                if not reassign_to:
                    raise ValueError(
                        f"Choose a category to move {in_use} transaction(s) to."
                    )
                if reassign_to == cat_id:
                    raise ValueError("Choose a different category to move transactions to.")
                target = conn.execute(
                    "SELECT tx_type FROM categories WHERE id = ?", (reassign_to,)
                ).fetchone()
                if target is None:
                    raise ValueError("The chosen target category was not found.")
                if target["tx_type"] != row["tx_type"]:
                    raise ValueError(
                        "The target category must be the same type (income or expense)."
                    )
                conn.execute(
                    "UPDATE transactions SET category_id = ? WHERE category_id = ?",
                    (reassign_to, cat_id),
                )
            conn.execute("DELETE FROM categories WHERE id = ?", (cat_id,))
            conn.commit()
        return {
            "deleted": True,
            "id": cat_id,
            "moved_transactions": in_use,
            "reassigned_to": reassign_to if in_use else None,
        }

    def _category_name_map(self) -> dict[str, str]:
        return {c["id"]: c["name"] for c in self.list_categories()}

    # ------------------------------------------------------------------
    # Transactions CRUD
    # ------------------------------------------------------------------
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

    # ------------------------------------------------------------------
    # Savings Goals CRUD (dedicated SQLite table)
    # ------------------------------------------------------------------
    def list_savings_goals(self) -> list[dict[str, Any]]:
        with self._connect() as conn:
            rows = conn.execute(
                """
                SELECT id, title, target_rp, saved_rp, color_hex, created_at
                FROM savings_goals
                ORDER BY created_at DESC, rowid DESC
                """
            ).fetchall()
            return [
                {
                    "id": r["id"],
                    "title": r["title"],
                    "target_rp": int(r["target_rp"]),
                    "saved_rp": int(r["saved_rp"]),
                    "color_hex": r["color_hex"],
                    "created_at": r["created_at"],
                }
                for r in rows
            ]

    def upsert_savings_goal(self, payload: dict[str, Any]) -> dict[str, Any]:
        goal_id = str(
            payload.get("id") or f"goal_{int(datetime.now().timestamp() * 1000000)}"
        ).strip()
        title = str(payload.get("title") or "").strip()
        if not title:
            raise ValueError("Savings goal title cannot be empty.")
        target_rp = int(payload.get("target_rp", 0))
        if target_rp <= 0:
            raise ValueError("Savings goal target_rp must be a positive integer.")
        saved_rp = int(payload.get("saved_rp", 0))
        if saved_rp < 0:
            raise ValueError("Savings goal saved_rp cannot be negative.")
        color_hex = str(payload.get("color_hex") or "#2563EB").strip() or "#2563EB"
        created_at = str(payload.get("created_at") or datetime.now().isoformat())

        with self._connect() as conn:
            conn.execute(
                """
                INSERT INTO savings_goals (id, title, target_rp, saved_rp, color_hex, created_at)
                VALUES (?, ?, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET
                    title = excluded.title,
                    target_rp = excluded.target_rp,
                    saved_rp = excluded.saved_rp,
                    color_hex = excluded.color_hex
                """,
                (goal_id, title, target_rp, saved_rp, color_hex, created_at),
            )
            conn.commit()
            row = conn.execute(
                "SELECT id, title, target_rp, saved_rp, color_hex, created_at FROM savings_goals WHERE id = ?",
                (goal_id,),
            ).fetchone()
            return {
                "id": row["id"],
                "title": row["title"],
                "target_rp": int(row["target_rp"]),
                "saved_rp": int(row["saved_rp"]),
                "color_hex": row["color_hex"],
                "created_at": row["created_at"],
            }

    def contribute_savings_goal(self, goal_id: str, amount_rp: int) -> dict[str, Any] | None:
        amount = int(amount_rp)
        if amount <= 0:
            raise ValueError("Contribution amount_rp must be a positive integer.")
        with self._connect() as conn:
            cur = conn.execute(
                "UPDATE savings_goals SET saved_rp = saved_rp + ? WHERE id = ?",
                (amount, goal_id),
            )
            conn.commit()
            if cur.rowcount == 0:
                return None
            row = conn.execute(
                "SELECT id, title, target_rp, saved_rp, color_hex, created_at FROM savings_goals WHERE id = ?",
                (goal_id,),
            ).fetchone()
            return {
                "id": row["id"],
                "title": row["title"],
                "target_rp": int(row["target_rp"]),
                "saved_rp": int(row["saved_rp"]),
                "color_hex": row["color_hex"],
                "created_at": row["created_at"],
            }

    def delete_savings_goal(self, goal_id: str) -> bool:
        with self._connect() as conn:
            cur = conn.execute("DELETE FROM savings_goals WHERE id = ?", (goal_id,))
            conn.commit()
            return cur.rowcount > 0

    # ------------------------------------------------------------------
    # Analytics, Forecasting & Reporting (computed in Python)
    # ------------------------------------------------------------------
    def compute_monthly_summary(
        self,
        year: int,
        month: int,
        *,
        reference_now: datetime | None = None,
    ) -> dict[str, Any]:
        all_txs = self.list_transactions()
        month_txs = self.list_transactions(year=year, month=month)
        cat_names = self._category_name_map()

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
        savings_rate_pct = (
            round(((monthly_income_rp - monthly_expense_rp) * 100) / monthly_income_rp)
            if monthly_income_rp > 0
            else 0
        )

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
                "category_name": cat_names.get(cid, cid.title()),
                "amount_rp": amt,
                "percentage": round((amt * 100.0) / monthly_expense_rp, 1)
                if monthly_expense_rp > 0
                else 0.0,
            }
            for cid, amt in sorted(cat_totals.items(), key=lambda kv: kv[1], reverse=True)
        ]

        summary: dict[str, Any] = {
            "year": year,
            "month": month,
            "total_balance_rp": total_balance_rp,
            "monthly_income_rp": monthly_income_rp,
            "monthly_expense_rp": monthly_expense_rp,
            "net_cashflow_rp": net_cashflow_rp,
            "savings_rate_percent": savings_rate_pct,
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

        forecast = compute_spending_forecast(
            monthly_expense_rp=monthly_expense_rp,
            monthly_income_rp=monthly_income_rp,
            budget_limit_rp=budget_rp,
            year=year,
            month=month,
            reference_now=reference_now,
        )
        insight = generate_smart_insight(summary, forecast, category_map=cat_names)
        summary["forecast"] = forecast
        summary["insight"] = insight
        return summary

    def compute_analytics_bundle(
        self,
        year: int,
        month: int,
        period: str = "weekly",
        *,
        reference_now: datetime | None = None,
    ) -> dict[str, Any]:
        """Compute complete Home + Analytics payload in Python."""
        all_txs = self.list_transactions()
        summary = self.compute_monthly_summary(year, month, reference_now=reference_now)
        bars = compute_trend_bars(
            all_txs,
            year=year,
            month=month,
            period=period,
            reference_now=reference_now,
        )
        cross_month = compute_cross_month_recap(
            all_txs,
            year=year,
            month=month,
            months_count=6,
        )
        return {
            "year": year,
            "month": month,
            "period": period,
            "summary": summary,
            "trend_bars": bars,
            "cross_month_recap": cross_month,
            "forecast": summary["forecast"],
            "insight": summary["insight"],
        }

    def query_ledger(
        self,
        *,
        year: int | None = None,
        month: int | None = None,
        tx_type: str | None = None,
        category_id: str | None = None,
        query: str = "",
        reference_now: datetime | None = None,
    ) -> dict[str, Any]:
        """Search, filter, and date-group transactions in Python."""
        all_txs = self.list_transactions()
        return filter_and_group_ledger(
            all_txs,
            year=year,
            month=month,
            tx_type=tx_type,
            category_id=category_id,
            query=query,
            category_names=self._category_name_map(),
            reference_now=reference_now,
        )

    def build_bootstrap_payload(
        self,
        year: int,
        month: int,
        period: str = "weekly",
    ) -> dict[str, Any]:
        """Single-shot state snapshot for Flutter thin client initialization."""
        analytics = self.compute_analytics_bundle(year, month, period=period)
        return {
            "engine": "python-sqlite3",
            "user_name": self.get_user_name(),
            "monthly_budget_rp": self.get_monthly_budget(),
            "alert_thresholds": self.get_alert_thresholds(),
            "preferences": self.get_preferences(),
            "savings_goals": self.list_savings_goals(),
            "categories": self.list_categories(),
            "transactions": self.list_transactions(),
            "analytics": analytics,
        }

    def export_csv(
        self,
        *,
        year: int | None = None,
        month: int | None = None,
    ) -> str:
        txs = self.list_transactions(year=year, month=month)
        cat_names = self._category_name_map()
        output = io.StringIO()
        writer = csv.writer(output)
        writer.writerow(
            [
                "id",
                "date",
                "type",
                "title",
                "category_id",
                "category_name",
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
                    sanitize_csv_cell(cat_names.get(t["category_id"], t["category_id"])),
                    t["amount_rp"],
                    sanitize_csv_cell(t["payment_method"]),
                    "yes" if t["is_auto_scanned"] else "no",
                    sanitize_csv_cell(t["note"]),
                ]
            )
        return output.getvalue()

    def export_xlsx(
        self,
        *,
        year: int | None = None,
        month: int | None = None,
    ) -> bytes:
        """Export transactions + 6-month cross-month recap as a styled Excel (.xlsx) workbook."""
        now = datetime.now()
        target_year = year or now.year
        target_month = month or now.month

        all_txs = self.list_transactions()
        txs = (
            self.list_transactions(year=year, month=month)
            if (year is not None and month is not None)
            else all_txs
        )
        cat_names = self._category_name_map()

        tx_rows: list[list[Any]] = [
            [
                "Date",
                "Type",
                "Title / Merchant",
                "Category",
                "Amount (Rp)",
                "Payment Method",
                "Auto QRIS",
                "Note",
            ]
        ]
        for t in txs:
            tx_rows.append(
                [
                    t["date"][:16].replace("T", " "),
                    "Income" if t["type"] == "income" else "Expense",
                    t["title"],
                    cat_names.get(t["category_id"], t["category_id"].title()),
                    int(t["amount_rp"]),
                    t["payment_method"],
                    bool(t["is_auto_scanned"]),
                    t["note"],
                ]
            )

        recap = compute_cross_month_recap(
            all_txs, year=target_year, month=target_month, months_count=6
        )
        recap_rows: list[list[Any]] = [
            [
                "Month",
                "Income (Rp)",
                "Expense (Rp)",
                "Net Cash Flow (Rp)",
                "Savings Rate (%)",
                "Transactions",
            ]
        ]
        total_inc = 0
        total_exp = 0
        total_tx = 0
        for m in recap["months"]:
            total_inc += int(m["income_rp"])
            total_exp += int(m["expense_rp"])
            total_tx += int(m["transaction_count"])
            recap_rows.append(
                [
                    m["full_label"],
                    int(m["income_rp"]),
                    int(m["expense_rp"]),
                    int(m["net_cashflow_rp"]),
                    int(m["savings_rate_percent"]),
                    int(m["transaction_count"]),
                ]
            )
        total_net = total_inc - total_exp
        total_sr = round((total_net * 100) / total_inc) if total_inc > 0 else 0
        recap_rows.append(
            ["Total (6 Months)", total_inc, total_exp, total_net, total_sr, total_tx]
        )

        return build_xlsx_workbook(
            [
                (
                    "Transactions",
                    tx_rows,
                    [18, 10, 28, 18, 16, 16, 12, 32],
                    False,
                ),
                (
                    "Monthly Recap",
                    recap_rows,
                    [18, 18, 18, 20, 16, 14],
                    True,
                ),
            ]
        )

    def export_monthly_report_text(self, year: int, month: int) -> str:
        summary = self.compute_monthly_summary(year, month)
        return render_monthly_text_report(
            user_name=self.get_user_name(),
            summary=summary,
            forecast=summary["forecast"],
            insight=summary["insight"],
        )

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


def user_repository_for(
    repository: CashFlowRepository, user: dict[str, Any]
) -> CashFlowRepository:
    """Return the established per-account data repository for an auth user."""
    user_db_dir = Path(repository.db_path).parent / "user_data"
    user_db_dir.mkdir(parents=True, exist_ok=True)
    user_db_path = user_db_dir / f"{user['id']}.sqlite3"
    is_new = not user_db_path.exists()
    user_repo = CashFlowRepository(user_db_path)
    if is_new:
        user_repo.set_user_name(str(user["full_name"]))
    return user_repo


def make_handler(repo: CashFlowRepository) -> type[BaseHTTPRequestHandler]:
    class PinotApiHandler(BaseHTTPRequestHandler):
        def _send_cors(self) -> None:
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header(
                "Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS"
            )
            self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization")

        def _bearer_token(self) -> str:
            value = self.headers.get("Authorization", "")
            scheme, _, token = value.partition(" ")
            return token.strip() if scheme.lower() == "bearer" else ""

        def _user_repository(self, user: dict[str, Any]) -> CashFlowRepository:
            return user_repository_for(repo, user)

        def _authenticated_repo(self) -> tuple[CashFlowRepository | None, dict[str, Any] | None]:
            user = repo.get_session_user(self._bearer_token())
            if user is None:
                return None, None
            return self._user_repository(user), user

        def _require_auth(self) -> CashFlowRepository | None:
            user_repo, _ = self._authenticated_repo()
            if user_repo is None:
                self._send_json(HTTPStatus.UNAUTHORIZED, {"error": "Please sign in to continue."})
            return user_repo

        def _send_json(self, status: int, data: Any) -> None:
            body = json.dumps(data, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self._send_cors()
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def _send_bytes(
            self,
            status: int,
            raw: bytes,
            content_type: str,
            attachment_name: str | None = None,
        ) -> None:
            self.send_response(status)
            self._send_cors()
            self.send_header("Content-Type", content_type)
            if attachment_name:
                self.send_header(
                    "Content-Disposition",
                    f'attachment; filename="{attachment_name}"',
                )
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def _send_text(
            self,
            status: int,
            text: str,
            content_type: str = "text/plain; charset=utf-8",
            attachment_name: str | None = None,
        ) -> None:
            raw = text.encode("utf-8")
            self.send_response(status)
            self._send_cors()
            self.send_header("Content-Type", content_type)
            if attachment_name:
                self.send_header(
                    "Content-Disposition",
                    f'attachment; filename="{attachment_name}"',
                )
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def _read_chunked_body(self) -> bytes:
            chunks: list[bytes] = []
            while True:
                size_line = self.rfile.readline()
                if not size_line:
                    break
                size_str = size_line.split(b";", 1)[0].strip()
                if not size_str:
                    continue
                chunk_size = int(size_str, 16)
                if chunk_size == 0:
                    while True:
                        trailer = self.rfile.readline()
                        if not trailer or trailer in (b"\r\n", b"\n"):
                            break
                    break
                chunks.append(self.rfile.read(chunk_size))
                self.rfile.readline()
            return b"".join(chunks)

        def _read_json(self) -> dict[str, Any]:
            transfer_encoding = self.headers.get("Transfer-Encoding", "").lower()
            if "chunked" in transfer_encoding:
                raw = self._read_chunked_body().decode("utf-8")
            else:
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
            now = datetime.now()

            if parsed.path == "/api/health":
                self._send_json(
                    HTTPStatus.OK,
                    {
                        "status": "ok",
                        "service": "pinot-python-api",
                        "engine": "python-sqlite3",
                    },
                )
                return

            data_repo = self._require_auth()
            if data_repo is None:
                return

            if parsed.path == "/api/bootstrap":
                year = int(qs.get("year", [str(now.year)])[0])
                month = int(qs.get("month", [str(now.month)])[0])
                period = str(qs.get("period", ["weekly"])[0])
                self._send_json(
                    HTTPStatus.OK,
                    data_repo.build_bootstrap_payload(year, month, period=period),
                )
                return

            if parsed.path == "/api/profile":
                self._send_json(
                    HTTPStatus.OK,
                    {
                        "user_name": data_repo.get_user_name(),
                        "monthly_budget_rp": data_repo.get_monthly_budget(),
                        "alert_thresholds": data_repo.get_alert_thresholds(),
                        "preferences": data_repo.get_preferences(),
                    },
                )
                return

            if parsed.path == "/api/categories":
                self._send_json(HTTPStatus.OK, {"items": data_repo.list_categories()})
                return

            if parsed.path == "/api/savings-goals":
                self._send_json(HTTPStatus.OK, {"items": data_repo.list_savings_goals()})
                return

            if parsed.path == "/api/transactions":
                year = int(qs["year"][0]) if "year" in qs else None
                month = int(qs["month"][0]) if "month" in qs else None
                tx_type = qs["type"][0] if "type" in qs else None
                cat_id = qs["category_id"][0] if "category_id" in qs else None
                search_q = qs["q"][0] if "q" in qs else ""

                if tx_type or cat_id or search_q:
                    ledger = data_repo.query_ledger(
                        year=year,
                        month=month,
                        tx_type=tx_type,
                        category_id=cat_id,
                        query=search_q,
                    )
                    self._send_json(
                        HTTPStatus.OK,
                        {
                            "monthly_budget_rp": data_repo.get_monthly_budget(),
                            "items": ledger["items"],
                            "sections": ledger["sections"],
                            "count": ledger["count"],
                        },
                    )
                    return

                items = data_repo.list_transactions(year=year, month=month)
                self._send_json(
                    HTTPStatus.OK,
                    {
                        "monthly_budget_rp": data_repo.get_monthly_budget(),
                        "items": items,
                    },
                )
                return

            if parsed.path == "/api/summary":
                year = int(qs.get("year", [str(now.year)])[0])
                month = int(qs.get("month", [str(now.month)])[0])
                self._send_json(HTTPStatus.OK, data_repo.compute_monthly_summary(year, month))
                return

            if parsed.path == "/api/analytics":
                year = int(qs.get("year", [str(now.year)])[0])
                month = int(qs.get("month", [str(now.month)])[0])
                period = str(qs.get("period", ["weekly"])[0])
                self._send_json(
                    HTTPStatus.OK,
                    data_repo.compute_analytics_bundle(year, month, period=period),
                )
                return

            if parsed.path == "/api/analytics/insights-pro":
                year = int(qs.get("year", [str(now.year)])[0])
                month = int(qs.get("month", [str(now.month)])[0])
                daily_cut = int(qs.get("daily_cut_rp", ["20000"])[0])
                bundle = data_repo.compute_analytics_bundle(year, month)
                report = build_pro_insights_report(
                    all_transactions=data_repo.list_transactions(),
                    summary=bundle["summary"],
                    forecast=bundle["forecast"],
                    savings_goals=data_repo.list_savings_goals(),
                    year=year,
                    month=month,
                    daily_cut_rp=daily_cut,
                )
                self._send_json(HTTPStatus.OK, report)
                return

            if parsed.path == "/api/analytics/streak":
                year = int(qs.get("year", [str(now.year)])[0])
                month = int(qs.get("month", [str(now.month)])[0])
                window_days = int(qs.get("days", ["7"])[0])
                bundle = data_repo.compute_analytics_bundle(year, month)
                streak = compute_weekly_streak(
                    data_repo.list_transactions(),
                    safe_daily_limit_rp=int(
                        bundle["forecast"].get("safe_daily_spend_rp", 0) or 0
                    ),
                    monthly_budget_rp=data_repo.get_monthly_budget(),
                    window_days=window_days,
                )
                self._send_json(HTTPStatus.OK, streak)
                return

            if parsed.path == "/api/export.csv":
                year = int(qs["year"][0]) if "year" in qs else None
                month = int(qs["month"][0]) if "month" in qs else None
                fname = (
                    f"pinot_transactions_{year}_{month:02d}.csv"
                    if (year is not None and month is not None)
                    else "pinot_transactions.csv"
                )
                self._send_text(
                    HTTPStatus.OK,
                    data_repo.export_csv(year=year, month=month),
                    content_type="text/csv; charset=utf-8",
                    attachment_name=fname,
                )
                return

            if parsed.path == "/api/export.xlsx":
                year = int(qs["year"][0]) if "year" in qs else None
                month = int(qs["month"][0]) if "month" in qs else None
                fname = (
                    f"pinot_cashflow_{year}_{month:02d}.xlsx"
                    if (year is not None and month is not None)
                    else "pinot_cashflow_report.xlsx"
                )
                self._send_bytes(
                    HTTPStatus.OK,
                    data_repo.export_xlsx(year=year, month=month),
                    content_type=(
                        "application/vnd.openxmlformats-officedocument"
                        ".spreadsheetml.sheet"
                    ),
                    attachment_name=fname,
                )
                return

            if parsed.path == "/api/report.txt":
                year = int(qs.get("year", [str(now.year)])[0])
                month = int(qs.get("month", [str(now.month)])[0])
                self._send_text(
                    HTTPStatus.OK,
                    data_repo.export_monthly_report_text(year, month),
                    content_type="text/plain; charset=utf-8",
                )
                return

            self._send_json(HTTPStatus.NOT_FOUND, {"error": "Endpoint not found"})

        def do_POST(self) -> None:  # noqa: N802
            parsed = urlparse(self.path)
            try:
                body = self._read_json()

                if parsed.path == "/api/auth/register":
                    try:
                        user = repo.register_account(
                            str(body.get("full_name", "")),
                            str(body.get("email", "")),
                            str(body.get("password", "")),
                        )
                    except ValueError as exc:
                        status = (
                            HTTPStatus.CONFLICT
                            if "already registered" in str(exc).lower()
                            else HTTPStatus.BAD_REQUEST
                        )
                        self._send_json(status, {"error": str(exc)})
                        return
                    self._user_repository(user)
                    token = repo.create_login_session(str(user["id"]))
                    self._send_json(HTTPStatus.CREATED, {"user": user, "token": token})
                    return

                if parsed.path == "/api/auth/login":
                    try:
                        user = repo.login_account(
                            str(body.get("email", "")),
                            str(body.get("password", "")),
                            auto_provision_demo=False,
                        )
                    except ValueError:
                        self._send_json(
                            HTTPStatus.UNAUTHORIZED,
                            {"error": "Email or password is incorrect."},
                        )
                        return
                    self._user_repository(user)
                    token = repo.create_login_session(str(user["id"]))
                    self._send_json(HTTPStatus.OK, {"user": user, "token": token})
                    return

                if parsed.path == "/api/auth/forgot-password":
                    reset = repo.request_password_reset(str(body.get("email", "")))
                    self._send_json(HTTPStatus.OK, reset)
                    return

                if parsed.path == "/api/auth/reset-password":
                    updated = repo.confirm_password_reset(
                        str(body.get("email", "")),
                        str(body.get("token", "")),
                        str(body.get("new_password", "")),
                    )
                    self._send_json(HTTPStatus.OK, updated)
                    return

                if parsed.path == "/api/auth/logout":
                    token = self._bearer_token()
                    if not token or not repo.logout_session(token):
                        self._send_json(HTTPStatus.UNAUTHORIZED, {"error": "Session is invalid or expired."})
                        return
                    self._send_json(HTTPStatus.OK, {"success": True, "message": "Signed out."})
                    return

                if parsed.path in (
                    "/api/auth/change-password",
                    "/api/auth/delete-account",
                ):
                    account = repo.get_session_user(self._bearer_token())
                    if account is None:
                        self._send_json(
                            HTTPStatus.UNAUTHORIZED,
                            {"error": "Please sign in to continue."},
                        )
                        return
                    if parsed.path == "/api/auth/change-password":
                        result = repo.change_account_password(
                            str(account["id"]),
                            str(body.get("current_password", "")),
                            str(body.get("new_password", "")),
                            keep_token=self._bearer_token(),
                        )
                    else:
                        result = repo.delete_account(
                            str(account["id"]),
                            str(body.get("password", "")),
                        )
                    self._send_json(HTTPStatus.OK, result)
                    return

                data_repo = self._require_auth()
                if data_repo is None:
                    return

                if parsed.path == "/api/profile":
                    if "user_name" in body:
                        data_repo.set_user_name(str(body["user_name"]))
                    if "monthly_budget_rp" in body:
                        data_repo.set_monthly_budget(int(body["monthly_budget_rp"]))
                    if "alert_thresholds" in body and isinstance(
                        body["alert_thresholds"], list
                    ):
                        data_repo.set_alert_thresholds(body["alert_thresholds"])
                    if "preferences" in body and isinstance(body["preferences"], dict):
                        data_repo.update_preferences(body["preferences"])
                    self._send_json(
                        HTTPStatus.OK,
                        {
                            "user_name": data_repo.get_user_name(),
                            "monthly_budget_rp": data_repo.get_monthly_budget(),
                            "alert_thresholds": data_repo.get_alert_thresholds(),
                            "preferences": data_repo.get_preferences(),
                        },
                    )
                    return

                if parsed.path == "/api/categories":
                    created = data_repo.add_category(body)
                    self._send_json(HTTPStatus.CREATED, created)
                    return

                if parsed.path == "/api/savings-goals":
                    saved_goal = data_repo.upsert_savings_goal(body)
                    self._send_json(HTTPStatus.CREATED, saved_goal)
                    return

                if parsed.path.startswith("/api/savings-goals/") and parsed.path.endswith("/contribute"):
                    goal_id = parsed.path[len("/api/savings-goals/"):-len("/contribute")].strip("/")
                    updated_goal = data_repo.contribute_savings_goal(
                        goal_id,
                        int(body.get("amount_rp", 0)),
                    )
                    if updated_goal is None:
                        self._send_json(HTTPStatus.NOT_FOUND, {"error": "Savings goal not found"})
                        return
                    self._send_json(HTTPStatus.OK, updated_goal)
                    return

                if parsed.path == "/api/transactions":
                    saved = data_repo.upsert_transaction(body)
                    self._send_json(HTTPStatus.CREATED, saved)
                    return

                if parsed.path == "/api/budget":
                    limit_rp = data_repo.set_monthly_budget(int(body.get("limit_rp", 0)))
                    self._send_json(HTTPStatus.OK, {"monthly_budget_rp": limit_rp})
                    return

                if parsed.path == "/api/analytics/what-if":
                    year = int(body.get("year", now.year))
                    month = int(body.get("month", now.month))
                    daily_cut_rp = int(body.get("daily_cut_rp", 0))
                    bundle = data_repo.compute_analytics_bundle(year, month)
                    sim = simulate_what_if(
                        projected_expense_rp=int(
                            bundle["forecast"].get("projected_expense_rp", 0) or 0
                        ),
                        daily_cut_rp=daily_cut_rp,
                        remaining_days=int(
                            bundle["forecast"].get("remaining_days", 1) or 1
                        ),
                        current_health_score=int(
                            bundle["forecast"].get("health_score", 70) or 70
                        ),
                        monthly_budget_rp=data_repo.get_monthly_budget(),
                        savings_goals=data_repo.list_savings_goals(),
                    )
                    self._send_json(HTTPStatus.OK, sim)
                    return

                if parsed.path == "/api/parse-qris":
                    draft = parse_qris_receipt_text(str(body.get("text", "")))
                    self._send_json(HTTPStatus.OK, draft)
                    return

                if parsed.path == "/api/scan-receipt":
                    raw_b64 = str(
                        body.get("image_base64") or body.get("file_base64") or ""
                    )
                    filename = str(body.get("filename") or "receipt.png")
                    auto_save = bool(body.get("auto_save", False))
                    min_conf = float(body.get("auto_save_min_confidence", 0.0))
                    file_bytes = decode_base64_payload(raw_b64)
                    ocr_text = extract_text_from_receipt_bytes(
                        file_bytes,
                        filename=filename,
                    )
                    draft = parse_qris_receipt_text(ocr_text)
                    response_payload: dict[str, Any] = {"draft": draft}
                    if auto_save and float(draft.get("confidence", 0.0)) >= min_conf:
                        note_val = str(draft.get("note") or "").strip()
                        saved = data_repo.upsert_transaction(
                            {
                                "title": draft["title"],
                                "amount_rp": draft["amount_rp"],
                                "type": "expense",
                                "category_id": draft["category_id"],
                                "payment_method": draft["payment_method"],
                                "note": note_val or f"Auto-imported from {filename}",
                                "is_auto_scanned": True,
                            }
                        )
                        response_payload["saved_transaction"] = saved
                    self._send_json(HTTPStatus.OK, response_payload)
                    return

                self._send_json(HTTPStatus.NOT_FOUND, {"error": "Endpoint not found"})
            except ValueError as exc:
                self._send_json(HTTPStatus.BAD_REQUEST, {"error": str(exc)})

        def do_PUT(self) -> None:  # noqa: N802
            parsed = urlparse(self.path)
            data_repo, user = self._authenticated_repo()
            if data_repo is None or user is None:
                self._send_json(HTTPStatus.UNAUTHORIZED, {"error": "Please sign in to continue."})
                return
            if parsed.path == "/api/profile":
                try:
                    body = self._read_json()
                    if not isinstance(body, dict):
                        self._send_json(
                            HTTPStatus.BAD_REQUEST,
                            {"error": "A valid JSON object is required."},
                        )
                        return
                    if "user_id" in body:
                        self._send_json(
                            HTTPStatus.BAD_REQUEST,
                            {"error": "User ID cannot be changed."},
                        )
                        return
                    if "full_name" in body or "email" in body:
                        full_name = body.get("full_name")
                        email = body.get("email")
                        if not isinstance(full_name, str) or not isinstance(email, str):
                            self._send_json(
                                HTTPStatus.BAD_REQUEST,
                                {"error": "Name and email are required."},
                            )
                            return
                        updated_user = repo.update_account_profile(
                            str(user["id"]), full_name, email
                        )
                        data_repo.set_user_name(str(updated_user["full_name"]))
                        self._send_json(
                            HTTPStatus.OK,
                            {"success": True, "user": updated_user},
                        )
                        return

                    if "preferences" in body and not isinstance(
                        body["preferences"], dict
                    ):
                        self._send_json(
                            HTTPStatus.BAD_REQUEST,
                            {"error": "Preferences must be an object."},
                        )
                        return
                    if "alert_thresholds" in body and not isinstance(
                        body["alert_thresholds"], list
                    ):
                        self._send_json(
                            HTTPStatus.BAD_REQUEST,
                            {"error": "Alert thresholds must be a list."},
                        )
                        return
                    monthly_budget = body.get("monthly_budget_rp")
                    if monthly_budget is not None and (
                        isinstance(monthly_budget, bool)
                        or not isinstance(monthly_budget, int)
                        or monthly_budget < 0
                    ):
                        self._send_json(
                            HTTPStatus.BAD_REQUEST,
                            {"error": "Monthly budget must be non-negative."},
                        )
                        return
                    if "user_name" in body:
                        data_repo.set_user_name(str(body["user_name"]))
                    if monthly_budget is not None:
                        data_repo.set_monthly_budget(monthly_budget)
                    if "alert_thresholds" in body:
                        data_repo.set_alert_thresholds(body["alert_thresholds"])
                    if "preferences" in body:
                        data_repo.update_preferences(body["preferences"])
                    self._send_json(
                        HTTPStatus.OK,
                        {
                            "success": True,
                            "user_name": data_repo.get_user_name(),
                            "monthly_budget_rp": data_repo.get_monthly_budget(),
                            "alert_thresholds": data_repo.get_alert_thresholds(),
                            "preferences": data_repo.get_preferences(),
                        },
                    )
                except ValueError as exc:
                    self._send_json(HTTPStatus.BAD_REQUEST, {"error": str(exc)})
                return
            if parsed.path.startswith("/api/categories/"):
                cat_id = unquote(parsed.path.rsplit("/", 1)[-1])
                try:
                    body = self._read_json()
                    if not isinstance(body, dict):
                        raise ValueError("A valid JSON object is required.")
                    updated_cat = data_repo.update_custom_category(cat_id, body)
                except ValueError as exc:
                    self._send_json(HTTPStatus.BAD_REQUEST, {"error": str(exc)})
                    return
                if updated_cat is None:
                    self._send_json(HTTPStatus.NOT_FOUND, {"error": "Category not found"})
                else:
                    self._send_json(HTTPStatus.OK, updated_cat)
                return
            if parsed.path.startswith("/api/transactions/"):
                tx_id = parsed.path.rsplit("/", 1)[-1]
                try:
                    body = self._read_json()
                    body["id"] = tx_id
                    saved = data_repo.upsert_transaction(body)
                    self._send_json(HTTPStatus.OK, saved)
                except ValueError as exc:
                    self._send_json(HTTPStatus.BAD_REQUEST, {"error": str(exc)})
                return
            if parsed.path.startswith("/api/savings-goals/"):
                goal_id = parsed.path.rsplit("/", 1)[-1]
                try:
                    body = self._read_json()
                    body["id"] = goal_id
                    saved_goal = data_repo.upsert_savings_goal(body)
                    self._send_json(HTTPStatus.OK, saved_goal)
                except ValueError as exc:
                    self._send_json(HTTPStatus.BAD_REQUEST, {"error": str(exc)})
                return
            self._send_json(HTTPStatus.NOT_FOUND, {"error": "Endpoint not found"})

        def do_DELETE(self) -> None:  # noqa: N802
            parsed = urlparse(self.path)
            data_repo = self._require_auth()
            if data_repo is None:
                return
            if parsed.path.startswith("/api/categories/"):
                cat_id = unquote(parsed.path.rsplit("/", 1)[-1])
                reassign_to = (parse_qs(parsed.query).get("reassign_to") or [""])[0] or None
                try:
                    removed = data_repo.delete_custom_category(cat_id, reassign_to)
                except ValueError as exc:
                    self._send_json(HTTPStatus.BAD_REQUEST, {"error": str(exc)})
                    return
                if removed is None:
                    self._send_json(HTTPStatus.NOT_FOUND, {"error": "Category not found"})
                else:
                    self._send_json(HTTPStatus.OK, removed)
                return
            if parsed.path.startswith("/api/transactions/"):
                tx_id = parsed.path.rsplit("/", 1)[-1]
                deleted = data_repo.delete_transaction(tx_id)
                self._send_json(HTTPStatus.OK, {"deleted": deleted, "id": tx_id})
                return
            if parsed.path.startswith("/api/savings-goals/"):
                goal_id = parsed.path.rsplit("/", 1)[-1]
                deleted = data_repo.delete_savings_goal(goal_id)
                self._send_json(HTTPStatus.OK, {"deleted": deleted, "id": goal_id})
                return
            self._send_json(HTTPStatus.NOT_FOUND, {"error": "Endpoint not found"})

        def log_message(self, fmt: str, *args: Any) -> None:
            # Keep server logs clean without printing sensitive user notes or tokens
            return

    return PinotApiHandler


class PinotHTTPServer(ThreadingHTTPServer):
    """Threaded HTTP server that skips slow reverse-DNS lookup on macOS startup."""

    allow_reuse_address = True

    def server_bind(self) -> None:
        socketserver.TCPServer.server_bind(self)
        host, port = self.server_address[:2]
        self.server_name = str(host)
        self.server_port = int(port)


def run_server(
    host: str = "127.0.0.1",
    port: int = 8050,
    db_path: str | Path | None = None,
) -> None:
    threading.Thread(target=_ensure_macos_ocr_binary, daemon=True).start()
    resolved_db_path = Path(db_path) if db_path is not None else resolve_db_path()
    repo = CashFlowRepository(resolved_db_path)
    server = PinotHTTPServer((host, port), make_handler(repo))
    print(
        f"PINOT Python Core Engine running on http://{host}:{port} "
        f"(db: {resolved_db_path})"
    )
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nShutting down PINOT Python Core Engine.")
    finally:
        server.server_close()


if __name__ == "__main__":
    port_raw = os.environ.get("PORT") or os.environ.get("PINOT_API_PORT") or "8050"
    default_host = "0.0.0.0" if os.environ.get("PORT") else "127.0.0.1"
    host_env = os.environ.get("PINOT_API_HOST", default_host)
    port_env = int(port_raw)
    run_server(host=host_env, port=port_env)
