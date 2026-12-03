from django.conf import settings
from django.db.models.signals import post_save
from django.dispatch import receiver

from .models import UserSettings


@receiver(post_save, sender=settings.AUTH_USER_MODEL)
def create_user_defaults(sender, instance, created, **kwargs):
    if not created:
        return

    UserSettings.objects.get_or_create(user=instance)

    from apps.finance.models import Policy

    Policy.objects.get_or_create(user=instance)
