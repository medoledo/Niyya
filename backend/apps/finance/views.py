from datetime import date

from django.db import transaction
from django.utils import timezone
from django.utils.dateparse import parse_date, parse_datetime
from drf_spectacular.utils import OpenApiParameter, extend_schema
from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from .enums import ContributionKind, GoalStatus, GoalType, WishlistStatus
from .filters import CommitmentFilter, EnvelopeFilter, IncomeSourceFilter, TransactionFilter
from .models import (
    Account,
    BalanceAdjustment,
    CashCount,
    Category,
    Commitment,
    Envelope,
    GoalContribution,
    IncomeSource,
    SavingsGoal,
    Transaction,
    Transfer,
    WishlistItem,
)
from .serializers import (
    AccountSerializer,
    AffordabilityRequestSerializer,
    BalanceAdjustmentSerializer,
    CashCountSerializer,
    CategorySerializer,
    CommitmentSerializer,
    EnvelopeSerializer,
    GoalContributeSerializer,
    GoalContributionSerializer,
    IncomeSourceSerializer,
    PolicySerializer,
    SavingsGoalSerializer,
    TransactionSerializer,
    TransferSerializer,
    WindfallPreviewSerializer,
    WindfallSplitSerializer,
    WishlistItemSerializer,
)
from .services.advisor import affordability_check, savings_recommendation
from .services.engine import (
    account_balances,
    get_policy,
    monthly_dashboard,
    windfall_split,
)
from .services.periods import advance_date
from .services.savings import goal_saved_minor


class OwnedModelViewSet(viewsets.ModelViewSet):
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return super().get_queryset().filter(user=self.request.user)

    def perform_create(self, serializer):
        serializer.save(user=self.request.user)


class AccountViewSet(OwnedModelViewSet):
    queryset = Account.objects.all()
    serializer_class = AccountSerializer
    filterset_fields = ["kind", "is_archived"]
    search_fields = ["name"]
    ordering_fields = ["name", "sort_order", "created_at"]

    def get_serializer_context(self):
        context = super().get_serializer_context()
        if self.request.user.is_authenticated:
            _, balances, _ = account_balances(self.request.user)
            context["balances"] = balances
        return context


class CategoryViewSet(OwnedModelViewSet):
    queryset = Category.objects.all()
    serializer_class = CategorySerializer
    filterset_fields = ["kind", "is_archived"]
    search_fields = ["name"]
    ordering_fields = ["name", "sort_order", "created_at"]


class TransactionViewSet(OwnedModelViewSet):
    queryset = Transaction.objects.select_related("account", "category", "envelope")
    serializer_class = TransactionSerializer
    filterset_class = TransactionFilter
    search_fields = ["merchant", "note", "external_ref"]
    ordering_fields = ["occurred_at", "amount_minor", "created_at"]
    ordering = ["-occurred_at"]


class TransferViewSet(OwnedModelViewSet):
    queryset = Transfer.objects.select_related("from_account", "to_account")
    serializer_class = TransferSerializer
    filterset_fields = ["status", "from_account", "to_account"]
    ordering_fields = ["occurred_at", "amount_minor", "created_at"]
    ordering = ["-occurred_at"]


class IncomeSourceViewSet(OwnedModelViewSet):
    queryset = IncomeSource.objects.select_related("account", "category")
    serializer_class = IncomeSourceSerializer
    filterset_class = IncomeSourceFilter
    search_fields = ["name"]
    ordering_fields = ["next_date", "amount_minor", "name"]


class CommitmentViewSet(OwnedModelViewSet):
    queryset = Commitment.objects.select_related("account", "category")
    serializer_class = CommitmentSerializer
    filterset_class = CommitmentFilter
    search_fields = ["name", "note"]
    ordering_fields = ["next_due_date", "amount_minor", "name"]

    @extend_schema(
        request=None,
        responses=CommitmentSerializer,
        description="Mark the current due occurrence paid and advance the next due date.",
    )
    @action(detail=True, methods=["post"], url_path="mark-paid")
    def mark_paid(self, request, pk=None):
        commitment = self.get_object()
        paid_on_raw = request.data.get("paid_on")
        if paid_on_raw:
            paid_on = parse_date(paid_on_raw)
            if paid_on is None:
                raise ValidationError({"paid_on": "Use YYYY-MM-DD."})
        else:
            paid_on = commitment.next_due_date

        commitment.paid_through_date = paid_on
        commitment.next_due_date = advance_date(paid_on, commitment.cadence)
        commitment.save(update_fields=["paid_through_date", "next_due_date", "updated_at"])
        return Response(self.get_serializer(commitment).data)


class EnvelopeViewSet(OwnedModelViewSet):
    queryset = Envelope.objects.select_related("category")
    serializer_class = EnvelopeSerializer
    filterset_class = EnvelopeFilter
    search_fields = ["name"]
    ordering_fields = ["sort_order", "amount_minor", "name"]


class PolicyView(APIView):
    permission_classes = [IsAuthenticated]

    @extend_schema(responses=PolicySerializer)
    def get(self, request):
        policy = get_policy(request.user)
        return Response(PolicySerializer(policy).data)

    @extend_schema(request=PolicySerializer, responses=PolicySerializer)
    def patch(self, request):
        policy = get_policy(request.user)
        serializer = PolicySerializer(policy, data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response(serializer.data)


@extend_schema(
    parameters=[
        OpenApiParameter(
            name="as_of",
            type=str,
            description="ISO datetime; defaults to now. Naive values use the user's timezone.",
            required=False,
        ),
        OpenApiParameter(
            name="month",
            type=str,
            description="YYYY-MM; defaults to the current financial month.",
            required=False,
        ),
    ],
    responses={200: dict},
)
class DashboardView(APIView):
    permission_classes = [IsAuthenticated]

    def get(self, request):
        as_of = None
        month = None

        as_of_raw = request.query_params.get("as_of")
        if as_of_raw:
            as_of = parse_datetime(as_of_raw)
            if as_of is None:
                raise ValidationError({"as_of": "Use an ISO datetime."})

        month_raw = request.query_params.get("month")
        if month_raw:
            try:
                month = date.fromisoformat(f"{month_raw}-01")
            except ValueError as exc:
                raise ValidationError({"month": "Use YYYY-MM."}) from exc

        return Response(
            monthly_dashboard(
                request.user,
                as_of=as_of,
                month=month,
            )
        )


class WindfallPreviewView(APIView):
    permission_classes = [IsAuthenticated]

    @extend_schema(
        request=WindfallPreviewSerializer,
        responses=WindfallSplitSerializer,
    )
    def post(self, request):
        amount_raw = request.data.get("amount_minor")
        try:
            amount = int(amount_raw)
        except (TypeError, ValueError) as exc:
            raise ValidationError({"amount_minor": "Enter a whole amount in minor units."}) from exc
        if amount <= 0:
            raise ValidationError({"amount_minor": "Amount must be greater than zero."})

        policy = get_policy(request.user)
        return Response(windfall_split(policy, amount), status=status.HTTP_200_OK)


class OwnedReadOnlyModelViewSet(viewsets.ReadOnlyModelViewSet):
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return super().get_queryset().filter(user=self.request.user)


class SavingsGoalViewSet(OwnedModelViewSet):
    queryset = SavingsGoal.objects.all()
    serializer_class = SavingsGoalSerializer
    filterset_fields = ["status", "goal_type"]
    search_fields = ["name", "note"]
    ordering_fields = ["priority", "target_date", "target_minor", "created_at"]

    @extend_schema(
        request=GoalContributeSerializer,
        responses=SavingsGoalSerializer,
        description="Deposit into or withdraw from a goal.",
    )
    @action(detail=True, methods=["post"])
    def contribute(self, request, pk=None):
        goal = self.get_object()
        if goal.status == GoalStatus.ARCHIVED:
            raise ValidationError({"goal": "Archived goals cannot be funded."})

        payload = GoalContributeSerializer(data=request.data)
        payload.is_valid(raise_exception=True)
        data = payload.validated_data
        amount = data["amount_minor"]

        if data["kind"] == ContributionKind.WITHDRAWAL:
            saved = goal_saved_minor(goal)
            if amount > saved:
                raise ValidationError(
                    {"amount_minor": "You cannot withdraw more than the goal has saved."}
                )

        with transaction.atomic():
            GoalContribution.objects.create(
                user=request.user,
                goal=goal,
                kind=data["kind"],
                amount_minor=amount,
                occurred_at=data.get("occurred_at") or timezone.now(),
                source=data["source"],
                note=data.get("note", ""),
            )

        return Response(self.get_serializer(goal).data)


class GoalContributionViewSet(OwnedReadOnlyModelViewSet):
    queryset = GoalContribution.objects.select_related("goal")
    serializer_class = GoalContributionSerializer
    filterset_fields = ["goal", "kind", "source"]
    ordering_fields = ["occurred_at", "amount_minor", "created_at"]
    ordering = ["-occurred_at"]


class WishlistViewSet(OwnedModelViewSet):
    queryset = WishlistItem.objects.select_related("converted_goal")
    serializer_class = WishlistItemSerializer
    filterset_fields = ["status"]
    search_fields = ["name", "notes"]
    ordering_fields = ["priority", "estimated_cost_minor", "created_at"]

    @extend_schema(responses={200: dict})
    @action(detail=True, methods=["post"])
    def check(self, request, pk=None):
        item = self.get_object()
        result = affordability_check(
            request.user,
            item.estimated_cost_minor,
            wishlist_item=item,
        )
        return Response(result)

    @extend_schema(request=None, responses=SavingsGoalSerializer)
    @action(detail=True, methods=["post"], url_path="convert-to-goal")
    def convert_to_goal(self, request, pk=None):
        item = self.get_object()
        if item.converted_goal_id:
            goal = item.converted_goal
            return Response(
                SavingsGoalSerializer(
                    goal,
                    context=self.get_serializer_context(),
                ).data
            )
        if item.status in (WishlistStatus.PURCHASED, WishlistStatus.ARCHIVED):
            raise ValidationError(
                {"status": "Only considering or planned items can become goals."}
            )

        with transaction.atomic():
            goal = SavingsGoal.objects.create(
                user=request.user,
                name=item.name,
                goal_type=GoalType.PURCHASE,
                target_minor=item.estimated_cost_minor,
                target_date=item.desired_by,
                priority=item.priority,
                note=item.notes,
            )
            item.converted_goal = goal
            item.status = WishlistStatus.PLANNED
            item.save(update_fields=["converted_goal", "status", "updated_at"])

        return Response(
            SavingsGoalSerializer(
                goal,
                context=self.get_serializer_context(),
            ).data,
            status=status.HTTP_201_CREATED,
        )


class AffordabilityCheckView(APIView):
    permission_classes = [IsAuthenticated]

    @extend_schema(
        request=AffordabilityRequestSerializer,
        responses={200: dict},
    )
    def post(self, request):
        payload = AffordabilityRequestSerializer(
            data=request.data,
            context={"request": request},
        )
        payload.is_valid(raise_exception=True)
        data = payload.validated_data

        wishlist_item = None
        if data.get("wishlist_item_id"):
            wishlist_item = WishlistItem.objects.filter(
                id=data["wishlist_item_id"],
                user=request.user,
            ).first()

        try:
            result = affordability_check(
                request.user,
                data["amount_minor"],
                goal_id=str(data["goal_id"]) if data.get("goal_id") else None,
                wishlist_item=wishlist_item,
            )
        except ValueError as exc:
            raise ValidationError({"amount_minor": str(exc)}) from exc

        return Response(result)


class SavingsRecommendationView(APIView):
    permission_classes = [IsAuthenticated]

    @extend_schema(
        parameters=[
            OpenApiParameter(
                name="as_of",
                type=str,
                description="ISO datetime; defaults to now.",
                required=False,
            ),
        ],
        responses={200: dict},
    )
    def get(self, request):
        as_of = None
        as_of_raw = request.query_params.get("as_of")
        if as_of_raw:
            as_of = parse_datetime(as_of_raw)
            if as_of is None:
                raise ValidationError({"as_of": "Use an ISO datetime."})
        return Response(savings_recommendation(request.user, as_of=as_of))


class CashCountViewSet(
    mixins.CreateModelMixin,
    mixins.ListModelMixin,
    mixins.RetrieveModelMixin,
    viewsets.GenericViewSet,
):
    permission_classes = [IsAuthenticated]
    queryset = CashCount.objects.all()
    serializer_class = CashCountSerializer
    filterset_fields = ["account"]
    ordering_fields = ["occurred_at", "difference_minor", "created_at"]
    ordering = ["-occurred_at"]

    def get_queryset(self):
        return super().get_queryset().filter(user=self.request.user)


class BalanceAdjustmentViewSet(OwnedReadOnlyModelViewSet):
    queryset = BalanceAdjustment.objects.select_related("account")
    serializer_class = BalanceAdjustmentSerializer
    filterset_fields = ["account"]
    ordering_fields = ["occurred_at", "amount_minor", "created_at"]
    ordering = ["-occurred_at"]
