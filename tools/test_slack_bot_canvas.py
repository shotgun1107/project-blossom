import os
from contextlib import redirect_stdout
from html import escape
from io import StringIO
from unittest import TestCase
from unittest.mock import patch

from slack_bot import __main__ as cli
from slack_bot.canvas import END_MARKER, MARKER, publish, reference, render
from slack_bot.fixtures import snapshot_from_fixture
from slack_bot.fixtures_http import FixtureHttp
from slack_bot.http import UncertainWrite
from slack_bot.model import BotError, instant
from slack_bot.slack import Slack

TARGET = "FTARGET"


class CanvasFixture:
    def __init__(self, sections=None):
        self.sections = dict(sections or {})
        self.calls = []

    def canvas_payload(self, options):
        payload = options["data"]
        if payload["canvas_id"] != TARGET:
            raise AssertionError("request targeted a different canvas")
        return payload

    def get_content(self, query, options):
        if self.canvas_payload(options)["content_type"] != "html":
            raise AssertionError("expected fixture canvas HTML")
        return {
            "ok": True,
            "content": "".join(
                "<p>" + escape(value).replace("\n", "<br>") + "</p>"
                for value in self.sections.values()
            ),
        }

    def lookup(self, query, options):
        needle = self.canvas_payload(options)["criteria"]["contains_text"]
        return {
            "ok": True,
            "sections": [
                {"id": key} for key, value in self.sections.items() if needle in value
            ],
        }

    def edit(self, query, options):
        (change,) = self.canvas_payload(options)["changes"]
        self.calls.append(change)
        if change["operation"] == "replace" and change["section_id"] in self.sections:
            key = change["section_id"]
        elif change["operation"] == "insert_at_end" and "section_id" not in change:
            key = f"SECTION{len(self.sections)}"
        else:
            raise AssertionError("unexpected canvas change")
        self.sections[key] = change["document_content"]["markdown"]
        raise UncertainWrite("fixture_write_response_lost")

    def slack(self):
        return Slack(
            FixtureHttp(
                {
                    ("POST", "slack.com", "/api/canvases.getContent"): self.get_content,
                    ("POST", "slack.com", "/api/canvases.sections.lookup"): self.lookup,
                    ("POST", "slack.com", "/api/canvases.edit"): self.edit,
                }
            ),
            "fixture",
        )


class CanvasTests(TestCase):
    def setUp(self):
        self.snapshot, _ = snapshot_from_fixture("demo")
        self.at = instant("2026-12-07T09:17+09:00")
        self.body = render(
            self.snapshot,
            self.at,
            "https://example.test/tasks",
            "https://example.test/m",
        )

    def test_missing_or_invalid_canvas_id_fails_before_network_with_setup_instructions(
        self,
    ):
        for env, error in (
            ({}, "missing"),
            ({"SLACK_CANVAS_ID": " "}, "missing"),
            ({"SLACK_CANVAS_ID": "CDEMO"}, "invalid"),
        ):
            with self.subTest(env=env), patch.dict(os.environ, env, clear=True):
                output = StringIO()
                with redirect_stdout(output), patch.object(cli, "Http") as transport:
                    self.assertEqual(cli.main(["canvas", "--initialize"]), 1)
                transport.assert_not_called()
                self.assertIn(f"{error}_SLACK_CANVAS_ID", output.getvalue())
                self.assertIn("Actions → Variables", output.getvalue())

    def test_initialization_requires_opt_in_then_replaces_only_one_section(self):
        existing = {"A": "기존 안내 첫 문단", "B": "기존 안내 마지막 문단"}
        fixture = CanvasFixture(existing)
        slack = fixture.slack()
        with self.assertRaisesRegex(BotError, "slack_canvas_marker_missing"):
            publish(slack, TARGET, self.body, self.at)
        self.assertFalse(fixture.calls)
        env = {
            "SLACK_CANVAS_ID": TARGET,
            "SLACK_BOT_TOKEN": "fixture",
            "NOTION_TASKS_URL": "https://example.test/tasks",
            "NOTION_MILESTONES_URL": "https://example.test/m",
        }
        with (
            patch.dict(os.environ, env, clear=True),
            patch.object(cli, "Http", return_value=slack.http),
            patch.object(cli, "notion_snapshot", return_value=self.snapshot),
            redirect_stdout(StringIO()),
        ):
            self.assertEqual(
                cli.main(["canvas", "--at", self.at.isoformat(), "--initialize"]), 0
            )
        self.assertEqual(
            list(fixture.sections.items()), [*existing.items(), ("SECTION2", self.body)]
        )
        fixture.sections["AFTER"] = "일정 아래에 따로 있는 안내 문단"
        for minute, initialize in ((47, False), (49, True)):
            at = self.at.replace(minute=minute)
            body = render(
                self.snapshot,
                at,
                "https://example.test/tasks",
                "https://example.test/m",
            )
            publish(slack, TARGET, body, at, initialize=initialize)
            self.assertEqual(
                list(fixture.sections.items()),
                [
                    *existing.items(),
                    ("SECTION2", body),
                    ("AFTER", "일정 아래에 따로 있는 안내 문단"),
                ],
            )
        self.assertEqual(
            [c["operation"] for c in fixture.calls],
            ["insert_at_end", "replace", "replace"],
        )
        self.assertEqual(
            [c.get("section_id") for c in fixture.calls], [None, "SECTION2", "SECTION2"]
        )

    def test_duplicate_marker_fails_before_write(self):
        for duplicate in (MARKER, END_MARKER):
            for sections in (
                {"A": self.body, "B": duplicate},
                {"A": f"{duplicate}\n{self.body}"},
            ):
                with self.subTest(sections=sections):
                    fixture = CanvasFixture(sections)
                    with self.assertRaisesRegex(
                        BotError, "slack_canvas_section_ambiguous"
                    ):
                        publish(
                            fixture.slack(), TARGET, self.body, self.at, initialize=True
                        )
                    self.assertFalse(fixture.calls)

    def test_split_marker_fails_before_any_replace(self):
        start = MARKER + "\n" + reference(self.at)
        for sections in (
            {"A": start, "B": END_MARKER},
            {"A": start},
            {"B": END_MARKER},
        ):
            with self.subTest(sections=sections):
                fixture = CanvasFixture(sections)
                with self.assertRaisesRegex(BotError, "slack_canvas_section_split"):
                    publish(
                        fixture.slack(), TARGET, self.body, self.at, initialize=True
                    )
                self.assertFalse(fixture.calls)

    def test_user_text_outside_markers_in_same_section_fails_before_write(self):
        for contents in (
            "수정 금지 안내  \n" + self.body,
            self.body + "  \n수정 금지 안내",
            "수정 금지 안내 " + self.body,
            self.body + " 수정 금지 안내",
            "수정 금지 안내  \n  \n" + self.body,
            self.body + "  \n  \n수정 금지 안내",
        ):
            with self.subTest(contents=contents):
                sections = {"SECTION": contents}
                fixture = CanvasFixture(sections)
                with self.assertRaisesRegex(
                    BotError, "slack_canvas_section_boundary_unconfirmed"
                ):
                    publish(fixture.slack(), TARGET, self.body, self.at)
                self.assertFalse(fixture.calls)
                self.assertEqual(fixture.sections, sections)

    def test_neighbor_without_a_matching_section_fails_before_write(self):
        sections = {"SECTION": self.body}
        fixture = CanvasFixture(sections)
        schedule = escape(self.body).replace("\n", "<br>")
        exported = {
            "ok": True,
            "content": f"<p>조회되지 않는 안내</p><p>{schedule}</p>",
        }
        with patch.object(fixture, "get_content", return_value=exported):
            with self.assertRaisesRegex(
                BotError, "slack_canvas_section_boundary_unconfirmed"
            ):
                publish(fixture.slack(), TARGET, self.body, self.at)
        self.assertFalse(fixture.calls)
        self.assertEqual(fixture.sections, sections)

    def test_short_lists_and_schedule_links(self):
        self.assertIn("■■□□□□□□□□ 25%", self.body)
        self.assertIn("□□□□□□□□□□ 0%", self.body)
        self.assertIn("■■■■■■■■■■ 100%", self.body)
        self.assertIn("D-day", self.body)
        self.assertIn("산정 전", self.body)
        self.assertNotIn("\n\n", self.body)
        self.assertIn("[수정은 노션에서](https://example.test/tasks)", self.body)
