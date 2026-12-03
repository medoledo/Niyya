import logging
from datetime import date, datetime, time, timedelta

from django.conf import settings
from django.db.models import Sum
from django.utils import timezone

from apps.finance.enums import TransactionKind, TransactionStatus
from apps.finance.models import Transaction
from apps.finance.services.advisor import savings_recommendation
from apps.finance.services.engine import get_user_settings, monthly_dashboard
from apps.finance.services.periods import (
    day_start_utc,
    financial_date,
    week_bounds,
)
from apps.integrations.firebase import send_push_to_user
from apps.integrations.gemini import generate_narrative

from .models import Report, ReportKind, ReportStatus

logger = logging.getLogger(__name__)

SYSTEM_PROMPT = (
    "You are Niyya, a calm and honest personal money coach. "
    "Use ONLY the facts JSON. Never calculate, invent, or change a number. "
    "Every monetary value is provided as a pre-formatted *_display string; "
    "use those values exactly, never mention minor units, and never expose JSON keys "
    "such as safe_to_spend_display or amount_display — write natural language instead. "
    "Do not give investment, loan, tax, or credit advice. "
    "Do not shame the user. Write 2-3 short sentences, maximum 70 words. "
    "Mention the single most useful number and one concrete action for tomorrow. "
    "Tone: {tone}."
)


def _money(amount_minor: int, currency: str) -> str:
    return f"{currency} {amount_minor / 100:,.2f}"


def _format_facts_for_llm(value, currency: str, parent_key: str = ""):
    """Replace raw minor-unit amounts with exact display strings for the LLM."""
    if isinstance(value, dict):
        formatted = {}
        for key, item in value.items():
            if key.endswith("_minor") and isinstance(item, (int, float)):
                formatted[f"{key[:-6]}_display"] = _money(int(item), currency)
            else:
                formatted[key] = _format_facts_for_llm(item, currency, key)
        return formatted
    if isinstance(value, list):
        return [_format_facts_for_llm(item, currency, parent_key) for item in value]
    return value


def _range_totals(user, start: datetime, end: datetime) -> tuple[int, int, list[dict]]:
    transactions = Transaction.objects.filter(
        user=user,
        status=TransactionStatus.CONFIRMED,
        occurred_at__gte=start,
        occurred_at__lt=end,
    )
    spent = (
        transactions.filter(kind=TransactionKind.EXPENSE).aggregate(
            total=Sum("amount_minor")
        )["total"]
        or 0
    )
    income = (
        transactions.filter(kind=TransactionKind.INCOME).aggregate(
            total=Sum("amount_minor")
        )["total"]
        or 0
    )
    categories = list(
        transactions.filter(kind=TransactionKind.EXPENSE)
        .values("category__name")
        .annotate(total=Sum("amount_minor"))
        .order_by("-total")[:3]
    )
    top_categories = [
        {
            "name": row["category__name"] or "Uncategorised",
            "amount_minor": row["total"] or 0,
        }
        for row in categories
    ]
    return spent, income, top_categories


def _fun_remaining(dashboard: dict) -> int:
    return sum(
        max(envelope["remaining_minor"], 0)
        for envelope in dashboard["envelopes"]
        if envelope["kind"] == "fun"
    )


def _base_facts(user, dashboard: dict, settings_obj) -> dict:
    return {
        "currency": dashboard["currency_code"],
        "tone": settings_obj.advice_tone,
        "month": dashboard["month_label"],
        "days_left": dashboard["days_left"],
        "safe_to_spend_minor": dashboard["safe_to_spend_minor"],
        "daily_safe_to_spend_minor": dashboard["daily_safe_to_spend_minor"],
        "month_spent_minor": dashboard["spent_minor"],
        "month_income_minor": dashboard["income_received_minor"],
        "protected_savings_minor": dashboard["protected_savings_minor"],
        "fun_remaining_minor": _fun_remaining(dashboard),
        "savings_allocated_minor": dashboard["savings_allocated_minor"],
        "buffer_target_minor": dashboard["buffer_target_minor"],
        "goals": [
            {
                "name": goal["name"],
                "saved_minor": goal["saved_minor"],
                "target_minor": goal["target_minor"],
                "progress": goal["progress"],
                "target_date": goal["target_date"],
            }
            for goal in dashboard["goals"][:3]
        ],
        "envelopes": [
            {
                "name": envelope["name"],
                "kind": envelope["kind"],
                "remaining_minor": envelope["remaining_minor"],
                "planned_minor": envelope["planned_minor"],
                "days_left": envelope["days_left"],
            }
            for envelope in dashboard["envelopes"][:4]
        ],
        "upcoming_commitments": dashboard["upcoming_commitments"][:3],
        "warnings": dashboard["warnings"],
    }


def _end_of_day(day: date, settings_obj) -> datetime:
    return day_start_utc(
        day + timedelta(days=1),
        settings_obj.tz,
        settings_obj.day_cutoff_hour,
    ) - timedelta(seconds=1)


def build_daily_facts(user, report_date: date, as_of: datetime | None = None) -> dict:
    settings_obj = get_user_settings(user)
    start = day_start_utc(
        report_date,
        settings_obj.tz,
        settings_obj.day_cutoff_hour,
    )
    end = day_start_utc(
        report_date + timedelta(days=1),
        settings_obj.tz,
        settings_obj.day_cutoff_hour,
    )
    moment = as_of or _end_of_day(report_date, settings_obj)
    dashboard = monthly_dashboard(user, as_of=moment)
    spent, income, top_categories = _range_totals(user, start, end)
    recommendation = savings_recommendation(user, as_of=moment)

    facts = _base_facts(user, dashboard, settings_obj)
    facts.update(
        {
            "kind": "daily",
            "date": report_date.isoformat(),
            "spent_today_minor": spent,
            "income_today_minor": income,
            "top_categories": top_categories,
            "recommended_savings_minor": recommendation["recommended_savings_minor"],
            "max_sustainable_savings_minor": recommendation[
                "max_sustainable_savings_minor"
            ],
            "goal_required_monthly_minor": recommendation[
                "total_required_monthly_minor"
            ],
        }
    )
    return facts


def build_weekly_facts(user, report_date: date, as_of: datetime | None = None) -> dict:
    settings_obj = get_user_settings(user)
    period = week_bounds(
        report_date,
        settings_obj.tz,
        settings_obj.day_cutoff_hour,
        settings_obj.week_starts_on,
    )
    moment = as_of or _end_of_day(report_date, settings_obj)
    dashboard = monthly_dashboard(user, as_of=moment)
    spent, income, top_categories = _range_totals(user, period.start, period.end)

    daily_spend = []
    for offset in range(7):
        day = period.start_date + timedelta(days=offset)
        start = day_start_utc(day, settings_obj.tz, settings_obj.day_cutoff_hour)
        end = day_start_utc(
            day + timedelta(days=1),
            settings_obj.tz,
            settings_obj.day_cutoff_hour,
        )
        day_total = (
            Transaction.objects.filter(
                user=user,
                status=TransactionStatus.CONFIRMED,
                kind=TransactionKind.EXPENSE,
                occurred_at__gte=start,
                occurred_at__lt=end,
            ).aggregate(total=Sum("amount_minor"))["total"]
            or 0
        )
        daily_spend.append({"date": day.isoformat(), "spent_minor": day_total})

    recommendation = savings_recommendation(user, as_of=moment)
    facts = _base_facts(user, dashboard, settings_obj)
    facts.update(
        {
            "kind": "weekly",
            "week_start_date": period.start_date.isoformat(),
            "week_end_date": period.end_date.isoformat(),
            "spent_week_minor": spent,
            "income_week_minor": income,
            "top_categories": top_categories,
            "daily_spend": daily_spend,
            "recommended_savings_minor": recommendation["recommended_savings_minor"],
            "max_sustainable_savings_minor": recommendation[
                "max_sustainable_savings_minor"
            ],
            "goal_required_monthly_minor": recommendation[
                "total_required_monthly_minor"
            ],
        }
    )
    return facts


def _fallback_narrative(facts: dict) -> str:
    currency = facts["currency"]
    safe = _money(facts["safe_to_spend_minor"], currency)
    days = facts["days_left"]
    if facts["kind"] == "daily":
        spent = _money(facts["spent_today_minor"], currency)
        if facts["spent_today_minor"] == 0:
            first = f"No spending recorded today. {safe} is still safe to spend across {days} days."
        else:
            first = f"You spent {spent} today, leaving {safe} safe to spend across {days} days."
        top = facts.get("top_categories") or []
        second = ""
        if top:
            second = (
                f"Most of today's spending went to {top[0]['name']} "
                f"({_money(top[0]['amount_minor'], currency)})."
            )
        goal = (facts.get("goals") or [None])[0]
        third = ""
        if goal:
            third = f"{goal['name']} is {round(goal['progress'] * 100)}% funded."
        return " ".join(part for part in [first, second, third] if part)

    spent = _money(facts["spent_week_minor"], currency)
    income = _money(facts["income_week_minor"], currency)
    first = f"This week you spent {spent} and received {income}."
    second = f"{safe} is safe to spend with {days} days left in the month."
    top = facts.get("top_categories") or []
    third = (
        f"The biggest category was {top[0]['name']} at {_money(top[0]['amount_minor'], currency)}."
        if top
        else ""
    )
    return " ".join(part for part in [first, second, third] if part)


def generate_report(
    user,
    kind: str,
    period_date: date | None = None,
    as_of: datetime | None = None,
    force: bool = False,
) -> Report:
    if kind not in (ReportKind.DAILY, ReportKind.WEEKLY):
        raise ValueError("kind must be daily or weekly.")

    settings_obj = get_user_settings(user)
    reference = period_date or financial_date(
        as_of or timezone.now(),
        settings_obj.tz,
        settings_obj.day_cutoff_hour,
    )

    if kind == ReportKind.DAILY:
        facts = build_daily_facts(user, reference, as_of=as_of)
        period = reference
        title = f"Daily report - {reference.strftime('%d %B %Y')}"
    else:
        facts = build_weekly_facts(user, reference, as_of=as_of)
        period = date.fromisoformat(facts["week_start_date"])
        title = f"Weekly report - week of {period.strftime('%d %B %Y')}"

    existing = Report.objects.filter(
        user=user,
        kind=kind,
        period_date=period,
    ).first()
    if existing and not force:
        return existing

    llm_facts = _format_facts_for_llm(facts, facts["currency"])
    narrative = generate_narrative(
        SYSTEM_PROMPT.format(tone=facts.get("tone", "honest")),
        llm_facts,
    )
    model_used = "template"
    if narrative:
        model_used = settings.GEMINI_MODEL
    else:
        narrative = _fallback_narrative(facts)

    report, _ = Report.objects.update_or_create(
        user=user,
        kind=kind,
        period_date=period,
        defaults={
            "title": title,
            "narrative": narrative,
            "facts": facts,
            "model": model_used,
            "status": ReportStatus.GENERATED,
            "error": "",
            "pushed_at": None if force else existing.pushed_at if existing else None,
        },
    )
    return report


def push_report(report: Report) -> int:
    if not report.narrative:
        return 0
    result = send_push_to_user(
        report.user,
        report.title,
        report.narrative[:180],
        {
            "type": f"{report.kind}_report",
            "report_id": str(report.id),
            "period_date": report.period_date.isoformat(),
        },
    )
    if result.error:
        report.error = result.error
    if result.sent > 0:
        report.status = ReportStatus.PUSHED
        report.pushed_at = timezone.now()
    report.save(update_fields=["error", "status", "pushed_at", "updated_at"])
    return result.sent


def generate_and_push_report(
    user,
    kind: str,
    period_date: date | None = None,
    as_of: datetime | None = None,
    force: bool = False,
) -> Report:
    report = generate_report(
        user,
        kind,
        period_date=period_date,
        as_of=as_of,
        force=force,
    )
    if report.pushed_at is None:
        push_report(report)
    return report


def _is_due(local_now: datetime, target: time, window_minutes: int = 15) -> bool:
    scheduled = datetime.combine(local_now.date(), target, tzinfo=local_now.tzinfo)
    return scheduled <= local_now < scheduled + timedelta(minutes=window_minutes)


def dispatch_scheduled_reports() -> int:
    from apps.accounts.models import UserSettings

    now = timezone.now()
    generated = 0
    for settings_obj in UserSettings.objects.select_related("user"):
        user = settings_obj.user
        local_now = now.astimezone(settings_obj.tz)
        day = financial_date(
            local_now,
            settings_obj.tz,
            settings_obj.day_cutoff_hour,
        )
        try:
            if _is_due(local_now, settings_obj.daily_report_time):
                report = Report.objects.filter(
                    user=user,
                    kind=ReportKind.DAILY,
                    period_date=day,
                ).first()
                if report is None:
                    report = generate_and_push_report(
                        user,
                        ReportKind.DAILY,
                        period_date=day,
                        as_of=now,
                    )
                    generated += 1
                elif report.pushed_at is None:
                    push_report(report)

            if (
                local_now.weekday() == settings_obj.weekly_report_day
                and _is_due(local_now, settings_obj.weekly_report_time)
            ):
                period = week_bounds(
                    day,
                    settings_obj.tz,
                    settings_obj.day_cutoff_hour,
                    settings_obj.week_starts_on,
                )
                report = Report.objects.filter(
                    user=user,
                    kind=ReportKind.WEEKLY,
                    period_date=period.start_date,
                ).first()
                if report is None:
                    report = generate_and_push_report(
                        user,
                        ReportKind.WEEKLY,
                        period_date=period.start_date,
                        as_of=now,
                    )
                    generated += 1
                elif report.pushed_at is None:
                    push_report(report)
        except Exception:
            logger.exception("Scheduled report failed for user %s", user.pk)

    return generated
