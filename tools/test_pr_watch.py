import json
import unittest
from datetime import datetime
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import call, patch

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


class FakeCli:
    def __init__(self):
        self.pulls = [pull(16)]
        self.reviews = {16: []}
        self.sent = []
        self.post_count = 0
        self.attempt = 1
        self.checks = []
        self.fail_post = self.lose_response = self.fail_send = self.fail_scan = False
        self.log = (
            f"@{watch.MEMBER}가 현재 커밋 {HEAD[:7]}을 확인한 뒤 PR에서 승인해 주세요."
        )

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
            if endpoint.startswith("pulls?"):
                if self.fail_scan:
                    raise watch.CommandError("GitHub offline")
                return json.dumps([[], self.pulls])
            if "/reviews?" in endpoint:
                return json.dumps([self.reviews.get(int(endpoint.split("/")[1]), [])])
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
        build = watch.ROOT / "build"
        build.mkdir(exist_ok=True)
        self.directory = Path(self.enterContext(TemporaryDirectory(dir=build)))
        self.cli = FakeCli()
        self.enterContext(patch.object(watch, "command", side_effect=self.cli.command))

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
