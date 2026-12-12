import subprocess
from unittest import TestCase
from unittest.mock import Mock, patch

import check_agents
import check_pr_rules


class PrRulesTests(TestCase):
    def setUp(self):
        self.pr = {
            "head": {"ref": "feat/dialogue-2", "repo": {"full_name": "fork/game"}},
            "base": {"repo": {"full_name": "team/game"}},
            "title": "feat(engine): [dialogue-2] 대사를 추가한다",
            "body": "Closes #17\r\n\r\n본문",
        }
        mock = patch("check_pr_rules.fetch_issue", return_value={"state": "open"})
        self.fetch = self.enterContext(mock)

    def test_accepts_optional_scope_and_checks_the_base_repository(self):
        for title in (self.pr["title"], "feat: [dialogue-2] 대사를 추가한다"):
            with self.subTest(title=title):
                self.pr["title"] = title
                self.assertEqual(check_pr_rules.check(self.pr), [])
                self.fetch.assert_called_with("team/game", "17")

    def test_accepts_declarative_summaries_including_pr_56(self):
        self.pr["head"]["ref"] = "feat/dialogue-format"
        self.pr["body"] = "Closes #55"
        for summary in (
            "인물 이름을 치환하고 한국어 조사를 고른다",
            "인물 이름 치환 규칙을 만든다",
            "조사를 바꾼다",
        ):
            with self.subTest(summary=summary):
                self.pr["title"] = f"feat(engine): [dialogue-format] {summary}"
                self.assertEqual(check_pr_rules.check(self.pr), [])
                self.fetch.assert_called_with("team/game", "55")

    def test_requires_a_one_line_summary(self):
        for summary in ("", "다", "대사 추가", "대사를 추가하나?", "대사를\n추가한다"):
            with self.subTest(summary=summary):
                self.pr["title"] = f"feat(engine): [dialogue-2] {summary}"
                errors = check_pr_rules.check(self.pr)
                self.assertEqual(len(errors), 1)
                self.assertIn("동사 현재형(…ㄴ다/는다)", errors[0])

    def test_requires_nieun_as_the_final_consonant_before_da(self):
        cases = (
            ("대사를 확인한다", True),
            ("대사를 고른다", True),
            ("규칙을 만든다", True),
            ("대사를 읽는다", True),
            ("대사를 골랐다", False),
            ("대사를 확인했다", False),
            ("메뉴가 있다", False),
            ("항목이 없다", False),
            ("대사를 바꾸겠다", False),
        )
        for summary, accepted in cases:
            with self.subTest(summary=summary):
                self.pr["title"] = f"feat(engine): [dialogue-2] {summary}"
                errors = check_pr_rules.check(self.pr)
                if accepted:
                    self.assertEqual(errors, [])
                else:
                    self.assertEqual(len(errors), 1)
                    self.assertIn("동사 현재형(…ㄴ다/는다)", errors[0])
                    self.assertIn("‘고른다’처럼 ‘다’ 앞 음절에 ㄴ 받침", errors[0])

    def test_rejects_bad_branch_and_title_format(self):
        self.pr["head"]["ref"] = "feature/Dialogue-2"
        self.pr["title"] = "feat(): 대사를 추가한다"
        errors = check_pr_rules.check(self.pr)
        self.assertEqual(len(errors), 2)
        self.assertIn("브랜치 이름", errors[0])
        self.assertIn("PR 제목", errors[1])

    def test_rejects_kind_or_id_mismatch(self):
        for title in (
            "fix: [dialogue-2] 대사를 수정한다",
            "feat: [dialogue-3] 대사를 추가한다",
        ):
            with self.subTest(title=title):
                self.pr["title"] = title
                self.assertIn(
                    "feat, 작업 ID를 dialogue-2", check_pr_rules.check(self.pr)[0]
                )

    def test_requires_exact_issue_link_on_first_line(self):
        for body in (
            None,
            "",
            "\nCloses #17",
            "Closes #",
            "Closes #0",
            "Closes other/repo#17",
        ):
            with self.subTest(body=body):
                self.pr["body"] = body
                self.assertIn("본문 첫 줄", check_pr_rules.check(self.pr)[0])
        self.fetch.assert_not_called()

    def test_rejects_closed_issues_and_pull_requests(self):
        for issue in ({"state": "closed"}, {"state": "open", "pull_request": {}}):
            with self.subTest(issue=issue):
                self.fetch.return_value = issue
                self.assertIn("열린 이슈가 아닙니다", check_pr_rules.check(self.pr)[0])

    def test_fails_when_issue_cannot_be_fetched(self):
        self.fetch.side_effect = subprocess.CalledProcessError(1, "gh")
        self.assertIn("이슈를 읽지 못했습니다", check_pr_rules.check(self.pr)[0])


class IssueLookupTests(TestCase):
    def test_gh_timeout_fails_the_check(self):
        pr = {
            "head": {"ref": "fix/tools"},
            "base": {"repo": {"full_name": "team/game"}},
            "title": "fix: [tools] 이슈를 확인한다",
            "body": "Closes #17",
        }
        with patch(
            "check_pr_rules.subprocess.run",
            side_effect=subprocess.TimeoutExpired("gh", 45),
        ) as run:
            errors = check_pr_rules.check(pr)
        self.assertEqual(run.call_args.kwargs["timeout"], 45)
        self.assertEqual(len(errors), 1)
        self.assertIn("#17 이슈 조회가 45초", errors[0])


class AgentsTests(TestCase):
    def setUp(self):
        self.files = {"docs/guide.md", "docs/design/concept.md", "AGENTS.md"}
        self.ignored = Mock(return_value={"build/", ".settings.local.json"})

    def test_accepts_200_lines_and_rejects_201(self):
        self.assertEqual(
            check_agents.check("문장\n" * 200, self.files, self.ignored), []
        )
        errors = check_agents.check("문장\n" * 201, self.files, self.ignored)
        self.assertIn("201줄", errors[0])

    def test_accepts_paths_and_resolves_bare_names_in_table_rows(self):
        contents = (
            "| `docs/` | `guide.md`와 `design/` |\n`./docs/design/concept.md`, `docs`"
        )
        self.assertEqual(check_agents.check(contents, self.files, self.ignored), [])
        self.ignored.assert_not_called()

    def test_checks_missing_paths_with_line_numbers(self):
        contents = "설명\n`docs/missing.md`\n`AGENTS.md/`\n`guide.md`"
        errors = check_agents.check(contents, self.files, self.ignored)
        self.assertEqual(len(errors), 3)
        for line, path, error in zip(
            (2, 3, 4), ("docs/missing.md", "AGENTS.md/", "guide.md"), errors
        ):
            self.assertIn(f"{line}행의 `{path}`", error)

    def test_checks_paths_with_spaces(self):
        self.files.add("game assets/title art.png")
        contents = "`game assets/title art.png`와 `game assets/missing.png`"
        errors = check_agents.check(contents, self.files, self.ignored)
        self.assertEqual(len(errors), 1)
        self.assertIn("`game assets/missing.png`", errors[0])

    def test_ignores_a_tracked_script_invoked_with_arguments(self):
        self.files.add("tools/check_game.py")
        contents = "`tools/check_game.py --help`"
        self.assertEqual(check_agents.check(contents, self.files, self.ignored), [])
        self.ignored.assert_not_called()

    def test_ignores_patterns_commands_external_paths_and_ignored_outputs(self):
        contents = (
            "`docs/*.md` `docs/file?.md` `docs/[ab].md` `docs/<작업 ID>/` "
            "`python tools/check_game.py` `main` `gpt-6.2-sol` `/tmp` "
            "`C:/Program Files/Git/bin/bash.exe` `build/` `.settings.local.json`"
        )
        self.assertEqual(check_agents.check(contents, self.files, self.ignored), [])
        self.ignored.assert_called_once_with({"build/", ".settings.local.json"})
