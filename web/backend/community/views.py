from blossom_api.relations import toggle
from django.db.models import Q
from django.shortcuts import get_object_or_404
from django.utils.functional import cached_property
from novels.models import VisualNovel
from rest_framework import generics, permissions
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


class ArticleDetail(generics.RetrieveUpdateDestroyAPIView):
    serializer_class = ArticleSerializer
    permission_classes = [AuthorOrReadOnly]
    http_method_names = ["get", "put", "delete", "head", "options"]

    def get_queryset(self):
        return articles_for(self.request.user)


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


class CommentDelete(generics.DestroyAPIView):
    permission_classes = [AuthorOrReadOnly]
    queryset = Comment.objects.all()
    serializer_class = CommentSerializer


@api_view(["POST"])
def like(request, pk):
    article = get_object_or_404(Article, pk=pk)
    liked = toggle(article.likes, request.user)
    return Response({"is_liked": liked, "like_count": article.likes.count()})
