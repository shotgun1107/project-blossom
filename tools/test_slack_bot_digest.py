from dataclasses import replace
from io import BytesIO
from unittest import TestCase

from slack_bot import alert, morning
from slack_bot.fixtures import snapshot_from_fixture
from slack_bot.fixtures_http import FixtureHttp
from slack_bot.http import UncertainWrite
from slack_bot.model import BotError, day_start, instant
from slack_bot.slack import Slack


class MorningTests(TestCase):
    def setUp(self):
        self.snapshot, self.owners = snapshot_from_fixture("demo")
        self.day = instant("2026-12-07T09:17+09:00").date()

    def test_gantt_has_korean_chart_and_empty_image(self):
        from PIL import Image

        for milestones in ((), self.snapshot.milestones):
            png = morning.gantt(milestones, self.day)
            with Image.open(BytesIO(png)) as image:
                self.assertEqual(image.format, "PNG")
                self.assertEqual(image.width, 900)
                self.assertGreaterEqual(image.height, 205)

    def test_lost_upload_response_and_interrupted_thread_resume_without_repost(self):
        cards = tuple(
            replace(
                self.snapshot.tasks[0], id=f"demo-{i}", title=f"장면 {i} " + "한" * 100
            )
            for i in range(30)
        )
        planned = morning.plan(cards, self.owners, self.day)
        self.assertGreater(len(planned["replies"]), 1)
        message = dict(
            bot_id="BDEMO",
            ts="1796600000.000000",
            text=planned["initial_comment"],
            files=[dict(name=planned["filename"], id="FDEMO", user="UDEMO")],
        )
        replies = [dict(bot_id="BDEMO", text=planned["replies"][0])]
        public = []

        def completed(query, options):
            public.append(message)
            raise UncertainWrite("fixture_lost_completion")

        def posted(query, options):
            text = options["data"]["text"]
            replies.append(dict(bot_id="BDEMO", text=text))
            raise UncertainWrite("fixture_lost_reply")

        http = FixtureHttp(
            {
                ("POST", "slack.com", "/api/auth.test"): dict(
                    ok=True, bot_id="BDEMO", user_id="UDEMO"
                ),
                ("GET", "slack.com", "/api/conversations.history"): lambda *_: dict(
                    ok=True, messages=public
                ),
                ("GET", "slack.com", "/api/conversations.replies"): lambda *_: dict(
                    ok=True, messages=replies
                ),
                ("POST", "slack.com", "/api/files.getUploadURLExternal"): {
                    "ok": True,
                    "file_id": "FDEMO",
                    "upload_url": "https://files.slack.com/upload/fixture",
                },
                ("POST", "files.slack.com", "/upload/fixture"): None,
                ("POST", "slack.com", "/api/files.completeUploadExternal"): completed,
                ("POST", "slack.com", "/api/chat.postMessage"): posted,
            }
        )
        slack = Slack(http, "fixture")
        for _ in range(2):
            morning.publish(slack, "CDEMO", self.day, planned, lambda: b"test PNG")
        self.assertEqual(len(public), 1)
        self.assertEqual([reply["text"] for reply in replies], planned["replies"])
        uploads = [c for c in http.calls if c[0][1] == "files.slack.com"]
        self.assertEqual(len(uploads), 1)
        self.assertNotIn("Authorization", uploads[0][2]["headers"])

    def test_existing_bot_marker_without_owned_file_is_unconfirmed(self):
        planned = morning.plan(self.snapshot.tasks, self.owners, self.day)
        owned = {"user": "UDEMO", "text": planned["initial_comment"]}
        http = FixtureHttp(
            {
                ("POST", "slack.com", "/api/auth.test"): {
                    "ok": True,
                    "bot_id": "BDEMO",
                    "user_id": "UDEMO",
                },
                ("GET", "slack.com", "/api/conversations.history"): {
                    "ok": True,
                    "messages": [owned],
                },
            }
        )
        with self.assertRaisesRegex(BotError, "morning_file_unconfirmed"):
            morning.publish(
                Slack(http, "fixture"), "CDEMO", self.day, planned, lambda: b"test PNG"
            )
        self.assertTrue(all("Upload" not in path for (_, _, path), _, _ in http.calls))

    def test_empty_list_keeps_zero_for_each_person(self):
        result = morning.plan((), self.owners, self.day)
        self.assertEqual(result["tasks"], 0)
        self.assertIn("<@UDEMO2> 0건", result["initial_comment"])
        self.assertIn("미배정 0건", result["initial_comment"])


class AlertTests(TestCase):
    def test_alert_then_update_on_resolution(self):
        snapshot, _ = snapshot_from_fixture("demo")
        today = instant("2026-12-07T09:37+09:00").date()
        planned = alert.plan(snapshot, today)
        self.assertEqual(planned["alerts"], 1)
        self.assertIn("기대 50% / 실제 25% · 격차 25%p", planned["text"])
        self.assertIn("달빛 정류장", planned["text"])
        old = {
            "bot_id": "BDEMO",
            "text": planned["text"],
            "ts": str(day_start(today).timestamp()),
        }
        http = FixtureHttp(
            {
                ("POST", "slack.com", "/api/auth.test"): dict(
                    ok=True, bot_id="BDEMO", user_id="UDEMO"
                ),
                ("GET", "slack.com", "/api/conversations.history"): {
                    "ok": True,
                    "messages": [old],
                },
                ("POST", "slack.com", "/api/chat.update"): lambda _, options: {
                    "ok": True,
                    "channel": "CDEMO",
                    "ts": old["ts"],
                    "message": options["data"],
                },
            }
        )
        slack = Slack(http, "fixture")
        alert.publish(slack, "CDEMO", today, planned)
        alert.publish(slack, "CDEMO", today, {"text": None})
        request, _, options = http.calls[-1]
        self.assertEqual(request[-1], "/api/chat.update")
        self.assertIn("지연 경보 해소", options["data"]["text"])
        self.assertEqual(set(options["data"]), {"channel", "text", "ts"})
