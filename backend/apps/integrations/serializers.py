from django.utils import timezone
from rest_framework import serializers

from .models import Device


class DeviceSerializer(serializers.ModelSerializer):
    class Meta:
        model = Device
        fields = [
            "id",
            "token",
            "platform",
            "is_active",
            "last_seen_at",
            "created_at",
        ]
        read_only_fields = ["id", "last_seen_at", "created_at"]
        extra_kwargs = {"token": {"validators": []}}

    def create(self, validated_data):
        request = self.context.get("request")
        user = validated_data.pop("user", None)
        if user is None and request is not None and request.user.is_authenticated:
            user = request.user
        if user is None:
            raise serializers.ValidationError("A user is required.")

        device, _ = Device.objects.update_or_create(
            token=validated_data["token"],
            defaults={
                "user": user,
                "platform": validated_data.get("platform", "android"),
                "is_active": True,
                "last_seen_at": timezone.now(),
            },
        )
        return device
