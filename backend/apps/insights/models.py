from django.conf import settings
from django.db import models

from apps.core.models import BaseModel


class ReportKind(models.TextChoices):
    DAILY = "daily", "Daily"
    WEEKLY = "weekly", "Weekly"


class ReportStatus(models.TextChoices):
    GENERATED = "generated", "Generated"
    PUSHED = "pushed", "Pushed"
    FAILED = "failed", "Failed"


class Report(BaseModel):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="reports",
    )
    kind = models.CharField(max_length=10, choices=ReportKind.choices)
    period_date = models.DateField()
    title = models.CharField(max_length=160)
    narrative = models.TextField()
    facts = models.JSONField(default=dict)
    model = models.CharField(max_length=80, blank=True)
    status = models.CharField(
        max_length=10,
        choices=ReportStatus.choices,
        default=ReportStatus.GENERATED,
    )
    error = models.TextField(blank=True)
    pushed_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ["-period_date", "-created_at"]
        indexes = [
            models.Index(fields=["user", "kind", "-period_date"], name="report_user_kind_idx"),
        ]
        constraints = [
            models.UniqueConstraint(
                fields=["user", "kind", "period_date"],
                name="unique_report_per_user_kind_date",
            )
        ]

    def __str__(self) -> str:
        return f"{self.kind} report {self.period_date} for {self.user}"
