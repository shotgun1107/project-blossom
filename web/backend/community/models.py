from django.conf import settings
from django.db import models


class Article(models.Model):
    class Category(models.TextChoices):
        REVIEW = "review", "감상"
        GUIDE = "guide", "공략"
        ENDING = "ending", "엔딩 공유"
        FREE = "free", "자유"

    user = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="articles"
    )
    visual_novel = models.ForeignKey(
        "novels.VisualNovel",
        on_delete=models.SET_NULL,
        null=True,
        related_name="articles",
    )
    ending_record = models.ForeignKey(
        "endings.EndingRecord", on_delete=models.SET_NULL, null=True
    )
    category = models.CharField(max_length=10, choices=Category.choices)
    title = models.CharField(max_length=200)
    content = models.TextField()
    has_spoiler = models.BooleanField(default=False)
    likes = models.ManyToManyField(
        settings.AUTH_USER_MODEL, related_name="liked_articles"
    )
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)


class Comment(models.Model):
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE)
    article = models.ForeignKey(
        Article, on_delete=models.CASCADE, related_name="comments"
    )
    content = models.TextField()
    created_at = models.DateTimeField(auto_now_add=True)
