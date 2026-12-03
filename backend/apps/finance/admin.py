from django.contrib import admin

from .models import (
    Account,
    BalanceAdjustment,
    CashCount,
    Category,
    Commitment,
    Envelope,
    GoalContribution,
    IncomeSource,
    Policy,
    SavingsGoal,
    Transaction,
    Transfer,
    WishlistItem,
)


@admin.register(Account)
class AccountAdmin(admin.ModelAdmin):
    list_display = ["name", "user", "kind", "opening_balance_minor", "is_archived"]
    list_filter = ["kind", "is_archived"]
    search_fields = ["name", "user__username"]


@admin.register(Category)
class CategoryAdmin(admin.ModelAdmin):
    list_display = ["name", "user", "kind", "is_archived"]
    list_filter = ["kind", "is_archived"]
    search_fields = ["name", "user__username"]


@admin.register(Transaction)
class TransactionAdmin(admin.ModelAdmin):
    list_display = [
        "occurred_at",
        "user",
        "kind",
        "amount_minor",
        "account",
        "merchant",
        "status",
        "source",
    ]
    list_filter = ["kind", "status", "source"]
    search_fields = ["merchant", "note", "external_ref", "user__username"]
    date_hierarchy = "occurred_at"
    autocomplete_fields = ["account", "category", "envelope"]


@admin.register(Transfer)
class TransferAdmin(admin.ModelAdmin):
    list_display = ["occurred_at", "user", "from_account", "to_account", "amount_minor"]
    list_filter = ["status"]
    autocomplete_fields = ["from_account", "to_account"]


@admin.register(IncomeSource)
class IncomeSourceAdmin(admin.ModelAdmin):
    list_display = [
        "name",
        "user",
        "kind",
        "amount_minor",
        "cadence",
        "certainty",
        "is_active",
    ]
    list_filter = ["cadence", "certainty", "is_active"]
    search_fields = ["name", "user__username"]


@admin.register(Commitment)
class CommitmentAdmin(admin.ModelAdmin):
    list_display = [
        "name",
        "user",
        "amount_minor",
        "cadence",
        "next_due_date",
        "is_active",
    ]
    list_filter = ["cadence", "certainty", "is_active", "auto_post"]
    search_fields = ["name", "user__username"]


@admin.register(Envelope)
class EnvelopeAdmin(admin.ModelAdmin):
    list_display = ["name", "user", "kind", "amount_minor", "period", "is_active"]
    list_filter = ["kind", "period", "is_active"]
    search_fields = ["name", "user__username"]


@admin.register(Policy)
class PolicyAdmin(admin.ModelAdmin):
    list_display = [
        "user",
        "version",
        "minimum_savings_rate",
        "buffer_target_minor",
        "default_envelope_period",
    ]
    search_fields = ["user__username"]

@admin.register(SavingsGoal)
class SavingsGoalAdmin(admin.ModelAdmin):
    list_display = [
        "name",
        "user",
        "goal_type",
        "target_minor",
        "target_date",
        "status",
        "priority",
    ]
    list_filter = ["goal_type", "status"]
    search_fields = ["name", "user__username"]


@admin.register(GoalContribution)
class GoalContributionAdmin(admin.ModelAdmin):
    list_display = ["goal", "user", "kind", "amount_minor", "occurred_at", "source"]
    list_filter = ["kind", "source"]
    search_fields = ["goal__name", "user__username"]
    date_hierarchy = "occurred_at"


@admin.register(WishlistItem)
class WishlistItemAdmin(admin.ModelAdmin):
    list_display = ["name", "user", "estimated_cost_minor", "desired_by", "status", "last_verdict"]
    list_filter = ["status", "last_verdict"]
    search_fields = ["name", "user__username"]


@admin.register(BalanceAdjustment)
class BalanceAdjustmentAdmin(admin.ModelAdmin):
    list_display = ["account", "user", "amount_minor", "occurred_at", "cash_count"]
    search_fields = ["account__name", "user__username", "note"]
    date_hierarchy = "occurred_at"


@admin.register(CashCount)
class CashCountAdmin(admin.ModelAdmin):
    list_display = [
        "account",
        "user",
        "expected_balance_minor",
        "counted_balance_minor",
        "difference_minor",
        "occurred_at",
    ]
    search_fields = ["account__name", "user__username", "note"]
    date_hierarchy = "occurred_at"
