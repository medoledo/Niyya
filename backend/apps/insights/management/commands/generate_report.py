from datetime import date

from django.contrib.auth import get_user_model
from django.core.management.base import BaseCommand, CommandError

from apps.insights.models import ReportKind
from apps.insights.services import generate_report, push_report

User = get_user_model()


class Command(BaseCommand):
    help = "Generate a daily or weekly Niyya report for a user."

    def add_arguments(self, parser):
        parser.add_argument("--username", default="demo")
        parser.add_argument(
            "--kind",
            choices=[ReportKind.DAILY, ReportKind.WEEKLY],
            default="daily",
        )
        parser.add_argument("--date", help="Report date in YYYY-MM-DD")
        parser.add_argument("--push", action="store_true")
        parser.add_argument("--force", action="store_true")

    def handle(self, *args, **options):
        try:
            user = User.objects.get(username=options["username"])
        except User.DoesNotExist as exc:
            raise CommandError("User not found.") from exc

        report_date = date.fromisoformat(options["date"]) if options["date"] else None
        report = generate_report(
            user,
            options["kind"],
            period_date=report_date,
            force=options["force"],
        )
        if options["push"]:
            sent = push_report(report)
            report.refresh_from_db()
            self.stdout.write(f"push sent: {sent}")

        self.stdout.write(self.style.SUCCESS(report.title))
        self.stdout.write(f"model: {report.model}")
        self.stdout.write(report.narrative)
