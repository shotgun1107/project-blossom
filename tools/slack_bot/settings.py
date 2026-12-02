"""Environment configuration for the scheduled jobs."""

import json
import os
import re

from .model import BotError, Owner, https_url, uuid

TASK_SOURCE = "427c2664-4137-8185-b36b-000bf7b96919"
MILESTONE_SOURCE = "427c2664-4137-81b8-a8f6-000bd727e6bf"
ANNOUNCEMENTS = "C0CMRC1QJN9"
DAILY = "C0CNRDC5TU0"


def required(name):
    value = os.getenv(name, "").strip()
    if not value:
        raise BotError("missing_" + name)
    return value


def canvas_target():
    target = os.getenv("SLACK_CANVAS_ID", "").strip()
    if re.fullmatch(r"F[A-Z0-9]+", target):
        return target
    code = "invalid_SLACK_CANVAS_ID" if target else "missing_SLACK_CANVAS_ID"
    raise BotError(
        f"{code} · 저장소 Settings → Secrets and variables → Actions → Variables에서 "
        "SLACK_CANVAS_ID에 대상 캔버스의 F로 시작하는 ID를 설정하세요"
    )


def boolean(name):
    value = os.getenv(name, "false").strip().lower()
    if value not in ("true", "false"):
        raise BotError("invalid_" + name)
    return value == "true"


def owners_from(value):
    try:
        owners = {}
        for owner_id, row in json.loads(value).items():
            if not row["name"].strip() or not re.fullmatch(
                r"[UW][A-Z0-9]+", row["slack_id"]
            ):
                raise ValueError()
            owners[uuid(owner_id)] = Owner(row["name"], row["slack_id"])
        if not owners or len({o.slack_id for o in owners.values()}) != len(owners):
            raise ValueError()
        return owners
    except (AttributeError, KeyError, TypeError, ValueError, BotError):
        raise BotError("invalid_NOTION_SLACK_OWNERS") from None


def board_urls():
    return https_url(required("NOTION_TASKS_URL")), https_url(
        required("NOTION_MILESTONES_URL")
    )
