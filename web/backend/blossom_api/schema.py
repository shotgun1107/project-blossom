"""여러 API에서 공통으로 사용하는 OpenAPI 응답 형식."""

from drf_spectacular.utils import OpenApiResponse
from rest_framework import serializers


class DetailSerializer(serializers.Serializer):
    detail = serializers.CharField()


INVALID = OpenApiResponse(
    description="입력값 오류. 필드별 메시지 또는 non_field_errors를 확인하세요.",
    response={
        "type": "object",
        "additionalProperties": {
            "oneOf": [
                {"type": "string"},
                {"type": "array", "items": {"type": "string"}},
            ]
        },
    },
)
UNAUTHORIZED = OpenApiResponse(
    DetailSerializer, description="토큰이 없거나 유효하지 않습니다."
)
FORBIDDEN = OpenApiResponse(
    DetailSerializer, description="작성자만 변경할 수 있습니다."
)
NOT_FOUND = OpenApiResponse(DetailSerializer, description="요청한 항목이 없습니다.")
