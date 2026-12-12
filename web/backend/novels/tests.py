import gzip
import json
from collections import Counter
from io import StringIO
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import Mock, patch

import requests
from django.conf import settings
from django.core.management import call_command
from django.core.management.base import CommandError
from django.test import SimpleTestCase

from .management.commands.fetch_vndb import FIXTURE


class FetchTests(SimpleTestCase):
    def setUp(self):
        tmp = TemporaryDirectory(dir=settings.BASE_DIR)
        self.addCleanup(tmp.cleanup)
        self.output = Path(tmp.name) / "vndb.json"

    def fetch(self, count):
        call_command("fetch_vndb", count=count, output=self.output, stdout=StringIO())

    def test_bundled_fixture(self):
        with gzip.open(FIXTURE, "rt", encoding="utf-8") as stream:
            data = json.load(stream)
        counts = Counter(item["model"] for item in data)
        self.assertGreaterEqual(counts["novels.visualnovel"], 500)
        self.assertGreater(counts["novels.tag"], 0)
        self.assertGreater(counts["novels.vntag"], 0)

    @patch("requests.Session.post")
    def test_failed_page_never_replaces_fixture(self, post):
        self.output.write_text("previous", encoding="utf-8")
        for failure in [requests.Timeout(), requests.HTTPError(), ValueError()]:
            with self.subTest(error=type(failure)):
                post.side_effect = failure
                with self.assertRaises(CommandError):
                    self.fetch(600)
                self.assertEqual(self.output.read_text(), "previous")

    @patch("requests.Session.post")
    def test_pagination_and_short_result(self, post):
        # 단위 시험의 Kana 응답에서 태그 중복, 연도만 있는 출시일, 평점 미상도 확인한다.
        def response(number, more):
            row = {
                "id": f"v{number}",
                "title": "test",
                "titles": [{"main": True, "title": "시험"}],
                "released": "2001",
                "rating": 85 if number == 1 else None,
                "votecount": 1,
                "length_minutes": None,
                "image": None,
                "tags": [
                    {
                        "id": "g1",
                        "name": "test",
                        "category": "cont",
                        "lie": False,
                        "rating": 2,
                        "spoiler": 1,
                    }
                ],
            }
            result = Mock()
            result.json.return_value = {"results": [row], "more": more}
            return result

        post.side_effect = [response(1, True), response(2, False)]
        self.fetch(2)
        rows = json.loads(self.output.read_text(encoding="utf-8"))
        self.assertEqual(post.call_count, 2)
        self.assertEqual(len([r for r in rows if r["model"] == "novels.tag"]), 1)
        novels = [r["fields"] for r in rows if r["model"] == "novels.visualnovel"]
        self.assertEqual(novels[0]["rating"], 8.5)
        self.assertIsNone(novels[1]["rating"])
        self.assertEqual(novels[1]["released"], "2001")
        post.side_effect = [response(1, False)]
        with self.assertRaises(CommandError):
            self.fetch(2)
        self.assertEqual(json.loads(self.output.read_text(encoding="utf-8")), rows)
