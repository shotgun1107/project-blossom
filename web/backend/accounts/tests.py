from rest_framework.test import APITestCase

from .models import User


class AccountTests(APITestCase):
    def test_signup_login_logout(self):
        password = "example-test-505!"
        credentials = {"username": "reader", "password": password}
        signup = {
            "username": "reader",
            "nickname": "독자",
            "password1": password,
            "password2": password,
        }
        response = self.client.post("/api/v1/accounts/signup/", signup, format="json")
        self.assertEqual(response.status_code, 201, response.data)
        self.assertTrue(response.data["key"])
        self.assertNotIn("sessionid", response.cookies)
        self.assertTrue(User.objects.get().check_password(password))
        self.assertEqual(
            self.client.post("/api/v1/accounts/signup/", signup).status_code, 400
        )
        profile = self.client.get("/api/v1/accounts/reader/").data
        self.assertEqual(profile["nickname"], "독자")
        self.assertNotIn("email", profile)
        self.assertNotIn("password", profile)

        login = self.client.post("/api/v1/accounts/login/", credentials)
        self.assertEqual(login.status_code, 200)
        self.assertNotIn("sessionid", login.cookies)
        self.client.credentials(HTTP_AUTHORIZATION=f"Token {login.data['key']}")
        self.assertEqual(self.client.get("/api/v1/endings/").status_code, 200)
        self.assertEqual(self.client.post("/api/v1/accounts/logout/").status_code, 200)
        self.assertEqual(self.client.get("/api/v1/endings/").status_code, 401)

    def test_private_routes_require_token(self):
        for path in (
            "accounts/logout",
            "accounts/reader/follow",
            "articles",
            "articles/1/like",
            "articles/1/comments",
            "novels/1/wish",
            "endings",
            "ai/articles/1/summary",
        ):
            with self.subTest(path=path):
                self.assertEqual(self.client.post(f"/api/v1/{path}/").status_code, 401)
        self.assertEqual(self.client.get("/api/v1/endings/").status_code, 401)

    def test_follow_is_directional(self):
        reader = User.objects.create_user("reader")
        User.objects.create_user("author")
        self.client.force_authenticate(reader)
        path = "/api/v1/accounts/author/"
        self.assertEqual(
            self.client.post("/api/v1/accounts/reader/follow/").status_code, 400
        )
        self.assertTrue(self.client.post(path + "follow/").data["is_following"])
        profile = self.client.get(path).data
        self.assertEqual(profile["followers"], ["reader"])
        self.assertEqual(profile["followings"], [])
        self.assertFalse(self.client.post(path + "follow/").data["is_following"])
