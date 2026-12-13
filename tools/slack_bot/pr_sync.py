"""Resolve a merged PR's declared Notion card, then update exactly that page."""

import hashlib
import re
from dataclasses import dataclass
from datetime import datetime
from urllib.parse import urlsplit

from .http import poll
from .model import BotError, https_url, instant, uuid

HEADING = re.compile(r"^##[ \t]+노션 작업 카드[ \t]*$")
UUID_PATTERN = (
    r"(?:[a-fA-F0-9]{32}|[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12})"
)
HOSTS = {"notion.so", "www.notion.so", "app.notion.com"}


def field(body):
    if not isinstance(body, str):
        raise BotError("pr_card_missing")
    sections = []
    active = False
    fence = None
    for line in re.sub(r"<!--.*?-->", "", body, flags=re.DOTALL).splitlines():
        stripped = line.strip()
        delimiter = re.match(r"^([\x60~])\1{2,}", stripped)
        if fence is not None:
            if (
                delimiter
                and stripped.rstrip(fence[0]) == ""
                and len(stripped) >= len(fence)
            ):
                fence = None
            continue
        if delimiter:
            fence = delimiter[0]
            if active:
                sections[-1].append(fence)
            continue
        if HEADING.fullmatch(line):
            sections.append([])
            active = True
        elif re.match(r"^#{1,2}[ \t]", line):
            active = False
        elif active and stripped:
            sections[-1].append(stripped)
    if len(sections) != 1 or len(sections[0]) != 1:
        raise BotError("pr_card_missing_or_ambiguous")
    return sections[0][0]


def card_id(value):
    if value == "해당 없음":
        return None
    if value.startswith("<") and value.endswith(">"):
        value = value[1:-1]
    target = urlsplit(https_url(value))
    if target.hostname not in HOSTS:
        raise BotError("pr_card_invalid_url")
    if target.hostname == "app.notion.com":
        match = re.fullmatch(r"/p/(" + UUID_PATTERN + r")/?", target.path)
    else:
        match = re.search(r"(?:/|-)(" + UUID_PATTERN + r")/?$", target.path)
    if match is None:
        raise BotError("pr_card_invalid_url")
    return uuid(match[1])


@dataclass(frozen=True)
class Sync:
    page_id: str | None
    pr_url: str
    merged_at: datetime


def merged_to_main(pull):
    return (
        pull["base"]["ref"] == "main"
        and bool(pull.get("merged_at"))
        and pull["state"] == "closed"
    )


def number_for_merge(github, sha):
    def read():
        numbers = [
            pull["number"]
            for pull in github.commit_pulls(sha)
            if github.is_own_pull(pull)
            and merged_to_main(pull)
            and pull["merge_commit_sha"] == sha
        ]
        if len(numbers) > 1:
            raise BotError("github_merge_pr_ambiguous")
        return numbers[0] if numbers else None

    # The push may arrive before the merged PR is visible through the API.
    number = poll(read, wait=github.http.wait)
    if number is None:
        raise BotError("github_merge_pr_not_found")
    return number


def prepare(github, number, *, merge_sha=None):
    pull = github.pull(number)
    if not merged_to_main(pull):
        raise BotError("github_pr_not_merged_to_main")
    if merge_sha is not None and pull["merge_commit_sha"] != merge_sha:
        raise BotError("github_wrong_merge_sha")
    return Sync(
        card_id(field(pull["body"])), pull["html_url"], instant(pull["merged_at"])
    )


def card_key(page_id):
    return hashlib.sha256(page_id.encode()).hexdigest()


def apply(notion, sync, expected):
    if sync.page_id is None or card_key(sync.page_id) != expected:
        raise BotError("pr_card_changed_after_validation")
    return notion.update_task_pr(sync.page_id, sync.pr_url)
