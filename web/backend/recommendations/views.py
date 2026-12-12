from blossom_api.schema import INVALID
from drf_spectacular.utils import extend_schema
from novels.serializers import RecommendationSerializer
from rest_framework import serializers
from rest_framework.decorators import api_view
from rest_framework.response import Response

from .service import recommend


class RecommendationParams(serializers.Serializer):
    limit = serializers.IntegerField(min_value=1, max_value=50, default=10)


@extend_schema(
    summary="내 취향 추천 또는 인기 추천",
    description="토큰이 없거나 취향 정보가 없으면 인기 작품을 반환합니다.",
    parameters=[RecommendationParams],
    responses={200: RecommendationSerializer(many=True), 400: INVALID},
)
@api_view(["GET"])
def recommendations(request):
    params = RecommendationParams(data=request.query_params)
    params.is_valid(raise_exception=True)
    return Response(recommend(request.user, params.validated_data["limit"]))
