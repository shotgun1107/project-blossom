from blossom_api.relations import toggle
from blossom_api.schema import FORBIDDEN, INVALID, NOT_FOUND, UNAUTHORIZED
from django.db.models import Q
from django.shortcuts import get_object_or_404
from django.utils.functional import cached_property
from drf_spectacular.utils import (
    OpenApiParameter,
    extend_schema,
    extend_schema_view,
    inline_serializer,
)
from novels.models import VisualNovel
from rest_framework import generics, permissions, serializers
from rest_framework.decorators import api_view
from rest_framework.response import Response

from .models import Article, Comment
from .serializers import (
    ArticleListSerializer,
    ArticleSerializer,
    CommentSerializer,
    articles_for,
)


class AuthorOrReadOnly(permissions.IsAuthenticatedOrReadOnly):
    def has_object_permission(self, request, view, obj):
        return (
            request.method in permissions.SAFE_METHODS or obj.user_id == request.user.pk
        )


@extend_schema_view(
    get=extend_schema(
        summary="최신 게시글 조회",
        parameters=[
            OpenApiParameter("q", description="제목 또는 본문 일부"),
            OpenApiParameter("category", enum=Article.Category.values),
            OpenApiParameter("visual_novel", int, description="관련 작품 ID"),
        ],
        responses={200: ArticleListSerializer(many=True), 404: NOT_FOUND},
    ),
    post=extend_schema(
        summary="게시글 작성",
        description="작품과 본인 엔딩 기록을 선택적으로 첨부할 수 있습니다.",
        responses={201: ArticleSerializer, 400: INVALID, 401: UNAUTHORIZED},
    ),
)
class Articles(generics.ListCreateAPIView):
    def get_serializer_class(self):
        return (
            ArticleSerializer
            if self.request.method == "POST"
            else ArticleListSerializer
        )

    def get_queryset(self):
        params = self.request.query_params
        rows = articles_for(self.request.user)
        if category := params.get("category"):
            rows = rows.filter(category=category)
        if query := params.get("q"):
            rows = rows.filter(Q(title__icontains=query) | Q(content__icontains=query))
        if novel := params.get("visual_novel"):
            rows = rows.filter(
                visual_novel=generics.get_object_or_404(VisualNovel, pk=novel)
            )
        return rows

    def perform_create(self, serializer):
        serializer.save(user=self.request.user)


@extend_schema_view(
    get=extend_schema(
        summary="게시글 상세 조회",
        auth=[{"tokenAuth": []}, {}],
        responses={200: ArticleSerializer, 404: NOT_FOUND},
    ),
    put=extend_schema(
        summary="작성한 게시글 수정",
        responses={
            200: ArticleSerializer,
            400: INVALID,
            401: UNAUTHORIZED,
            403: FORBIDDEN,
            404: NOT_FOUND,
        },
    ),
    delete=extend_schema(
        summary="작성한 게시글 삭제",
        responses={204: None, 401: UNAUTHORIZED, 403: FORBIDDEN, 404: NOT_FOUND},
    ),
)
class ArticleDetail(generics.RetrieveUpdateDestroyAPIView):
    serializer_class = ArticleSerializer
    permission_classes = [AuthorOrReadOnly]
    http_method_names = ["get", "put", "delete", "head", "options"]

    def get_queryset(self):
        return articles_for(self.request.user)


@extend_schema_view(
    get=extend_schema(
        summary="게시글 댓글 조회",
        responses={200: CommentSerializer(many=True), 404: NOT_FOUND},
    ),
    post=extend_schema(
        summary="댓글 작성",
        responses={
            201: CommentSerializer,
            400: INVALID,
            401: UNAUTHORIZED,
            404: NOT_FOUND,
        },
    ),
)
class Comments(generics.ListCreateAPIView):
    serializer_class = CommentSerializer
    pagination_class = None

    @cached_property
    def article(self):
        return get_object_or_404(Article, pk=self.kwargs["pk"])

    def get_queryset(self):
        return self.article.comments.select_related("user").order_by("created_at", "pk")

    def perform_create(self, serializer):
        serializer.save(user=self.request.user, article=self.article)


@extend_schema(
    summary="작성한 댓글 삭제",
    responses={204: None, 401: UNAUTHORIZED, 403: FORBIDDEN, 404: NOT_FOUND},
)
class CommentDelete(generics.DestroyAPIView):
    permission_classes = [AuthorOrReadOnly]
    queryset = Comment.objects.all()
    serializer_class = CommentSerializer


@extend_schema(
    summary="게시글 좋아요 또는 취소",
    request=None,
    responses={
        200: inline_serializer(
            "Like",
            fields={
                "is_liked": serializers.BooleanField(),
                "like_count": serializers.IntegerField(),
            },
        ),
        401: UNAUTHORIZED,
        404: NOT_FOUND,
    },
)
@api_view(["POST"])
def like(request, pk):
    article = get_object_or_404(Article, pk=pk)
    liked = toggle(article.likes, request.user)
    return Response({"is_liked": liked, "like_count": article.likes.count()})
