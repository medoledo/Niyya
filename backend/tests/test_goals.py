from datetime import UTC, date, datetime

import pytest

from apps.finance.enums import (
    CategoryKind,
    EnvelopeKind,
    EnvelopePeriod,
    GoalType,
    TransactionKind,
    WishlistStatus,
)
from apps.finance.models import (
    BalanceAdjustment,
    CashCount,
    GoalContribution,
    SavingsGoal,
    WishlistItem,
)
from apps.finance.services.advisor import affordability_check, savings_recommendation
from apps.finance.services.engine import monthly_dashboard
from apps.finance.services.savings import total_protected_savings_minor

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

AS_OF = datetime(2026, 12, 2, 12, 0, tzinfo=UTC)


@pytest.mark.django_db
def test_goal_contributions_protect_cash_and_reduce_safe_to_spend(user):
    set_utc_settings(user)
    set_policy(user, minimum_savings_rate=10)
    account = AccountFactory(user=user, name="Cash")
    IncomeSourceFactory(user=user, account=account, amount_minor=300000)
    TransactionFactory(
        user=user,
        account=account,
        kind=TransactionKind.INCOME,
        amount_minor=300000,
        occurred_at=datetime(2026, 12, 1, 10, 0, tzinfo=UTC),
    )
    goal = SavingsGoal.objects.create(
        user=user,
        name="Emergency buffer",
        goal_type=GoalType.EMERGENCY,
        target_minor=100000,
        target_date=date(2027, 1, 31),
    )

    before = monthly_dashboard(user, as_of=AS_OF)
    assert before["protected_savings_minor"] == 0
    assert before["safe_to_spend_minor"] == 270000

    GoalContribution.objects.create(
        user=user,
        goal=goal,
        amount_minor=50000,
        occurred_at=datetime(2026, 12, 2, 11, 0, tzinfo=UTC),
    )

    after = monthly_dashboard(user, as_of=AS_OF)
    assert after["protected_savings_minor"] == 50000
    assert after["spendable_balance_minor"] == 250000
    assert after["safe_to_spend_minor"] == 250000
    assert after["goals_contributed_this_month_minor"] == 50000
    assert after["goals"][0]["saved_minor"] == 50000

    GoalContribution.objects.create(
        user=user,
        goal=goal,
        kind="withdrawal",
        amount_minor=10000,
        occurred_at=datetime(2026, 12, 2, 13, 0, tzinfo=UTC),
    )
    assert total_protected_savings_minor(user) == 40000


@pytest.mark.django_db
def test_savings_recommendation_reports_required_and_options(user):
    set_utc_settings(user)
    set_policy(user, minimum_savings_rate=10)
    account = AccountFactory(user=user, name="Cash")
    IncomeSourceFactory(user=user, account=account, amount_minor=300000)
    CommitmentFactory(user=user, account=account, amount_minor=50000)
    category = CategoryFactory(user=user, name="Essentials", kind=CategoryKind.EXPENSE)
    EnvelopeFactory(
        user=user,
        name="Essentials",
        kind=EnvelopeKind.NEEDS,
        category=category,
        amount_minor=50000,
        period=EnvelopePeriod.MONTHLY,
    )
    goal = SavingsGoal.objects.create(
        user=user,
        name="Headphones",
        goal_type=GoalType.PURCHASE,
        target_minor=400000,
        target_date=date(2027, 1, 31),
    )
    GoalContribution.objects.create(user=user, goal=goal, amount_minor=100000)

    result = savings_recommendation(user, as_of=AS_OF)

    assert result["max_sustainable_savings_minor"] == 200000
    assert result["recommended_savings_minor"] == 30000
    assert result["total_required_monthly_minor"] == 150000
    goal_row = result["goals"][0]
    assert goal_row["remaining_minor"] == 300000
    assert goal_row["required_monthly_minor"] == 150000
    assert goal_row["deadline_status"] == "planned"

    options = {option["name"]: option for option in result["options"]}
    assert options["comfortable"]["monthly_savings_minor"] == 120000
    assert options["balanced"]["monthly_savings_minor"] == 30000
    assert options["ambitious"]["monthly_savings_minor"] == 200000
    assert options["balanced"]["shortfall_minor"] == 120000


@pytest.mark.django_db
def test_affordability_verdicts_and_goal_impact(user):
    set_utc_settings(user)
    set_policy(
        user,
        minimum_savings_rate=10,
        cooling_off_threshold_minor=20000,
        cooling_off_hours=24,
    )
    account = AccountFactory(
        user=user,
        name="Cash",
        opening_balance_minor=300000,
    )
    IncomeSourceFactory(user=user, account=account, amount_minor=300000)
    fun_category = CategoryFactory(user=user, name="Fun", kind=CategoryKind.EXPENSE)
    EnvelopeFactory(
        user=user,
        name="Fun",
        kind=EnvelopeKind.FUN,
        category=fun_category,
        amount_minor=40000,
        period=EnvelopePeriod.WEEKLY,
    )
    SavingsGoal.objects.create(
        user=user,
        name="Emergency buffer",
        goal_type=GoalType.EMERGENCY,
        target_minor=100000,
    )

    yes = affordability_check(user, 35000, as_of=AS_OF)
    assert yes["verdict"] == "yes"
    assert yes["cooling_off"]["recommended"] is True
    assert yes["goal_impacts"][0]["estimated_delay_days"] == 35

    tradeoff = affordability_check(user, 60000, as_of=AS_OF)
    assert tradeoff["verdict"] == "yes_with_tradeoff"

    wait = affordability_check(user, 500000, as_of=AS_OF)
    assert wait["verdict"] == "wait"
    assert wait["alternative"]["weeks_to_afford"] > 0

    no = affordability_check(user, 2500000, as_of=AS_OF)
    assert no["verdict"] == "no"

    # A goal with no saved money does not protect cash yet.
    assert monthly_dashboard(user, as_of=AS_OF)["protected_savings_minor"] == 0


@pytest.mark.django_db
def test_goal_contribution_api_and_withdrawal_guard(api_client, user):
    goal = SavingsGoal.objects.create(
        user=user,
        name="Headphones",
        goal_type=GoalType.PURCHASE,
        target_minor=100000,
    )

    response = api_client.post(
        f"/api/v1/goals/{goal.id}/contribute/",
        {"amount_minor": 30000},
        format="json",
    )
    assert response.status_code == 200, response.data
    assert response.data["saved_minor"] == 30000

    too_much = api_client.post(
        f"/api/v1/goals/{goal.id}/contribute/",
        {"amount_minor": 40000, "kind": "withdrawal"},
        format="json",
    )
    assert too_much.status_code == 400
    assert "amount_minor" in too_much.data

    listing = api_client.get("/api/v1/goals/")
    assert listing.status_code == 200
    assert listing.data["count"] == 1
    assert listing.data["results"][0]["saved_minor"] == 30000


@pytest.mark.django_db
def test_wishlist_check_and_convert_to_goal(api_client, user):
    set_utc_settings(user)
    set_policy(user, minimum_savings_rate=10)
    account = AccountFactory(user=user, name="Cash")
    IncomeSourceFactory(user=user, account=account, amount_minor=300000)
    TransactionFactory(
        user=user,
        account=account,
        kind=TransactionKind.INCOME,
        amount_minor=300000,
        occurred_at=datetime(2026, 12, 1, 10, 0, tzinfo=UTC),
    )
    item = WishlistItem.objects.create(
        user=user,
        name="Headphones",
        estimated_cost_minor=250000,
        desired_by=date(2027, 2, 28),
        status=WishlistStatus.CONSIDERING,
    )

    check = api_client.post(f"/api/v1/wishlist/{item.id}/check/", {}, format="json")
    assert check.status_code == 200, check.data
    assert check.data["verdict"] in {"yes", "yes_with_tradeoff", "wait", "no"}
    item.refresh_from_db()
    assert item.last_verdict == check.data["verdict"]
    assert item.last_checked_at is not None

    convert = api_client.post(
        f"/api/v1/wishlist/{item.id}/convert-to-goal/",
        {},
        format="json",
    )
    assert convert.status_code == 201, convert.data
    assert convert.data["target_minor"] == 250000
    item.refresh_from_db()
    assert item.converted_goal_id is not None
    assert item.status == WishlistStatus.PLANNED
    assert SavingsGoal.objects.filter(user=user).count() == 1


@pytest.mark.django_db
def test_cash_count_adjusts_balance_without_counting_as_income_or_spend(api_client, user):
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

    response = api_client.post(
        "/api/v1/cash-counts/",
        {
            "account": str(account.id),
            "counted_balance_minor": 120000,
            "occurred_at": "2026-12-02T12:00:00Z",
            "note": "Counted the cash jar",
        },
        format="json",
    )
    assert response.status_code == 201, response.data
    assert response.data["expected_balance_minor"] == 100000
    assert response.data["difference_minor"] == 20000

    dashboard = monthly_dashboard(user, as_of=AS_OF)
    assert dashboard["liquid_balance_minor"] == 120000
    assert dashboard["income_received_minor"] == 100000
    assert dashboard["spent_minor"] == 0

    count = CashCount.objects.get(user=user)
    assert count.adjustment.amount_minor == 20000
    assert BalanceAdjustment.objects.filter(user=user).count() == 1

    second = api_client.post(
        "/api/v1/cash-counts/",
        {
            "account": str(account.id),
            "counted_balance_minor": 100000,
            "occurred_at": "2026-12-03T12:00:00Z",
        },
        format="json",
    )
    assert second.status_code == 201, second.data
    assert second.data["expected_balance_minor"] == 120000
    assert second.data["difference_minor"] == -20000
    assert monthly_dashboard(user, as_of=AS_OF)["liquid_balance_minor"] == 100000


@pytest.mark.django_db
def test_goals_are_scoped_to_the_user(api_client, user, other_user):
    SavingsGoal.objects.create(user=other_user, name="Other goal", target_minor=100000)
    response = api_client.get("/api/v1/goals/")
    assert response.status_code == 200
    assert response.data["count"] == 0
