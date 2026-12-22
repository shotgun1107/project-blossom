from blossom_api.schema import INVALID, UNAUTHORIZED
from drf_spectacular.utils import extend_schema, extend_schema_view
from rest_framework import generics, permissions, serializers
from rest_framework.validators import UniqueTogetherValidator

from .models import EndingRecord


class EndingSerializer(serializers.ModelSerializer):
    user = serializers.HiddenField(default=serializers.CurrentUserDefault())
    # 게임이 발급하는 PB1 형식. game/docs/design/ending-code.md "코드 형식 PB1"
    ending_code = serializers.RegexField(
        r"^PB1-[0-9a-f]{32}\Z",
        error_messages={
            "invalid": "게임 엔딩 화면의 PB1-로 시작하는 코드를 그대로 입력하세요."
        },
    )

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


@extend_schema_view(
    get=extend_schema(
        summary="내 엔딩 기록 조회",
        responses={200: EndingSerializer(many=True), 401: UNAUTHORIZED},
    ),
    post=extend_schema(
        summary="엔딩 코드 등록",
        description="PB1 코드 형식과 사용자별 중복을 검사합니다. 게임 발급 여부는 확인하지 않습니다.",
        responses={201: EndingSerializer, 400: INVALID, 401: UNAUTHORIZED},
    ),
)
class Endings(generics.ListCreateAPIView):
    permission_classes = [permissions.IsAuthenticated]
    serializer_class = EndingSerializer
    pagination_class = None

    def get_queryset(self):
        return self.request.user.endings.order_by("-reached_at", "-pk")
