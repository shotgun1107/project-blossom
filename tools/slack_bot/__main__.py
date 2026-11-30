"""Run scheduled bot jobs or preview them with synthetic data."""

import argparse
from datetime import datetime
import json
import os
from pathlib import Path
import sys

from .fixtures import snapshot_from_fixture
from .model import BotError, KST, instant, milestone_delays, today_tasks, windows


def write_json(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def summary(feature, day, result):
    line = f"{feature} | {day or '-'} | {result}"
    print(line)
    if path := os.getenv("GITHUB_STEP_SUMMARY"):
        with open(path, "a", encoding="utf-8") as report:
            report.write(line + "\n\n")


def run_preview(args, at):
    snapshot, _ = snapshot_from_fixture(args.fixture)
    result = {key: len(tasks) for key, tasks in windows(snapshot.tasks, at.date()).items()}
    result["today"] = len(today_tasks(snapshot.tasks, at.date()))
    delays, missing = milestone_delays(snapshot.milestones, at.date())
    result.update(alerts=len(delays), missing_dates=missing)
    args.out.mkdir(parents=True, exist_ok=True)
    write_json(args.out / "summary.json", result)
    return ", ".join(f"{field}={count}" for field, count in result.items())


def parser():
    root = argparse.ArgumentParser(description=__doc__)
    commands = root.add_subparsers(dest="feature", required=True)
    preview = commands.add_parser("preview")
    preview.add_argument("--dry-run", required=True, action="store_true")
    preview.add_argument("--fixture", required=True, choices=["demo"])
    preview.add_argument("--at", required=True)
    preview.add_argument("--out", required=True, type=Path)
    return root


def main(argv=None):
    args = parser().parse_args(argv)
    day = None
    try:
        at = instant(args.at) if args.at else datetime.now(KST)
        day = at.date()
        summary(args.feature, day, run_preview(args, at))
        return 0
    except BotError as exc:
        summary(args.feature, day, f"오류 {exc} · 설정 또는 입력 확인 후 재실행")
    except OSError:
        summary(args.feature, day, "오류 local_io · 출력 경로 확인 후 재실행")
    return 1


if __name__ == "__main__":
    sys.exit(main())
