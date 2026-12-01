from unittest import TestCase

from slack_bot.canvas import END_MARKER, MARKER, publish, reference, render
from slack_bot.fixtures import snapshot_from_fixture
from slack_bot.fixtures_http import FixtureHttp
from slack_bot.http import UncertainWrite
from slack_bot.model import BotError, instant
from slack_bot.slack import Slack


class CanvasFixture:
    def __init__(self, sections=None):
        self.sections = dict(sections or {})
        self.calls = []
        self.channel = {
            "id": "CDEMO", "properties": {"canvas": {"file_id": "FDEMO"}},
        }

    def lookup(self, query, options):
        needle = options["data"]["criteria"]["contains_text"]
        return {"ok": True, "sections": [
            {"id": key} for key, value in self.sections.items() if needle in value
        ]}

    def edit(self, query, options):
        change, = options["data"]["changes"]
        self.calls.append(change)
        if change["operation"] == "replace" and change["section_id"] in self.sections:
            key = change["section_id"]
        elif change["operation"] == "insert_at_end" and "section_id" not in change:
            key = "SECTION"
        else:
            raise AssertionError("unexpected canvas change")
        self.sections[key] = change["document_content"]["markdown"]
        raise UncertainWrite("fixture_write_response_lost")

    def slack(self):
        return Slack(FixtureHttp({
            ("GET", "slack.com", "/api/conversations.info"): {"ok": True, "channel": self.channel},
            ("POST", "slack.com", "/api/canvases.sections.lookup"): self.lookup,
            ("POST", "slack.com", "/api/canvases.edit"): self.edit,
        }), "fixture")


class CanvasTests(TestCase):
    def setUp(self):
        self.snapshot, _ = snapshot_from_fixture("demo")
        self.at = instant("2026-12-07T09:17+09:00")
        self.body = render(self.snapshot, self.at, "https://example.test/tasks", "https://example.test/m")

    def test_initialization_requires_opt_in_then_replaces_only_one_section(self):
        existing = {"BEFORE": "기존 안내 앞", "AFTER": "기존 안내 뒤"}
        fixture = CanvasFixture(existing)
        slack = fixture.slack()
        with self.assertRaisesRegex(BotError, "slack_canvas_marker_missing"):
            publish(slack, "CDEMO", self.body, self.at)
        publish(slack, "CDEMO", self.body, self.at, initialize=True)
        for minute in (47, 49):
            at = self.at.replace(minute=minute)
            body = render(self.snapshot, at, "https://example.test/tasks", "https://example.test/m")
            publish(slack, "CDEMO", body, at)
            self.assertIn(reference(at), fixture.sections["SECTION"])
        self.assertEqual({k: fixture.sections[k] for k in existing}, existing)
        self.assertEqual([c["operation"] for c in fixture.calls], ["insert_at_end", "replace", "replace"])

    def test_duplicate_marker_fails_before_write(self):
        fixture = CanvasFixture({"A": MARKER, "B": MARKER})
        with self.assertRaisesRegex(BotError, "slack_canvas_section_ambiguous"):
            publish(fixture.slack(), "CDEMO", self.body, self.at, initialize=True)
        self.assertFalse(fixture.calls)

    def test_split_marker_fails_before_any_replace(self):
        fixture = CanvasFixture({"A": MARKER + "\n" + reference(self.at), "B": END_MARKER})
        with self.assertRaisesRegex(BotError, "slack_canvas_section_split"):
            publish(fixture.slack(), "CDEMO", self.body, self.at, initialize=True)
        self.assertFalse(fixture.calls)

    def test_short_lists_and_schedule_links(self):
        self.assertIn("■■□□□□□□□□ 25%", self.body)
        self.assertIn("□□□□□□□□□□ 0%", self.body)
        self.assertIn("■■■■■■■■■■ 100%", self.body)
        self.assertIn("D-day", self.body)
        self.assertIn("산정 전", self.body)
        self.assertNotIn("\n\n", self.body)
        self.assertIn("[수정은 노션에서](https://example.test/tasks)", self.body)
