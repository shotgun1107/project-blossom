"""Run scheduled bot jobs or preview them with synthetic data."""

import argparse
import os
import sys
from datetime import date, datetime
from pathlib import Path

from . import alert, canvas, evening, morning, pr_sync, preview
from .github import GitHub
from .http import Http
from .model import KST, BotError, instant
from .notion import Notion
from .settings import (
    ANNOUNCEMENTS,
    DAILY,
    board_urls,
    canvas_target,
    owners_from,
    required,
)
from .slack import Slack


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
    return Notion(http, token).load()


def run_preview(args, at):
    result = preview.run(args.fixture, at, args.out)
    return f"작업 {result['tasks']}건 · 마일스톤 {result['milestones']}건 · 경보 {result['alerts']}건"


def run_job(args, at):
    if args.feature == "clock":
        github_output(day=at.date(), at=at.isoformat())
        return "기준 시각 설정"
    target = canvas_target() if args.feature == "canvas" else None
    ai = None
    if args.feature == "evening":
        ai = evening.settings()
        if ai is None:
            return "꺼짐 · 설정 비활성"
    http = Http()
    if args.feature in ("pr-prepare", "pr-sync"):
        github = GitHub(http, required("GITHUB_TOKEN"), required("GITHUB_REPOSITORY"))
        merge_sha = args.merge_sha if args.feature == "pr-prepare" else None
        number = (
            pr_sync.number_for_merge(github, merge_sha)
            if merge_sha is not None
            else args.number
        )
        synced = pr_sync.prepare(github, number, merge_sha=merge_sha)
        if args.feature == "pr-prepare":
            github_output(
                number=str(number),
                card=pr_sync.card_key(synced.page_id) if synced.page_id else "",
                at=synced.merged_at.isoformat(),
            )
            return "카드 검증 완료" if synced.page_id else "해당 없음 · 명시적으로 제외"
        notion = Notion(http, required("NOTION_TOKEN"))
        return pr_sync.apply(notion, synced, args.expected)
    if args.feature == "evening":
        slack = Slack(http, required("SLACK_BOT_TOKEN"))
        github = GitHub(http, required("GITHUB_TOKEN"), required("GITHUB_REPOSITORY"))
        snapshot = notion_snapshot(http)
        evidence = evening.collect(slack, github, snapshot, at)
        planned = evening.plan(
            http, *ai, evidence, at.date(), milestones=snapshot.milestones
        )
        evening.publish(slack, ANNOUNCEMENTS, at.date(), planned)
        return (
            f"입력 {planned['inputs']}건 · 사용 {planned['used']}건 "
            f"· 제외 {planned['omitted']}건 · 잘림 {planned['shortened']}건"
        )
    slack = Slack(http, required("SLACK_BOT_TOKEN"))
    if args.feature == "morning":
        owners = owners_from(required("NOTION_SLACK_OWNERS"))
        snapshot = notion_snapshot(http)
        planned = morning.plan(snapshot.tasks, owners, at.date())
        result = morning.publish(
            slack,
            DAILY,
            at.date(),
            planned,
            lambda: morning.gantt(snapshot.milestones, at.date()),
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
    canvas.publish(slack, target, content, at, initialize=args.initialize)
    return f"작업 {len(snapshot.tasks)}건 · 마일스톤 {len(snapshot.milestones)}건"


def parser():
    root = argparse.ArgumentParser(description=__doc__)
    commands = root.add_subparsers(dest="feature", required=True)
    fixture_preview = commands.add_parser("preview")
    fixture_preview.add_argument("--dry-run", required=True, action="store_true")
    fixture_preview.add_argument("--fixture", required=True, choices=["demo"])
    fixture_preview.add_argument("--at", required=True)
    fixture_preview.add_argument("--out", required=True, type=Path)
    commands.add_parser("clock").add_argument("--at")
    for name in ("pr-prepare", "pr-sync"):
        action = commands.add_parser(name)
        action.add_argument("--at")
        if name == "pr-prepare":
            source = action.add_mutually_exclusive_group(required=True)
            source.add_argument("--number")
            source.add_argument("--merge-sha")
        else:
            action.add_argument("--number", required=True)
            action.add_argument("--expected", required=True)
    for name in ("morning", "alert", "evening"):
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
