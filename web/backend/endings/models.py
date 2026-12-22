from django.conf import settings
from django.db import models


class EndingRecord(models.Model):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="endings"
    )
    ending_code = models.CharField(max_length=100)
    ending_name = models.CharField(max_length=100, null=True)
    route = models.CharField(max_length=100, null=True)
    chapter = models.PositiveSmallIntegerField(null=True)
    reached_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        constraints = [
            models.UniqueConstraint(
                fields=["user", "ending_code"], name="unique_user_ending"
            ),
        ]
