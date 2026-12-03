from datetime import UTC, date, datetime

import factory
from django.contrib.auth import get_user_model
from factory.django import DjangoModelFactory

from apps.accounts.models import UserSettings
from apps.finance.enums import (
    AccountKind,
    Cadence,
    CategoryKind,
    Certainty,
    EnvelopeKind,
    EnvelopePeriod,
    IncomeType,
    TransactionKind,
    TransactionStatus,
)
from apps.finance.models import (
    Account,
    Category,
    Commitment,
    Envelope,
    IncomeSource,
    Policy,
    Transaction,
)

User = get_user_model()


class UserFactory(DjangoModelFactory):
    class Meta:
        model = User
        skip_postgeneration_save = True

    username = factory.Sequence(lambda n: f"user{n}")
    email = factory.LazyAttribute(lambda obj: f"{obj.username}@example.com")
    password = "testpass123"

    @classmethod
    def _create(cls, model_class, *args, **kwargs):
        password = kwargs.pop("password", "testpass123")
        return model_class.objects.create_user(*args, password=password, **kwargs)


class AccountFactory(DjangoModelFactory):
    class Meta:
        model = Account

    user = factory.SubFactory(UserFactory)
    name = factory.Sequence(lambda n: f"Account {n}")
    kind = AccountKind.CASH
    opening_balance_minor = 0


class CategoryFactory(DjangoModelFactory):
    class Meta:
        model = Category

    user = factory.SubFactory(UserFactory)
    name = factory.Sequence(lambda n: f"Category {n}")
    kind = CategoryKind.EXPENSE


class EnvelopeFactory(DjangoModelFactory):
    class Meta:
        model = Envelope

    user = factory.SubFactory(UserFactory)
    name = factory.Sequence(lambda n: f"Envelope {n}")
    kind = EnvelopeKind.FUN
    amount_minor = 40000
    period = EnvelopePeriod.WEEKLY


class IncomeSourceFactory(DjangoModelFactory):
    class Meta:
        model = IncomeSource

    user = factory.SubFactory(UserFactory)
    name = "Monthly allowance"
    kind = IncomeType.ALLOWANCE
    amount_minor = 300000
    cadence = Cadence.MONTHLY
    next_date = date(2026, 12, 1)
    certainty = Certainty.GUARANTEED
    account = factory.SubFactory(AccountFactory, user=factory.SelfAttribute("..user"))


class CommitmentFactory(DjangoModelFactory):
    class Meta:
        model = Commitment

    user = factory.SubFactory(UserFactory)
    name = "Phone bill"
    amount_minor = 50000
    cadence = Cadence.MONTHLY
    next_due_date = date(2026, 12, 15)
    certainty = Certainty.GUARANTEED
    account = factory.SubFactory(AccountFactory, user=factory.SelfAttribute("..user"))


class TransactionFactory(DjangoModelFactory):
    class Meta:
        model = Transaction

    user = factory.SubFactory(UserFactory)
    account = factory.SubFactory(AccountFactory, user=factory.SelfAttribute("..user"))
    kind = TransactionKind.EXPENSE
    amount_minor = 10000
    occurred_at = datetime(2026, 12, 2, 12, 0, tzinfo=UTC)
    status = TransactionStatus.CONFIRMED


def set_utc_settings(user) -> UserSettings:
    settings_obj, _ = UserSettings.objects.get_or_create(user=user)
    settings_obj.timezone_name = "UTC"
    settings_obj.day_cutoff_hour = 0
    settings_obj.week_starts_on = 0
    settings_obj.currency_code = "EGP"
    settings_obj.save()
    return settings_obj


def set_policy(user, **overrides) -> Policy:
    policy, _ = Policy.objects.get_or_create(user=user)
    policy.minimum_savings_rate = 10
    policy.buffer_target_minor = 0
    policy.windfall_savings_pct = 60
    policy.windfall_wishlist_pct = 20
    policy.windfall_fun_pct = 20
    for field, value in overrides.items():
        setattr(policy, field, value)
    policy.save()
    return policy
