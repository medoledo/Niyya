from django.urls import include, path
from rest_framework.routers import DefaultRouter

from .views import (
    AccountViewSet,
    AffordabilityCheckView,
    BalanceAdjustmentViewSet,
    CashCountViewSet,
    CategoryViewSet,
    CommitmentViewSet,
    DashboardView,
    EnvelopeViewSet,
    GoalContributionViewSet,
    IncomeSourceViewSet,
    PolicyView,
    SavingsGoalViewSet,
    SavingsRecommendationView,
    TransactionViewSet,
    TransferViewSet,
    WindfallPreviewView,
    WishlistViewSet,
)

router = DefaultRouter()
router.register("accounts", AccountViewSet, basename="account")
router.register("categories", CategoryViewSet, basename="category")
router.register("transactions", TransactionViewSet, basename="transaction")
router.register("transfers", TransferViewSet, basename="transfer")
router.register("income-sources", IncomeSourceViewSet, basename="income-source")
router.register("commitments", CommitmentViewSet, basename="commitment")
router.register("envelopes", EnvelopeViewSet, basename="envelope")
router.register("goals", SavingsGoalViewSet, basename="goal")
router.register("goal-contributions", GoalContributionViewSet, basename="goal-contribution")
router.register("wishlist", WishlistViewSet, basename="wishlist")
router.register("cash-counts", CashCountViewSet, basename="cash-count")
router.register(
    "balance-adjustments",
    BalanceAdjustmentViewSet,
    basename="balance-adjustment",
)

urlpatterns = [
    path("", include(router.urls)),
    path("policy/", PolicyView.as_view(), name="policy"),
    path("dashboard/", DashboardView.as_view(), name="dashboard"),
    path(
        "plan/recommendation/",
        SavingsRecommendationView.as_view(),
        name="savings-recommendation",
    ),
    path(
        "affordability/check/",
        AffordabilityCheckView.as_view(),
        name="affordability-check",
    ),
    path(
        "income/windfall-preview/",
        WindfallPreviewView.as_view(),
        name="windfall-preview",
    ),
]
