from blossom_api.relations import toggle
from blossom_api.schema import INVALID, NOT_FOUND, UNAUTHORIZED
from community.serializers import ArticleListSerializer, articles_for
from django.db.models import Q
from django.shortcuts import get_object_or_404
from drf_spectacular.utils import OpenApiParameter, extend_schema, inline_serializer
from recommendations.service import recommend
from rest_framework import generics, serializers
from rest_framework.decorators import api_view
from rest_framework.response import Response

from .models import VisualNovel
from .serializers import (
    NovelDetailSerializer,
    NovelSerializer,
    novels_for,
    visible_tags,
)

ORDER_FIELDS = ("title", "released", "rating", "votecount")


@extend_schema(
    summary="작품 검색",
    parameters=[
        OpenApiParameter("q", description="제목 또는 원제 일부"),
        OpenApiParameter("tag", description="태그 이름 또는 VNDB ID (예: g51)"),
        OpenApiParameter(
            "ordering",
            default="-rating",
            enum=[prefix + field for field in ORDER_FIELDS for prefix in ("", "-")],
        ),
    ],
    responses={200: NovelSerializer(many=True), 400: INVALID, 404: NOT_FOUND},
)
class Novels(generics.ListAPIView):
    serializer_class = NovelSerializer

    def get_queryset(self):
        params = self.request.query_params
        rows = novels_for(self.request.user)
        if query := params.get("q"):
            rows = rows.filter(
                Q(title__icontains=query) | Q(original_title__icontains=query)
            )
        if tag := params.get("tag"):
            matches = visible_tags().filter(
                Q(tag__vndb_id=tag) | Q(tag__name__iexact=tag)
            )
            rows = rows.filter(pk__in=matches.values("visual_novel_id"))
        order = params.get("ordering") or "-rating"
        if order.removeprefix("-") not in ORDER_FIELDS:
            raise serializers.ValidationError(
                {"ordering": "지원하지 않는 정렬 기준입니다."}
            )
        return rows.order_by(order, "pk")


@extend_schema(
    summary="작품 상세와 관련 글·비슷한 작품 조회",
    responses={200: NovelDetailSerializer, 404: NOT_FOUND},
)
@api_view(["GET"])
def novel_detail(request, pk):
    novel = get_object_or_404(novels_for(request.user), pk=pk)
    articles = articles_for(request.user).filter(visual_novel=novel)[:20]
    return Response(
        {
            **NovelSerializer(novel).data,
            "description": novel.description,
            "articles": ArticleListSerializer(articles, many=True).data,
            "similar": recommend(request.user, 6, similar_to=novel.pk),
        }
    )


@extend_schema(
    summary="작품 찜 또는 취소",
    request=None,
    responses={
        200: inline_serializer(
            "Wish", fields={"is_wished": serializers.BooleanField()}
        ),
        401: UNAUTHORIZED,
        404: NOT_FOUND,
    },
)
@api_view(["POST"])
def wish(request, pk):
    novel = get_object_or_404(VisualNovel, pk=pk)
    return Response({"is_wished": toggle(request.user.wishlist, novel)})
