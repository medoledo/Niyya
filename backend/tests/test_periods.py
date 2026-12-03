from datetime import UTC, date, datetime
from zoneinfo import ZoneInfo

from apps.finance.enums import Cadence
from apps.finance.services.periods import (
    days_left,
    financial_date,
    iter_occurrences,
    month_bounds,
    monthly_equivalent,
    week_bounds,
)

CAIRO = ZoneInfo("Africa/Cairo")


def test_financial_date_uses_late_night_cutoff():
    before_cutoff = datetime(2026, 12, 2, 1, 30, tzinfo=UTC)  # 03:30 Cairo
    after_cutoff = datetime(2026, 12, 2, 2, 30, tzinfo=UTC)  # 04:30 Cairo

    assert financial_date(before_cutoff, CAIRO, 4) == date(2026, 12, 1)
    assert financial_date(after_cutoff, CAIRO, 4) == date(2026, 12, 2)


def test_month_bounds_are_cutoff_aligned():
    period = month_bounds(date(2026, 12, 2), CAIRO, 4)

    assert period.start_date == date(2026, 12, 1)
    assert period.end_date == date(2026, 12, 31)
    assert period.start == datetime(2026, 12, 1, 2, 0, tzinfo=UTC)
    assert period.end == datetime(2027, 1, 1, 2, 0, tzinfo=UTC)
    assert period.days == 31


def test_week_bounds_respect_week_start():
    reference = date(2026, 12, 2)
    period = week_bounds(reference, CAIRO, 4, week_starts_on=5)

    assert period.start_date.weekday() == 5
    assert period.start_date == date(2026, 11, 28)
    assert period.end_date == date(2026, 12, 4)
    assert days_left(period, reference) == 3


def test_monthly_equivalents():
    assert monthly_equivalent(40000, Cadence.MONTHLY, 31) == 40000
    assert monthly_equivalent(40000, Cadence.WEEKLY, 31) == 177143
    assert monthly_equivalent(40000, Cadence.BIWEEKLY, 31) == 88571


def test_iter_occurrences_skips_past_dates_and_caps_range():
    weekly = iter_occurrences(
        date(2026, 11, 1),
        Cadence.WEEKLY,
        date(2026, 12, 1),
        date(2026, 12, 31),
    )
    assert weekly == [
        date(2026, 12, 6),
        date(2026, 12, 13),
        date(2026, 12, 20),
        date(2026, 12, 27),
    ]

    monthly = iter_occurrences(
        date(2026, 12, 15),
        Cadence.MONTHLY,
        date(2026, 12, 1),
        date(2026, 12, 31),
    )
    assert monthly == [date(2026, 12, 15)]


def test_days_left_clamps_outside_period():
    period = month_bounds(date(2026, 12, 1), CAIRO, 4)
    assert days_left(period, date(2026, 11, 30)) == 31
    assert days_left(period, date(2027, 1, 1)) == 0
