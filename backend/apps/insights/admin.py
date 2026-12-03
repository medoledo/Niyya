from django.contrib import admin

from .models import Report


@admin.register(Report)
class ReportAdmin(admin.ModelAdmin):
    list_display = ["title", "user", "kind", "period_date", "status", "pushed_at"]
    list_filter = ["kind", "status", "model"]
    search_fields = ["title", "narrative", "user__username"]
    date_hierarchy = "period_date"
    readonly_fields = ["facts"]
