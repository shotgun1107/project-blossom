from django.contrib import admin

from .models import Article, Comment


class ModerationAdmin(admin.ModelAdmin):
    """관리자는 회원 이름으로 새 글을 쓰지 않고 이미 있는 글만 고치거나 지운다."""

    list_select_related = ("user",)

    def has_add_permission(self, request):
        return False


@admin.register(Article)
class ArticleAdmin(ModerationAdmin):
    fields = ("user", "category", "title", "content", "has_spoiler")
    readonly_fields = ("user",)
    list_display = ("title", "user", "category", "has_spoiler", "created_at")
    list_filter = ("category", "has_spoiler")
    search_fields = ("title", "content", "user__username")


@admin.register(Comment)
class CommentAdmin(ModerationAdmin):
    fields = ("user", "article", "content")
    readonly_fields = ("user", "article")
    list_display = ("content", "user", "article_id", "created_at")
    search_fields = ("content", "user__username")
