import logging
from dataclasses import dataclass
from pathlib import Path

from django.conf import settings

logger = logging.getLogger(__name__)


@dataclass
class PushResult:
    sent: int = 0
    failed: int = 0
    deactivated: int = 0
    error: str = ""


def _get_firebase_app():
    try:
        import firebase_admin
        from firebase_admin import credentials
    except ImportError as exc:
        raise RuntimeError("firebase-admin is not installed.") from exc

    if firebase_admin._apps:
        return next(iter(firebase_admin._apps.values()))

    path = settings.FIREBASE_CREDENTIALS_PATH
    if not path or not Path(path).is_file():
        raise RuntimeError("FIREBASE_CREDENTIALS_PATH is missing or not a file.")

    credential = credentials.Certificate(path)
    return firebase_admin.initialize_app(credential)


def send_push_to_user(user, title: str, body: str, data: dict | None = None) -> PushResult:
    from firebase_admin import messaging

    from .models import Device

    tokens = list(
        Device.objects.filter(user=user, is_active=True).values_list("token", flat=True)
    )
    if not tokens:
        return PushResult()

    try:
        app = _get_firebase_app()
        message = messaging.MulticastMessage(
            tokens=tokens,
            notification=messaging.Notification(title=title, body=body),
            data={key: str(value) for key, value in (data or {}).items()},
            android=messaging.AndroidConfig(
                priority="high",
                notification=messaging.AndroidNotification(sound="default"),
            ),
        )
        response = messaging.send_each_for_multicast(message, app=app)
    except Exception as exc:
        logger.exception("FCM send failed")
        return PushResult(failed=len(tokens), error=str(exc))

    invalid_tokens: list[str] = []
    for token, result in zip(tokens, response.responses, strict=False):
        if result.success:
            continue
        error_code = getattr(result.exception, "code", "") or ""
        error_text = str(result.exception)
        if error_code in {"NOT_FOUND", "INVALID_ARGUMENT"} or (
            "not-registered" in error_text or "not found" in error_text.lower()
        ):
            invalid_tokens.append(token)

    if invalid_tokens:
        Device.objects.filter(token__in=invalid_tokens).update(is_active=False)

    return PushResult(
        sent=response.success_count,
        failed=response.failure_count,
        deactivated=len(invalid_tokens),
    )
