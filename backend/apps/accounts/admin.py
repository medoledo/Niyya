from django.contrib import admin

from .models import UserSettings


@admin.register(UserSettings)
class UserSettingsAdmin(admin.ModelAdmin):
    list_display = [
        "user",
        "currency_code",
        "timezone_name",
        "day_cutoff_hour",
        "advice_tone",
        "onboarding_completed",
    ]
    search_fields = ["user__username", "user__email"]
