from django.contrib import admin

from .models import Device


@admin.register(Device)
class DeviceAdmin(admin.ModelAdmin):
    list_display = ["user", "platform", "is_active", "last_seen_at", "created_at"]
    list_filter = ["platform", "is_active"]
    search_fields = ["user__username", "token"]
    date_hierarchy = "created_at"
