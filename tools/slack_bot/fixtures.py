"""Synthetic fixture inputs for offline runs."""

import json
from pathlib import Path

from .model import BotError, Milestone, Snapshot, Task, local_day, progress_by_milestone
from .settings import owners_from


def read_fixture(name):
    if name != "demo":
        raise BotError("unknown_fixture")
    return json.loads(
        (Path(__file__).parent / "fixtures" / "demo.json").read_text(encoding="utf-8")
    )


def page_url(page_id):
    return "https://app.notion.com/p/" + page_id.replace("-", "")


def person_id(number):
    return f"10000000-0000-4000-8000-{number:012d}"


def snapshot_from_fixture(name):
    source = read_fixture(name)

    def common(row):
        return dict(
            id=row["id"],
            url=page_url(row["id"]),
            title=row["title"],
            status=row["status"],
            start=local_day(row.get("start")),
            end=local_day(row.get("end")),
        )

    milestone_ids = [row["id"] for row in source["milestones"]]
    tasks = tuple(
        Task(
            **common(row),
            people=tuple(person_id(n) for n in row.get("people", [])),
            milestones=tuple(milestone_ids[n - 1] for n in row.get("milestones", [])),
        )
        for row in source["tasks"]
    )
    progress = progress_by_milestone(tasks)
    milestones = tuple(
        Milestone(**common(row), progress=progress.get(row["id"]))
        for row in source["milestones"]
    )
    return Snapshot(tasks, milestones), owners_from(json.dumps(source["owners"]))
