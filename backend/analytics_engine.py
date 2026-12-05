"""
PINOT Financial Analytics, Forecasting & Ledger Engine (Kelompok 2 — DDP 1)

Pure Python standard-library analytics engine using integer Rupiah arithmetic:
- Rupiah & compact currency formatting
- Daily (7-day), Weekly (4-week), and Monthly (6-month) trend bars
- Category spending breakdown & savings rate
- End-of-month spending forecast & daily safe-to-spend allowance
- Automated Smart Cash Flow Insights & financial health score
- Cash flow ledger search, filtering, and date grouping
"""

from __future__ import annotations

import calendar
from datetime import date, datetime, timedelta
from typing import Any

MONTH_NAMES_SHORT = [
    "Jan",
    "Feb",
    "Mar",
    "Apr",
    "May",
    "Jun",
    "Jul",
    "Aug",
    "Sep",
    "Oct",
    "Nov",
    "Dec",
]

WEEKDAY_NAMES_SHORT = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

DEFAULT_CATEGORIES: list[dict[str, Any]] = [
    {
        "id": "dining",
        "name": "Dining",
        "type": "expense",
        "color_hex": "#2563EB",
        "is_custom": False,
    },
    {
        "id": "transport",
        "name": "Transport",
        "type": "expense",
        "color_hex": "#0EA5E9",
        "is_custom": False,
    },
    {
        "id": "shopping",
        "name": "Shopping",
        "type": "expense",
        "color_hex": "#8B5CF6",
        "is_custom": False,
    },
    {
        "id": "bills",
        "name": "Bills & Utilities",
        "type": "expense",
        "color_hex": "#F59E0B",
        "is_custom": False,
    },
    {
        "id": "entertainment",
        "name": "Lifestyle",
        "type": "expense",
        "color_hex": "#EC4899",
        "is_custom": False,
    },
    {
        "id": "transfer",
        "name": "Transfer & Others",
        "type": "expense",
        "color_hex": "#6366F1",
        "is_custom": False,
    },
    {
        "id": "allowance",
        "name": "Allowance / Salary",
        "type": "income",
        "color_hex": "#16A34A",
        "is_custom": False,
    },
    {
        "id": "freelance",
        "name": "Freelance & Bonus",
        "type": "income",
        "color_hex": "#0D9488",
        "is_custom": False,
    },
]


def format_rupiah(
    amount_rp: int,
    *,
    signed: bool = False,
    tx_type: str | None = None,
) -> str:
    """Format an integer Rupiah amount with dot thousands separators (e.g. 'Rp 2.500.000')."""
    abs_val = abs(int(amount_rp))
    formatted_digits = f"{abs_val:,}".replace(",", ".")
    core = f"Rp {formatted_digits}"

    if tx_type == "income":
        return f"+{core}"
    if tx_type == "expense":
        return f"-{core}"
    if signed:
        if amount_rp > 0:
            return f"+{core}"
        if amount_rp < 0:
            return f"-{core}"
    elif amount_rp < 0:
        return f"-{core}"
    return core


def format_compact_rupiah(amount_rp: int) -> str:
    """Format compact Rupiah strings such as 'Rp 2.5M' or 'Rp 38k'."""
    abs_val = abs(int(amount_rp))
    if abs_val >= 1_000_000:
        jt = abs_val / 1_000_000
        text = str(int(jt)) if jt.is_integer() else f"{jt:.1f}"
        return f"Rp {text}M"
    if abs_val >= 1_000:
        rb = round(abs_val / 1_000)
        return f"Rp {rb}k"
    return f"Rp {abs_val}"


def parse_tx_datetime(raw_date: str) -> datetime:
    """Safely parse ISO-8601 transaction date strings."""
    cleaned = raw_date.strip()
    if cleaned.endswith("Z"):
        cleaned = cleaned[:-1]
    try:
        return datetime.fromisoformat(cleaned)
    except ValueError:
        return datetime.now()


def shift_year_month(year: int, month: int, delta_months: int) -> tuple[int, int]:
    """Shift a (year, month) pair by `delta_months` safely."""
    total_months = (year * 12 + (month - 1)) + delta_months
    new_year, zero_month = divmod(total_months, 12)
    return new_year, zero_month + 1


def compute_trend_bars(
    transactions: list[dict[str, Any]],
    year: int,
    month: int,
    period: str = "weekly",
    reference_now: datetime | None = None,
) -> list[dict[str, Any]]:
    """
    Compute bar chart points for 'daily' (7 days), 'weekly' (4 weeks), or 'monthly' (6 months).
    """
    now = reference_now or datetime.now()
    is_current_month = (year == now.year) and (month == now.month)
    days_in_month = calendar.monthrange(year, month)[1]
    anchor_day = (
        date(now.year, now.month, now.day)
        if is_current_month
        else date(year, month, days_in_month)
    )
    month_label = f"{MONTH_NAMES_SHORT[month - 1]} {year}"

    parsed_items = [(tx, parse_tx_datetime(tx["date"])) for tx in transactions]
    norm_period = period.strip().lower()

    if norm_period == "daily":
        bars: list[dict[str, Any]] = []
        for offset in range(6, -1, -1):
            target = anchor_day - timedelta(days=offset)
            exp = 0
            inc = 0
            for tx, dt in parsed_items:
                if dt.year == target.year and dt.month == target.month and dt.day == target.day:
                    if tx["type"] == "expense":
                        exp += int(tx["amount_rp"])
                    else:
                        inc += int(tx["amount_rp"])
            wname = WEEKDAY_NAMES_SHORT[target.weekday()]
            bars.append(
                {
                    "label": wname,
                    "full_label": f"{wname}, {target.day}/{target.month}",
                    "expense_rp": exp,
                    "income_rp": inc,
                    "is_current": offset == 0,
                }
            )
        return bars

    if norm_period == "monthly":
        bars = []
        for offset in range(5, -1, -1):
            m_year, m_month = shift_year_month(year, month, -offset)
            exp = 0
            inc = 0
            for tx, dt in parsed_items:
                if dt.year == m_year and dt.month == m_month:
                    if tx["type"] == "expense":
                        exp += int(tx["amount_rp"])
                    else:
                        inc += int(tx["amount_rp"])
            m_short = MONTH_NAMES_SHORT[m_month - 1]
            bars.append(
                {
                    "label": m_short,
                    "full_label": f"{m_short} {m_year}",
                    "expense_rp": exp,
                    "income_rp": inc,
                    "is_current": offset == 0,
                }
            )
        return bars

    # Default: 'weekly' (4 weeks within selected month)
    ranges = [(1, 7), (8, 14), (15, 21), (22, days_in_month)]
    bars = []
    for idx, (start_d, end_d) in enumerate(ranges):
        exp = 0
        inc = 0
        for tx, dt in parsed_items:
            if dt.year == year and dt.month == month and start_d <= dt.day <= end_d:
                if tx["type"] == "expense":
                    exp += int(tx["amount_rp"])
                else:
                    inc += int(tx["amount_rp"])
        is_curr = is_current_month and (start_d <= now.day <= end_d)
        bars.append(
            {
                "label": f"W{idx + 1}",
                "full_label": f"Week {idx + 1} ({start_d}–{end_d} {month_label})",
                "expense_rp": exp,
                "income_rp": inc,
                "is_current": is_curr or (not is_current_month and idx == 3),
            }
        )
    return bars


def compute_cross_month_recap(
    transactions: list[dict[str, Any]],
    year: int,
    month: int,
    months_count: int = 6,
) -> dict[str, Any]:
    """
    Compute cross-month cash flow recap (last `months_count` months ending at year/month)
    plus month-over-month (MoM) comparison against the previous month.
    """
    count = max(2, min(12, int(months_count)))
    parsed_items = [(tx, parse_tx_datetime(tx["date"])) for tx in transactions]

    months: list[dict[str, Any]] = []
    for offset in range(count - 1, -1, -1):
        m_year, m_month = shift_year_month(year, month, -offset)
        inc = 0
        exp = 0
        tx_count = 0
        for tx, dt in parsed_items:
            if dt.year == m_year and dt.month == m_month:
                tx_count += 1
                if tx["type"] == "income":
                    inc += int(tx["amount_rp"])
                else:
                    exp += int(tx["amount_rp"])
        net = inc - exp
        savings_pct = round(((inc - exp) * 100) / inc) if inc > 0 else 0
        m_short = MONTH_NAMES_SHORT[m_month - 1]
        months.append(
            {
                "year": m_year,
                "month": m_month,
                "label": m_short,
                "full_label": f"{m_short} {m_year}",
                "income_rp": inc,
                "expense_rp": exp,
                "net_cashflow_rp": net,
                "savings_rate_percent": savings_pct,
                "transaction_count": tx_count,
                "is_selected": offset == 0,
            }
        )

    current = months[-1]
    previous = months[-2]

    def _pct_delta(curr_val: int, prev_val: int) -> float | None:
        if prev_val <= 0:
            return None
        return round(((curr_val - prev_val) * 100.0) / prev_val, 1)

    comparison = {
        "current_label": current["full_label"],
        "previous_label": previous["full_label"],
        "current_income_rp": current["income_rp"],
        "previous_income_rp": previous["income_rp"],
        "income_delta_rp": current["income_rp"] - previous["income_rp"],
        "income_delta_percent": _pct_delta(
            current["income_rp"], previous["income_rp"]
        ),
        "current_expense_rp": current["expense_rp"],
        "previous_expense_rp": previous["expense_rp"],
        "expense_delta_rp": current["expense_rp"] - previous["expense_rp"],
        "expense_delta_percent": _pct_delta(
            current["expense_rp"], previous["expense_rp"]
        ),
        "current_net_rp": current["net_cashflow_rp"],
        "previous_net_rp": previous["net_cashflow_rp"],
        "net_delta_rp": current["net_cashflow_rp"] - previous["net_cashflow_rp"],
    }

    return {
        "months": months,
        "comparison": comparison,
    }


def compute_spending_forecast(
    monthly_expense_rp: int,
    monthly_income_rp: int,
    budget_limit_rp: int,
    year: int,
    month: int,
    reference_now: datetime | None = None,
) -> dict[str, Any]:
    """
    Calculate Python-driven spending projection, daily burn rate, safe daily allowance,
    and overall Financial Health Score (0..100).
    """
    now = reference_now or datetime.now()
    days_in_month = calendar.monthrange(year, month)[1]

    if (year, month) == (now.year, now.month):
        elapsed_days = max(1, now.day)
        remaining_days = max(0, days_in_month - now.day)
    elif (year, month) < (now.year, now.month):
        elapsed_days = days_in_month
        remaining_days = 0
    else:
        elapsed_days = 1
        remaining_days = days_in_month

    daily_average_rp = round(monthly_expense_rp / elapsed_days)
    projected_expense_rp = (
        monthly_expense_rp + (daily_average_rp * remaining_days)
        if remaining_days > 0
        else monthly_expense_rp
    )

    budget_remaining_rp = max(0, budget_limit_rp - monthly_expense_rp)
    safe_daily_spend_rp = (
        budget_remaining_rp // max(1, remaining_days)
        if budget_limit_rp > 0 and remaining_days > 0
        else budget_remaining_rp
    )

    will_exceed_budget = budget_limit_rp > 0 and projected_expense_rp > budget_limit_rp

    # Financial Health Score (0..100) combining savings ratio & budget discipline
    score = 70
    if monthly_income_rp > 0:
        savings_ratio = (monthly_income_rp - monthly_expense_rp) / monthly_income_rp
        if savings_ratio >= 0.30:
            score += 20
        elif savings_ratio >= 0.10:
            score += 10
        elif savings_ratio < 0:
            score -= 25

    if budget_limit_rp > 0:
        usage = monthly_expense_rp / budget_limit_rp
        if usage <= 0.75:
            score += 10
        elif usage <= 1.0:
            score -= 5
        else:
            score -= 25

    health_score = max(0, min(100, score))
    if health_score >= 80:
        health_grade = "Excellent"
    elif health_score >= 60:
        health_grade = "Healthy"
    elif health_score >= 40:
        health_grade = "Watchlist"
    else:
        health_grade = "Critical"

    return {
        "days_in_month": days_in_month,
        "elapsed_days": elapsed_days,
        "remaining_days": remaining_days,
        "daily_average_rp": daily_average_rp,
        "projected_expense_rp": projected_expense_rp,
        "safe_daily_spend_rp": safe_daily_spend_rp,
        "will_exceed_budget": will_exceed_budget,
        "health_score": health_score,
        "health_grade": health_grade,
    }


def generate_smart_insight(
    summary: dict[str, Any],
    forecast: dict[str, Any],
    category_map: dict[str, str] | None = None,
) -> dict[str, str]:
    """Generate actionable Indonesian/English financial insights & saving recommendations."""
    cat_names = {c["id"]: c["name"] for c in DEFAULT_CATEGORIES}
    if category_map:
        cat_names.update(category_map)

    inc = int(summary["monthly_income_rp"])
    exp = int(summary["monthly_expense_rp"])
    net = int(summary["net_cashflow_rp"])
    breakdown = summary.get("category_breakdown", [])
    budget = summary.get("monthly_budget", {})
    limit_rp = int(budget.get("limit_rp", 0))
    month_label = f"{MONTH_NAMES_SHORT[int(summary['month']) - 1]} {summary['year']}"

    top_item = breakdown[0] if breakdown else None
    top_name = cat_names.get(top_item["category_id"], top_item["category_id"].title()) if top_item else ""
    top_pct = round(float(top_item["percentage"])) if top_item else 0
    top_amt = format_rupiah(int(top_item["amount_rp"])) if top_item else "Rp 0"

    if top_item is None and inc == 0:
        headline = "Add income or scan QRIS receipts to generate automated Python insights."
        recommendation = "Set a monthly budget limit to unlock daily safe-to-spend guidance."
    elif net >= 0 and top_item is not None:
        headline = (
            f"Positive surplus of {format_rupiah(net)}! Largest category is "
            f"{top_name} ({top_pct}% · {top_amt})."
        )
        if forecast["remaining_days"] > 0 and limit_rp > 0:
            recommendation = (
                f"Safe daily limit: {format_rupiah(forecast['safe_daily_spend_rp'])}/day "
                f"for the next {forecast['remaining_days']} days "
                f"(projected month-end: {format_compact_rupiah(forecast['projected_expense_rp'])})."
            )
        else:
            recommendation = (
                f"Financial health score: {forecast['health_score']}/100 ({forecast['health_grade']})."
            )
    elif net < 0 and top_item is not None:
        headline = (
            f"Expenses exceed income by {format_rupiah(abs(net))}, driven primarily by "
            f"{top_name} ({top_pct}% · {top_amt})."
        )
        recommendation = (
            f"Trim {top_name} by 15% ({format_rupiah(round(int(top_item['amount_rp']) * 0.15))}) "
            f"to improve your cash flow balance."
        )
    else:
        headline = f"Healthy balance with {format_rupiah(net)} net surplus recorded for {month_label}."
        recommendation = f"Financial health score: {forecast['health_score']}/100 ({forecast['health_grade']})."

    return {
        "headline": headline,
        "recommendation": recommendation,
    }


def filter_and_group_ledger(
    transactions: list[dict[str, Any]],
    *,
    year: int | None = None,
    month: int | None = None,
    tx_type: str | None = None,
    category_id: str | None = None,
    query: str = "",
    category_names: dict[str, str] | None = None,
    reference_now: datetime | None = None,
) -> dict[str, Any]:
    """Filter transactions by month, type, category, and search query, then group by date."""
    now = reference_now or datetime.now()
    today = date(now.year, now.month, now.day)
    yesterday = today - timedelta(days=1)

    cat_lookup = {c["id"]: c["name"] for c in DEFAULT_CATEGORIES}
    if category_names:
        cat_lookup.update(category_names)

    q = query.strip().lower()
    norm_type = tx_type.strip().lower() if tx_type and tx_type != "all" else None
    norm_cat = category_id.strip() if category_id else None

    filtered: list[dict[str, Any]] = []
    for tx in transactions:
        dt = parse_tx_datetime(tx["date"])
        if year is not None and dt.year != year:
            continue
        if month is not None and dt.month != month:
            continue
        if norm_type and tx["type"] != norm_type:
            continue
        if norm_cat and tx["category_id"] != norm_cat:
            continue
        if q:
            cat_label = cat_lookup.get(tx["category_id"], tx["category_id"]).lower()
            haystack = " ".join(
                [
                    str(tx.get("title", "")).lower(),
                    str(tx.get("note", "")).lower(),
                    str(tx.get("payment_method", "")).lower(),
                    cat_label,
                ]
            )
            if q not in haystack:
                continue
        filtered.append(tx)

    sections: list[dict[str, Any]] = []
    index_by_label: dict[str, int] = {}

    for tx in filtered:
        dt = parse_tx_datetime(tx["date"])
        tx_day = date(dt.year, dt.month, dt.day)
        m_name = MONTH_NAMES_SHORT[dt.month - 1]
        if tx_day == today:
            label = f"Today · {dt.day} {m_name}"
        elif tx_day == yesterday:
            label = f"Yesterday · {dt.day} {m_name}"
        else:
            label = f"{dt.day} {m_name} {dt.year}"

        signed_amt = int(tx["amount_rp"]) if tx["type"] == "income" else -int(tx["amount_rp"])
        if label not in index_by_label:
            index_by_label[label] = len(sections)
            sections.append({"date_label": label, "day_net_rp": signed_amt, "items": [tx]})
        else:
            sec = sections[index_by_label[label]]
            sec["day_net_rp"] += signed_amt
            sec["items"].append(tx)

    return {
        "count": len(filtered),
        "items": filtered,
        "sections": sections,
    }


def render_monthly_text_report(
    user_name: str,
    summary: dict[str, Any],
    forecast: dict[str, Any],
    insight: dict[str, str],
) -> str:
    """Render a clean ASCII/text financial report from Python analytics."""
    month_label = f"{MONTH_NAMES_SHORT[int(summary['month']) - 1]} {summary['year']}"
    budget = summary["monthly_budget"]
    lines = [
        "=" * 58,
        f"PINOT PYTHON FINANCIAL REPORT — {month_label.upper()}",
        f"Account Holder : {user_name}",
        "=" * 58,
        f"Total Balance      : {format_rupiah(summary['total_balance_rp'])}",
        f"Monthly Inflow     : {format_rupiah(summary['monthly_income_rp'], tx_type='income')}",
        f"Monthly Outflow    : {format_rupiah(summary['monthly_expense_rp'], tx_type='expense')}",
        f"Net Cash Flow      : {format_rupiah(summary['net_cashflow_rp'], signed=True)}",
        "-" * 58,
        f"Monthly Budget     : {format_rupiah(budget['limit_rp'])} ({budget['usage_percent']}% used)",
        f"Daily Avg Burn     : {format_rupiah(forecast['daily_average_rp'])} / day",
        f"Projected Month-End: {format_rupiah(forecast['projected_expense_rp'])}",
        f"Safe Daily Spend   : {format_rupiah(forecast['safe_daily_spend_rp'])} / day",
        f"Health Score       : {forecast['health_score']}/100 ({forecast['health_grade']})",
        "-" * 58,
        "Category Breakdown :",
    ]
    breakdown = summary.get("category_breakdown", [])
    if not breakdown:
        lines.append("  (No expenses recorded in this period)")
    else:
        for item in breakdown:
            cid = item["category_id"]
            amt = format_rupiah(item["amount_rp"])
            pct = item["percentage"]
            lines.append(f"  - {cid:<15} {amt:>16}  ({pct:>5.1f}%)")

    lines.extend(
        [
            "-" * 58,
            f"Insight : {insight['headline']}",
            f"Advice  : {insight['recommendation']}",
            "=" * 58,
        ]
    )
    return "\n".join(lines)
