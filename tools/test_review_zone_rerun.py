"""Exercise the workflow's write step with GitHub API responses, without a token."""

import json
from copy import deepcopy
from pathlib import Path
from unittest import TestCase
from unittest.mock import Mock

import yaml

REPO = "team/game"
HEAD = "a" * 40
ROOT = f"repos/{REPO}"
PULL = f"{ROOT}/pulls/184"
REVIEW = {"user": {"login": "artist"}, "state": "APPROVED", "commit_id": HEAD}
PR = {
    "number": 184,
    "base": {"ref": "main", "repo": {"full_name": REPO, "id": 1234}, "sha": "b" * 40},
    "head": {"ref": "fix/probe", "repo": {"full_name": REPO, "id": 1234}, "sha": HEAD},
    "user": {"login": "writer"},
    "state": "open",
    "draft": False,
}


class ZoneRerunTests(TestCase):
    def setUp(self):
        path = (
            Path(__file__).resolve().parents[1] / ".github/workflows/review-zones.yml"
        )
        self.workflow = yaml.safe_load(path.read_text(encoding="utf-8"))
        run = self.workflow["jobs"]["rerun"]["steps"][0]["run"]
        _, script = run.split("<<'PY'\n", 1)
        script, _ = script.rsplit("\nPY", 1)
        self.namespace = {"__name__": "zone_rerun_test"}
        exec(compile(script, str(path), "exec"), self.namespace)
        self.namespace["api"] = self.api
        self.namespace["time"] = Mock()
        self.namespace["time"].monotonic.return_value = 0
        self.pr = deepcopy(PR)
        self.reviews = [deepcopy(REVIEW)]
        self.event = {
            "action": "submitted",
            "pull_request": deepcopy(PR),
            "review": deepcopy(REVIEW),
        }
        self.run = {
            "id": 42,
            "display_title": self.workflow["run-name"].replace(
                "${{ github.event.pull_request.number }}", str(PR["number"])
            ),
            "event": "pull_request",
            "head_sha": HEAD,
            "head_branch": "fix/probe",
            "head_repository": {"full_name": REPO},
            "pull_requests": [],
            "status": "completed",
            "conclusion": "failure",
            "run_attempt": 2,
        }
        self.run_pages = [[self.run]]
        self.jobs = [
            {"id": 50, "name": "구역 검사 테스트", "conclusion": "failure"},
            {"id": 51, "name": self.namespace["CHECK"], "conclusion": "failure"},
        ]
        self.posts = []

    def api(self, endpoint, *options):
        if options == ("--method", "POST"):
            self.posts.append(endpoint)
            return b""
        if endpoint == f"{ROOT}/contents/.github/review-zones.json?ref={'b' * 40}":
            return json.dumps({"members": {"code_story": "writer", "art": "artist"}})
        if endpoint == PULL:
            return json.dumps(self.pr)
        if endpoint == f"{PULL}/reviews?per_page=100":
            return json.dumps([[review] for review in self.reviews])
        if endpoint.startswith(f"{ROOT}/actions/workflows/review-zones.yml/runs?"):
            return json.dumps([{"workflow_runs": page} for page in self.run_pages])
        if endpoint == f"{ROOT}/actions/runs/42/attempts/2/jobs?per_page=100":
            return json.dumps([{"jobs": [job]} for job in self.jobs])
        self.fail(f"Unexpected API request: {endpoint} {options}")

    def run_step(self):
        self.namespace["rerun"](self.event, REPO)

    def test_retries_only_the_current_prs_failed_preview_from_latest_attempt(self):
        self.run_pages.insert(
            0,
            [
                dict(self.run, id=10, display_title="PR #185 구역"),
                dict(self.run, id=11, head_sha="c" * 40),
                dict(self.run, id=12, event="pull_request_review"),
                dict(self.run, id=13, head_branch="fix/other"),
                dict(self.run, id=14, head_repository={"full_name": "fork/game"}),
                dict(self.run, id=15, conclusion="success"),
            ],
        )
        self.reviews.append(dict(REVIEW, state="COMMENTED"))
        self.run_step()
        self.assertEqual(self.posts, [f"{ROOT}/actions/jobs/51/rerun"])

    def test_legacy_run_uses_github_pr_link_instead_of_display_title(self):
        self.run.update(display_title="이전 실행 제목", pull_requests=[deepcopy(PR)])
        self.run_step()
        self.assertEqual(self.posts, [f"{ROOT}/actions/jobs/51/rerun"])

    def test_does_not_guess_from_sha_title_or_ambiguous_links(self):
        stale = dict(PR, head=dict(PR["head"], sha="c" * 40))
        self.run_pages = [
            [
                dict(self.run, id=10, display_title="fix: #184 구역을 고친다"),
                dict(self.run, id=11, pull_requests=[dict(PR, number=185)]),
                dict(self.run, id=12, pull_requests=[PR, dict(PR, number=185)]),
                dict(self.run, id=13, pull_requests=[stale]),
            ]
        ]
        self.run_step()
        self.assertEqual(self.posts, [])

    def test_early_approval_waits_for_original_check_to_finish(self):
        self.run.update(status="in_progress", conclusion=None)
        clock = self.namespace["time"]
        clock.sleep.side_effect = lambda _: self.run.update(
            status="completed", conclusion="failure"
        )
        self.run_step()
        clock.sleep.assert_called_once_with(10)
        self.assertEqual(self.posts, [f"{ROOT}/actions/jobs/51/rerun"])

    def test_ignores_fork_and_nonmember_author_or_reviewer(self):
        original = deepcopy(self.event)
        for actor in ("author", "reviewer", "fork"):
            with self.subTest(actor=actor):
                self.event = deepcopy(original)
                if actor == "author":
                    self.event["pull_request"]["user"]["login"] = "outsider"
                elif actor == "reviewer":
                    self.event["review"]["user"]["login"] = "outsider"
                else:
                    self.event["pull_request"]["head"]["repo"]["full_name"] = (
                        "fork/game"
                    )
                self.run_step()
        self.assertEqual(self.posts, [])

    def test_does_not_post_after_the_approval_is_dismissed_or_head_changes(self):
        clock = self.namespace["time"]

        def finish_with_new_head(_):
            self.run.update(status="completed", conclusion="failure")
            self.pr["head"]["sha"] = "c" * 40

        self.reviews.append(dict(REVIEW, state="DISMISSED"))
        self.run_step()
        self.assertEqual(self.posts, [])
        self.reviews.pop()
        self.run.update(status="in_progress", conclusion=None)
        clock.sleep.side_effect = finish_with_new_head
        self.run_step()
        clock.sleep.assert_called_once_with(10)
        self.assertEqual(self.posts, [])
