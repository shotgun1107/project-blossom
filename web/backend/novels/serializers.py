from blossom_api.relations import contains
from community.serializers import ArticleListSerializer
from django.db.models import Prefetch
from rest_framework import serializers

from .models import VisualNovel, VNTag


def visible_tags():
    return VNTag.objects.filter(spoiler=0).exclude(tag__category="ero")


def novels_for(user):
    tags = visible_tags().select_related("tag").order_by("-score", "tag_id")
    return VisualNovel.objects.annotate(
        is_wished=contains(user.wishlist if user.is_authenticated else None),
    ).prefetch_related(Prefetch("vntag_set", queryset=tags, to_attr="public_tags"))


class NovelSerializer(serializers.ModelSerializer):
    tags = serializers.SerializerMethodField()
    is_wished = serializers.BooleanField(read_only=True)

    class Meta:
        model = VisualNovel
        fields = (
            "id",
            "vndb_id",
            "title",
            "original_title",
            "released",
            "rating",
            "votecount",
            "length_minutes",
            "image_url",
            "tags",
            "is_wished",
        )

    def get_tags(self, obj) -> list[str]:
        return [link.tag.name for link in obj.public_tags]


class RecommendationSerializer(serializers.Serializer):
    novel = NovelSerializer()
    score = serializers.FloatField(
        allow_null=True, help_text="코사인 유사도. 인기 추천은 null입니다."
    )
    reasons = serializers.ListField(child=serializers.CharField(), max_length=3)


class NovelDetailSerializer(NovelSerializer):
    articles = ArticleListSerializer(many=True)
    similar = RecommendationSerializer(many=True)

    class Meta(NovelSerializer.Meta):
        fields = NovelSerializer.Meta.fields + ("description", "articles", "similar")
