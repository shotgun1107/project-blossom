"""Run scheduled bot jobs or preview them with synthetic data."""

import argparse
from datetime import date, datetime
import json
import os
from pathlib import Path
import sys

from . import alert, canvas, morning, pr_sync
from .fixture_notion import NotionFixture, PR_NUMBER
from .fixtures import snapshot_from_fixture
from .fixtures_http import FixtureHttp
from .github import GitHub
from .http import Http
from .model import BotError, KST, instant, milestone_delays, today_tasks, windows
from .notion import Notion
from .settings import ANNOUNCEMENTS, DAILY, board_urls, owners_from, required
from .slack import Slack


def write_json(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def github_output(**values):
    if path := os.getenv("GITHUB_OUTPUT"):
        with open(path, "a", encoding="utf-8") as outputs:
            for key, value in values.items():
                outputs.write(f"{key}={value}\n")


def summary(feature, day, result):
    line = f"{feature} | {day or '-'} | {result}"
    print(line)
    if path := os.getenv("GITHUB_STEP_SUMMARY"):
        with open(path, "a", encoding="utf-8") as report:
            report.write(line + "\n\n")


def scheduled_at(at):
    if target := os.getenv("TARGET_DATE"):
        try:
            day = date.fromisoformat(target)
            if str(day) != target or day > at.date():
                raise ValueError()
        except ValueError:
            raise BotError("invalid_target_date") from None
        return datetime.combine(day, at.timetz())
    return at


def notion_snapshot(http):
    token = required("NOTION_TOKEN")
    function = required("NOTION_ROLLUP_FUNCTION")
    unit = required("NOTION_ROLLUP_UNIT")
    return Notion(http, token).load(function, unit)


def run_preview(args, at):
    snapshot, owners = snapshot_from_fixture(args.fixture)
    result = {key: len(tasks) for key, tasks in windows(snapshot.tasks, at.date()).items()}
    result["today"] = len(today_tasks(snapshot.tasks, at.date()))
    delays, missing = milestone_delays(snapshot.milestones, at.date())
    result.update(alerts=len(delays), missing_dates=missing)
    args.out.mkdir(parents=True, exist_ok=True)
    markdown = canvas.render(snapshot, at, "https://example.test/tasks", "https://example.test/milestones")
    (args.out / "canvas.md").write_text(markdown + "\n", encoding="utf-8")
    (args.out / "gantt.png").write_bytes(morning.gantt(snapshot.milestones, at.date()))
    write_json(args.out / "morning.json", morning.plan(snapshot.tasks, owners, at.date()))
    write_json(args.out / "alert.json", alert.plan(snapshot, at.date()))
    fixture = NotionFixture(args.fixture, at)
    http = FixtureHttp(fixture.routes())
    sync = pr_sync.prepare(fixture.github(http), PR_NUMBER)
    pr_sync.apply(fixture.notion(http), sync, pr_sync.card_key(sync.page_id))
    write_json(args.out / "pr-patch.json", fixture.patch)
    write_json(args.out / "summary.json", result)
    return ", ".join(f"{field}={count}" for field, count in result.items())


def run_job(args, at):
    if args.feature == "clock":
        github_output(day=at.date(), at=at.isoformat())
        return "기준 시각 설정"
    http = Http()
    if args.feature in ("pr-prepare", "pr-sync"):
        github = GitHub(http, required("GITHUB_TOKEN"), required("GITHUB_REPOSITORY"))
        synced = pr_sync.prepare(github, args.number)
        if args.feature == "pr-prepare":
            github_output(card=pr_sync.card_key(synced.page_id) if synced.page_id else "", at=synced.merged_at.isoformat())
            return "카드 검증 완료" if synced.page_id else "해당 없음 · 명시적으로 제외"
        notion = Notion(http, required("NOTION_TOKEN"))
        return pr_sync.apply(notion, synced, args.expected)
    slack = Slack(http, required("SLACK_BOT_TOKEN"))
    if args.feature == "morning":
        owners = owners_from(required("NOTION_SLACK_OWNERS"))
        snapshot = notion_snapshot(http)
        planned = morning.plan(snapshot.tasks, owners, at.date())
        result = morning.publish(
            slack, DAILY, at.date(), planned, lambda: morning.gantt(snapshot.milestones, at.date()),
        )
        return f"{result} · 전체 {planned['tasks']}건"
    snapshot = notion_snapshot(http)
    if args.feature == "alert":
        planned = alert.plan(snapshot, at.date())
        alert.publish(slack, ANNOUNCEMENTS, at.date(), planned)
        return (
            f"판정 {planned['evaluated']}건 · 날짜 미정 {planned['missing_dates']}건 "
            f"· 경보 {planned['alerts']}건"
        )
    task_url, milestone_url = board_urls()
    content = canvas.render(snapshot, at, task_url, milestone_url)
    canvas.publish(slack, ANNOUNCEMENTS, content, at, initialize=args.initialize)
    return f"작업 {len(snapshot.tasks)}건 · 마일스톤 {len(snapshot.milestones)}건"


def parser():
    root = argparse.ArgumentParser(description=__doc__)
    commands = root.add_subparsers(dest="feature", required=True)
    preview = commands.add_parser("preview")
    preview.add_argument("--dry-run", required=True, action="store_true")
    preview.add_argument("--fixture", required=True, choices=["demo"])
    preview.add_argument("--at", required=True)
    preview.add_argument("--out", required=True, type=Path)
    commands.add_parser("clock").add_argument("--at")
    for name in ("pr-prepare", "pr-sync"):
        action = commands.add_parser(name)
        action.add_argument("--at")
        action.add_argument("--number", required=True)
        if name == "pr-sync":
            action.add_argument("--expected", required=True)
    for name in ("morning", "alert"):
        commands.add_parser(name).add_argument("--at")
    canvas_parser = commands.add_parser("canvas")
    canvas_parser.add_argument("--at")
    canvas_parser.add_argument("--initialize", action="store_true")
    return root


def main(argv=None):
    args = parser().parse_args(argv)
    day = None
    try:
        at = instant(args.at) if args.at else datetime.now(KST)
        if args.feature == "clock":
            at = scheduled_at(at)
        day = at.date()
        handler = run_preview if args.feature == "preview" else run_job
        summary(args.feature, day, handler(args, at))
        return 0
    except BotError as exc:
        summary(args.feature, day, f"오류 {exc} · 설정 또는 입력 확인 후 재실행")
    except (KeyError, ValueError, TypeError, AttributeError, IndexError):
        summary(args.feature, day, "오류 invalid_response · 데이터 계약 확인 후 재실행")
    except OSError:
        summary(args.feature, day, "오류 local_io · 출력 경로 확인 후 재실행")
    return 1


if __name__ == "__main__":
    sys.exit(main())
