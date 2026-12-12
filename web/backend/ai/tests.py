from unittest.mock import patch

from accounts.models import User
from community.models import Article
from django.test import override_settings
from openai import OpenAIError
from rest_framework.test import APITestCase


@override_settings(GMS_BASE_URL="https://example.invalid/v1", GMS_MODEL="test-model")
class SummaryTests(APITestCase):
    def setUp(self):
        user = User.objects.create_user("reader")
        self.client.force_authenticate(user)
        article = Article.objects.create(
            user=user, title="후기", category="review", content="결말"
        )
        self.path = f"/api/v1/ai/articles/{article.pk}/summary/"

    @override_settings(GMS_API_KEY="")
    @patch("ai.views.OpenAI")
    def test_unconfigured(self, client):
        self.assertEqual(self.client.post(self.path).status_code, 503)
        client.assert_not_called()

    @override_settings(GMS_API_KEY="test")
    @patch("ai.views.OpenAI")
    def test_summary_and_provider_failures(self, client):
        create = client.return_value.__enter__.return_value.chat.completions.create
        message = create.return_value.choices[0].message
        message.content = '{"summary": "감상", "has_spoiler": true}'
        self.assertEqual(
            self.client.post(self.path).data, {"summary": "감상", "has_spoiler": True}
        )
        message.content = '{"summary": "잘못된 응답", "has_spoiler": "false"}'
        self.assertEqual(self.client.post(self.path).status_code, 502)
        create.side_effect = OpenAIError("서비스 오류")
        self.assertEqual(self.client.post(self.path).status_code, 502)
