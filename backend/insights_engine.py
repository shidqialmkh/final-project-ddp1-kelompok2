"""
PINOT Advanced Financial Insights & Behavioral Analytics Engine (Pure Python)
Kelompok 2 — Dasar-Dasar Pemrograman 1 (DDP 1)

Provides zero-dependency Python algorithms for:
1. 7-Day Smart Spend Streak & No-Spend Day tracking
2. What-If Daily Cut Savings Simulator (with Health Score & Goal ETA projection)
3. Recurring Expense & Subscription Detection
4. Category Spending Anomaly Detection (comparing active month vs historical baseline)
5. 50/30/20 Budget Allocation & Emergency Fund Planner
6. Terminal ASCII Bar Chart rendering for the PINOT Python CLI
"""

from __future__ import annotations

from collections import defaultdict
from datetime import date, datetime, timedelta
import math
import re
from statistics import mean, pstdev
from typing import Any, Iterable

try:
    from backend.analytics_engine import format_compact_rupiah, format_rupiah
except ImportError:
    from analytics_engine import format_compact_rupiah, format_rupiah  # type: ignore[no-redef]


# Category grouping for 50/30/20 personal finance rule
NEEDS_CATEGORIES = frozenset({"bills", "transport", "health", "education"})
WANTS_CATEGORIES = frozenset({"dining", "shopping", "entertainment"})

_WHITESPACE_RE = re.compile(r"\s+")
_NON_ALNUM_RE = re.compile(r"[^a-z0-9\s]")


def _parse_tx_date(raw: Any) -> datetime | None:
    if isinstance(raw, datetime):
        return raw
    if isinstance(raw, date):
        return datetime(raw.year, raw.month, raw.day)
    text = str(raw or "").strip()
    if not text:
        return None
    try:
        return datetime.fromisoformat(text.replace("Z", "+00:00"))
    except ValueError:
        try:
            return datetime.strptime(text[:10], "%Y-%m-%d")
        except ValueError:
            return None


def _normalize_merchant(title: str) -> str:
    lowered = _NON_ALNUM_RE.sub(" ", (title or "").lower())
    return _WHITESPACE_RE.sub(" ", lowered).strip()


def compute_weekly_streak(
    transactions: Iterable[dict[str, Any]],
    *,
    safe_daily_limit_rp: int,
    monthly_budget_rp: int = 0,
    reference_date: date | None = None,
    window_days: int = 7,
) -> dict[str, Any]:
    """Compute rolling 7-day smart spend streak and no-spend day metrics."""
    today = reference_date or date.today()
    window = max(1, min(31, int(window_days)))
    effective_limit = (
        int(safe_daily_limit_rp)
        if safe_daily_limit_rp > 0
        else (round(monthly_budget_rp / 30) if monthly_budget_rp > 0 else 100_000)
    )

    daily_spent: dict[date, int] = defaultdict(int)
    daily_counts: dict[date, int] = defaultdict(int)

    for tx in transactions:
        if str(tx.get("type", "")).lower() != "expense":
            continue
        dt = _parse_tx_date(tx.get("date"))
        if dt is None:
            continue
        day = dt.date()
        amount = int(tx.get("amount_rp", 0) or 0)
        if amount > 0:
            daily_spent[day] += amount
            daily_counts[day] += 1

    days_list: list[dict[str, Any]] = []
    for offset in range(window - 1, -1, -1):
        day = today - timedelta(days=offset)
        spent = daily_spent.get(day, 0)
        count = daily_counts.get(day, 0)
        is_no_spend = spent == 0
        is_under_limit = spent <= effective_limit
        days_list.append(
            {
                "date": day.isoformat(),
                "weekday": day.strftime("%a"),
                "spent_rp": spent,
                "transaction_count": count,
                "is_no_spend": is_no_spend,
                "is_under_limit": is_under_limit,
                "delta_vs_limit_rp": effective_limit - spent,
            }
        )

    current_streak = 0
    for item in reversed(days_list):
        if item["is_under_limit"]:
            current_streak += 1
        else:
            break

    longest_streak = 0
    running = 0
    for item in days_list:
        if item["is_under_limit"]:
            running += 1
            longest_streak = max(longest_streak, running)
        else:
            running = 0

    no_spend_days = sum(1 for item in days_list if item["is_no_spend"])
    total_window_spent = sum(item["spent_rp"] for item in days_list)

    return {
        "reference_date": today.isoformat(),
        "window_days": window,
        "effective_daily_limit_rp": effective_limit,
        "current_streak_days": current_streak,
        "longest_streak_days": longest_streak,
        "no_spend_days": no_spend_days,
        "total_window_spent_rp": total_window_spent,
        "days": days_list,
    }


def simulate_what_if(
    *,
    projected_expense_rp: int,
    daily_cut_rp: int,
    remaining_days: int,
    current_health_score: int,
    monthly_budget_rp: int = 0,
    savings_goals: Iterable[dict[str, Any]] = (),
) -> dict[str, Any]:
    """Simulate the financial impact of trimming daily spending by `daily_cut_rp`."""
    cut = max(0, int(daily_cut_rp))
    rem_days = max(1, int(remaining_days))
    base_proj = max(0, int(projected_expense_rp))
    base_score = max(0, min(100, int(current_health_score)))

    extra_monthly_saved = cut * rem_days
    simulated_projected = max(0, base_proj - extra_monthly_saved)
    budget_ref = monthly_budget_rp if monthly_budget_rp > 0 else max(1, base_proj)

    if cut <= 0:
        score_boost = 0
    else:
        raw_boost = round((extra_monthly_saved / budget_ref) * 28)
        score_boost = max(1, min(20, raw_boost))

    simulated_score = min(100, base_score + score_boost)
    annualized_savings_rp = cut * 365

    goal_projections: list[dict[str, Any]] = []
    if cut > 0:
        for goal in savings_goals:
            target_rp = int(goal.get("target_rp", 0) or 0)
            saved_rp = int(goal.get("saved_rp", 0) or 0)
            remaining_goal = max(0, target_rp - saved_rp)
            if target_rp <= 0 or remaining_goal == 0:
                continue
            days_needed = math.ceil(remaining_goal / cut)
            goal_projections.append(
                {
                    "id": str(goal.get("id", "")),
                    "title": str(goal.get("title", "Savings Goal")),
                    "remaining_rp": remaining_goal,
                    "days_to_complete": days_needed,
                    "estimated_completion_date": (
                        date.today() + timedelta(days=days_needed)
                    ).isoformat(),
                }
            )

    return {
        "daily_cut_rp": cut,
        "remaining_days": rem_days,
        "base_projected_expense_rp": base_proj,
        "simulated_projected_expense_rp": simulated_projected,
        "extra_monthly_saved_rp": extra_monthly_saved,
        "annualized_savings_rp": annualized_savings_rp,
        "base_health_score": base_score,
        "simulated_health_score": simulated_score,
        "health_score_delta": simulated_score - base_score,
        "within_budget_after_cut": (
            monthly_budget_rp <= 0 or simulated_projected <= monthly_budget_rp
        ),
        "goal_projections": goal_projections,
    }


def detect_recurring_expenses(
    transactions: Iterable[dict[str, Any]],
    *,
    min_occurrences: int = 2,
) -> list[dict[str, Any]]:
    """Detect recurring merchants/habits from expense history."""
    grouped: dict[str, list[tuple[datetime, int, str, str]]] = defaultdict(list)

    for tx in transactions:
        if str(tx.get("type", "")).lower() != "expense":
            continue
        title = str(tx.get("title", "")).strip()
        norm = _normalize_merchant(title)
        if not norm:
            continue
        dt = _parse_tx_date(tx.get("date"))
        amount = int(tx.get("amount_rp", 0) or 0)
        if dt is None or amount <= 0:
            continue
        cat_id = str(tx.get("category_id", "dining"))
        grouped[norm].append((dt, amount, title, cat_id))

    recurring: list[dict[str, Any]] = []
    for norm_key, entries in grouped.items():
        if len(entries) < min_occurrences:
            continue
        entries.sort(key=lambda item: item[0])
        amounts = [item[1] for item in entries]
        avg_amount = round(mean(amounts))
        total_spent = sum(amounts)

        gaps = [
            max(1, (entries[i][0].date() - entries[i - 1][0].date()).days)
            for i in range(1, len(entries))
        ]
        avg_gap_days = round(mean(gaps), 1) if gaps else 30.0
        if avg_gap_days <= 3.5:
            cadence = "frequent"
        elif avg_gap_days <= 10.0:
            cadence = "weekly"
        elif avg_gap_days <= 20.0:
            cadence = "biweekly"
        else:
            cadence = "monthly"

        est_monthly_rp = round(avg_amount * (30.0 / max(1.0, avg_gap_days)))
        recurring.append(
            {
                "merchant_key": norm_key,
                "title": entries[-1][2],
                "category_id": entries[-1][3],
                "occurrences": len(entries),
                "average_amount_rp": avg_amount,
                "total_spent_rp": total_spent,
                "average_interval_days": avg_gap_days,
                "cadence": cadence,
                "estimated_monthly_rp": est_monthly_rp,
                "last_seen": entries[-1][0].date().isoformat(),
            }
        )

    recurring.sort(key=lambda item: (-item["estimated_monthly_rp"], -item["occurrences"]))
    return recurring


def detect_spending_anomalies(
    transactions: Iterable[dict[str, Any]],
    *,
    year: int,
    month: int,
    spike_ratio_threshold: float = 1.35,
) -> list[dict[str, Any]]:
    """Flag categories whose active-month spend spikes above historical baseline."""
    monthly_cat_totals: dict[tuple[int, int], dict[str, int]] = defaultdict(
        lambda: defaultdict(int)
    )

    for tx in transactions:
        if str(tx.get("type", "")).lower() != "expense":
            continue
        dt = _parse_tx_date(tx.get("date"))
        amount = int(tx.get("amount_rp", 0) or 0)
        if dt is None or amount <= 0:
            continue
        cat_id = str(tx.get("category_id", "dining"))
        monthly_cat_totals[(dt.year, dt.month)][cat_id] += amount

    current_totals = monthly_cat_totals.get((year, month), {})
    if not current_totals:
        return []

    historical_by_cat: dict[str, list[int]] = defaultdict(list)
    for (y, m), cat_map in monthly_cat_totals.items():
        if (y, m) == (year, month):
            continue
        for cat_id, amt in cat_map.items():
            historical_by_cat[cat_id].append(amt)

    anomalies: list[dict[str, Any]] = []
    for cat_id, current_amt in current_totals.items():
        history = historical_by_cat.get(cat_id, [])
        if not history:
            continue
        baseline = mean(history)
        if baseline <= 0:
            continue
        ratio = current_amt / baseline
        sigma = pstdev(history) if len(history) >= 2 else 0.0
        z_score = round((current_amt - baseline) / sigma, 2) if sigma > 0 else 0.0

        if ratio >= spike_ratio_threshold or z_score >= 1.5:
            delta_rp = current_amt - round(baseline)
            pct_increase = round((ratio - 1.0) * 100)
            severity = "high" if ratio >= 1.75 or z_score >= 2.2 else "moderate"
            anomalies.append(
                {
                    "category_id": cat_id,
                    "current_amount_rp": current_amt,
                    "historical_average_rp": round(baseline),
                    "delta_rp": delta_rp,
                    "percent_above_baseline": pct_increase,
                    "z_score": z_score,
                    "severity": severity,
                }
            )

    anomalies.sort(key=lambda item: (-item["percent_above_baseline"], -item["delta_rp"]))
    return anomalies


def compute_budget_allocation_plan(
    *,
    monthly_income_rp: int,
    monthly_expense_rp: int,
    category_breakdown: Iterable[dict[str, Any]],
    total_saved_in_goals_rp: int = 0,
) -> dict[str, Any]:
    """Evaluate actual spending against the classic 50/30/20 rule + emergency fund."""
    income = max(0, int(monthly_income_rp))
    expense = max(0, int(monthly_expense_rp))

    needs_spent = 0
    wants_spent = 0
    for item in category_breakdown:
        cid = str(item.get("category_id", ""))
        amt = int(item.get("amount_rp", 0) or 0)
        if cid in NEEDS_CATEGORIES:
            needs_spent += amt
        elif cid in WANTS_CATEGORIES:
            wants_spent += amt
        else:
            wants_spent += amt

    savings_actual = max(0, income - expense)
    recommended_needs = round(income * 0.50)
    recommended_wants = round(income * 0.30)
    recommended_savings = max(0, income - recommended_needs - recommended_wants)

    emergency_target_3m = max(expense, recommended_needs) * 3
    emergency_coverage_pct = (
        min(100, round((total_saved_in_goals_rp / emergency_target_3m) * 100))
        if emergency_target_3m > 0
        else 0
    )

    return {
        "monthly_income_rp": income,
        "buckets": {
            "needs": {
                "target_percent": 50,
                "recommended_rp": recommended_needs,
                "actual_rp": needs_spent,
                "actual_percent": round((needs_spent / income) * 100) if income > 0 else 0,
                "status": "on_track" if needs_spent <= recommended_needs else "over",
            },
            "wants": {
                "target_percent": 30,
                "recommended_rp": recommended_wants,
                "actual_rp": wants_spent,
                "actual_percent": round((wants_spent / income) * 100) if income > 0 else 0,
                "status": "on_track" if wants_spent <= recommended_wants else "over",
            },
            "savings": {
                "target_percent": 20,
                "recommended_rp": recommended_savings,
                "actual_rp": savings_actual,
                "actual_percent": round((savings_actual / income) * 100) if income > 0 else 0,
                "status": "on_track" if savings_actual >= recommended_savings else "below_target",
            },
        },
        "emergency_fund": {
            "recommended_3m_rp": emergency_target_3m,
            "current_saved_rp": max(0, int(total_saved_in_goals_rp)),
            "coverage_percent": emergency_coverage_pct,
        },
    }


def render_ascii_bar_chart(
    items: Iterable[tuple[str, int]],
    *,
    title: str = "PINOT Spending Chart",
    width: int = 28,
) -> str:
    """Render a clean, pure-Python Unicode bar chart for terminal CLI output."""
    rows = [(str(label), max(0, int(val))) for label, val in items]
    if not rows:
        return f"{title}\n  (No data available)"

    max_val = max((v for _, v in rows), default=0)
    label_w = max(len(lbl) for lbl, _ in rows)
    lines = [title, "-" * max(40, label_w + width + 18)]

    for label, val in rows:
        bar_len = round((val / max_val) * width) if max_val > 0 else 0
        bar = "█" * bar_len + "░" * max(0, width - bar_len)
        lines.append(f"  {label:<{label_w}} | {bar} | {format_compact_rupiah(val)}")
    return "\n".join(lines)


def build_pro_insights_report(
    *,
    all_transactions: list[dict[str, Any]],
    summary: dict[str, Any],
    forecast: dict[str, Any],
    savings_goals: list[dict[str, Any]],
    year: int,
    month: int,
    daily_cut_rp: int = 20_000,
) -> dict[str, Any]:
    """Assemble full Python behavioral analytics payload for API and CLI."""
    budget = summary.get("monthly_budget", {})
    budget_limit = int(budget.get("limit_rp", 0) or 0)
    total_goal_saved = sum(int(g.get("saved_rp", 0) or 0) for g in savings_goals)

    streak = compute_weekly_streak(
        all_transactions,
        safe_daily_limit_rp=int(forecast.get("safe_daily_spend_rp", 0) or 0),
        monthly_budget_rp=budget_limit,
    )
    what_if = simulate_what_if(
        projected_expense_rp=int(forecast.get("projected_expense_rp", 0) or 0),
        daily_cut_rp=daily_cut_rp,
        remaining_days=int(forecast.get("remaining_days", 1) or 1),
        current_health_score=int(forecast.get("health_score", 70) or 70),
        monthly_budget_rp=budget_limit,
        savings_goals=savings_goals,
    )
    recurring = detect_recurring_expenses(all_transactions)
    anomalies = detect_spending_anomalies(all_transactions, year=year, month=month)
    allocation = compute_budget_allocation_plan(
        monthly_income_rp=int(summary.get("monthly_income_rp", 0) or 0),
        monthly_expense_rp=int(summary.get("monthly_expense_rp", 0) or 0),
        category_breakdown=summary.get("category_breakdown", []),
        total_saved_in_goals_rp=total_goal_saved,
    )

    return {
        "period": {"year": year, "month": month},
        "weekly_streak": streak,
        "what_if_sample": what_if,
        "recurring_expenses": recurring,
        "spending_anomalies": anomalies,
        "budget_allocation_50_30_20": allocation,
        "summary_text": (
            f"Streak {streak['current_streak_days']}d · "
            f"{len(recurring)} recurring · "
            f"{len(anomalies)} anomalies · "
            f"Cut {format_rupiah(daily_cut_rp)}/day saves "
            f"{format_rupiah(what_if['extra_monthly_saved_rp'])}/mo"
        ),
    }
