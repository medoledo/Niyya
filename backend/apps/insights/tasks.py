from celery import shared_task

from . import services


@shared_task(ignore_result=True)
def dispatch_scheduled_reports():
    return services.dispatch_scheduled_reports()
