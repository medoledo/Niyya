from django.core.management.base import BaseCommand

from apps.insights.services import dispatch_scheduled_reports


class Command(BaseCommand):
    help = "Run the scheduled report dispatcher once (same logic as Celery beat)."

    def handle(self, *args, **options):
        generated = dispatch_scheduled_reports()
        self.stdout.write(self.style.SUCCESS(f"reports generated: {generated}"))
