import json
import unittest
from collections import Counter
from datetime import datetime
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import call, patch
from urllib.parse import parse_qsl

import pr_watch as watch

START = "2026-12-01T09:00:00Z"
BEFORE = "2026-12-01T08:59:00Z"
AFTER = "2026-12-01T09:01:00Z"
NEXT = "2026-12-01T09:02:00Z"
HEAD = "abcdef123"
REPO = "https://github.com/example/project"


def pull(number, closed=None, merged=False):
    return {
        "number": number,
        "state": "closed" if closed else "open",
        "closed_at": closed,
        "merged_at": closed if merged else None,
        "updated_at": closed or BEFORE,
        "draft": False,
        "head": {"sha": HEAD},
        "base": {"ref": "main", "repo": {"html_url": REPO}},
    }


def review(review_id, state="APPROVED", submitted=AFTER, login=watch.MEMBER, head=HEAD):
    return {
        "id": review_id,
        "state": state,
        "submitted_at": submitted,
        "commit_id": head,
        "user": {"login": login},
    }


def previous_pulls(since):
    # #217 변경 전의 전체 페이지 조회. 동일한 poll과 가짜 서버에 두 방식을 넣어 비교한다.
    endpoint = (
        f"{watch.GITHUB}/pulls?state=all&sort=updated&direction=desc&per_page=100"
    )
    return [
        p
        for p in watch.pages(endpoint)
        if p["state"] == "open" or p["updated_at"] >= since
    ]


class FakeCli:
    def __init__(self):
        self.pulls = [pull(16)]
        self.issues = []
        self.before_page = None
        self.calls = Counter()
        self.rows = Counter()
        self.reviews = {16: []}
        self.sent = []
        self.post_count = 0
        self.attempt = 1
        self.checks = []
        self.fail_post = self.lose_response = self.fail_send = self.fail_scan = False
        self.log = (
            f"@{watch.MEMBER}가 현재 커밋 {HEAD[:7]}을 확인한 뒤 PR에서 승인해 주세요."
        )

    def listing(self, endpoint):
        resource, query = endpoint.split("?")
        options = dict(parse_qsl(query))
        size = int(options["per_page"])
        pages = []
        start = 0
        while True:
            if self.before_page:
                self.before_page(resource, len(pages) + 1)
            # 입력 순서는 서버의 응답 순서다. 다음 페이지 요청 때 상태를 다시 읽는다.
            items = self.pulls
            if resource == "issues":
                items = self.issues + [
                    {
                        "number": p["number"],
                        "state": p["state"],
                        "updated_at": p["updated_at"],
                        "closed_at": p["closed_at"],
                        "pull_request": {"merged_at": p["merged_at"]},
                    }
                    for p in items
                ]
            items = [
                p
                for p in items
                if options["state"] in ("all", p["state"])
                and p["updated_at"] > options.get("since", "")
            ]
            page = items[start : start + size]
            pages.append(page)
            self.calls[resource] += 1
            self.rows[resource] += len(page)
            start += size
            if start >= len(items):
                return pages

    def command(self, *args):
        if args[:2] == ("paseo", "send"):
            assert args[2:-1] == (
                "coordinator",
                "--behavior",
                "queue",
                "--no-wait",
                "--prompt-file",
            )
            if self.fail_send:
                raise watch.CommandError("send offline")
            message = (watch.ROOT / args[-1]).read_text(encoding="utf-8")
            self.sent.append(message.splitlines())
            return ""
        if args[:2] == ("gh", "api"):
            endpoint = args[2].removeprefix(watch.GITHUB + "/")
            if endpoint.startswith(("pulls?", "issues?")):
                if self.fail_scan:
                    raise watch.CommandError("GitHub offline")
                assert args[3:] == ("--paginate", "--slurp")
                return json.dumps(self.listing(endpoint))
            if "/reviews?" in endpoint:
                reviews = self.reviews.get(int(endpoint.split("/")[1]), [])
                pages = [reviews[i : i + 100] for i in range(0, len(reviews), 100)]
                self.calls["reviews"] += len(pages) or 1
                return json.dumps(pages or [[]])
            if endpoint.startswith("actions/"):
                self.calls["actions"] += 1
            if endpoint == "actions/runs/100":
                return json.dumps(
                    {
                        "head_sha": HEAD,
                        "path": ".github/workflows/review-zones.yml",
                        "status": "completed",
                        "run_attempt": self.attempt,
                    }
                )
            if endpoint == "actions/jobs/200":
                return json.dumps(
                    {
                        "name": watch.CHECK,
                        "conclusion": "failure",
                        "run_id": 100,
                        "run_attempt": self.attempt,
                    }
                )
            if endpoint == "actions/jobs/200/rerun" and args[3:] == (
                "--method",
                "POST",
            ):
                self.post_count += 1
                if self.fail_post:
                    raise watch.CommandError("POST offline")
                self.attempt += 1
                if self.lose_response:
                    raise watch.CommandError("POST response lost")
                return ""
        if args[:3] == ("gh", "pr", "view"):
            return json.dumps(
                {
                    "state": "OPEN",
                    "headRefOid": HEAD,
                    "baseRefName": "main",
                    "mergeStateStatus": "BLOCKED",
                }
            )
        if args[:3] == ("gh", "pr", "checks") and "--required" in args:
            return json.dumps(self.checks)
        if args[:3] == ("gh", "run", "view"):
            assert args[3:] == (
                "100",
                "--attempt",
                str(self.attempt),
                "--job",
                "200",
                "--log-failed",
            )
            return self.log
        raise AssertionError(args)


class SaveTests(unittest.TestCase):
    def setUp(self):
        build = watch.ROOT / "build"
        build.mkdir(exist_ok=True)
        directory = Path(self.enterContext(TemporaryDirectory(dir=build)))
        self.path = directory / "state.json"
        self.previous = '{"version": 1}\n'
        self.path.write_text(self.previous, encoding="utf-8")
        self.state = {"version": 2}

    def test_save_retries_temporary_replace_failure(self):
        real_replace = Path.replace
        locked = iter((True, True, False))

        def replace_after_unlock(source, target):
            if next(locked):
                raise PermissionError("state file locked")
            return real_replace(source, target)

        with (
            patch.object(
                Path, "replace", autospec=True, side_effect=replace_after_unlock
            ) as replace,
            patch.object(watch.time, "sleep") as sleep,
        ):
            watch.save(self.path, self.state)

        self.assertEqual(
            replace.call_args_list, [call(self.path.with_suffix(".tmp"), self.path)] * 3
        )
        self.assertEqual(sleep.call_count, 2)
        self.assertEqual(json.loads(self.path.read_text(encoding="utf-8")), self.state)
        self.assertFalse(self.path.with_suffix(".tmp").exists())

    def test_save_raises_if_replace_stays_locked(self):
        error = PermissionError("state file locked")
        with (
            patch.object(Path, "replace", autospec=True, side_effect=error) as replace,
            patch.object(watch.time, "sleep") as sleep,
            self.assertRaises(PermissionError) as raised,
        ):
            watch.save(self.path, self.state)

        self.assertIs(raised.exception, error)
        self.assertEqual(replace.call_count, 4)
        self.assertEqual(sleep.call_count, 3)
        self.assertEqual(self.path.read_text(encoding="utf-8"), self.previous)

    def test_save_does_not_retry_other_replace_errors(self):
        error = FileNotFoundError("temporary state file missing")
        with (
            patch.object(Path, "replace", autospec=True, side_effect=error) as replace,
            patch.object(watch.time, "sleep") as sleep,
            self.assertRaises(FileNotFoundError) as raised,
        ):
            watch.save(self.path, self.state)

        self.assertIs(raised.exception, error)
        replace.assert_called_once()
        sleep.assert_not_called()


class WatchTests(unittest.TestCase):
    def setUp(self):
        self.build = watch.ROOT / "build"
        self.build.mkdir(exist_ok=True)
        self.directory = Path(self.enterContext(TemporaryDirectory(dir=self.build)))
        self.cli = FakeCli()
        self.enterContext(
            patch.object(
                watch, "command", side_effect=lambda *args: self.cli.command(*args)
            )
        )

    def poll(self, when=NEXT):
        watch.poll(self.directory, "coordinator", datetime.fromisoformat(when))

    def check_failure(self, approval=AFTER, head=HEAD):
        self.cli.reviews[16] = [review(1, submitted=approval, head=head)]
        self.cli.checks = [
            {
                "name": watch.CHECK,
                "workflow": "PR 구역",
                "state": "FAILURE",
                "link": f"{REPO}/actions/runs/100/job/200",
                "startedAt": BEFORE,
            }
        ]

    def exercise_pages(self, selector, during_scan):
        old = "2026-11-01T00:00:00Z"
        boundary = "2026-12-01T08:45:00Z"
        # 101번째 열린 PR의 승인은 오래됐지만 재실행 대상이다.
        self.cli.pulls = [pull(n) for n in range(300, 200, -1)]
        self.cli.pulls += [pull(15, boundary), {**pull(16), "updated_at": old}]
        self.cli.pulls += [pull(n, old) for n in range(1000, 1800)]
        self.cli.issues = [{"number": 99, "state": "closed", "updated_at": AFTER}]
        self.check_failure(approval=old)
        self.cli.checks[0]["startedAt"] = "2026-10-31T23:00:00Z"

        def close_first(resource, page):
            if resource == "pulls" and page == 2:
                self.cli.pulls[0] = pull(300, AFTER, merged=True)
                self.cli.before_page = None

        with patch.object(watch, "watched_pulls", selector):
            self.poll(START)
            self.assertEqual((self.cli.sent, self.cli.post_count), ([], 0))
            self.cli.calls.clear()
            self.cli.rows.clear()
            self.cli.reviews[300] = [
                review(n, login="other") for n in range(2, 102)
            ] + [review(102, "COMMENTED")]
            if during_scan:
                self.cli.before_page = close_first
            else:
                close_first("pulls", 2)
            self.poll()
            first_batch = self.cli.sent.copy()
            self.poll("2026-12-01T09:03:00Z")

        state = json.loads((self.directory / "state.json").read_text(encoding="utf-8"))
        return self.cli, first_batch, state

    def compare_pages(self, during_scan, expected_lists):
        previous, _, old_state = self.exercise_pages(previous_pulls, during_scan)
        self.directory = Path(self.enterContext(TemporaryDirectory(dir=self.build)))
        self.cli = FakeCli()
        current, first_batch, state = self.exercise_pages(
            watch.watched_pulls, during_scan
        )
        expected = [
            "[PR 감시] #300 이채운 댓글",
            "[PR 감시] #300 병합됨",
            "[PR 감시] #16 구역 검사 미리보기 재실행",
        ]
        # 전체 PR 조회는 첫 페이지에서 본 PR이 닫히면 다음 주기에 종료를 알렸다.
        self.assertEqual(
            previous.sent,
            [[expected[0], expected[2]], [expected[1]]] if during_scan else [expected],
        )
        self.assertEqual(first_batch, [expected])
        self.assertEqual(current.sent, first_batch)
        self.assertEqual(state, old_state)
        self.assertEqual(
            set(state), {"started_at", "scanned_at", "seen", "outbox", "pending_reruns"}
        )
        self.assertEqual((previous.post_count, current.post_count), (1, 1))
        # gh api가 가져온 페이지와 Actions REST 요청 수. gh pr/run 내부 호출은 제외한다.
        shared = {"reviews": 205, "actions": 3}
        self.assertEqual(previous.calls, {"pulls": 20, **shared})
        self.assertEqual(current.calls, {**expected_lists, **shared})
        self.assertLess(sum(current.rows.values()), sum(previous.rows.values()))

    def test_history_is_not_paged_and_reviews_still_are(self):
        self.compare_pages(False, {"pulls": 2, "issues": 4})

    def test_closing_on_page_two_does_not_skip_the_next_open_pull(self):
        # 첫 페이지가 줄어들어 16번이 첫 페이지로 이동한다.
        self.compare_pages(True, {"pulls": 4, "issues": 6})

    def test_reopen_between_lists_uses_open_pr_for_repair(self):
        self.cli.pulls = [pull(16, BEFORE)]
        self.poll(START)
        self.check_failure()

        def reopen(resource, page):
            if resource == "issues":
                self.cli.pulls[0] = {**pull(16), "updated_at": AFTER}
                self.cli.before_page = None

        self.cli.before_page = reopen
        self.poll()
        self.poll()
        self.assertEqual(self.cli.post_count, 1)
        self.assertEqual(
            self.cli.sent,
            [["[PR 감시] #16 이채운 승인", "[PR 감시] #16 구역 검사 미리보기 재실행"]],
        )

    def test_new_closure_shifts_the_boundary_between_issue_pages(self):
        self.cli.pulls.extend(pull(n, BEFORE) for n in range(100, 200))
        self.poll(START)

        def insert_before_second_page(resource, page):
            if resource == "issues" and page == 2:
                # 새로 닫힌 PR은 이미 읽은 첫 페이지로 들어가고 198번이 두 번 보인다.
                self.cli.pulls.insert(0, pull(17, AFTER))
                self.cli.before_page = None

        self.cli.before_page = insert_before_second_page
        self.poll()
        self.assertEqual(self.cli.sent, [["[PR 감시] #17 병합 없이 닫힘"]])
        self.poll()
        self.assertEqual(len(self.cli.sent), 1)

    def test_continuing_changes_keep_previous_scan_until_next_poll(self):
        self.poll(START)
        path = self.directory / "state.json"
        baseline = path.read_bytes()
        self.cli.calls.clear()
        self.check_failure()

        def change_on_each_scan(resource, page):
            if resource == "issues":
                closed = self.cli.pulls[0]["state"] == "closed"
                self.cli.pulls[0] = pull(16) if closed else pull(16, AFTER)

        self.cli.before_page = change_on_each_scan
        with self.assertLogs(level="ERROR"):
            self.poll()
        self.assertEqual(self.cli.calls, {"pulls": 2, "issues": 2})
        self.assertEqual(path.read_bytes(), baseline)
        self.assertEqual((self.cli.sent, self.cli.post_count), ([], 0))
        self.cli.before_page = None
        self.poll()
        self.assertEqual(self.cli.post_count, 1)
        self.assertEqual(len(self.cli.sent), 1)

    def test_baseline_and_event_batch(self):
        self.cli.pulls.append(pull(11, START, merged=True))
        self.cli.reviews[16] = [review(1, submitted=START)]
        self.poll(START)
        self.assertTrue((self.directory / "state.json").is_file())
        self.assertEqual(self.cli.sent, [])
        self.cli.pulls.extend([pull(17, AFTER, merged=True), pull(18, AFTER)])
        self.cli.reviews[16].extend(
            [
                review(2),
                review(3, "CHANGES_REQUESTED"),
                review(4, "COMMENTED"),
                review(5, "PENDING", None),
                review(6, login="other"),
            ]
        )
        self.poll()
        self.poll()
        self.assertEqual(
            self.cli.sent,
            [
                [
                    "[PR 감시] #16 이채운 승인",
                    "[PR 감시] #16 이채운 수정 요청",
                    "[PR 감시] #16 이채운 댓글",
                    "[PR 감시] #17 병합됨",
                    "[PR 감시] #18 병합 없이 닫힘",
                ]
            ],
        )

    def test_failed_send_is_redelivered_even_if_github_is_offline(self):
        self.poll(START)
        self.cli.reviews[16] = [review(1)]
        self.cli.fail_send = True
        with self.assertLogs(level="ERROR") as logs:
            self.poll()
        self.assertIn("Paseo 알림 전송 실패", logs.output[0])
        self.cli.fail_send = False
        self.cli.fail_scan = True
        with self.assertLogs(level="ERROR") as logs:
            self.poll()
        self.assertIn("GitHub 상태 읽기 실패", logs.output[0])
        self.assertEqual(self.cli.sent, [["[PR 감시] #16 이채운 승인"]])

    def test_rerun_once_and_first_poll_has_no_side_effects(self):
        self.check_failure(approval=START)
        self.poll(START)
        self.assertEqual((self.cli.post_count, self.cli.sent), (0, []))
        self.poll()
        self.poll()
        self.assertEqual(self.cli.post_count, 1)
        self.assertEqual(self.cli.sent, [["[PR 감시] #16 구역 검사 미리보기 재실행"]])

    def test_rerun_retries_failed_post_but_recovers_lost_confirmation(self):
        self.poll(START)
        self.check_failure()
        self.cli.fail_post = True
        with self.assertLogs(level="ERROR"):
            self.poll()
        self.cli.fail_post = False
        self.cli.lose_response = True
        with self.assertLogs(level="ERROR"):
            self.poll()
        self.poll()
        self.poll()
        self.assertEqual(self.cli.post_count, 2)
        self.assertEqual(self.cli.attempt, 2)
        self.assertEqual(
            self.cli.sent,
            [
                ["[PR 감시] #16 이채운 승인"],
                ["[PR 감시] #16 구역 검사 미리보기 재실행"],
            ],
        )

    def test_ignores_unrelated_failure_and_stale_or_revoked_approval(self):
        self.poll(START)
        self.check_failure(head="old")
        self.poll()
        self.check_failure()
        self.cli.reviews[16].append(review(2, "DISMISSED"))
        self.poll()
        self.check_failure()
        self.cli.log = "network failure in checkout"
        self.poll()
        self.assertEqual(self.cli.post_count, 0)
