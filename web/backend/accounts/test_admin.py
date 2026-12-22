from community.models import Article, Comment
from django.test import TestCase

from .models import User


class AdminTests(TestCase):
    def setUp(self):
        self.member = User.objects.create_user("reader", nickname="독자")
        self.article = Article.objects.create(
            user=self.member, title="광고", category="free", content="본문"
        )
        self.comment = Comment.objects.create(
            user=self.member, article=self.article, content="댓글"
        )

    def test_members_cannot_open_admin(self):
        self.client.force_login(self.member)
        response = self.client.get("/admin/community/article/")
        self.assertRedirects(response, "/admin/login/?next=/admin/community/article/")

    def test_admin_manages_members_and_posts(self):
        self.client.force_login(User.objects.create_superuser("admin"))
        for path, pk, text in (
            ("accounts/user", self.member.pk, "독자"),
            ("community/article", self.article.pk, "광고"),
            ("community/comment", self.comment.pk, "댓글"),
        ):
            with self.subTest(path):
                self.assertContains(self.client.get(f"/admin/{path}/"), text)
                page = self.client.get(f"/admin/{path}/{pk}/change/")
                self.assertContains(page, text)

        article = f"/admin/community/article/{self.article.pk}/"
        edited = {"category": "free", "title": "광고", "content": "본문"}
        self.client.post(f"{article}change/", {**edited, "has_spoiler": "on"})
        self.article.refresh_from_db()
        self.assertTrue(self.article.has_spoiler)
        self.assertEqual(self.article.user, self.member)
        self.client.post(f"{article}delete/", {"post": "yes"})
        self.assertFalse(Article.objects.exists())
        self.assertFalse(Comment.objects.exists())
