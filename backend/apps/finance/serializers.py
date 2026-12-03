from django.db import transaction
from django.utils import timezone
from rest_framework import serializers

from .enums import (
    CategoryKind,
    ContributionKind,
    ContributionSource,
    IncomeType,
    TransactionKind,
)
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
from .services.engine import (
    account_balances,
    get_policy,
    get_user_settings,
    windfall_split,
)
from .services.periods import financial_date
from .services.savings import goal_saved_minor, months_until


def _request_user(serializer):
    request = serializer.context.get("request")
    if request is None or not request.user.is_authenticated:
        return None
    return request.user


class PolicySerializer(serializers.ModelSerializer):
    class Meta:
        model = Policy
        exclude = ["user"]
        read_only_fields = ["version", "created_at", "updated_at"]

    def validate(self, attrs):
        instance = self.instance
        savings = attrs.get(
            "windfall_savings_pct",
            getattr(instance, "windfall_savings_pct", 60),
        )
        wishlist = attrs.get(
            "windfall_wishlist_pct",
            getattr(instance, "windfall_wishlist_pct", 20),
        )
        fun = attrs.get(
            "windfall_fun_pct",
            getattr(instance, "windfall_fun_pct", 20),
        )
        if savings + wishlist + fun != 100:
            raise serializers.ValidationError(
                {"windfall_savings_pct": "Windfall percentages must add up to 100."}
            )
        return attrs

    def update(self, instance, validated_data):
        for field, value in validated_data.items():
            setattr(instance, field, value)
        instance.version += 1
        instance.full_clean()
        instance.save()
        return instance


class WindfallPreviewSerializer(serializers.Serializer):
    amount_minor = serializers.IntegerField(min_value=1)


class WindfallSplitSerializer(serializers.Serializer):
    amount_minor = serializers.IntegerField()
    savings_minor = serializers.IntegerField()
    wishlist_minor = serializers.IntegerField()
    fun_minor = serializers.IntegerField()
    policy_version = serializers.IntegerField()


class AccountSerializer(serializers.ModelSerializer):
    balance_minor = serializers.SerializerMethodField()

    class Meta:
        model = Account
        fields = [
            "id",
            "name",
            "kind",
            "opening_balance_minor",
            "balance_minor",
            "is_archived",
            "sort_order",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "balance_minor", "created_at", "updated_at"]

    def get_balance_minor(self, obj: Account) -> int:
        balances = self.context.get("balances")
        if balances is not None:
            return balances.get(obj.id, obj.opening_balance_minor)
        _, computed, _ = account_balances(obj.user)
        return computed.get(obj.id, obj.opening_balance_minor)


class CategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = Category
        fields = [
            "id",
            "name",
            "kind",
            "icon",
            "color",
            "is_archived",
            "sort_order",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "created_at", "updated_at"]


class EnvelopeSerializer(serializers.ModelSerializer):
    class Meta:
        model = Envelope
        fields = [
            "id",
            "name",
            "kind",
            "amount_minor",
            "period",
            "category",
            "rollover",
            "is_active",
            "sort_order",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "created_at", "updated_at"]

    def validate_amount_minor(self, value: int) -> int:
        if value < 0:
            raise serializers.ValidationError("Amount cannot be negative.")
        return value

    def validate(self, attrs):
        user = _request_user(self)
        category = attrs.get("category")
        if category and user and category.user_id != user.id:
            raise serializers.ValidationError(
                {"category": "Category does not belong to you."}
            )
        if category and category.kind != CategoryKind.EXPENSE:
            raise serializers.ValidationError(
                {"category": "Envelopes can only use expense categories."}
            )
        return attrs


class TransactionSerializer(serializers.ModelSerializer):
    id = serializers.UUIDField(required=False)
    amount_minor = serializers.IntegerField(min_value=1)

    class Meta:
        model = Transaction
        fields = [
            "id",
            "account",
            "category",
            "envelope",
            "kind",
            "income_type",
            "amount_minor",
            "occurred_at",
            "merchant",
            "note",
            "source",
            "status",
            "external_ref",
            "allocation_snapshot",
            "policy_version",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["policy_version", "created_at", "updated_at"]

    def validate(self, attrs):
        user = _request_user(self)
        instance = self.instance

        account = attrs.get("account", getattr(instance, "account", None))
        category = attrs.get("category", getattr(instance, "category", None))
        envelope = attrs.get("envelope", getattr(instance, "envelope", None))
        kind = attrs.get("kind", getattr(instance, "kind", None))
        income_type = attrs.get(
            "income_type",
            getattr(instance, "income_type", ""),
        )
        external_ref = attrs.get(
            "external_ref",
            getattr(instance, "external_ref", ""),
        )
        source = attrs.get("source", getattr(instance, "source", "manual"))

        if user and account and account.user_id != user.id:
            raise serializers.ValidationError(
                {"account": "Account does not belong to you."}
            )
        if user and category and category.user_id != user.id:
            raise serializers.ValidationError(
                {"category": "Category does not belong to you."}
            )
        if user and envelope and envelope.user_id != user.id:
            raise serializers.ValidationError(
                {"envelope": "Envelope does not belong to you."}
            )
        if category and kind and category.kind != kind:
            raise serializers.ValidationError(
                {"category": "Category kind must match the transaction kind."}
            )
        if envelope and kind and kind != TransactionKind.EXPENSE:
            raise serializers.ValidationError(
                {"envelope": "Only expenses can be assigned to an envelope."}
            )
        if kind == TransactionKind.EXPENSE:
            attrs["income_type"] = ""
        elif kind == TransactionKind.INCOME:
            if not income_type:
                attrs["income_type"] = IncomeType.OTHER
            if envelope:
                raise serializers.ValidationError(
                    {"envelope": "Income cannot be assigned to an envelope."}
                )

        if user and external_ref:
            duplicates = Transaction.objects.filter(
                user=user,
                source=source,
                external_ref=external_ref,
            )
            if instance:
                duplicates = duplicates.exclude(pk=instance.pk)
            if duplicates.exists():
                raise serializers.ValidationError(
                    {"external_ref": "This external reference is already stored."}
                )

        return attrs

    def create(self, validated_data):
        user = validated_data.pop("user", None) or _request_user(self)
        if user is None:
            raise serializers.ValidationError("A user is required.")

        client_id = validated_data.pop("id", None)
        if client_id and Transaction.objects.filter(id=client_id).exists():
            raise serializers.ValidationError(
                {"id": "A transaction with this id already exists."}
            )

        if (
            validated_data.get("kind") == TransactionKind.INCOME
            and validated_data.get("income_type") in (IncomeType.GIFT, IncomeType.WINDFALL)
            and not validated_data.get("allocation_snapshot")
        ):
            policy = get_policy(user)
            snapshot = windfall_split(policy, validated_data["amount_minor"])
            validated_data["allocation_snapshot"] = snapshot
            validated_data["policy_version"] = policy.version

        if client_id:
            validated_data["id"] = client_id
        return Transaction.objects.create(user=user, **validated_data)

    def update(self, instance, validated_data):
        validated_data.pop("id", None)
        validated_data.pop("user", None)
        for field, value in validated_data.items():
            setattr(instance, field, value)
        instance.save()
        return instance


class TransferSerializer(serializers.ModelSerializer):
    amount_minor = serializers.IntegerField(min_value=1)

    class Meta:
        model = Transfer
        fields = [
            "id",
            "from_account",
            "to_account",
            "amount_minor",
            "occurred_at",
            "status",
            "note",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "created_at", "updated_at"]

    def validate(self, attrs):
        user = _request_user(self)
        instance = self.instance
        from_account = attrs.get(
            "from_account", getattr(instance, "from_account", None)
        )
        to_account = attrs.get("to_account", getattr(instance, "to_account", None))

        if user and from_account and from_account.user_id != user.id:
            raise serializers.ValidationError(
                {"from_account": "Account does not belong to you."}
            )
        if user and to_account and to_account.user_id != user.id:
            raise serializers.ValidationError(
                {"to_account": "Account does not belong to you."}
            )
        if from_account and to_account and from_account.pk == to_account.pk:
            raise serializers.ValidationError(
                {"to_account": "Choose two different accounts."}
            )
        return attrs


class IncomeSourceSerializer(serializers.ModelSerializer):
    amount_minor = serializers.IntegerField(min_value=1)

    class Meta:
        model = IncomeSource
        fields = [
            "id",
            "name",
            "kind",
            "amount_minor",
            "cadence",
            "next_date",
            "certainty",
            "account",
            "category",
            "is_active",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "created_at", "updated_at"]

    def validate(self, attrs):
        user = _request_user(self)
        account = attrs.get("account")
        category = attrs.get("category")
        if account and user and account.user_id != user.id:
            raise serializers.ValidationError(
                {"account": "Account does not belong to you."}
            )
        if category and user and category.user_id != user.id:
            raise serializers.ValidationError(
                {"category": "Category does not belong to you."}
            )
        if category and category.kind != CategoryKind.INCOME:
            raise serializers.ValidationError(
                {"category": "Use an income category for income sources."}
            )
        return attrs


class CommitmentSerializer(serializers.ModelSerializer):
    amount_minor = serializers.IntegerField(min_value=1)

    class Meta:
        model = Commitment
        fields = [
            "id",
            "name",
            "amount_minor",
            "cadence",
            "next_due_date",
            "paid_through_date",
            "certainty",
            "account",
            "category",
            "auto_post",
            "is_active",
            "note",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "paid_through_date", "created_at", "updated_at"]

    def validate(self, attrs):
        user = _request_user(self)
        account = attrs.get("account")
        category = attrs.get("category")
        if account and user and account.user_id != user.id:
            raise serializers.ValidationError(
                {"account": "Account does not belong to you."}
            )
        if category and user and category.user_id != user.id:
            raise serializers.ValidationError(
                {"category": "Category does not belong to you."}
            )
        if category and category.kind != CategoryKind.EXPENSE:
            raise serializers.ValidationError(
                {"category": "Use an expense category for commitments."}
            )
        return attrs



class GoalContributionSerializer(serializers.ModelSerializer):
    goal_name = serializers.CharField(source="goal.name", read_only=True)

    class Meta:
        model = GoalContribution
        fields = [
            "id",
            "goal",
            "goal_name",
            "kind",
            "amount_minor",
            "occurred_at",
            "source",
            "note",
            "created_at",
        ]
        read_only_fields = fields


class GoalContributeSerializer(serializers.Serializer):
    amount_minor = serializers.IntegerField(min_value=1)
    kind = serializers.ChoiceField(
        choices=ContributionKind.choices,
        default=ContributionKind.DEPOSIT,
    )
    occurred_at = serializers.DateTimeField(required=False)
    source = serializers.ChoiceField(
        choices=ContributionSource.choices,
        default=ContributionSource.MANUAL,
    )
    note = serializers.CharField(required=False, allow_blank=True, default="")


class SavingsGoalSerializer(serializers.ModelSerializer):
    target_minor = serializers.IntegerField(min_value=1)
    saved_minor = serializers.SerializerMethodField()
    remaining_minor = serializers.SerializerMethodField()
    progress = serializers.SerializerMethodField()
    monthly_required_minor = serializers.SerializerMethodField()
    deadline_status = serializers.SerializerMethodField()

    class Meta:
        model = SavingsGoal
        fields = [
            "id",
            "name",
            "goal_type",
            "target_minor",
            "target_date",
            "priority",
            "status",
            "note",
            "saved_minor",
            "remaining_minor",
            "progress",
            "monthly_required_minor",
            "deadline_status",
            "created_at",
            "updated_at",
        ]
        read_only_fields = [
            "id",
            "saved_minor",
            "remaining_minor",
            "progress",
            "monthly_required_minor",
            "deadline_status",
            "created_at",
            "updated_at",
        ]

    def get_saved_minor(self, obj: SavingsGoal) -> int:
        return goal_saved_minor(obj)

    def get_remaining_minor(self, obj: SavingsGoal) -> int:
        return max(obj.target_minor - self.get_saved_minor(obj), 0)

    def get_progress(self, obj: SavingsGoal) -> float:
        return round(min(self.get_saved_minor(obj) / obj.target_minor, 1.0), 4)

    def _months_left(self, obj: SavingsGoal):
        user = _request_user(self)
        if user is None or obj.target_date is None:
            return None
        settings_obj = get_user_settings(user)
        reference = financial_date(
            timezone.now(),
            settings_obj.tz,
            settings_obj.day_cutoff_hour,
        )
        return months_until(reference, obj.target_date)

    def get_monthly_required_minor(self, obj: SavingsGoal):
        remaining = self.get_remaining_minor(obj)
        months = self._months_left(obj)
        if remaining == 0 or months is None:
            return 0
        if months <= 0:
            return remaining
        return (remaining + months - 1) // months

    def get_deadline_status(self, obj: SavingsGoal) -> str:
        remaining = self.get_remaining_minor(obj)
        months = self._months_left(obj)
        if remaining == 0:
            return "completed"
        if obj.target_date is None:
            return "no_deadline"
        if months is None or months <= 0:
            return "overdue"
        return "planned"


class WishlistItemSerializer(serializers.ModelSerializer):
    estimated_cost_minor = serializers.IntegerField(min_value=1)

    class Meta:
        model = WishlistItem
        fields = [
            "id",
            "name",
            "notes",
            "estimated_cost_minor",
            "desired_by",
            "priority",
            "status",
            "last_verdict",
            "last_checked_at",
            "converted_goal",
            "created_at",
            "updated_at",
        ]
        read_only_fields = [
            "id",
            "last_verdict",
            "last_checked_at",
            "converted_goal",
            "created_at",
            "updated_at",
        ]


class AffordabilityRequestSerializer(serializers.Serializer):
    amount_minor = serializers.IntegerField(min_value=1)
    goal_id = serializers.UUIDField(required=False)
    wishlist_item_id = serializers.UUIDField(required=False)

    def validate(self, attrs):
        user = _request_user(self)
        if user is None:
            return attrs
        goal_id = attrs.get("goal_id")
        if goal_id and not SavingsGoal.objects.filter(id=goal_id, user=user).exists():
            raise serializers.ValidationError({"goal_id": "Goal does not belong to you."})
        wishlist_id = attrs.get("wishlist_item_id")
        if wishlist_id and not WishlistItem.objects.filter(
            id=wishlist_id,
            user=user,
        ).exists():
            raise serializers.ValidationError(
                {"wishlist_item_id": "Wishlist item does not belong to you."}
            )
        return attrs


class BalanceAdjustmentSerializer(serializers.ModelSerializer):
    class Meta:
        model = BalanceAdjustment
        fields = [
            "id",
            "account",
            "amount_minor",
            "occurred_at",
            "note",
            "cash_count",
            "created_at",
        ]
        read_only_fields = fields


class CashCountSerializer(serializers.ModelSerializer):
    expected_balance_minor = serializers.IntegerField(read_only=True)
    difference_minor = serializers.IntegerField(read_only=True)

    class Meta:
        model = CashCount
        fields = [
            "id",
            "account",
            "expected_balance_minor",
            "counted_balance_minor",
            "difference_minor",
            "occurred_at",
            "note",
            "created_at",
        ]
        read_only_fields = [
            "id",
            "expected_balance_minor",
            "difference_minor",
            "created_at",
        ]

    def create(self, validated_data):
        user = validated_data.pop("user", None) or _request_user(self)
        if user is None:
            raise serializers.ValidationError("A user is required.")
        account = validated_data["account"]
        if account.user_id != user.id:
            raise serializers.ValidationError(
                {"account": "Account does not belong to you."}
            )
        _, balances, _ = account_balances(user)
        expected = balances.get(account.id, account.opening_balance_minor)
        counted = validated_data["counted_balance_minor"]
        difference = counted - expected
        occurred_at = validated_data.get("occurred_at") or timezone.now()

        with transaction.atomic():
            count = CashCount.objects.create(
                user=user,
                account=account,
                expected_balance_minor=expected,
                counted_balance_minor=counted,
                difference_minor=difference,
                occurred_at=occurred_at,
                note=validated_data.get("note", ""),
            )
            if difference != 0:
                BalanceAdjustment.objects.create(
                    user=user,
                    account=account,
                    amount_minor=difference,
                    occurred_at=occurred_at,
                    note=f"Cash reconciliation: {count.note or 'counted cash'}",
                    cash_count=count,
                )
        return count
