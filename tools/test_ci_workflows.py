"""전체 도구 시험의 PyYAML로 CI 설정을 확인한다."""

from pathlib import Path
from unittest import TestCase

import yaml

ROOT = Path(__file__).resolve().parents[1]
WORKFLOWS = ROOT / ".github" / "workflows"


def workflow(name):
    return yaml.safe_load((WORKFLOWS / name).read_text(encoding="utf-8"))


def jobs():
    for path in sorted(WORKFLOWS.glob("*.yml")):
        if path.name == "review-zones.yml":  # 구역 검사 변경은 #184에서 다룬다.
            continue
        for name, job in workflow(path.name)["jobs"].items():
            yield path.name, name, job


class WorkflowTests(TestCase):
    def test_jobs_have_time_limits(self):
        for filename, name, job in jobs():
            with self.subTest(workflow=filename, job=name):
                self.assertGreater(job["timeout-minutes"], 0)

    def test_external_actions_are_pinned_and_checkout_does_not_save_credentials(self):
        for filename, name, job in jobs():
            for step in job["steps"]:
                action = step.get("uses")
                if not action or action.startswith("./"):
                    continue
                with self.subTest(workflow=filename, job=name, action=action):
                    self.assertRegex(action, r"@[0-9a-f]{40}$")
                    if action.startswith("actions/checkout@"):
                        self.assertIs(step["with"]["persist-credentials"], False)

    def test_issue_write_permission_is_local_to_card_job(self):
        card = workflow("issue-notion-card.yml")
        self.assertEqual(card["permissions"], {})
        self.assertEqual(
            card["jobs"]["link-card"]["permissions"],
            {"contents": "read", "issues": "write"},
        )

    def test_pip_cache_covers_requirements_including_test_dependencies(self):
        for name, job, requirements in [
            ("pr-rules.yml", "style", "tools/requirements-lint.txt"),
            ("slack-bot-tests.yml", "fixtures", "tools/requirements-test.txt"),
            ("slack-morning.yml", "publish", "tools/slack_bot/requirements.txt"),
        ]:
            with self.subTest(workflow=name, job=job):
                steps = workflow(name)["jobs"][job]["steps"]
                (setup,) = [
                    step["with"]
                    for step in steps
                    if step.get("uses", "").startswith("actions/setup-python@")
                ]
                self.assertEqual(setup["cache"], "pip")
                manifest = Path(requirements)
                inputs = {requirements}
                for line in (ROOT / manifest).read_text(encoding="utf-8").splitlines():
                    if line.startswith("-r "):
                        inputs.add((manifest.parent / line[3:].strip()).as_posix())
                self.assertCountEqual(
                    setup["cache-dependency-path"].splitlines(), inputs
                )
