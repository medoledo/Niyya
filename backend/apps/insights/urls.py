from django.urls import include, path
from rest_framework.routers import DefaultRouter

from .views import GenerateReportView, ReportViewSet

router = DefaultRouter()
router.register("reports", ReportViewSet, basename="report")

urlpatterns = [
    path("reports/generate/", GenerateReportView.as_view(), name="report-generate"),
    path("", include(router.urls)),
]
