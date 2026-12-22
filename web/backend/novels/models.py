from django.db import models


class Tag(models.Model):
    vndb_id = models.CharField(max_length=20, unique=True)
    name = models.CharField(max_length=200)
    category = models.CharField(max_length=8)


class VisualNovel(models.Model):
    vndb_id = models.CharField(max_length=20, unique=True)
    title = models.CharField(max_length=500)
    original_title = models.CharField(max_length=500)
    # VNDB는 연도, 연월, TBA만 아는 경우도 있어 원래 정밀도를 보존한다.
    released = models.CharField(max_length=10, null=True)
    rating = models.FloatField(null=True)
    votecount = models.PositiveIntegerField()
    length_minutes = models.PositiveIntegerField(null=True)
    image_url = models.URLField(null=True)
    description = models.TextField(null=True)
    tags = models.ManyToManyField(Tag, through="VNTag")


class VNTag(models.Model):
    visual_novel = models.ForeignKey(VisualNovel, on_delete=models.CASCADE)
    tag = models.ForeignKey(Tag, on_delete=models.CASCADE)
    score = models.FloatField()
    spoiler = models.PositiveSmallIntegerField()

    class Meta:
        constraints = [
            models.UniqueConstraint(
                fields=["visual_novel", "tag"], name="unique_vn_tag"
            ),
        ]
