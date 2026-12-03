from datetime import UTC, date, datetime, time
from unittest.mock import patch

import pytest
from freezegun import freeze_time

from apps.insights.models import Report
from apps.insights.services import (
    _format_facts_for_llm,
    dispatch_scheduled_reports,
    generate_report,
    push_report,
)
from apps.integrations.firebase import PushResult
from apps.integrations.models import Device

from .factories import (
    AccountFactory,
    IncomeSourceFactory,
    TransactionFactory,
    set_policy,
    set_utc_settings,
)

AS_OF = datetime(2026, 12, 3, 21, 0, tzinfo=UTC)


@pytest.fixture
def report_user(db):
    from .factories import UserFactory

    user = UserFactory()
    settings_obj = set_utc_settings(user)
    settings_obj.daily_report_time = time(21, 0)
    settings_obj.weekly_report_day = 5
    settings_obj.save()
    set_policy(user)
    account = AccountFactory(user=user, name="Cash")
    IncomeSourceFactory(user=user, account=account, amount_minor=300000)
    TransactionFactory(
        user=user,
        account=account,
        amount_minor=10000,
        occurred_at=datetime(2026, 12, 3, 10, 0, tzinfo=UTC),
    )
    return user


@pytest.mark.django_db
def test_generate_daily_report_uses_gemini_and_is_idempotent(report_user):
    with patch(
        "apps.insights.services.generate_narrative",
        return_value="Gemini says the plan is on track.",
    ):
        report = generate_report(
            report_user,
            "daily",
            period_date=date(2026, 12, 3),
            as_of=AS_OF,
        )
        again = generate_report(
            report_user,
            "daily",
            period_date=date(2026, 12, 3),
            as_of=AS_OF,
        )

    assert report.pk == again.pk
    assert report.narrative == "Gemini says the plan is on track."
    assert report.model == "test-gemini-model"
    assert report.facts["spent_today_minor"] == 10000
    assert report.facts["kind"] == "daily"
    assert Report.objects.filter(user=report_user).count() == 1


@pytest.mark.django_db
def test_generate_report_falls_back_to_template(report_user):
    with patch("apps.insights.services.generate_narrative", return_value=None):
        report = generate_report(
            report_user,
            "daily",
            period_date=date(2026, 12, 4),
            as_of=datetime(2026, 12, 4, 21, 0, tzinfo=UTC),
        )

    assert report.model == "template"
    assert report.narrative
    assert "safe to spend" in report.narrative


@pytest.mark.django_db
def test_push_report_marks_pushed(report_user):
    report = Report.objects.create(
        user=report_user,
        kind="daily",
        period_date=date(2026, 12, 3),
        title="Daily report",
        narrative="A short report.",
        facts={},
    )
    with patch(
        "apps.insights.services.send_push_to_user",
        return_value=PushResult(sent=1),
    ):
        sent = push_report(report)

    report.refresh_from_db()
    assert sent == 1
    assert report.status == "pushed"
    assert report.pushed_at is not None


@pytest.mark.django_db
def test_dispatch_scheduled_reports_generates_and_pushes(report_user):
    with (
        freeze_time("2026-12-03 21:05:00"),
        patch(
            "apps.insights.services.generate_narrative",
            return_value="Scheduled report.",
        ),
        patch(
            "apps.insights.services.send_push_to_user",
            return_value=PushResult(sent=1),
        ),
    ):
        generated = dispatch_scheduled_reports()
        second_run = dispatch_scheduled_reports()

    assert generated == 1
    assert second_run == 0
    report = Report.objects.get(user=report_user, kind="daily")
    assert report.status == "pushed"


@pytest.mark.django_db
def test_device_registration_upserts_and_scopes(api_client, user, other_user):
    first = api_client.post(
        "/api/v1/devices/",
        {"token": "fcm-token-1", "platform": "android"},
        format="json",
    )
    assert first.status_code == 201, first.data

    second = api_client.post(
        "/api/v1/devices/",
        {"token": "fcm-token-1", "platform": "android"},
        format="json",
    )
    assert second.status_code == 201, second.data
    assert Device.objects.filter(user=user).count() == 1

    listing = api_client.get("/api/v1/devices/")
    assert listing.status_code == 200
    assert listing.data["count"] == 1

    Device.objects.create(user=other_user, token="other-token")
    listing = api_client.get("/api/v1/devices/")
    assert listing.data["count"] == 1


@pytest.mark.django_db
def test_report_list_is_scoped(api_client, user, other_user):
    Report.objects.create(
        user=user,
        kind="daily",
        period_date=date(2026, 12, 3),
        title="Mine",
        narrative="Mine.",
    )
    Report.objects.create(
        user=other_user,
        kind="daily",
        period_date=date(2026, 12, 3),
        title="Other",
        narrative="Other.",
    )
    response = api_client.get("/api/v1/reports/")
    assert response.status_code == 200
    assert response.data["count"] == 1
    assert response.data["results"][0]["title"] == "Mine"

def test_llm_facts_use_preformatted_money():
    facts = {
        "currency": "EGP",
        "safe_to_spend_minor": 118000,
        "goals": [{"saved_minor": 100000, "target_minor": 300000, "progress": 0.33}],
    }
    formatted = _format_facts_for_llm(facts, "EGP")
    assert formatted["safe_to_spend_display"] == "EGP 1,180.00"
    assert formatted["goals"][0]["saved_display"] == "EGP 1,000.00"
    assert "safe_to_spend_minor" not in formatted
