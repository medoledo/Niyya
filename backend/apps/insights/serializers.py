from rest_framework import serializers

from .models import Report


class ReportSerializer(serializers.ModelSerializer):
    class Meta:
        model = Report
        fields = [
            "id",
            "kind",
            "period_date",
            "title",
            "narrative",
            "facts",
            "model",
            "status",
            "error",
            "pushed_at",
            "created_at",
        ]
        read_only_fields = fields
