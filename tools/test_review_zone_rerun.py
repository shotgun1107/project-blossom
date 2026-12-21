"""Exercise the workflow's write step with GitHub API responses, without a token."""

import json
from copy import deepcopy
from pathlib import Path
from unittest import TestCase

import yaml

REPO = "team/game"
REPO_ID = 1234
HEAD = "a" * 40
ROOT = f"repos/{REPO}"
PULL = f"{ROOT}/pulls/184"
REVIEW = {"user": {"login": "artist"}, "state": "APPROVED", "commit_id": HEAD}
PR = {
    "number": 184,
    "base": {"ref": "main", "repo": {"id": REPO_ID}, "sha": "b" * 40},
    "head": {"ref": "fix/probe", "repo": {"id": REPO_ID}, "sha": HEAD},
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
        path = path.with_name("review-zones-rerun.yml")
        self.rerun = yaml.safe_load(path.read_text(encoding="utf-8"))
        run = self.rerun["jobs"]["rerun"]["steps"][0]["run"]
        _, script = run.split("<<'PY'\n", 1)
        script, _ = script.rsplit("\nPY", 1)
        self.namespace = {"__name__": "zone_rerun_test"}
        exec(compile(script, str(path), "exec"), self.namespace)
        self.namespace["api"] = self.api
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
            "path": ".github/workflows/review-zones.yml",
            "head_sha": HEAD,
            "head_branch": "fix/probe",
            "head_repository": {"id": REPO_ID},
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
        self.on_jobs = None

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
        if endpoint == f"{ROOT}/actions/runs/42":
            return json.dumps(self.run)
        attempt = self.run["run_attempt"]
        if endpoint == f"{ROOT}/actions/runs/42/attempts/{attempt}/jobs?per_page=100":
            if self.on_jobs:
                self.on_jobs()
            return json.dumps([{"jobs": [job]} for job in self.jobs])
        self.fail(f"Unexpected API request: {endpoint} {options}")

    def run_step(self):
        self.namespace["rerun"](self.event, REPO, REPO_ID)

    def approve_during_run(self):
        self.run.update(status="in_progress", conclusion=None, run_attempt=1)
        self.event["review"]["submitted_at"] = "2026-12-11T00:00:00Z"
        self.run_step()
        self.assertEqual(self.posts, [])

    def complete_original_run(self):
        self.run["updated_at"] = "2026-12-11T00:03:10Z"
        self.run.update(status="completed", conclusion="failure", run_attempt=1)
        self.event = {"action": "completed", "workflow_run": deepcopy(self.run)}

    def test_retries_only_the_current_prs_failed_preview_from_latest_attempt(self):
        self.run_pages.insert(
            0,
            [
                dict(self.run, id=10, display_title="PR #185 구역"),
                dict(self.run, id=11, head_sha="c" * 40),
                dict(self.run, id=12, event="pull_request_review"),
                dict(self.run, id=13, head_branch="fix/other"),
                dict(self.run, id=14, head_repository={"id": 9999}),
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

    def test_completion_190_seconds_after_approval_retries_only_failed_preview(self):
        self.approve_during_run()
        self.complete_original_run()
        self.run_step()
        self.assertEqual(self.posts, [f"{ROOT}/actions/jobs/51/rerun"])

    def test_completion_event_does_not_retry_when_attempt_has_already_changed(self):
        self.complete_original_run()
        self.run["run_attempt"] = 2
        self.run_step()
        self.assertEqual(self.posts, [])

    def test_only_rerun_requests_are_serialized_without_cancellation(self):
        triggers = self.rerun[True]  # PyYAML's YAML 1.1 uses True for 'on'.
        self.assertEqual(triggers["workflow_run"]["workflows"], [self.workflow["name"]])
        self.assertEqual(triggers["workflow_run"]["types"], ["completed"])
        self.assertIn("workflow_call", triggers)
        self.assertNotIn("workflow_run", self.workflow[True])
        self.assertEqual(
            self.workflow["jobs"]["rerun"]["uses"],
            "./.github/workflows/review-zones-rerun.yml",
        )
        self.assertNotIn("concurrency", self.workflow)
        jobs = self.rerun["jobs"]
        self.assertEqual(jobs["rerun"]["concurrency"]["queue"], "max")
        self.assertFalse(jobs["rerun"]["concurrency"]["cancel-in-progress"])
        self.assertNotIn("actions", self.workflow["permissions"])

    def test_ignores_fork_and_nonmember_author_or_reviewer(self):
        original = deepcopy(self.event)
        for actor in ("author", "reviewer", "fork"):
            with self.subTest(actor=actor):
                self.event = deepcopy(original)
                self.pr = deepcopy(PR)
                if actor == "author":
                    self.event["pull_request"]["user"]["login"] = "outsider"
                    self.pr["user"]["login"] = "outsider"
                elif actor == "reviewer":
                    self.event["review"]["user"]["login"] = "outsider"
                else:
                    self.event["pull_request"]["head"]["repo"]["id"] = 9999
                self.run_step()
        self.assertEqual(self.posts, [])

    def test_late_completion_skips_dismissed_approval(self):
        self.approve_during_run()
        self.reviews.append(dict(REVIEW, state="DISMISSED"))
        self.complete_original_run()
        self.run_step()
        self.assertEqual(self.posts, [])

    def test_late_completion_skips_new_head(self):
        self.approve_during_run()
        self.pr["head"]["sha"] = "c" * 40
        self.complete_original_run()
        self.run_step()
        self.assertEqual(self.posts, [])

    def test_rechecks_head_after_listing_failed_jobs(self):
        self.complete_original_run()
        self.on_jobs = lambda: self.pr["head"].update(sha="c" * 40)
        self.run_step()
        self.assertEqual(self.pr["head"]["sha"], "c" * 40)
        self.assertEqual(self.posts, [])

    def test_rechecks_approval_after_listing_failed_jobs(self):
        self.complete_original_run()
        self.on_jobs = lambda: self.reviews.append(dict(REVIEW, state="DISMISSED"))
        self.run_step()
        self.assertEqual(self.reviews[-1]["state"], "DISMISSED")
        self.assertEqual(self.posts, [])

    def test_late_completion_rejects_wrong_source(self):
        original = self.run
        for change in (
            {"path": ".github/workflows/other.yml"},
            {"head_repository": {"id": 9999}},
            {"event": "pull_request_review"},
            {"pull_requests": [PR, dict(PR, number=185)]},
        ):
            with self.subTest(change=change):
                self.run = dict(self.run, **change)
                self.complete_original_run()
                self.run_step()
                self.assertEqual(self.posts, [])
                self.run = original
