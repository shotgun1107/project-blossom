from rest_framework import generics, permissions, serializers
from rest_framework.validators import UniqueTogetherValidator

from .models import EndingRecord


class EndingSerializer(serializers.ModelSerializer):
    user = serializers.HiddenField(default=serializers.CurrentUserDefault())
    ending_code = serializers.RegexField(r"^[\w-]+\Z", max_length=100)

    class Meta:
        model = EndingRecord
        fields = (
            "id",
            "user",
            "ending_code",
            "ending_name",
            "route",
            "chapter",
            "reached_at",
        )
        read_only_fields = ("ending_name", "route", "chapter", "reached_at")
        validators = [
            UniqueTogetherValidator(
                queryset=EndingRecord.objects.all(), fields=("user", "ending_code")
            ),
        ]


class Endings(generics.ListCreateAPIView):
    permission_classes = [permissions.IsAuthenticated]
    serializer_class = EndingSerializer
    pagination_class = None

    def get_queryset(self):
        return self.request.user.endings.order_by("-reached_at", "-pk")
