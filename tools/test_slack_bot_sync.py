from decimal import Decimal
from unittest import TestCase
from unittest.mock import patch

from slack_bot import __main__ as cli
from slack_bot import pr_sync
from slack_bot.fixture_notion import MILESTONES, PR_NUMBER, REPO, TASKS, NotionFixture
from slack_bot.fixtures_http import FixtureHttp
from slack_bot.http import UncertainWrite
from slack_bot.model import BotError, instant


class PRSyncTests(TestCase):
    def setUp(self):
        self.fixture = NotionFixture("demo", instant("2026-12-07T09:17+09:00"))
        self.http = FixtureHttp(self.fixture.routes())
        self.github = self.fixture.github(self.http)
        self.notion = self.fixture.notion(self.http)

    def test_matching_columns_with_other_selects_and_milestone_state_options(self):
        at = instant("2026-12-07T09:17+09:00")
        for kind in ("select", "status"):
            with self.subTest(kind=kind):
                fixture = NotionFixture("demo", at)
                routes = fixture.routes()
                if kind == "status":
                    schema = routes[
                        "GET", "api.notion.com", f"/v1/data_sources/{MILESTONES}"
                    ]["properties"]
                    phase = schema["단계"]
                    phase["type"] = kind
                    phase[kind] = phase.pop("select")
                    for page in fixture.sources[MILESTONES]:
                        field = page["properties"]["단계"]
                        field["type"] = kind
                        field[kind] = field.pop("select")
                notion = fixture.notion(FixtureHttp(routes))
                snapshot = notion.load()
                self.assertEqual(snapshot.tasks[0].priority, "높음")
                self.assertEqual(snapshot.milestones[0].goal, "가상 화면 확인")
                self.assertEqual(snapshot.milestones[0].status, "제작")

    def test_milestone_progress_uses_task_status_without_rollup(self):
        self.assertEqual(
            [m.progress for m in self.notion.load().milestones],
            [
                Decimal(25),
                Decimal(0),
                None,
                Decimal(100),
            ],
        )
        card = self.fixture.card
        card["properties"]["상태"]["status"]["name"] = "완료"
        after = self.notion.load()
        self.assertEqual(after.milestones[0].progress, Decimal(50))
        self.assertEqual(after.milestones[1].progress, Decimal(100) / 3)

    def test_milestone_progress_reads_all_pages_of_task_relations(self):
        card = self.fixture.sources[TASKS][-1]
        relation = card["properties"]["마일스톤"]
        first, last = relation["relation"]
        relation.update(relation=[first], has_more=True)
        endpoint = (
            "GET",
            "api.notion.com",
            f"/v1/pages/{card['id']}/properties/relation",
        )
        routes = self.fixture.routes()
        routes[endpoint] = [
            {
                "object": "list",
                "results": [{"relation": first}],
                "has_more": True,
                "next_cursor": "next",
            },
            {"object": "list", "results": [{"relation": last}], "has_more": False},
        ]
        http = FixtureHttp(routes)
        self.assertEqual(
            self.fixture.notion(http).load().milestones[3].progress, Decimal(100)
        )
        self.assertEqual(
            [url for key, url, _ in http.calls if key == endpoint],
            [
                "page_size=100",
                "page_size=100&start_cursor=next",
            ],
        )

    def test_current_format_and_legacy_paths_and_query_fragment(self):
        card = self.fixture.card
        sync = pr_sync.prepare(self.github, PR_NUMBER)
        self.assertEqual(sync.page_id, card["id"])
        for host in ("notion.so", "www.notion.so"):
            self.assertEqual(
                pr_sync.card_id(f"https://{host}/workspace/card-{card['id']}"),
                card["id"],
            )

    def test_bad_links_and_multiple_fields(self):
        card = self.fixture.card
        for value in (
            f"https://www.notion.so.evil.test/{card['id']}",
            f"https://evil.test/app.notion.com/p/{card['id']}",
            f"https://app.notion.com/{card['id']}",
            f"https://app.notion.com/p/incorrect?p={card['id']}",
            f"http://app.notion.com/p/{card['id']}",
            f"https://app.notion.com:444/p/{card['id']}",
            f"https://www.notion.so@evil.test/{card['id']}",
        ):
            with self.subTest(value=value), self.assertRaises(BotError):
                pr_sync.card_id(value)
        for value in (
            "",
            "## 노션 작업 카드\nlink\nlink",
            "## 노션 작업 카드\n해당 없음\n## 노션 작업 카드\n해당 없음",
        ):
            with self.assertRaises(BotError):
                pr_sync.field(value)

    def test_pr_must_be_merged_to_main_or_explicitly_excluded(self):
        self.fixture.pr["merged_at"] = None
        with self.assertRaisesRegex(BotError, "github_pr_not_merged"):
            pr_sync.prepare(self.github, PR_NUMBER)
        self.fixture.pr["merged_at"] = "2026-12-07T00:00Z"
        self.fixture.pr["base"]["ref"] = "other"
        with self.assertRaisesRegex(BotError, "github_pr_not_merged"):
            pr_sync.prepare(self.github, PR_NUMBER)
        self.fixture.pr["base"]["ref"] = "main"
        self.fixture.pr["body"] = "## 노션 작업 카드\n\n<!-- 안내 -->\n해당 없음"
        self.assertIsNone(pr_sync.prepare(self.github, PR_NUMBER).page_id)
        self.assertIsNone(self.fixture.patch)

    def merge_endpoint(self):
        sha = "a" * 40
        self.fixture.pr["merge_commit_sha"] = sha
        return sha, ("GET", "api.github.com", f"/repos/{REPO}/commits/{sha}/pulls")

    def test_push_resolves_exact_merged_pr_after_api_catches_up(self):
        sha, endpoint = self.merge_endpoint()
        pull = self.fixture.pr
        routes = self.fixture.routes()
        routes[endpoint] = [
            [],
            [
                dict(pull, merge_commit_sha="b" * 40),
                dict(pull, merged_at=None),
                dict(pull, base=dict(pull["base"], ref="other")),
                dict(pull, html_url="https://github.com/other/repo/pull/1"),
                pull,
            ],
        ]
        http = FixtureHttp(routes)
        github = self.fixture.github(http)
        number = pr_sync.number_for_merge(github, sha)
        sync = pr_sync.prepare(github, number, merge_sha=sha)
        self.assertEqual(number, PR_NUMBER)
        self.assertEqual(sync.page_id, self.fixture.card["id"])
        self.assertEqual(
            pr_sync.apply(
                self.fixture.notion(http), sync, pr_sync.card_key(sync.page_id)
            ),
            "synced",
        )
        self.assertEqual(
            self.fixture.card["properties"]["상태"]["status"]["name"], "완료"
        )
        self.assertEqual(
            self.fixture.card["properties"]["PR 링크"]["url"], pull["html_url"]
        )

    def test_push_rejects_missing_ambiguous_or_invalid_associations(self):
        sha, endpoint = self.merge_endpoint()
        self.http.routes[endpoint] = lambda *_: []
        with self.assertRaisesRegex(BotError, "github_merge_pr_not_found"):
            pr_sync.number_for_merge(self.github, sha)
        self.assertEqual(len(self.http.calls), 4)
        pull = self.fixture.pr
        other = dict(pull, number=500, html_url=f"https://github.com/{REPO}/pull/500")
        self.http.routes[endpoint] = lambda *_: [pull, other]
        with self.assertRaisesRegex(BotError, "github_merge_pr_ambiguous"):
            pr_sync.number_for_merge(self.github, sha)
        with self.assertRaisesRegex(BotError, "github_invalid_merge_sha"):
            pr_sync.number_for_merge(self.github, "main")
        with self.assertRaisesRegex(BotError, "github_wrong_merge_sha"):
            pr_sync.prepare(self.github, PR_NUMBER, merge_sha="b" * 40)
        self.assertIsNone(self.fixture.patch)

    def test_push_and_manual_prepare_exclude_no_card_before_notion(self):
        sha, endpoint = self.merge_endpoint()
        self.fixture.pr["body"] = "## 노션 작업 카드\n해당 없음"
        self.http.routes[endpoint] = lambda *_: [self.fixture.pr]
        for option, value in (("--merge-sha", sha), ("--number", str(PR_NUMBER))):
            with (
                self.subTest(option=option),
                patch.object(cli, "Http", return_value=self.http),
                patch.object(cli, "required", side_effect=["fixture", REPO]),
                patch.object(cli, "github_output") as output,
            ):
                args = cli.parser().parse_args(["pr-prepare", option, value])
                result = cli.run_job(args, None)
                self.assertEqual(result, "해당 없음 · 명시적으로 제외")
                output.assert_called_once_with(
                    number=str(PR_NUMBER), card="", at="2026-12-07T00:00:00+09:00"
                )
        self.assertTrue(all(call[0][1] == "api.github.com" for call in self.http.calls))

    def test_update_two_fields_and_duplicate_after_response_lost(self):
        sync = pr_sync.prepare(self.github, PR_NUMBER)
        endpoint = ("PATCH", "api.notion.com", f"/v1/pages/{sync.page_id}")

        def lost(*args):
            self.fixture.change(*args)
            raise UncertainWrite("fixture_notion_patch_response_lost")

        self.http.routes[endpoint] = lost
        expected = pr_sync.card_key(sync.page_id)
        self.assertEqual(pr_sync.apply(self.notion, sync, expected), "synced")
        self.assertEqual(set(self.fixture.patch["properties"]), {"status", "pr"})
        self.assertEqual(pr_sync.apply(self.notion, sync, expected), "already_synced")
        self.assertEqual(sum(call[0] == endpoint for call in self.http.calls), 1)

    def test_wrong_parent_conflict_and_stale_lock(self):
        sync = pr_sync.prepare(self.github, PR_NUMBER)
        with self.assertRaisesRegex(BotError, "pr_card_changed"):
            pr_sync.apply(self.notion, sync, "wrong")
        expected = pr_sync.card_key(sync.page_id)
        self.fixture.card["parent"]["data_source_id"] = MILESTONES
        with self.assertRaisesRegex(BotError, "notion_wrong_or_inactive"):
            pr_sync.apply(self.notion, sync, expected)
        self.fixture.card["parent"]["data_source_id"] = TASKS
        self.fixture.card["properties"]["PR 링크"]["url"] = (
            "https://github.com/fixture/blossom/pull/14"
        )
        with self.assertRaisesRegex(BotError, "notion_pr_link_conflict"):
            pr_sync.apply(self.notion, sync, expected)
        self.assertIsNone(self.fixture.patch)
