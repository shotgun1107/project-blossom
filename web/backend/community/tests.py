from accounts.models import User
from endings.models import EndingRecord
from novels.models import VisualNovel
from rest_framework.test import APITestCase

from .models import Article


class CommunityTests(APITestCase):
    path = "/api/v1/articles/"

    @classmethod
    def setUpTestData(cls):
        cls.writer = User.objects.create_user("writer")
        cls.other = User.objects.create_user("reader")
        cls.novel = VisualNovel.objects.create(vndb_id="v1", title="작품", votecount=10)

    def setUp(self):
        self.client.force_authenticate(self.writer)
        self.body = {
            "title": "감상",
            "category": "review",
            "content": "마지막 장",
            "has_spoiler": True,
            "visual_novel": self.novel.pk,
        }

    def test_create_edit_delete_and_author(self):
        result = self.client.post(
            self.path, {**self.body, "user": self.other.pk}, format="json"
        )
        self.assertEqual(result.status_code, 201, result.data)
        url = f"{self.path}{result.data['id']}/"
        self.assertEqual(result.data["user"], self.writer.username)
        changed = {**self.body, "title": "수정"}
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.put(url, changed, format="json").status_code, 403)
        self.assertEqual(self.client.delete(url).status_code, 403)
        self.client.force_authenticate(self.writer)
        self.assertEqual(self.client.put(url, changed, format="json").status_code, 200)
        self.client.force_authenticate(None)
        self.assertEqual(self.client.get(url).data["title"], "수정")
        self.assertEqual(
            self.client.get(f"/api/v1/novels/{self.novel.pk}/").data["articles"][0][
                "title"
            ],
            "수정",
        )
        self.client.force_authenticate(self.writer)
        self.assertEqual(self.client.delete(url).status_code, 204)
        self.assertEqual(self.client.get(url).status_code, 404)

    def test_comments_likes_and_counts(self):
        article = Article.objects.create(
            user=self.writer, title="첫 글", category="free", content="본문"
        )
        url = f"{self.path}{article.pk}/"
        self.client.post(url + "like/")
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.post(url + "like/").data["like_count"], 2)
        comments = url + "comments/"
        for content in ("가", "나"):
            self.assertEqual(
                self.client.post(comments, {"content": content}).status_code, 201
            )
        self.assertEqual(self.client.get(url).data["comment_count"], 2)
        self.assertEqual(self.client.get(url).data["like_count"], 2)
        self.assertFalse(self.client.post(url + "like/").data["is_liked"])
        self.client.force_authenticate(None)
        comment = self.client.get(comments).data[0]
        self.assertEqual(comment["user"], "reader")
        delete = f"/api/v1/comments/{comment['id']}/"
        self.client.force_authenticate(self.writer)
        self.assertEqual(self.client.delete(delete).status_code, 403)
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.delete(delete).status_code, 204)
        self.assertEqual(len(self.client.get(comments).data), 1)

    def test_filters_paging_and_spoiler(self):
        for i in range(21):
            self.client.post(
                self.path, {**self.body, "title": f"감상 {i}"}, format="json"
            )
        self.client.post(self.path, {**self.body, "category": "guide"}, format="json")
        self.client.force_authenticate(None)
        page = self.client.get(self.path, {"category": "review", "q": "감상"}).data
        self.assertEqual(page["count"], 21)
        self.assertEqual(len(page["results"]), 20)
        first = page["results"][0]
        self.assertEqual(first["title"], "감상 20")
        self.assertTrue(first["has_spoiler"])
        self.assertNotIn("content", first)

    def test_endings_are_private_and_user_scoped(self):
        path = "/api/v1/endings/"
        data = {
            # ending-code.md의 예시 코드
            "ending_code": "PB1-8f6ee3abd92a681549e0bba0221b3e75",
            "ending_name": "임의 이름",
            "user": self.other.pk,
        }
        code = data["ending_code"]
        for bad in ("TEST-01", code[4:], code[:-1], code + "0", code.upper()):
            with self.subTest(bad):
                response = self.client.post(path, {"ending_code": bad})
                self.assertEqual(response.status_code, 400)
        record = self.client.post(path, data)
        self.assertEqual(record.status_code, 201, record.data)
        self.assertIsNone(record.data["ending_name"])
        self.assertEqual(EndingRecord.objects.get().user, self.writer)
        self.assertEqual(self.client.post(path, data).status_code, 400)
        payload = {**self.body, "ending_record": record.data["id"]}
        self.assertEqual(
            self.client.post(self.path, payload, format="json").status_code, 201
        )
        self.client.force_authenticate(self.other)
        self.assertEqual(self.client.get(path).data, [])
        self.assertEqual(
            self.client.post(self.path, payload, format="json").status_code, 400
        )
        self.assertEqual(self.client.post(path, data).status_code, 201)
