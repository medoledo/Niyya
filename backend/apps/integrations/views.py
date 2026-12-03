from rest_framework import mixins, viewsets
from rest_framework.permissions import IsAuthenticated

from .models import Device
from .serializers import DeviceSerializer


class DeviceViewSet(
    mixins.CreateModelMixin,
    mixins.ListModelMixin,
    mixins.RetrieveModelMixin,
    mixins.DestroyModelMixin,
    viewsets.GenericViewSet,
):
    permission_classes = [IsAuthenticated]
    serializer_class = DeviceSerializer
    filterset_fields = ["platform", "is_active"]
    ordering_fields = ["last_seen_at", "created_at"]
    ordering = ["-last_seen_at"]

    def get_queryset(self):
        return Device.objects.filter(user=self.request.user)
