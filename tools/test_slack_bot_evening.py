import json
import os
from contextlib import redirect_stdout
from datetime import timedelta
from io import StringIO
from unittest import TestCase
from unittest.mock import patch

from slack_bot import alert, evening
from slack_bot.__main__ import main
from slack_bot.fixture_notion import MILESTONES, NotionFixture
from slack_bot.fixtures_http import FixtureHttp
from slack_bot.http import UncertainWrite
from slack_bot.model import BotError, day_start, instant
from slack_bot.preview import ANNOUNCEMENTS, DAILY, SlackFixture, fixed_summary
from slack_bot.slack import Slack


class EveningTests(TestCase):
    def setUp(self):
        self.at = instant("2026-12-07T20:17+09:00")
        self.workspace = SlackFixture(self.at)

    def test_disabled_and_missing_key_fail_before_any_input_reads(self):
        def cli(env):
            output = StringIO()
            with (
                patch.dict(os.environ, env, clear=True),
                redirect_stdout(output),
                patch(
                    "slack_bot.__main__.Http",
                    side_effect=AssertionError("unexpected transport"),
                ),
            ):
                code = main(["evening", "--at", self.at.isoformat()])
            return code, output.getvalue()

        code, value = cli({})
        self.assertEqual(code, 0)
        self.assertIn("꺼짐 · 설정 비활성", value)
        for provider, key in evening.KEYS.items():
            code, value = cli({"AI_SUMMARY_ENABLED": "true", "AI_PROVIDER": provider})
            self.assertEqual(code, 1)
            self.assertIn("꺼짐 · 키 누락 " + key, value)

    def test_both_provider_contracts_redact_inputs_and_link_verified_sources(self):
        entry = evening.Evidence(
            "슬랙 대화",
            self.at,
            "확인 xoxb-FAKE-MOCK fake@example.test https://example.test/private",
            "https://app.slack.com/archives/CDEMO/p123456",
        )
        for provider, domain, path in (
            ("openai", "api.openai.com", "/v1/responses"),
            ("anthropic", "api.anthropic.com", "/v1/messages"),
        ):
            routes = {("POST", domain, path): fixed_summary(provider)}
            http = FixtureHttp(routes)
            result = evening.plan(
                http, provider, "fixture-key", "fixture-model", [entry], self.at.date()
            )
            self.assertIn(entry.url, result["text"])
            payload = http.calls[0][2]["data"]
            body = json.dumps(payload)
            self.assertNotIn("xoxb-", body)
            self.assertNotIn("fake@example.test", body)
            self.assertNotIn("example.test/private", body)
            self.assertNotIn("tools", payload)
            self.assertEqual(len(http.calls), 1)
            if provider == "openai":
                self.assertFalse(payload["store"])

    def test_provider_unavailable_and_invalid_evidence(self):
        request = ("POST", "api.openai.com", "/v1/responses")
        http = FixtureHttp({request: UncertainWrite("openai_write_uncertain")})
        entry = evening.Evidence("노션 편집", self.at, "가상", "https://example.test")
        with self.assertRaisesRegex(BotError, "openai_write_uncertain"):
            evening.plan(http, "openai", "fixture", "fixture", [entry], self.at.date())
        response = dict.fromkeys(evening.KINDS, [])
        response["결정"] = [{"text": "가상", "refs": [2]}]
        with self.assertRaisesRegex(BotError, "ai_invalid_evidence_reference"):
            evening.validated(response, 1)
        self.assertIn(
            "입력 0건",
            evening.plan(http, "openai", "fixture", "fixture", [], self.at.date())[
                "text"
            ],
        )
        self.assertEqual(len(http.calls), 1)

    def test_old_parent_reply_included_bot_ignored_and_thread_reused(self):
        at, day = self.at, self.at.date()
        routes = self.workspace.routes()
        slack = Slack(FixtureHttp(routes), "fixture")
        alarm = self.workspace.add_message(
            ANNOUNCEMENTS, alert.marker(day) + "\n가상 경보"
        )
        found = list(
            evening.slack_evidence(slack, day_start(day), at, (ANNOUNCEMENTS, DAILY))
        )
        self.assertEqual([e.text for e in found], ["가상 간트의 기준 날짜를 확인했다."])
        planned = {"text": evening.marker(day) + "\n가상"}
        for _ in range(2):
            self.assertEqual(
                evening.publish(slack, ANNOUNCEMENTS, day, planned), alarm["ts"]
            )
        self.assertEqual(len(self.workspace.messages[ANNOUNCEMENTS]), 1)
        self.assertEqual(len(self.workspace.threads[ANNOUNCEMENTS, alarm["ts"]]), 1)

    def test_summary_shows_live_progress_even_if_milestone_was_not_edited_today(self):
        at = self.at
        database = NotionFixture("demo", at)
        database.card["properties"]["상태"]["status"]["name"] = "완료"
        for page in database.sources[MILESTONES]:
            page["last_edited_time"] = (
                day_start(at.date()) - timedelta(seconds=1)
            ).isoformat()
        http = FixtureHttp(
            {
                **database.routes(),
                **self.workspace.routes(),
                ("POST", "api.openai.com", "/v1/responses"): fixed_summary("openai"),
            }
        )
        snapshot = database.notion(http).load()
        evidence = evening.collect(
            Slack(http, "fixture"),
            database.github(http),
            snapshot,
            at,
            channels=(ANNOUNCEMENTS, DAILY),
        )
        edited = {entry.url for entry in evidence if entry.kind == "노션 편집"}
        self.assertIn(database.card["url"], edited)
        self.assertTrue(edited.isdisjoint(m.url for m in snapshot.milestones))

        planned = evening.plan(
            http,
            "openai",
            "fixture",
            "fixture-model",
            evidence,
            at.date(),
            milestones=snapshot.milestones,
        )
        for milestone, actual in zip(
            snapshot.milestones, ("50%", "33.33%", "산정 전", "100%"), strict=True
        ):
            self.assertIn(
                f"<{milestone.url}|{milestone.title}> · {actual}", planned["text"]
            )

    def test_resume_after_parent_only(self):
        day = self.at.date()
        parent = self.workspace.add_message(ANNOUNCEMENTS, evening.parent_marker(day))
        slack = Slack(FixtureHttp(self.workspace.routes()), "fixture")
        evening.publish(
            slack, ANNOUNCEMENTS, day, {"text": evening.marker(day) + "\n합성"}
        )
        self.assertEqual(len(self.workspace.messages[ANNOUNCEMENTS]), 1)
        self.assertEqual(len(self.workspace.threads[ANNOUNCEMENTS, parent["ts"]]), 1)

    def test_limits_report_omitted_and_shortened_counts(self):
        entries = [
            evening.Evidence(
                "노션 편집",
                self.at - timedelta(seconds=i),
                "가" * 705,
                "https://example.test",
            )
            for i in range(60)
        ]
        _, payload, omitted, shortened = evening.limit(entries)
        self.assertEqual(len(payload) + omitted, 60)
        self.assertTrue(all(len(item["text"]) <= evening.MAX_ITEM for item in payload))
        self.assertEqual(sum(len(item["text"]) for item in payload), evening.MAX_TOTAL)
        self.assertEqual(shortened, len(payload))
