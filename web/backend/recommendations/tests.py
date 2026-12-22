from accounts.models import User
from community.models import Article
from django.test import override_settings
from novels.models import Tag, VisualNovel, VNTag
from rest_framework.test import APITestCase


class RecommendationTests(APITestCase):
    path = "/api/v1/recommendations/"

    @classmethod
    def setUpTestData(cls):
        cls.user = User.objects.create_user("reader")
        mystery = Tag.objects.create(vndb_id="g1", name="Mystery", category="cont")
        loop = Tag.objects.create(vndb_id="g2", name="Time Loop", category="cont")
        hidden = Tag.objects.create(vndb_id="g3", name="Finale", category="cont")

        def novel(number, rating, x, y, votes=200):
            row = VisualNovel.objects.create(
                vndb_id=f"v{number}",
                title=f"작품 {number}",
                original_title=f"Novel {number}",
                rating=rating,
                votecount=votes,
            )
            for tag, score in ((mystery, x), (loop, y), (hidden, 3)):
                if score:
                    VNTag.objects.create(
                        visual_novel=row,
                        tag=tag,
                        score=score,
                        spoiler=int(tag == hidden),
                    )
            return row

        cls.seed = novel(1, 7, 2, 0)
        cls.match = novel(2, 8, 1, 0)
        cls.both = novel(3, 8, 2, 2)
        cls.popular = novel(4, 9, 0, 2)
        cls.few_votes = novel(5, 10, 0, 1, votes=2)

    def test_public_and_cold_start(self):
        for user in [None, self.user]:
            self.client.force_authenticate(user)
            result = self.client.get(self.path, {"limit": 1}).data
            self.assertEqual(len(result), 1)
            self.assertEqual(result[0]["novel"]["id"], self.popular.pk)
            self.assertIsNone(result[0]["score"])
        self.assertEqual(self.client.get(self.path, {"limit": -1}).status_code, 400)

    def test_cosine_excludes_seen_and_uses_likes(self):
        self.client.force_authenticate(self.user)
        self.user.wishlist.add(self.seed)
        matches = self.client.get(self.path).data
        self.assertEqual(
            [m["novel"]["id"] for m in matches], [self.match.pk, self.both.pk]
        )
        self.assertEqual(matches[0]["score"], 1)
        self.assertEqual(matches[0]["reasons"], ["Mystery"])
        self.assertAlmostEqual(matches[1]["score"], 2**-0.5, places=5)
        article = Article.objects.create(
            user=self.user,
            visual_novel=self.popular,
            category="free",
            title="글",
            content="본문",
        )
        article.likes.add(self.user)
        matches = self.client.get(self.path).data
        self.assertEqual(matches[0]["novel"]["id"], self.both.pk)
        self.assertCountEqual(matches[0]["reasons"], ["Time Loop", "Mystery"])
        self.assertNotIn(self.popular.pk, [m["novel"]["id"] for m in matches])

    @override_settings(ENDING_TAGS={"TEST": ["g1"]})
    def test_mapped_ending_contributes(self):
        self.user.endings.create(ending_code="TEST")
        self.client.force_authenticate(self.user)
        result = self.client.get(self.path).data
        self.assertEqual(result[0]["novel"]["id"], self.match.pk)
        self.assertEqual(result[0]["reasons"], ["Mystery"])

    def test_search_tag_order_and_wish(self):
        path = "/api/v1/novels/"
        for tag in ("g1", "Mystery"):
            page = self.client.get(
                path, {"q": "novel", "tag": tag, "ordering": "-rating"}
            ).data
            self.assertEqual(page["count"], 3)
            self.assertEqual(page["results"][-1]["tags"], ["Mystery"])
        self.assertEqual(self.client.get(path, {"tag": "g3"}).data["count"], 0)
        self.assertEqual(
            self.client.get(path, {"ordering": "unknown"}).status_code, 400
        )
        self.client.force_authenticate(self.user)
        url = f"{path}{self.seed.pk}/"
        self.assertTrue(self.client.post(url + "wish/").data["is_wished"])
        detail = self.client.get(url).data
        self.assertTrue(detail["is_wished"])
        self.assertEqual(detail["similar"][0]["novel"]["id"], self.match.pk)
        self.assertEqual(
            self.client.get("/api/v1/accounts/reader/").data["wishlist"][0]["id"],
            self.seed.pk,
        )
        self.assertFalse(self.client.post(url + "wish/").data["is_wished"])
