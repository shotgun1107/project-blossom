from novels.models import Tag, VisualNovel, VNTag
from rest_framework.test import APITestCase


class PlayerJourneyTests(APITestCase):
    def test_signup_to_logout(self):
        tag = Tag.objects.create(vndb_id="g1", name="Mystery", category="cont")
        for i, title in enumerate(["첫 작품", "다음 작품"], start=1):
            novel = VisualNovel.objects.create(
                vndb_id=f"v{i}", title=title, original_title=title, votecount=2
            )
            VNTag.objects.create(visual_novel=novel, tag=tag, score=2, spoiler=0)

        def post(path, payload=None, status=200):
            response = self.client.post(f"/api/v1/{path}/", payload, format="json")
            self.assertEqual(response.status_code, status, path)
            return response.json()

        password = "Flow-test-932!"
        signup = post(
            "accounts/signup",
            {
                "username": "reader",
                "nickname": "독자",
                "password1": password,
                "password2": password,
            },
            201,
        )
        self.assertTrue(signup["key"])
        login = post("accounts/login", {"username": "reader", "password": password})
        self.client.credentials(HTTP_AUTHORIZATION=f"Token {login['key']}")

        results = self.client.get("/api/v1/novels/", {"q": "첫", "tag": "g1"}).json()
        self.assertEqual(results["count"], 1)
        novel_id = results["results"][0]["id"]
        self.assertTrue(post(f"novels/{novel_id}/wish")["is_wished"])
        article = post(
            "articles",
            {
                "title": "첫 감상",
                "content": "단서를 찾았다.",
                "category": "review",
                "visual_novel": novel_id,
                "has_spoiler": True,
            },
            201,
        )
        self.assertEqual(article["user"], "reader")
        path = f"articles/{article['id']}"
        comment = post(f"{path}/comments", {"content": "두 번째 단서"}, 201)
        self.assertEqual(comment["user"], "reader")
        self.assertTrue(post(f"{path}/like")["is_liked"])
        detail = self.client.get(f"/api/v1/{path}/").json()
        self.assertEqual((detail["like_count"], detail["comment_count"]), (1, 1))

        # 두 작품 모두 인기 추천 최소 투표 수 미만이므로 개인 추천만 성공한다.
        picks = self.client.get("/api/v1/recommendations/", {"limit": 1}).json()
        self.assertEqual([item["novel"]["title"] for item in picks], ["다음 작품"])
        self.assertEqual(picks[0]["score"], 1.0)
        self.assertEqual(picks[0]["reasons"], ["Mystery"])
        # ending-code.md의 예시 코드
        code = "PB1-8f6ee3abd92a681549e0bba0221b3e75"
        ending = post("endings", {"ending_code": code}, 201)
        self.assertEqual(self.client.get("/api/v1/endings/").json(), [ending])
        post("accounts/logout")
        self.assertEqual(self.client.get("/api/v1/endings/").status_code, 401)
