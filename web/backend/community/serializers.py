from blossom_api.relations import contains
from django.db.models import Count
from rest_framework import serializers

from .models import Article, Comment


def articles_for(user):
    return (
        Article.objects.select_related("user")
        .annotate(
            like_count=Count("likes", distinct=True),
            comment_count=Count("comments", distinct=True),
            is_liked=contains(user.liked_articles if user.is_authenticated else None),
        )
        .order_by("-created_at", "-pk")
    )


class ArticleListSerializer(serializers.ModelSerializer):
    user = serializers.CharField(source="user.username", read_only=True)
    like_count = serializers.IntegerField(read_only=True, default=0)
    comment_count = serializers.IntegerField(read_only=True, default=0)
    is_liked = serializers.BooleanField(read_only=True, default=False)

    class Meta:
        model = Article
        fields = (
            "id",
            "title",
            "user",
            "category",
            "has_spoiler",
            "like_count",
            "comment_count",
            "is_liked",
            "created_at",
        )


class ArticleSerializer(ArticleListSerializer):
    class Meta(ArticleListSerializer.Meta):
        fields = ArticleListSerializer.Meta.fields + (
            "content",
            "visual_novel",
            "ending_record",
            "updated_at",
        )

    def validate_ending_record(self, value):
        if value and value.user_id != self.context["request"].user.pk:
            raise serializers.ValidationError("본인 엔딩 기록만 첨부할 수 있습니다.")
        return value


class CommentSerializer(serializers.ModelSerializer):
    user = serializers.CharField(source="user.username", read_only=True)

    class Meta:
        model = Comment
        fields = ("id", "user", "content", "created_at")
