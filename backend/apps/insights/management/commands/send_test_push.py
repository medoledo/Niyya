from django.contrib.auth import get_user_model
from django.core.management.base import BaseCommand, CommandError

from apps.integrations.firebase import send_push_to_user

User = get_user_model()


class Command(BaseCommand):
    help = "Send a test FCM notification to a user's active devices."

    def add_arguments(self, parser):
        parser.add_argument("--username", default="demo")
        parser.add_argument("--title", default="Niyya test")
        parser.add_argument("--body", default="Push notifications are working.")

    def handle(self, *args, **options):
        try:
            user = User.objects.get(username=options["username"])
        except User.DoesNotExist as exc:
            raise CommandError("User not found.") from exc

        result = send_push_to_user(
            user,
            options["title"],
            options["body"],
            {"type": "test"},
        )
        if result.error:
            raise CommandError(result.error)
        self.stdout.write(
            self.style.SUCCESS(
                f"sent={result.sent} failed={result.failed} deactivated={result.deactivated}"
            )
        )
