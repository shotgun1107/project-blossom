from rest_framework import serializers
from rest_framework.decorators import api_view
from rest_framework.response import Response

from .service import recommend


class RecommendationParams(serializers.Serializer):
    limit = serializers.IntegerField(min_value=1, max_value=50, default=10)


@api_view(["GET"])
def recommendations(request):
    params = RecommendationParams(data=request.query_params)
    params.is_valid(raise_exception=True)
    return Response(recommend(request.user, params.validated_data["limit"]))
