from datetime import date

import pytest
from rest_framework.test import APIClient

from apps.finance.enums import AccountKind, CategoryKind, TransactionKind
from apps.finance.models import Transaction

from .factories import AccountFactory, TransactionFactory


@pytest.mark.django_db
def test_health_is_public():
    response = APIClient().get("/api/v1/health/")
    assert response.status_code == 200
    assert response.json()["database"] == "ok"


@pytest.mark.django_db
def test_token_login(api_client, user):
    anonymous = APIClient()
    response = anonymous.post(
        "/api/v1/auth/token/",
        {"username": user.username, "password": "testpass123"},
        format="json",
    )
    assert response.status_code == 200
    assert "access" in response.data
    assert "refresh" in response.data


@pytest.mark.django_db
def test_settings_and_policy_defaults(api_client):
    settings_response = api_client.get("/api/v1/settings/")
    assert settings_response.status_code == 200
    assert settings_response.data["currency_code"] == "EGP"
    assert settings_response.data["timezone_name"] == "Africa/Cairo"

    bad_settings = api_client.patch(
        "/api/v1/settings/",
        {"timezone_name": "Not/AZone"},
        format="json",
    )
    assert bad_settings.status_code == 400

    policy_response = api_client.get("/api/v1/policy/")
    assert policy_response.status_code == 200
    assert policy_response.data["version"] == 1
    assert policy_response.data["windfall_savings_pct"] == 60

    updated_policy = api_client.patch(
        "/api/v1/policy/",
        {"minimum_savings_rate": "15.00"},
        format="json",
    )
    assert updated_policy.status_code == 200
    assert updated_policy.data["version"] == 2
    assert updated_policy.data["minimum_savings_rate"] == "15.00"


@pytest.mark.django_db
def test_create_account_category_and_transaction(api_client, user):
    account_response = api_client.post(
        "/api/v1/accounts/",
        {"name": "Cash", "kind": AccountKind.CASH, "opening_balance_minor": 0},
        format="json",
    )
    assert account_response.status_code == 201, account_response.data
    account_id = account_response.data["id"]

    category_response = api_client.post(
        "/api/v1/categories/",
        {"name": "Food", "kind": CategoryKind.EXPENSE},
        format="json",
    )
    assert category_response.status_code == 201, category_response.data
    category_id = category_response.data["id"]

    transaction_response = api_client.post(
        "/api/v1/transactions/",
        {
            "account": account_id,
            "category": category_id,
            "kind": TransactionKind.EXPENSE,
            "amount_minor": 12550,
            "occurred_at": "2026-12-02T12:00:00Z",
            "merchant": "Lunch",
        },
        format="json",
    )
    assert transaction_response.status_code == 201, transaction_response.data
    assert transaction_response.data["amount_minor"] == 12550

    account_list = api_client.get("/api/v1/accounts/")
    assert account_list.status_code == 200
    assert account_list.data["results"][0]["balance_minor"] == -12550

    dashboard = api_client.get(
        "/api/v1/dashboard/",
        {"month": "2026-12", "as_of": "2026-12-02T12:00:00Z"},
    )
    assert dashboard.status_code == 200, dashboard.data
    assert dashboard.data["spent_minor"] == 12550
    assert "safe_to_spend_minor" in dashboard.data


@pytest.mark.django_db
def test_user_cannot_use_another_users_account(api_client, other_user):
    other_account = AccountFactory(user=other_user, name="Other cash")
    response = api_client.post(
        "/api/v1/transactions/",
        {
            "account": str(other_account.id),
            "kind": TransactionKind.EXPENSE,
            "amount_minor": 1000,
            "occurred_at": "2026-12-02T12:00:00Z",
        },
        format="json",
    )
    assert response.status_code == 400
    assert "account" in response.data

    detail = api_client.get(f"/api/v1/accounts/{other_account.id}/")
    assert detail.status_code == 404


@pytest.mark.django_db
def test_transactions_are_scoped_to_the_user(api_client, user, other_user):
    other_account = AccountFactory(user=other_user, name="Other cash")
    TransactionFactory(user=other_user, account=other_account)
    TransactionFactory(user=user, account=AccountFactory(user=user, name="Cash"))

    response = api_client.get("/api/v1/transactions/")
    assert response.status_code == 200
    assert response.data["count"] == 1


@pytest.mark.django_db
def test_gift_income_gets_windfall_split(api_client, user):
    account = AccountFactory(user=user, name="Cash")
    response = api_client.post(
        "/api/v1/transactions/",
        {
            "account": str(account.id),
            "kind": TransactionKind.INCOME,
            "income_type": "gift",
            "amount_minor": 100000,
            "occurred_at": "2026-12-02T12:00:00Z",
        },
        format="json",
    )
    assert response.status_code == 201, response.data
    snapshot = response.data["allocation_snapshot"]
    assert snapshot["savings_minor"] == 60000
    assert snapshot["wishlist_minor"] == 20000
    assert snapshot["fun_minor"] == 20000
    assert response.data["policy_version"] == 1


@pytest.mark.django_db
def test_windfall_preview(api_client):
    response = api_client.post(
        "/api/v1/income/windfall-preview/",
        {"amount_minor": 50000},
        format="json",
    )
    assert response.status_code == 200
    assert response.data["savings_minor"] == 30000
    assert response.data["wishlist_minor"] == 10000
    assert response.data["fun_minor"] == 10000


@pytest.mark.django_db
def test_mark_commitment_paid_advances_due_date(api_client, user):
    account = AccountFactory(user=user, name="Cash")
    from apps.finance.models import Commitment

    commitment = Commitment.objects.create(
        user=user,
        name="Phone bill",
        amount_minor=15000,
        cadence="monthly",
        next_due_date=date(2026, 12, 15),
        account=account,
    )

    response = api_client.post(
        f"/api/v1/commitments/{commitment.id}/mark-paid/",
        {},
        format="json",
    )
    assert response.status_code == 200, response.data
    commitment.refresh_from_db()
    assert commitment.paid_through_date == date(2026, 12, 15)
    assert commitment.next_due_date == date(2027, 1, 15)


@pytest.mark.django_db
def test_external_ref_is_idempotent_for_source(api_client, user):
    account = AccountFactory(user=user, name="Cash")
    payload = {
        "account": str(account.id),
        "kind": TransactionKind.EXPENSE,
        "amount_minor": 1000,
        "occurred_at": "2026-12-02T12:00:00Z",
        "source": "sms",
        "external_ref": "sms-hash-1",
    }
    first = api_client.post("/api/v1/transactions/", payload, format="json")
    assert first.status_code == 201, first.data

    second = api_client.post("/api/v1/transactions/", payload, format="json")
    assert second.status_code == 400
    assert "external_ref" in second.data


@pytest.mark.django_db
def test_client_supplied_uuid_is_used(api_client, user):
    account = AccountFactory(user=user, name="Cash")
    client_id = "b7e2f63e-4d23-4d4c-a2f1-ecfe65b8b8c7"
    response = api_client.post(
        "/api/v1/transactions/",
        {
            "id": client_id,
            "account": str(account.id),
            "kind": TransactionKind.EXPENSE,
            "amount_minor": 1000,
            "occurred_at": "2026-12-02T12:00:00Z",
        },
        format="json",
    )
    assert response.status_code == 201, response.data
    assert response.data["id"] == client_id
    assert Transaction.objects.filter(id=client_id, user=user).exists()
