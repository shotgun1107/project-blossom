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

    @staticmethod
    def kana_page(number, more=False):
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
                },
                {
                    "id": "g235",
                    "name": "No Sexual Content",
                    "category": "tech",
                    "lie": False,
                    "rating": 2,
                    "spoiler": 0,
                },
            ],
        }
        result = Mock()
        result.json.return_value = {"results": [row], "more": more}
        return result

    @patch("requests.Session.post")
    def test_requires_all_ages_and_excludes_mixed_releases(self, post):
        post.return_value = self.kana_page(1)
        self.fetch(1)
        filters = post.call_args.kwargs["json"]["filters"]
        self.assertEqual(filters[0], "and")
        self.assertIn(["dtag", "=", "g235"], filters)
        self.assertIn(
            [
                "release",
                "=",
                [
                    "and",
                    ["official", "=", 1],
                    ["rtype", "=", "complete"],
                    ["patch", "!=", 1],
                    ["minage", "=", 0],
                ],
            ],
            filters,
        )
        # 단일 전체이용가 판본만 통과시키면 별도 성인판·패치가 있는 작품도 섞인다.
        self.assertIn(
            [
                "release",
                "!=",
                ["or", ["minage", "=", None], ["minage", ">", 0], ["has_ero", "=", 1]],
            ],
            filters,
        )

    @patch("requests.Session.post")
    def test_excluded_works_are_replaced_by_later_pages(self, post):
        pages = [self.kana_page(i, more=True) for i in range(1, 9)]
        rows = [page.json.return_value["results"][0] for page in pages]
        rows[0]["tags"][0]["category"] = "ero"
        rows[1]["image"] = {
            "sexual": 0.1,
            "violence": 0,
            "url": "https://example.org/test",
        }
        rows[2]["tags"] = rows[2]["tags"][:1]
        rows[3]["tags"][1]["lie"] = True
        for row, tag_id in zip(rows[4:], ("g1274", "g499", "g646", "g161")):
            row["tags"][0]["id"] = tag_id
        post.side_effect = [*pages, self.kana_page(9)]
        self.fetch(1)
        output = json.loads(self.output.read_text(encoding="utf-8"))
        self.assertEqual(
            [
                row["fields"]["vndb_id"]
                for row in output
                if row["model"] == "novels.visualnovel"
            ],
            ["v9"],
        )
        self.assertEqual(
            [
                row["fields"]["vndb_id"]
                for row in output
                if row["model"] == "novels.tag"
            ],
            ["g1"],
        )
        self.assertEqual(
            [call.kwargs["json"]["page"] for call in post.call_args_list],
            list(range(1, 10)),
        )

    @patch("requests.Session.post")
    def test_selection_shortfall_preserves_previous_fixture(self, post):
        self.output.write_bytes(b"previous")
        post.return_value = self.kana_page(1)
        post.return_value.json.return_value["results"][0]["tags"] = []
        with self.assertRaises(CommandError):
            self.fetch(1)
        self.assertEqual(self.output.read_bytes(), b"previous")

    def test_bundled_catalog_excludes_restricted_and_selection_tags(self):
        with gzip.open(FIXTURE, "rt", encoding="utf-8") as stream:
            data = json.load(stream)
        books = [
            item["fields"]["vndb_id"]
            for item in data
            if item["model"] == "novels.visualnovel"
        ]
        self.assertEqual(len(books), 600)
        self.assertEqual(len(set(books)), 600)
        for item in data:
            if item["model"] == "novels.tag":
                tag = item["fields"]
                self.assertNotEqual(tag["category"], "ero")
                self.assertNotIn(
                    tag["vndb_id"], {"g235", "g1274", "g499", "g646", "g161"}
                )

    @patch("requests.Session.post")
    def test_invalid_tag_keeps_previous_fixture(self, post):
        self.output = self.output.with_suffix(".json.gz")
        previous = FIXTURE.read_bytes()
        for case in ("rating", "spoiler", "name", "category", "duplicate"):
            with self.subTest(case=case):
                self.output.write_bytes(previous)
                last = self.kana_page(2)
                tags = last.json.return_value["results"][0]["tags"]
                tags[0]["id"] = "g2"
                if case == "duplicate":
                    tags.append({**tags[0], "rating": 1})
                else:
                    tags[0][case] = None
                post.side_effect = [self.kana_page(1, more=True), last]
                with self.assertRaises(CommandError):
                    self.fetch(2)
                self.assertEqual(self.output.read_bytes(), previous)

    @patch("requests.Session.post")
    def test_invalid_novel_keeps_previous_fixture(self, post):
        self.output.write_bytes(b"previous")
        for field in ("title", "votecount", "original_title"):
            with self.subTest(field=field):
                page = self.kana_page(1)
                novel = page.json.return_value["results"][0]
                if field == "original_title":
                    novel["titles"][0]["title"] = None
                else:
                    novel[field] = None
                post.return_value = page
                with self.assertRaises(CommandError):
                    self.fetch(1)
                self.assertEqual(self.output.read_bytes(), b"previous")

    @patch("requests.Session.post")
    def test_pagination_and_short_result(self, post):
        post.side_effect = [self.kana_page(1, more=True), self.kana_page(2)]
        self.fetch(2)
        rows = json.loads(self.output.read_text(encoding="utf-8"))
        self.assertEqual(post.call_count, 2)
        self.assertEqual(len([r for r in rows if r["model"] == "novels.tag"]), 1)
        self.assertEqual(len([r for r in rows if r["model"] == "novels.vntag"]), 2)
        novels = [r["fields"] for r in rows if r["model"] == "novels.visualnovel"]
        self.assertEqual(novels[0]["rating"], 8.5)
        self.assertIsNone(novels[1]["rating"])
        self.assertEqual(novels[1]["released"], "2001")
        post.side_effect = [self.kana_page(1)]
        with self.assertRaises(CommandError):
            self.fetch(2)
        self.assertEqual(json.loads(self.output.read_text(encoding="utf-8")), rows)
