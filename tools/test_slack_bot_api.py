from email.message import Message
from io import BytesIO
from unittest import TestCase
from unittest.mock import Mock
from urllib.error import HTTPError, URLError
from urllib.parse import parse_qs

from slack_bot.fixtures_http import FixtureHttp
from slack_bot.http import Http, UncertainWrite
from slack_bot.model import BotError
from slack_bot.notion import Notion
from slack_bot.slack import Slack


def page(results, cursor=None, **extra):
    return dict(object="list", results=results, has_more=bool(cursor), next_cursor=cursor, **extra)


class TransportTests(TestCase):
    def test_read_retries_429_and_transient(self):
        headers = Message()
        headers["Retry-After"] = "3"
        opener = Mock()
        opener.open.side_effect = [
            HTTPError("https://example.test", 429, "", headers, BytesIO()),
            URLError("private data"),
            BytesIO(b'{"ok":true}'),
        ]
        wait = Mock()
        http = Http(opener, wait=wait, jitter=lambda *_: 0.25)
        self.assertTrue(http.request("GET", "https://example.test", service="test", read=True)["ok"])
        self.assertEqual([args[0] for (args, _) in wait.call_args_list], [3, 2.25])

    def test_403_and_write_response_loss(self):
        opener = Mock()
        opener.open.side_effect = HTTPError("https://example.test", 403, "", Message(), BytesIO())
        http = Http(opener)
        with self.assertRaisesRegex(BotError, "^test_http_403$"):
            http.request("GET", "https://example.test", service="test", read=True)
        opener.open.side_effect = URLError("signed URL must not appear")
        with self.assertRaisesRegex(UncertainWrite, "^test_write_uncertain$"):
            http.request("POST", "https://example.test", service="test")
        self.assertEqual(opener.open.call_count, 2)

    def test_upload_ticket_uses_post_form_and_auth_test_uses_post(self):
        opener = Mock()
        opener.open.side_effect = [
            BytesIO(b'{"ok":true,"upload_url":"https://files.slack.com/upload/fixture","file_id":"FDEMO"}'),
            BytesIO(b'{"ok":true,"bot_id":"BDEMO","user_id":"UDEMO"}'),
        ]
        slack = Slack(Http(opener), "fixture")
        ticket = slack.call(
            "files.getUploadURLExternal", filename="blossom-gantt-2026-12-07.png",
            length=321, alt_txt="가상 일정",
        )
        request = opener.open.call_args.args[0]
        self.assertEqual(ticket["file_id"], "FDEMO")
        self.assertEqual(request.get_method(), "POST")
        self.assertEqual(request.get_header("Content-type"), "application/x-www-form-urlencoded")
        self.assertEqual(parse_qs(request.data.decode("ascii")), {
            "filename": ["blossom-gantt-2026-12-07.png"], "length": ["321"], "alt_txt": ["가상 일정"],
        })
        self.assertEqual(slack.author, ("BDEMO", "UDEMO"))
        self.assertEqual(opener.open.call_args.args[0].get_method(), "POST")

    def test_notion_pagination_and_incomplete_rollup(self):
        source = "30000000-0000-4000-8000-000000000001"
        query = "/v1/data_sources/" + source + "/query"
        prop = "/v1/pages/" + source + "/properties/prog"
        http = FixtureHttp({
            ("POST", "api.notion.com", query): [page([{"id": 1}], "more"), page([{"id": 2}])],
            ("GET", "api.notion.com", prop): [
                page([], "next", property_item={"rollup": {"type": "incomplete"}}),
                page([], property_item={"rollup": {"type": "number", "function": "percent_checked", "number": 0.3}}),
            ],
        })
        notion = Notion(http, "fixture")
        self.assertEqual([p["id"] for p in notion.query(source)], [1, 2])
        self.assertEqual(http.calls[1][2]["data"]["start_cursor"], "more")
        self.assertEqual(
            notion.progress(source, {"id": "prog", "rollup": {"type": "incomplete"}}, "percent_checked", "ratio"),
            30,
        )
        self.assertIn("start_cursor=next", http.calls[3][1])
        with self.assertRaisesRegex(BotError, "notion_rollup_type"):
            notion.progress(source, {"rollup": {"type": "unsupported"}}, "percent_checked", "ratio")
        with self.assertRaises(AssertionError):
            notion.query("no-route").__next__()

    def test_slack_ok_false_and_cursor_cycle(self):
        http = FixtureHttp({
            ("GET", "slack.com", "/api/conversations.history"): {
                "ok": True, "messages": [], "response_metadata": {"next_cursor": "stuck"},
            },
            ("GET", "slack.com", "/api/conversations.replies"): {"ok": False, "error": "missing_scope"},
        })
        slack = Slack(http, "fixture")
        with self.assertRaisesRegex(BotError, "slack_invalid_cursor"):
            list(slack.history("CDEMO"))
        with self.assertRaisesRegex(BotError, "slack_missing_scope"):
            list(slack.replies("CDEMO", "1234.56"))

    def test_slack_reconciles_write_without_reposting(self):
        text = "일정 요약 2026-12-07"
        http = FixtureHttp({
            ("POST", "slack.com", "/api/chat.postMessage"): UncertainWrite("slack_write_uncertain"),
        })
        slack = Slack(http, "fixture")
        self.assertEqual(slack.message("CDEMO", text, lambda: {"text": text, "ts": "123.4"})["ts"], "123.4")
        self.assertEqual(len(http.calls), 1)
