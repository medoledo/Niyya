from decimal import Decimal

from django.conf import settings
from django.core.exceptions import ValidationError
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models
from django.utils import timezone

from apps.core.models import BaseModel, TimeStampedModel

from .enums import (
    AccountKind,
    AffordabilityVerdict,
    AllocationMode,
    Cadence,
    CategoryKind,
    Certainty,
    ContributionKind,
    ContributionSource,
    EnvelopeKind,
    EnvelopePeriod,
    GoalStatus,
    GoalType,
    IncomeType,
    TransactionKind,
    TransactionSource,
    TransactionStatus,
    TransferStatus,
    WishlistStatus,
)


class Policy(TimeStampedModel):
    """All configurable budgeting behaviour. No amounts are hardcoded in the engine."""

    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="policy",
    )
    version = models.PositiveIntegerField(default=1)
    allocation_mode = models.CharField(
        max_length=20,
        choices=AllocationMode.choices,
        default=AllocationMode.FIXED,
    )
    minimum_savings_rate = models.DecimalField(
        max_digits=5,
        decimal_places=2,
        default=Decimal("10.00"),
        validators=[MinValueValidator(0), MaxValueValidator(100)],
    )
    buffer_target_minor = models.PositiveBigIntegerField(default=0)
    windfall_savings_pct = models.PositiveSmallIntegerField(
        default=60,
        validators=[MaxValueValidator(100)],
    )
    windfall_wishlist_pct = models.PositiveSmallIntegerField(
        default=20,
        validators=[MaxValueValidator(100)],
    )
    windfall_fun_pct = models.PositiveSmallIntegerField(
        default=20,
        validators=[MaxValueValidator(100)],
    )
    default_envelope_period = models.CharField(
        max_length=10,
        choices=EnvelopePeriod.choices,
        default=EnvelopePeriod.WEEKLY,
    )
    rollover_enabled = models.BooleanField(default=False)
    include_expected_income = models.BooleanField(
        default=False,
        help_text="Use expected (not guaranteed) income in the safe-to-spend baseline.",
    )
    cooling_off_threshold_minor = models.PositiveBigIntegerField(default=0)
    cooling_off_hours = models.PositiveSmallIntegerField(default=24)

    class Meta:
        verbose_name_plural = "policies"
        constraints = [
            models.CheckConstraint(
                condition=models.Q(windfall_savings_pct__gte=0)
                & models.Q(windfall_wishlist_pct__gte=0)
                & models.Q(windfall_fun_pct__gte=0),
                name="policy_windfall_pcts_non_negative",
            ),
            models.CheckConstraint(
                condition=models.Q(minimum_savings_rate__gte=0)
                & models.Q(minimum_savings_rate__lte=100),
                name="policy_savings_rate_range",
            ),
        ]

    def __str__(self) -> str:
        return f"Policy v{self.version} for {self.user}"

    def clean(self) -> None:
        super().clean()
        total = self.windfall_savings_pct + self.windfall_wishlist_pct + self.windfall_fun_pct
        if total != 100:
            raise ValidationError(
                {"windfall_savings_pct": "Windfall percentages must add up to 100."}
            )

    def save(self, *args, **kwargs):
        self.full_clean()
        return super().save(*args, **kwargs)


class Account(BaseModel):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="accounts",
    )
    name = models.CharField(max_length=100)
    kind = models.CharField(
        max_length=20,
        choices=AccountKind.choices,
        default=AccountKind.CASH,
    )
    opening_balance_minor = models.BigIntegerField(default=0)
    is_archived = models.BooleanField(default=False)
    sort_order = models.PositiveSmallIntegerField(default=0)

    class Meta:
        ordering = ["sort_order", "name"]
        constraints = [
            models.UniqueConstraint(
                fields=["user", "name"],
                name="unique_account_name_per_user",
            )
        ]

    def __str__(self) -> str:
        return self.name


class Category(BaseModel):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="categories",
    )
    name = models.CharField(max_length=100)
    kind = models.CharField(
        max_length=10,
        choices=CategoryKind.choices,
        default=CategoryKind.EXPENSE,
    )
    icon = models.CharField(max_length=50, blank=True, default="circle")
    color = models.CharField(max_length=9, blank=True, default="#0B6E4F")
    is_archived = models.BooleanField(default=False)
    sort_order = models.PositiveSmallIntegerField(default=0)

    class Meta:
        ordering = ["sort_order", "name"]
        verbose_name_plural = "categories"
        constraints = [
            models.UniqueConstraint(
                fields=["user", "kind", "name"],
                name="unique_category_name_per_kind_per_user",
            )
        ]

    def __str__(self) -> str:
        return self.name


class Transaction(BaseModel):
    """The single money ledger. Transfers live in their own model and never count as spend."""

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="transactions",
    )
    account = models.ForeignKey(
        Account,
        on_delete=models.PROTECT,
        related_name="transactions",
    )
    category = models.ForeignKey(
        Category,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="transactions",
    )
    envelope = models.ForeignKey(
        "finance.Envelope",
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="transactions",
    )
    kind = models.CharField(max_length=10, choices=TransactionKind.choices)
    income_type = models.CharField(
        max_length=20,
        choices=IncomeType.choices,
        blank=True,
    )
    amount_minor = models.PositiveBigIntegerField()
    occurred_at = models.DateTimeField()
    merchant = models.CharField(max_length=200, blank=True)
    note = models.TextField(blank=True)
    source = models.CharField(
        max_length=20,
        choices=TransactionSource.choices,
        default=TransactionSource.MANUAL,
    )
    status = models.CharField(
        max_length=10,
        choices=TransactionStatus.choices,
        default=TransactionStatus.CONFIRMED,
    )
    external_ref = models.CharField(max_length=255, blank=True)
    allocation_snapshot = models.JSONField(default=dict, blank=True)
    policy_version = models.PositiveIntegerField(null=True, blank=True)

    class Meta:
        ordering = ["-occurred_at", "-created_at"]
        indexes = [
            models.Index(fields=["user", "-occurred_at"], name="tx_user_occurred_idx"),
            models.Index(fields=["user", "kind", "status"], name="tx_user_kind_status_idx"),
            models.Index(fields=["user", "account"], name="tx_user_account_idx"),
            models.Index(fields=["user", "envelope"], name="tx_user_envelope_idx"),
        ]
        constraints = [
            models.CheckConstraint(
                condition=models.Q(amount_minor__gt=0),
                name="tx_amount_positive",
            ),
            models.UniqueConstraint(
                fields=["user", "source", "external_ref"],
                condition=~models.Q(external_ref=""),
                name="unique_tx_external_ref_per_source",
            ),
        ]

    def __str__(self) -> str:
        return f"{self.kind} {self.amount_minor} at {self.occurred_at:%Y-%m-%d}"


class Transfer(BaseModel):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="transfers",
    )
    from_account = models.ForeignKey(
        Account,
        on_delete=models.PROTECT,
        related_name="transfers_out",
    )
    to_account = models.ForeignKey(
        Account,
        on_delete=models.PROTECT,
        related_name="transfers_in",
    )
    amount_minor = models.PositiveBigIntegerField()
    occurred_at = models.DateTimeField()
    status = models.CharField(
        max_length=10,
        choices=TransferStatus.choices,
        default=TransferStatus.CONFIRMED,
    )
    note = models.TextField(blank=True)

    class Meta:
        ordering = ["-occurred_at", "-created_at"]
        indexes = [
            models.Index(fields=["user", "-occurred_at"], name="transfer_user_date_idx"),
        ]
        constraints = [
            models.CheckConstraint(
                condition=models.Q(amount_minor__gt=0),
                name="transfer_amount_positive",
            ),
        ]

    def __str__(self) -> str:
        return f"Transfer {self.amount_minor} {self.from_account} -> {self.to_account}"

    def clean(self) -> None:
        super().clean()
        if self.from_account_id and self.from_account_id == self.to_account_id:
            raise ValidationError({"to_account": "Choose two different accounts."})
        if self.user_id:
            account_users = {
                self.from_account.user_id if self.from_account_id else None,
                self.to_account.user_id if self.to_account_id else None,
            }
            if account_users != {self.user_id}:
                raise ValidationError("Both accounts must belong to the same user.")


class IncomeSource(BaseModel):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="income_sources",
    )
    name = models.CharField(max_length=100)
    kind = models.CharField(
        max_length=20,
        choices=IncomeType.choices,
        default=IncomeType.ALLOWANCE,
    )
    amount_minor = models.PositiveBigIntegerField()
    cadence = models.CharField(
        max_length=10,
        choices=Cadence.choices,
        default=Cadence.MONTHLY,
    )
    next_date = models.DateField()
    certainty = models.CharField(
        max_length=10,
        choices=Certainty.choices,
        default=Certainty.GUARANTEED,
    )
    account = models.ForeignKey(
        Account,
        on_delete=models.PROTECT,
        related_name="income_sources",
    )
    category = models.ForeignKey(
        Category,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="income_sources",
    )
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ["name"]

    def __str__(self) -> str:
        return self.name


class Commitment(BaseModel):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="commitments",
    )
    name = models.CharField(max_length=100)
    amount_minor = models.PositiveBigIntegerField()
    cadence = models.CharField(
        max_length=10,
        choices=Cadence.choices,
        default=Cadence.MONTHLY,
    )
    next_due_date = models.DateField()
    paid_through_date = models.DateField(null=True, blank=True)
    certainty = models.CharField(
        max_length=10,
        choices=Certainty.choices,
        default=Certainty.GUARANTEED,
    )
    account = models.ForeignKey(
        Account,
        on_delete=models.PROTECT,
        related_name="commitments",
    )
    category = models.ForeignKey(
        Category,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="commitments",
    )
    auto_post = models.BooleanField(default=False)
    is_active = models.BooleanField(default=True)
    note = models.TextField(blank=True)

    class Meta:
        ordering = ["next_due_date", "name"]

    def __str__(self) -> str:
        return self.name


class Envelope(BaseModel):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="envelopes",
    )
    name = models.CharField(max_length=100)
    kind = models.CharField(
        max_length=10,
        choices=EnvelopeKind.choices,
        default=EnvelopeKind.CUSTOM,
    )
    amount_minor = models.PositiveBigIntegerField(default=0)
    period = models.CharField(
        max_length=10,
        choices=EnvelopePeriod.choices,
        default=EnvelopePeriod.WEEKLY,
    )
    category = models.ForeignKey(
        Category,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="envelopes",
    )
    rollover = models.BooleanField(default=False)
    is_active = models.BooleanField(default=True)
    sort_order = models.PositiveSmallIntegerField(default=0)

    class Meta:
        ordering = ["sort_order", "name"]

    def __str__(self) -> str:
        return self.name

class SavingsGoal(BaseModel):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="savings_goals",
    )
    name = models.CharField(max_length=120)
    goal_type = models.CharField(
        max_length=20,
        choices=GoalType.choices,
        default=GoalType.GENERAL,
    )
    target_minor = models.PositiveBigIntegerField()
    target_date = models.DateField(null=True, blank=True)
    priority = models.PositiveSmallIntegerField(
        default=2,
        validators=[MinValueValidator(1), MaxValueValidator(5)],
        help_text="1 is the highest priority.",
    )
    status = models.CharField(
        max_length=10,
        choices=GoalStatus.choices,
        default=GoalStatus.ACTIVE,
    )
    note = models.TextField(blank=True)

    class Meta:
        ordering = ["priority", "target_date", "name"]
        indexes = [
            models.Index(fields=["user", "status"], name="goal_user_status_idx"),
        ]
        constraints = [
            models.CheckConstraint(
                condition=models.Q(target_minor__gt=0),
                name="goal_target_positive",
            )
        ]

    def __str__(self) -> str:
        return self.name


class GoalContribution(BaseModel):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="goal_contributions",
    )
    goal = models.ForeignKey(
        SavingsGoal,
        on_delete=models.CASCADE,
        related_name="contributions",
    )
    kind = models.CharField(
        max_length=12,
        choices=ContributionKind.choices,
        default=ContributionKind.DEPOSIT,
    )
    amount_minor = models.PositiveBigIntegerField()
    occurred_at = models.DateTimeField(default=timezone.now)
    source = models.CharField(
        max_length=20,
        choices=ContributionSource.choices,
        default=ContributionSource.MANUAL,
    )
    note = models.TextField(blank=True)

    class Meta:
        ordering = ["-occurred_at", "-created_at"]
        indexes = [
            models.Index(fields=["user", "-occurred_at"], name="contrib_user_date_idx"),
            models.Index(fields=["goal", "-occurred_at"], name="contrib_goal_date_idx"),
        ]
        constraints = [
            models.CheckConstraint(
                condition=models.Q(amount_minor__gt=0),
                name="contribution_amount_positive",
            )
        ]

    def __str__(self) -> str:
        return f"{self.kind} {self.amount_minor} for {self.goal}"

    def clean(self) -> None:
        super().clean()
        if self.goal_id and self.user_id and self.goal.user_id != self.user_id:
            raise ValidationError({"goal": "Goal does not belong to this user."})


class WishlistItem(BaseModel):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="wishlist_items",
    )
    name = models.CharField(max_length=120)
    notes = models.TextField(blank=True)
    estimated_cost_minor = models.PositiveBigIntegerField()
    desired_by = models.DateField(null=True, blank=True)
    priority = models.PositiveSmallIntegerField(
        default=3,
        validators=[MinValueValidator(1), MaxValueValidator(5)],
    )
    status = models.CharField(
        max_length=12,
        choices=WishlistStatus.choices,
        default=WishlistStatus.CONSIDERING,
    )
    last_verdict = models.CharField(
        max_length=20,
        choices=AffordabilityVerdict.choices,
        blank=True,
        default="",
    )
    last_checked_at = models.DateTimeField(null=True, blank=True)
    converted_goal = models.ForeignKey(
        SavingsGoal,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="converted_from_wishlist",
    )

    class Meta:
        ordering = ["priority", "-created_at"]
        indexes = [
            models.Index(fields=["user", "status"], name="wishlist_user_status_idx"),
        ]
        constraints = [
            models.CheckConstraint(
                condition=models.Q(estimated_cost_minor__gt=0),
                name="wishlist_cost_positive",
            )
        ]

    def __str__(self) -> str:
        return self.name


class BalanceAdjustment(BaseModel):
    """Non-spending adjustment used when physical cash differs from the ledger."""

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="balance_adjustments",
    )
    account = models.ForeignKey(
        Account,
        on_delete=models.PROTECT,
        related_name="balance_adjustments",
    )
    amount_minor = models.BigIntegerField(
        help_text="Signed: positive adds cash, negative removes cash."
    )
    occurred_at = models.DateTimeField(default=timezone.now)
    note = models.TextField(blank=True)
    cash_count = models.OneToOneField(
        "finance.CashCount",
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="adjustment",
    )

    class Meta:
        ordering = ["-occurred_at", "-created_at"]
        indexes = [
            models.Index(fields=["user", "account"], name="adjustment_user_account_idx"),
        ]
        constraints = [
            models.CheckConstraint(
                condition=~models.Q(amount_minor=0),
                name="adjustment_non_zero",
            )
        ]

    def __str__(self) -> str:
        return f"Adjustment {self.amount_minor} {self.account}"

    def clean(self) -> None:
        super().clean()
        if self.account_id and self.user_id and self.account.user_id != self.user_id:
            raise ValidationError({"account": "Account does not belong to this user."})


class CashCount(BaseModel):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="cash_counts",
    )
    account = models.ForeignKey(
        Account,
        on_delete=models.PROTECT,
        related_name="cash_counts",
    )
    expected_balance_minor = models.BigIntegerField()
    counted_balance_minor = models.BigIntegerField()
    difference_minor = models.BigIntegerField()
    occurred_at = models.DateTimeField(default=timezone.now)
    note = models.TextField(blank=True)

    class Meta:
        ordering = ["-occurred_at", "-created_at"]
        indexes = [
            models.Index(fields=["user", "-occurred_at"], name="cashcount_user_date_idx"),
        ]

    def __str__(self) -> str:
        return f"Count {self.counted_balance_minor} vs {self.expected_balance_minor}"
