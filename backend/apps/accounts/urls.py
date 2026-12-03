from django.urls import path

from .views import MeView, UserSettingsView

urlpatterns = [
    path("me/", MeView.as_view(), name="me"),
    path("settings/", UserSettingsView.as_view(), name="settings"),
]
