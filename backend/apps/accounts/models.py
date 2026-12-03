from datetime import time
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from django.conf import settings
from django.core.exceptions import ValidationError
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models

from apps.core.models import TimeStampedModel


class AdviceTone(models.TextChoices):
    GENTLE = "gentle", "Gentle"
    HONEST = "honest", "Honest"
    STRICT = "strict", "Strict"


class UserSettings(TimeStampedModel):
    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        related_name="settings",
    )
    currency_code = models.CharField(max_length=3, default="EGP")
    timezone_name = models.CharField(max_length=64, default="Africa/Cairo")
    locale = models.CharField(max_length=10, default="en")
    week_starts_on = models.PositiveSmallIntegerField(
        default=5,
        validators=[MaxValueValidator(6)],
        help_text="0=Monday, 6=Sunday",
    )
    day_cutoff_hour = models.PositiveSmallIntegerField(
        default=4,
        validators=[MaxValueValidator(23)],
        help_text="Late-night spending before this hour counts toward the previous financial day.",
    )
    daily_report_time = models.TimeField(default=time(21, 0))
    weekly_report_day = models.PositiveSmallIntegerField(
        default=5,
        validators=[MaxValueValidator(6)],
        help_text="0=Monday, 6=Sunday",
    )
    weekly_report_time = models.TimeField(default=time(20, 0))
    monthly_report_day = models.PositiveSmallIntegerField(
        default=1,
        validators=[MinValueValidator(1), MaxValueValidator(28)],
    )
    ai_enabled = models.BooleanField(default=True)
    ai_allow_receipt_images = models.BooleanField(default=False)
    ai_allow_sms_text = models.BooleanField(default=False)
    ai_allow_natural_language = models.BooleanField(default=False)
    advice_tone = models.CharField(
        max_length=10,
        choices=AdviceTone.choices,
        default=AdviceTone.HONEST,
    )
    onboarding_completed = models.BooleanField(default=False)

    class Meta:
        verbose_name_plural = "user settings"

    def __str__(self) -> str:
        return f"Settings for {self.user}"

    def clean(self) -> None:
        super().clean()
        self.currency_code = self.currency_code.upper()
        try:
            ZoneInfo(self.timezone_name)
        except (ZoneInfoNotFoundError, ValueError) as exc:
            raise ValidationError({"timezone_name": "Unknown IANA timezone."}) from exc

    def save(self, *args, **kwargs):
        self.full_clean()
        return super().save(*args, **kwargs)

    @property
    def tz(self) -> ZoneInfo:
        return ZoneInfo(self.timezone_name)
