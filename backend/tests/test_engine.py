from datetime import UTC, date, datetime

import pytest

from apps.finance.enums import (
    CategoryKind,
    EnvelopeKind,
    EnvelopePeriod,
    TransactionKind,
    TransactionStatus,
)
from apps.finance.models import Transaction
from apps.finance.services.engine import monthly_dashboard

from .factories import (
    AccountFactory,
    CategoryFactory,
    CommitmentFactory,
    EnvelopeFactory,
    IncomeSourceFactory,
    TransactionFactory,
    set_policy,
    set_utc_settings,
)


@pytest.mark.django_db
def test_monthly_dashboard_math(user):
    set_utc_settings(user)
    set_policy(user, minimum_savings_rate=10, buffer_target_minor=0)

    account = AccountFactory(user=user, name="Cash")
    fun_category = CategoryFactory(user=user, name="Fun", kind=CategoryKind.EXPENSE)
    food_category = CategoryFactory(user=user, name="Food", kind=CategoryKind.EXPENSE)

    IncomeSourceFactory(
        user=user,
        account=account,
        amount_minor=300000,
        next_date=date(2026, 12, 1),
    )
    CommitmentFactory(
        user=user,
        account=account,
        amount_minor=50000,
        next_due_date=date(2026, 12, 15),
    )
    fun_envelope = EnvelopeFactory(
        user=user,
        name="Fun",
        category=fun_category,
        amount_minor=40000,
        period=EnvelopePeriod.WEEKLY,
    )
    EnvelopeFactory(
        user=user,
        name="Essentials",
        kind=EnvelopeKind.NEEDS,
        category=food_category,
        amount_minor=50000,
        period=EnvelopePeriod.MONTHLY,
    )

    TransactionFactory(
        user=user,
        account=account,
        kind=TransactionKind.INCOME,
        amount_minor=300000,
        occurred_at=datetime(2026, 12, 1, 10, 0, tzinfo=UTC),
    )
    TransactionFactory(
        user=user,
        account=account,
        category=fun_category,
        envelope=fun_envelope,
        kind=TransactionKind.EXPENSE,
        amount_minor=10000,
        occurred_at=datetime(2026, 12, 2, 9, 0, tzinfo=UTC),
    )
    TransactionFactory(
        user=user,
        account=account,
        kind=TransactionKind.EXPENSE,
        amount_minor=5000,
        occurred_at=datetime(2026, 12, 2, 10, 0, tzinfo=UTC),
        status=TransactionStatus.PENDING,
    )

    dashboard = monthly_dashboard(
        user,
        as_of=datetime(2026, 12, 2, 12, 0, tzinfo=UTC),
    )

    assert dashboard["month"] == "2026-12"
    assert dashboard["financial_date"] == "2026-12-02"
    assert dashboard["days_left"] == 30
    assert dashboard["income_received_minor"] == 300000
    assert dashboard["spent_minor"] == 10000
    assert dashboard["pending_transactions"] == 1
    assert dashboard["liquid_balance_minor"] == 290000
    assert dashboard["commitments_due_minor"] == 50000
    assert dashboard["envelope_plan_minor"] == 227143
    assert dashboard["recommended_savings_minor"] == 30000
    assert dashboard["savings_allocated_minor"] == 22857
    assert dashboard["plan_remaining_minor"] == 217143
    assert dashboard["safe_to_spend_minor"] == 217143
    assert dashboard["daily_safe_to_spend_minor"] == 7238

    envelopes = {item["name"]: item for item in dashboard["envelopes"]}
    assert envelopes["Fun"]["planned_minor"] == 40000
    assert envelopes["Fun"]["spent_minor"] == 10000
    assert envelopes["Fun"]["remaining_minor"] == 30000
    assert envelopes["Fun"]["days_left"] == 5
    assert envelopes["Fun"]["daily_remaining_minor"] == 6000
    assert envelopes["Essentials"]["remaining_minor"] == 50000

    assert dashboard["upcoming_commitments"][0]["name"] == "Phone bill"

    pending = Transaction.objects.get(user=user, status=TransactionStatus.PENDING)
    assert pending.amount_minor == 5000


@pytest.mark.django_db
def test_dashboard_respects_financial_day_cutoff(user):
    settings_obj = set_utc_settings(user)
    settings_obj.day_cutoff_hour = 4
    settings_obj.save()
    set_policy(user)
    account = AccountFactory(user=user, name="Cash")
    IncomeSourceFactory(
        user=user,
        account=account,
        amount_minor=300000,
        next_date=date(2026, 11, 1),
    )

    # 01:00 UTC is before the 04:00 financial-day cutoff, so it still belongs to November.
    dashboard = monthly_dashboard(
        user,
        as_of=datetime(2026, 12, 1, 1, 0, tzinfo=UTC),
    )

    assert dashboard["financial_date"] == "2026-11-30"
    assert dashboard["month"] == "2026-11"
    assert dashboard["days_left"] == 1


@pytest.mark.django_db
def test_dashboard_falls_back_to_received_income_without_income_sources(user):
    set_utc_settings(user)
    set_policy(user)
    account = AccountFactory(user=user, name="Cash")
    TransactionFactory(
        user=user,
        account=account,
        kind=TransactionKind.INCOME,
        amount_minor=100000,
        occurred_at=datetime(2026, 12, 1, 10, 0, tzinfo=UTC),
    )

    dashboard = monthly_dashboard(
        user,
        as_of=datetime(2026, 12, 1, 12, 0, tzinfo=UTC),
    )

    assert dashboard["guaranteed_income_minor"] == 100000
    assert dashboard["safe_to_spend_minor"] == 90000
