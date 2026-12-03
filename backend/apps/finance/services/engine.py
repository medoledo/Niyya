from datetime import UTC, date, datetime, timedelta
from decimal import ROUND_HALF_UP, Decimal

from django.db.models import Sum
from django.utils import timezone

from apps.accounts.models import UserSettings

from ..enums import (
    Certainty,
    TransactionKind,
    TransactionStatus,
    TransferStatus,
)
from ..models import (
    Account,
    BalanceAdjustment,
    Commitment,
    Envelope,
    IncomeSource,
    Policy,
    Transaction,
    Transfer,
)
from .periods import (
    DatePeriod,
    days_left,
    envelope_bounds,
    envelope_monthly_equivalent,
    financial_date,
    iter_occurrences,
    month_bounds,
    monthly_equivalent,
)
from .savings import (
    contributions_net_for_period,
    goal_summaries,
    total_protected_savings_minor,
)


def _round_minor(value: Decimal) -> int:
    return int(value.quantize(Decimal("1"), rounding=ROUND_HALF_UP))


def get_user_settings(user) -> UserSettings:
    settings_obj, _ = UserSettings.objects.get_or_create(user=user)
    return settings_obj


def get_policy(user) -> Policy:
    policy, _ = Policy.objects.get_or_create(user=user)
    return policy


def resolve_as_of(as_of: datetime | None, settings_obj: UserSettings) -> datetime:
    if as_of is None:
        return timezone.now()
    if as_of.tzinfo is None:
        as_of = as_of.replace(tzinfo=settings_obj.tz)
    return as_of.astimezone(UTC)


def account_balances(user) -> tuple[list[Account], dict, int]:
    accounts = list(Account.objects.filter(user=user).order_by("sort_order", "name"))
    balances = {account.id: account.opening_balance_minor for account in accounts}

    income_rows = (
        Transaction.objects.filter(
            user=user,
            status=TransactionStatus.CONFIRMED,
            kind=TransactionKind.INCOME,
        )
        .values("account_id")
        .annotate(total=Sum("amount_minor"))
    )
    for row in income_rows:
        balances[row["account_id"]] += row["total"] or 0

    expense_rows = (
        Transaction.objects.filter(
            user=user,
            status=TransactionStatus.CONFIRMED,
            kind=TransactionKind.EXPENSE,
        )
        .values("account_id")
        .annotate(total=Sum("amount_minor"))
    )
    for row in expense_rows:
        balances[row["account_id"]] -= row["total"] or 0

    transfers_out = (
        Transfer.objects.filter(user=user, status=TransferStatus.CONFIRMED)
        .values("from_account_id")
        .annotate(total=Sum("amount_minor"))
    )
    for row in transfers_out:
        balances[row["from_account_id"]] -= row["total"] or 0

    transfers_in = (
        Transfer.objects.filter(user=user, status=TransferStatus.CONFIRMED)
        .values("to_account_id")
        .annotate(total=Sum("amount_minor"))
    )
    for row in transfers_in:
        balances[row["to_account_id"]] += row["total"] or 0

    adjustments = (
        BalanceAdjustment.objects.filter(user=user)
        .values("account_id")
        .annotate(total=Sum("amount_minor"))
    )
    for row in adjustments:
        balances[row["account_id"]] += row["total"] or 0

    liquid = sum(
        balances[account.id] for account in accounts if not account.is_archived
    )
    return accounts, balances, liquid


def windfall_split(policy: Policy, amount_minor: int) -> dict:
    savings = _round_minor(
        Decimal(amount_minor) * Decimal(policy.windfall_savings_pct) / Decimal(100)
    )
    wishlist = _round_minor(
        Decimal(amount_minor) * Decimal(policy.windfall_wishlist_pct) / Decimal(100)
    )
    fun = amount_minor - savings - wishlist
    return {
        "amount_minor": amount_minor,
        "savings_minor": savings,
        "wishlist_minor": wishlist,
        "fun_minor": fun,
        "policy_version": policy.version,
    }


def _confirmed_transactions(user, period: DatePeriod):
    return Transaction.objects.filter(
        user=user,
        status=TransactionStatus.CONFIRMED,
        occurred_at__gte=period.start,
        occurred_at__lt=period.end,
    )


def _sum_transactions(queryset, kind: str) -> int:
    return (
        queryset.filter(kind=kind).aggregate(total=Sum("amount_minor"))["total"] or 0
    )


def _income_plan(user, policy: Policy, days_in_month: int) -> tuple[int, int]:
    guaranteed = 0
    expected = 0
    for source in IncomeSource.objects.filter(user=user, is_active=True):
        amount = monthly_equivalent(source.amount_minor, source.cadence, days_in_month)
        if source.certainty == Certainty.GUARANTEED:
            guaranteed += amount
        else:
            expected += amount
    baseline = guaranteed + (expected if policy.include_expected_income else 0)
    return baseline, expected


def _commitments_due(user, period: DatePeriod) -> int:
    total = 0
    for commitment in Commitment.objects.filter(user=user, is_active=True):
        occurrences = iter_occurrences(
            commitment.next_due_date,
            commitment.cadence,
            period.start_date,
            period.end_date,
        )
        total += len(occurrences) * commitment.amount_minor
    return total


def _upcoming_commitments(user, reference: date, horizon_days: int = 60, limit: int = 10):
    horizon_end = reference + timedelta(days=horizon_days)
    upcoming: list[dict] = []
    for commitment in Commitment.objects.filter(user=user, is_active=True):
        for due_date in iter_occurrences(
            commitment.next_due_date,
            commitment.cadence,
            reference,
            horizon_end,
        ):
            upcoming.append(
                {
                    "id": str(commitment.id),
                    "name": commitment.name,
                    "amount_minor": commitment.amount_minor,
                    "due_date": due_date.isoformat(),
                    "cadence": commitment.cadence,
                }
            )
    upcoming.sort(key=lambda item: item["due_date"])
    return upcoming[:limit]


def _envelope_summaries(
    user,
    settings_obj: UserSettings,
    reference: date,
) -> list[dict]:
    envelopes = Envelope.objects.filter(user=user, is_active=True).order_by(
        "sort_order", "name"
    )
    summaries: list[dict] = []
    for envelope in envelopes:
        period = envelope_bounds(
            envelope.period,
            reference,
            settings_obj.tz,
            settings_obj.day_cutoff_hour,
            settings_obj.week_starts_on,
        )
        spent = (
            Transaction.objects.filter(
                user=user,
                status=TransactionStatus.CONFIRMED,
                kind=TransactionKind.EXPENSE,
                envelope=envelope,
                occurred_at__gte=period.start,
                occurred_at__lt=period.end,
            ).aggregate(total=Sum("amount_minor"))["total"]
            or 0
        )
        remaining = envelope.amount_minor - spent
        remaining_days = days_left(period, reference)
        daily_remaining = (
            max(remaining, 0) // remaining_days if remaining_days > 0 else 0
        )
        summaries.append(
            {
                "id": str(envelope.id),
                "name": envelope.name,
                "kind": envelope.kind,
                "period": envelope.period,
                "planned_minor": envelope.amount_minor,
                "spent_minor": spent,
                "remaining_minor": remaining,
                "days_left": remaining_days,
                "daily_remaining_minor": daily_remaining,
                "period_start": period.start_date.isoformat(),
                "period_end": period.end_date.isoformat(),
            }
        )
    return summaries


def monthly_dashboard(
    user,
    as_of: datetime | None = None,
    month: date | None = None,
) -> dict:
    settings_obj = get_user_settings(user)
    policy = get_policy(user)
    moment = resolve_as_of(as_of, settings_obj)
    financial_day = financial_date(moment, settings_obj.tz, settings_obj.day_cutoff_hour)

    month_reference = month if month is not None else financial_day
    period = month_bounds(month_reference, settings_obj.tz, settings_obj.day_cutoff_hour)
    days_in_month = period.days

    confirmed = _confirmed_transactions(user, period)
    income_received = _sum_transactions(confirmed, TransactionKind.INCOME)
    spent = _sum_transactions(confirmed, TransactionKind.EXPENSE)
    pending_count = Transaction.objects.filter(
        user=user,
        status=TransactionStatus.PENDING,
        occurred_at__gte=period.start,
        occurred_at__lt=period.end,
    ).count()

    accounts, balances, liquid = account_balances(user)
    baseline_income, expected_income = _income_plan(user, policy, days_in_month)
    if baseline_income == 0:
        baseline_income = income_received

    commitments_due = _commitments_due(user, period)

    envelope_plan = 0
    for envelope in Envelope.objects.filter(user=user, is_active=True):
        envelope_plan += envelope_monthly_equivalent(
            envelope.amount_minor,
            envelope.period,
            days_in_month,
        )

    savings_rate = Decimal(policy.minimum_savings_rate) / Decimal(100)
    recommended_savings = _round_minor(Decimal(baseline_income) * savings_rate)
    residual_before_savings = baseline_income - commitments_due - envelope_plan
    savings_allocated = min(recommended_savings, max(residual_before_savings, 0))

    protected_savings = total_protected_savings_minor(user)
    spendable_balance = liquid - protected_savings
    contributions_this_month = contributions_net_for_period(
        user,
        period.start,
        period.end,
    )

    plan_remaining = (
        baseline_income - commitments_due - savings_allocated - spent
    )
    cash_remaining = (
        spendable_balance - policy.buffer_target_minor - commitments_due
    )
    safe_to_spend = max(min(plan_remaining, cash_remaining), 0)

    remaining_days = days_left(period, financial_day)
    daily_safe = safe_to_spend // remaining_days if remaining_days > 0 else 0

    if month is None:
        envelope_reference = financial_day
    elif financial_day < period.start_date:
        envelope_reference = period.start_date
    elif financial_day > period.end_date:
        envelope_reference = period.end_date
    else:
        envelope_reference = financial_day

    envelope_summaries = _envelope_summaries(
        user,
        settings_obj,
        envelope_reference,
    )

    warnings: list[str] = []
    if baseline_income == 0:
        warnings.append("Add an income source to unlock a complete plan.")
    if plan_remaining < 0:
        warnings.append("Your plan is over budget for this period.")
    if spendable_balance < policy.buffer_target_minor:
        warnings.append("Cash above protected savings is below your buffer target.")
    if spendable_balance < 0:
        warnings.append("Protected savings exceed the cash currently on hand.")
    for summary in envelope_summaries:
        if summary["remaining_minor"] < 0:
            warnings.append(f"{summary['name']} envelope is overspent.")

    return {
        "as_of": moment.isoformat(),
        "financial_date": financial_day.isoformat(),
        "currency_code": settings_obj.currency_code,
        "timezone_name": settings_obj.timezone_name,
        "month": period.start_date.strftime("%Y-%m"),
        "month_label": period.start_date.strftime("%B %Y"),
        "days_left": remaining_days,
        "income_received_minor": income_received,
        "expected_income_minor": expected_income,
        "guaranteed_income_minor": baseline_income,
        "commitments_due_minor": commitments_due,
        "envelope_plan_minor": envelope_plan,
        "spent_minor": spent,
        "pending_transactions": pending_count,
        "recommended_savings_minor": recommended_savings,
        "savings_allocated_minor": savings_allocated,
        "minimum_savings_rate": str(policy.minimum_savings_rate),
        "buffer_target_minor": policy.buffer_target_minor,
        "liquid_balance_minor": liquid,
        "protected_savings_minor": protected_savings,
        "spendable_balance_minor": spendable_balance,
        "goals_contributed_this_month_minor": contributions_this_month,
        "plan_remaining_minor": plan_remaining,
        "safe_to_spend_minor": safe_to_spend,
        "daily_safe_to_spend_minor": daily_safe,
        "goals": goal_summaries(user),
        "accounts": [
            {
                "id": str(account.id),
                "name": account.name,
                "kind": account.kind,
                "is_archived": account.is_archived,
                "balance_minor": balances[account.id],
            }
            for account in accounts
        ],
        "envelopes": envelope_summaries,
        "upcoming_commitments": _upcoming_commitments(user, financial_day),
        "warnings": warnings,
    }
