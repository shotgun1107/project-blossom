"""Exercise the opened-issue job without making network requests."""

import json
from unittest import TestCase
from unittest.mock import patch

from . import issue_card, pr_sync
from .fixture_notion import REPO, TASKS, NotionFixture
from .fixtures_http import FixtureHttp
from .http import UncertainWrite
from .model import BotError, instant

DATABASE = "40000000-0000-4000-8000-000000000099"
BOARD_URL = f"https://app.notion.com/p/{DATABASE}"
ISSUE = f"https://github.com/{REPO}/issues/69"
TITLE = "가상 이슈 $()와 줄임표"
EVENT = {"action": "opened", "issue": {"number": 69, "title": TITLE, "html_url": ISSUE}}
COMMENTS = f"/repos/{REPO}/issues/69/comments"
CREATE = ("POST", "api.notion.com", "/v1/pages")
DATABASE_GET = ("GET", "api.notion.com", f"/v1/databases/{DATABASE}")
COMMENT = ("POST", "api.github.com", COMMENTS)


class IssueCardTests(TestCase):
    def setUp(self):
        fixture = NotionFixture("demo", instant("2026-12-07T09:17+09:00"))
        self.pages = fixture.sources[TASKS]
        self.card = self.pages[-1]
        self.card_id = self.card["id"]
        self.comment_body = f"노션 작업 카드\n\n<https://app.notion.com/p/{self.card_id.replace('-', '')}>"
        self.comments = []
        routes = fixture.routes()
        routes[DATABASE_GET] = {
            "object": "database",
            "id": DATABASE,
            "data_sources": [{"id": TASKS}],
        }
        routes[CREATE] = self.card
        routes["GET", "api.github.com", COMMENTS] = lambda *_: self.comments
        routes[COMMENT] = self.post_comment
        self.http = FixtureHttp(routes)
        self.notion = fixture.notion(self.http)
        self.github = fixture.github(self.http)
        for page in self.pages:
            self.set_blocks(page["id"], [])
        self.set_blocks(
            self.pages[0]["id"],
            [{"type": "bookmark", "bookmark": {"url": ISSUE + "0"}}],
        )

    def post_comment(self, query, options):
        comment = {
            "body": options["data"]["body"],
            "user": {"login": "github-actions[bot]"},
        }
        self.comments.append(comment)
        return comment

    def set_blocks(self, page_id, blocks):
        self.http.routes["GET", "api.notion.com", f"/v1/blocks/{page_id}/children"] = {
            "object": "list",
            "has_more": False,
            "results": blocks,
        }

    def writes(self, endpoint):
        return [options for key, _, options in self.http.calls if key == endpoint]

    def run_job(self):
        issue_card.run(EVENT, self.github, self.notion, BOARD_URL)

    def test_creation_with_exact_fields_and_merge_compatible_comment(self):
        self.run_job()

        (write,) = self.writes(CREATE)
        self.assertFalse(write["read"])
        self.assertEqual(
            write["data"],
            {
                "parent": {"type": "data_source_id", "data_source_id": TASKS},
                "properties": {
                    "title": {"title": [{"type": "text", "text": {"content": TITLE}}]},
                    "status": {"status": {"name": "할 일"}},
                },
                "children": [
                    {
                        "type": "paragraph",
                        "paragraph": {
                            "rich_text": [
                                {
                                    "type": "text",
                                    "text": {"content": ISSUE, "link": {"url": ISSUE}},
                                }
                            ]
                        },
                    }
                ],
            },
        )
        self.assertEqual(self.comments[0]["body"], self.comment_body)
        card_link = self.comments[0]["body"].splitlines()[-1]
        self.assertEqual(pr_sync.card_id(card_link), self.card_id)

    def test_existing_card_on_next_result_page_and_comment_rerun(self):
        for issue_block in (
            {
                "type": "paragraph",
                "paragraph": {"rich_text": [{"plain_text": "이슈", "href": ISSUE}]},
            },
            {
                "type": "paragraph",
                "paragraph": {"rich_text": [{"plain_text": f"이슈: {ISSUE}"}]},
            },
            {"type": "bookmark", "bookmark": {"url": ISSUE}},
        ):
            with self.subTest(issue_block=issue_block):
                self.set_blocks(self.card_id, [issue_block])
                self.run_job()

        self.assertEqual(self.writes(CREATE), [])
        self.assertEqual(len(self.writes(COMMENT)), 1)

    def test_reference_in_other_cards_later_block_does_not_match(self):
        other_issue = f"https://github.com/{REPO}/issues/68"
        self.set_blocks(
            self.pages[0]["id"],
            [
                {
                    "type": "paragraph",
                    "paragraph": {"rich_text": [{"plain_text": other_issue}]},
                },
                {
                    "type": "paragraph",
                    "paragraph": {"rich_text": [{"plain_text": f"참고: {ISSUE}"}]},
                },
            ],
        )
        self.set_blocks(
            self.card_id,
            [
                {
                    "type": "paragraph",
                    "paragraph": {"rich_text": [{"plain_text": ISSUE}]},
                }
            ],
        )

        self.run_job()

        self.assertEqual(self.writes(CREATE), [])
        self.assertEqual(self.comments[0]["body"], self.comment_body)

    def test_later_lines_in_first_paragraph_do_not_match(self):
        other_issue = f"https://github.com/{REPO}/issues/68"
        for fragments in (
            [{"plain_text": f"{other_issue}\n참고: {ISSUE}"}],
            [
                {"plain_text": "대표 이슈", "href": other_issue},
                {"plain_text": "\r\n참고: "},
                {"plain_text": "관련 이슈", "href": ISSUE},
            ],
            [
                {"plain_text": other_issue},
                {"plain_text": "\n관련 이슈", "href": ISSUE},
            ],
        ):
            with self.subTest(fragments=fragments):
                self.comments.clear()
                self.set_blocks(
                    self.pages[0]["id"],
                    [{"type": "paragraph", "paragraph": {"rich_text": fragments}}],
                )
                self.set_blocks(
                    self.card_id,
                    [
                        {
                            "type": "paragraph",
                            "paragraph": {
                                "rich_text": [
                                    {"plain_text": ISSUE[:-2]},
                                    {"plain_text": ISSUE[-2:] + "\n추가 정보"},
                                ]
                            },
                        }
                    ],
                )
                self.run_job()
                self.assertEqual(self.comments[0]["body"], self.comment_body)
        self.assertEqual(self.writes(CREATE), [])

    def test_wrong_board_stops_before_card_search(self):
        self.http.routes[DATABASE_GET]["data_sources"] = []
        with self.assertRaisesRegex(BotError, "notion_wrong_tasks_board"):
            self.run_job()
        self.assertEqual(len(self.http.calls), 1)

    def test_uncertain_create_fails_without_an_extra_write_or_comment(self):
        self.http.routes[CREATE] = UncertainWrite("notion_write_uncertain")
        with self.assertRaisesRegex(BotError, "notion_write_uncertain"):
            self.run_job()
        self.assertEqual(len(self.writes(CREATE)), 1)
        self.assertEqual(self.writes(COMMENT), [])

        self.set_blocks(
            self.card_id, [{"type": "bookmark", "bookmark": {"url": ISSUE}}]
        )
        self.run_job()
        self.assertEqual(len(self.writes(CREATE)), 1)
        self.assertEqual(self.comments[0]["body"], self.comment_body)

    def test_cli_fails_when_notion_rejects_a_write(self):
        self.http.routes[CREATE] = BotError("notion_http_403")
        env = {
            "GITHUB_TOKEN": "fixture",
            "GITHUB_REPOSITORY": REPO,
            "GITHUB_EVENT_PATH": "event.json",
            "NOTION_TOKEN": "fixture",
            "NOTION_TASKS_URL": BOARD_URL,
        }
        with (
            patch.dict("os.environ", env),
            patch.object(issue_card, "Http", return_value=self.http),
            patch.object(issue_card, "Notion", return_value=self.notion),
            patch.object(issue_card.Path, "read_text", return_value=json.dumps(EVENT)),
            patch("builtins.print") as log,
        ):
            self.assertEqual(issue_card.main(), 1)
        log.assert_called_once_with("오류 notion_http_403")
        self.assertEqual(self.writes(COMMENT), [])
