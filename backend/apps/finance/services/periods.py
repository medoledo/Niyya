from dataclasses import dataclass
from datetime import UTC, date, datetime, time, timedelta
from decimal import ROUND_HALF_UP, Decimal
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from dateutil.relativedelta import relativedelta

from ..enums import Cadence, EnvelopePeriod


@dataclass(frozen=True)
class DatePeriod:
    start_date: date
    end_date: date
    start: datetime
    end: datetime

    @property
    def days(self) -> int:
        return (self.end_date - self.start_date).days + 1


def get_tz(name: str) -> ZoneInfo:
    try:
        return ZoneInfo(name)
    except (ZoneInfoNotFoundError, ValueError):
        return ZoneInfo("UTC")


def financial_date(moment: datetime, tz: ZoneInfo, cutoff_hour: int) -> date:
    """The financial day that a moment belongs to, honouring the late-night cutoff."""
    if moment.tzinfo is None:
        moment = moment.replace(tzinfo=UTC)
    local = moment.astimezone(tz)
    result = local.date()
    if local.hour < cutoff_hour:
        result -= timedelta(days=1)
    return result


def day_start_utc(day: date, tz: ZoneInfo, cutoff_hour: int) -> datetime:
    local_start = datetime.combine(day, time(hour=cutoff_hour), tzinfo=tz)
    return local_start.astimezone(UTC)


def month_bounds(reference: date, tz: ZoneInfo, cutoff_hour: int) -> DatePeriod:
    start_date = reference.replace(day=1)
    next_month = start_date + relativedelta(months=1)
    end_date = next_month - timedelta(days=1)
    return DatePeriod(
        start_date=start_date,
        end_date=end_date,
        start=day_start_utc(start_date, tz, cutoff_hour),
        end=day_start_utc(next_month, tz, cutoff_hour),
    )


def week_bounds(
    reference: date,
    tz: ZoneInfo,
    cutoff_hour: int,
    week_starts_on: int,
) -> DatePeriod:
    start_date = reference - timedelta(days=(reference.weekday() - week_starts_on) % 7)
    end_date = start_date + timedelta(days=6)
    return DatePeriod(
        start_date=start_date,
        end_date=end_date,
        start=day_start_utc(start_date, tz, cutoff_hour),
        end=day_start_utc(start_date + timedelta(days=7), tz, cutoff_hour),
    )


def envelope_bounds(
    period: str,
    reference: date,
    tz: ZoneInfo,
    cutoff_hour: int,
    week_starts_on: int,
) -> DatePeriod:
    if period == EnvelopePeriod.WEEKLY:
        return week_bounds(reference, tz, cutoff_hour, week_starts_on)
    return month_bounds(reference, tz, cutoff_hour)


def days_left(period: DatePeriod, reference: date) -> int:
    if reference > period.end_date:
        return 0
    if reference < period.start_date:
        return period.days
    return (period.end_date - reference).days + 1


def advance_date(day: date, cadence: str) -> date:
    if cadence == Cadence.WEEKLY:
        return day + timedelta(days=7)
    if cadence == Cadence.BIWEEKLY:
        return day + timedelta(days=14)
    return day + relativedelta(months=1)


def iter_occurrences(
    start: date,
    cadence: str,
    range_start: date,
    range_end: date,
    max_iterations: int = 400,
) -> list[date]:
    """All cadence occurrences in an inclusive date range, skipping missed history."""
    if start > range_end:
        return []

    current = start
    iterations = 0
    while current < range_start and iterations < max_iterations:
        current = advance_date(current, cadence)
        iterations += 1

    occurrences: list[date] = []
    while current <= range_end and len(occurrences) < max_iterations:
        occurrences.append(current)
        current = advance_date(current, cadence)
    return occurrences


def _round_minor(value: Decimal) -> int:
    return int(value.quantize(Decimal("1"), rounding=ROUND_HALF_UP))


def monthly_equivalent(amount_minor: int, cadence: str, days_in_month: int) -> int:
    if cadence == Cadence.MONTHLY:
        return amount_minor
    if cadence == Cadence.WEEKLY:
        return _round_minor(Decimal(amount_minor) * Decimal(days_in_month) / Decimal(7))
    if cadence == Cadence.BIWEEKLY:
        return _round_minor(Decimal(amount_minor) * Decimal(days_in_month) / Decimal(14))
    return amount_minor


def envelope_monthly_equivalent(
    amount_minor: int,
    period: str,
    days_in_month: int,
) -> int:
    if period == EnvelopePeriod.MONTHLY:
        return amount_minor
    return _round_minor(Decimal(amount_minor) * Decimal(days_in_month) / Decimal(7))
