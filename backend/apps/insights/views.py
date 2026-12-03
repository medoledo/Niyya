from datetime import date

from drf_spectacular.utils import extend_schema
from rest_framework import mixins, status, viewsets
from rest_framework.exceptions import ValidationError
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from .models import Report, ReportKind
from .serializers import ReportSerializer
from .services import generate_report, push_report


class ReportViewSet(
    mixins.ListModelMixin,
    mixins.RetrieveModelMixin,
    viewsets.GenericViewSet,
):
    permission_classes = [IsAuthenticated]
    serializer_class = ReportSerializer
    filterset_fields = ["kind", "status"]
    ordering_fields = ["period_date", "created_at"]
    ordering = ["-period_date", "-created_at"]

    def get_queryset(self):
        return Report.objects.filter(user=self.request.user)


class GenerateReportView(APIView):
    permission_classes = [IsAuthenticated]

    @extend_schema(
        request=dict,
        responses=ReportSerializer,
        description="Generate a daily or weekly report on demand.",
    )
    def post(self, request):
        kind = request.data.get("kind", ReportKind.DAILY)
        if kind not in (ReportKind.DAILY, ReportKind.WEEKLY):
            raise ValidationError({"kind": "Use daily or weekly."})

        raw_date = request.data.get("date")
        report_date = None
        if raw_date:
            try:
                report_date = date.fromisoformat(raw_date)
            except ValueError as exc:
                raise ValidationError({"date": "Use YYYY-MM-DD."}) from exc

        report = generate_report(
            request.user,
            kind,
            period_date=report_date,
            force=bool(request.data.get("force", False)),
        )
        if request.data.get("push") is True:
            push_report(report)
            report.refresh_from_db()
        return Response(
            ReportSerializer(report).data,
            status=status.HTTP_200_OK,
        )
