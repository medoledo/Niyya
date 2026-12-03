from datetime import UTC, date, datetime, timedelta
from decimal import ROUND_HALF_UP, Decimal

from django.utils import timezone

from ..enums import AffordabilityVerdict, GoalStatus
from ..models import SavingsGoal, WishlistItem
from .engine import get_policy, monthly_dashboard
from .savings import goal_saved_minor, goal_summary, months_until


def _round_minor(value: Decimal) -> int:
    return int(value.quantize(Decimal("1"), rounding=ROUND_HALF_UP))


def _ceil_div(numerator: int, denominator: int) -> int:
    if denominator <= 0:
        return 0
    return (numerator + denominator - 1) // denominator


def savings_recommendation(user, as_of: datetime | None = None) -> dict:
    dashboard = monthly_dashboard(user, as_of=as_of)
    policy = get_policy(user)
    financial_day = date.fromisoformat(dashboard["financial_date"])

    goals = SavingsGoal.objects.filter(
        user=user,
        status=GoalStatus.ACTIVE,
    ).order_by("priority", "target_date", "name")

    goal_rows: list[dict] = []
    total_required = 0
    for goal in goals:
        saved = goal_saved_minor(goal)
        remaining = max(goal.target_minor - saved, 0)
        months_left = months_until(financial_day, goal.target_date)
        required = None
        deadline_status = "no_deadline"
        if remaining == 0:
            deadline_status = "completed"
        elif months_left is not None and months_left <= 0:
            deadline_status = "overdue"
            required = remaining
        elif months_left is not None:
            deadline_status = "planned"
            required = _ceil_div(remaining, months_left)

        if required:
            total_required += required

        row = goal_summary(goal)
        row.update(
            {
                "months_left": months_left,
                "required_monthly_minor": required,
                "deadline_status": deadline_status,
            }
        )
        goal_rows.append(row)

    income = dashboard["guaranteed_income_minor"]
    commitments = dashboard["commitments_due_minor"]
    envelope_plan = dashboard["envelope_plan_minor"]
    max_sustainable = max(income - commitments - envelope_plan, 0)
    rate = Decimal(policy.minimum_savings_rate) / Decimal(100)
    recommended = min(_round_minor(Decimal(income) * rate), max_sustainable)

    option_values = {
        "comfortable": _round_minor(Decimal(max_sustainable) * Decimal("0.6")),
        "balanced": recommended or _round_minor(Decimal(max_sustainable) * Decimal("0.8")),
        "ambitious": max_sustainable,
    }
    options = []
    for name, monthly in option_values.items():
        options.append(
            {
                "name": name,
                "monthly_savings_minor": monthly,
                "covers_required_goals": monthly >= total_required,
                "shortfall_minor": max(total_required - monthly, 0),
            }
        )

    warnings: list[str] = []
    if goals.exists() and max_sustainable == 0:
        warnings.append("No sustainable savings capacity at the current plan.")
    if total_required > max_sustainable:
        warnings.append(
            "Your deadline goals need more each month than the current plan allows."
        )

    return {
        "month": dashboard["month"],
        "currency_code": dashboard["currency_code"],
        "guaranteed_income_minor": income,
        "commitments_due_minor": commitments,
        "envelope_plan_minor": envelope_plan,
        "max_sustainable_savings_minor": max_sustainable,
        "recommended_savings_minor": recommended,
        "minimum_savings_rate": str(policy.minimum_savings_rate),
        "total_required_monthly_minor": total_required,
        "goals": goal_rows,
        "options": options,
        "warnings": warnings,
    }


def affordability_check(
    user,
    amount_minor: int,
    goal_id: str | None = None,
    wishlist_item: WishlistItem | None = None,
    as_of: datetime | None = None,
) -> dict:
    if amount_minor <= 0:
        raise ValueError("Amount must be greater than zero.")

    dashboard = monthly_dashboard(user, as_of=as_of)
    policy = get_policy(user)

    fun_remaining = sum(
        max(item["remaining_minor"], 0)
        for item in dashboard["envelopes"]
        if item["kind"] == "fun"
    )
    safe_before = dashboard["safe_to_spend_minor"]
    protected = dashboard["protected_savings_minor"]
    buffer_target = dashboard["buffer_target_minor"]
    commitments_due = dashboard["commitments_due_minor"]
    spendable = dashboard["spendable_balance_minor"]
    income = dashboard["guaranteed_income_minor"]
    monthly_surplus = max(
        income - commitments_due - dashboard["envelope_plan_minor"],
        0,
    )

    cash_after = spendable - buffer_target - commitments_due - amount_minor
    plan_after = dashboard["plan_remaining_minor"] - amount_minor
    safe_after = max(min(plan_after, cash_after), 0)
    annual_capacity = max(spendable, 0) + monthly_surplus * 12
    buffer_after = spendable - amount_minor

    if amount_minor > max(annual_capacity, safe_before):
        verdict = AffordabilityVerdict.NO
        headline = "This is beyond your current cash and a year of savings capacity."
    elif cash_after >= 0 and amount_minor <= safe_before:
        if amount_minor <= fun_remaining:
            verdict = AffordabilityVerdict.YES
            headline = "Yes — it fits inside this period's fun envelope."
        else:
            verdict = AffordabilityVerdict.YES_WITH_TRADEOFF
            headline = (
                "Yes, but it uses money planned for other things. Your goals slow down."
            )
    else:
        verdict = AffordabilityVerdict.WAIT
        headline = "Not safely today. Save toward it instead of forcing it."

    reasons: list[str] = []
    if verdict == AffordabilityVerdict.YES:
        reasons.append("Covered by the remaining fun envelope.")
    elif verdict == AffordabilityVerdict.YES_WITH_TRADEOFF:
        reasons.append("It fits safe-to-spend, but not inside the fun envelope.")
    elif verdict == AffordabilityVerdict.WAIT:
        reasons.append("It goes beyond what is safe to spend right now.")
    else:
        reasons.append("It is far above current cash plus a year of surplus.")

    if buffer_after < buffer_target:
        reasons.append("After buying, cash above protected savings would be below the buffer.")
    if goal_id:
        reasons.append("The impact below is calculated against the selected goal.")
    if fun_remaining <= 0:
        reasons.append("Your fun envelope is already used up for this period.")

    selected_goals: list[SavingsGoal]
    if goal_id:
        selected_goals = list(SavingsGoal.objects.filter(id=goal_id, user=user))
    else:
        selected_goals = list(
            SavingsGoal.objects.filter(
                user=user,
                status=GoalStatus.ACTIVE,
            ).order_by("priority", "target_date")[:2]
        )

    savings_capacity = max(dashboard["savings_allocated_minor"], 0)
    goal_impacts = []
    for goal in selected_goals:
        delay_days = None
        if savings_capacity > 0:
            delay_days = min(
                _ceil_div(amount_minor * 30, savings_capacity),
                3650,
            )
        goal_impacts.append(
            {
                **goal_summary(goal),
                "estimated_delay_days": delay_days,
            }
        )

    cooling_recommended = (
        amount_minor >= policy.cooling_off_threshold_minor
        if policy.cooling_off_threshold_minor > 0
        else False
    ) or verdict != AffordabilityVerdict.YES
    moment = datetime.fromisoformat(dashboard["as_of"])
    if moment.tzinfo is None:
        moment = moment.replace(tzinfo=UTC)
    cooling_until = (
        moment + timedelta(hours=policy.cooling_off_hours)
        if cooling_recommended
        else None
    )
    if cooling_recommended:
        reasons.append(
            f"Wait {policy.cooling_off_hours}h before deciding. The impulse usually fades."
        )

    weekly_capacity = max(monthly_surplus // 4, 0)
    if amount_minor <= safe_before or weekly_capacity == 0:
        weeks_to_afford = 0
        save_per_week = 0
    else:
        target = amount_minor - safe_before
        weeks_to_afford = _ceil_div(target, weekly_capacity)
        save_per_week = _ceil_div(target, weeks_to_afford)

    if wishlist_item is not None:
        wishlist_item.last_verdict = verdict
        wishlist_item.last_checked_at = timezone.now()
        wishlist_item.save(update_fields=["last_verdict", "last_checked_at", "updated_at"])

    return {
        "amount_minor": amount_minor,
        "currency_code": dashboard["currency_code"],
        "verdict": verdict,
        "headline": headline,
        "reasons": reasons,
        "fun_remaining_minor": fun_remaining,
        "safe_to_spend_before_minor": safe_before,
        "safe_to_spend_after_minor": safe_after,
        "daily_safe_before_minor": dashboard["daily_safe_to_spend_minor"],
        "daily_safe_after_minor": safe_after // max(dashboard["days_left"], 1),
        "buffer_target_minor": buffer_target,
        "buffer_after_minor": buffer_after,
        "protected_savings_minor": protected,
        "goal_impacts": goal_impacts,
        "cooling_off": {
            "recommended": cooling_recommended,
            "hours": policy.cooling_off_hours,
            "until": cooling_until.isoformat() if cooling_until else None,
        },
        "alternative": {
            "max_affordable_today_minor": safe_before,
            "save_per_week_minor": save_per_week,
            "weeks_to_afford": weeks_to_afford,
        },
    }
