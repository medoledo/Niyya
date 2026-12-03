import django_filters

from .models import Commitment, Envelope, IncomeSource, Transaction


class TransactionFilter(django_filters.FilterSet):
    occurred_after = django_filters.IsoDateTimeFilter(
        field_name="occurred_at",
        lookup_expr="gte",
    )
    occurred_before = django_filters.IsoDateTimeFilter(
        field_name="occurred_at",
        lookup_expr="lt",
    )
    min_amount = django_filters.NumberFilter(
        field_name="amount_minor",
        lookup_expr="gte",
    )
    max_amount = django_filters.NumberFilter(
        field_name="amount_minor",
        lookup_expr="lte",
    )

    class Meta:
        model = Transaction
        fields = [
            "kind",
            "status",
            "source",
            "account",
            "category",
            "envelope",
            "income_type",
        ]


class IncomeSourceFilter(django_filters.FilterSet):
    class Meta:
        model = IncomeSource
        fields = ["is_active", "certainty", "cadence", "kind", "account"]


class CommitmentFilter(django_filters.FilterSet):
    due_after = django_filters.DateFilter(
        field_name="next_due_date",
        lookup_expr="gte",
    )
    due_before = django_filters.DateFilter(
        field_name="next_due_date",
        lookup_expr="lte",
    )

    class Meta:
        model = Commitment
        fields = ["is_active", "certainty", "cadence", "account", "auto_post"]


class EnvelopeFilter(django_filters.FilterSet):
    class Meta:
        model = Envelope
        fields = ["is_active", "kind", "period", "category"]
