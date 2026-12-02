"""Shared calendar and schedule rules."""

from collections import Counter
from dataclasses import dataclass
from datetime import date, datetime, time, timedelta, timezone
from decimal import Decimal
from urllib.parse import urlsplit
from uuid import UUID
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

try:
    KST = ZoneInfo("Asia/Seoul")
except ZoneInfoNotFoundError:
    KST = timezone(timedelta(hours=9), "Asia/Seoul")

STATES = ("대기", "할 일", "진행 중", "검토 중", "막힘", "완료")
ACTIVE = ("진행 중", "검토 중", "막힘")


class BotError(Exception):
    """The exception message is safe to include in public Actions logs."""


def instant(value):
    try:
        result = datetime.fromisoformat(value)
        if result.utcoffset() is not None:
            return result.astimezone(KST)
    except (ValueError, TypeError, OverflowError):
        pass
    raise BotError("invalid_timestamp")


def local_day(value):
    if value is None:
        return None
    try:
        return date.fromisoformat(value)
    except (ValueError, TypeError):
        return instant(value).date()


def day_start(day):
    return datetime.combine(day, time.min, KST)


def uuid(value):
    try:
        return str(UUID(value))
    except (ValueError, TypeError, AttributeError):
        raise BotError("invalid_uuid") from None


def https_url(value):
    try:
        parsed = urlsplit(value)
        if (
            parsed.scheme == "https"
            and parsed.hostname
            and not parsed.username
            and not parsed.password
            and parsed.port in (None, 443)
            and not any(ord(c) <= 32 or c in "<>\\|" for c in value)
        ):
            return value
    except (ValueError, TypeError, AttributeError):
        pass
    raise BotError("invalid_https_url")


@dataclass(frozen=True)
class ScheduleItem:
    id: str
    url: str
    title: str
    status: str
    start: date | None = None
    end: date | None = None
    edited_at: datetime | None = None

    def __post_init__(self):
        if not isinstance(self.status, str) or not self.status.strip():
            raise BotError("unexpected_status")
        if self.end and (not self.start or self.end < self.start):
            raise BotError("invalid_period")

    @property
    def due(self):
        return self.end or self.start


@dataclass(frozen=True)
class Task(ScheduleItem):
    people: tuple[str, ...] = ()
    milestones: tuple[str, ...] = ()
    priority: str | None = None
    pr_url: str | None = None

    def __post_init__(self):
        super().__post_init__()
        if self.status not in STATES:
            raise BotError("unexpected_status")


@dataclass(frozen=True)
class Milestone(ScheduleItem):
    progress: Decimal | None = None
    goal: str | None = None

    def __post_init__(self):
        super().__post_init__()
        if self.progress is not None and (
            not self.progress.is_finite() or not 0 <= self.progress <= 100
        ):
            raise BotError("invalid_progress")


@dataclass(frozen=True)
class Snapshot:
    tasks: tuple[Task, ...]
    milestones: tuple[Milestone, ...]

    def __post_init__(self):
        for pages in (self.tasks, self.milestones):
            if len({page.id for page in pages}) != len(pages):
                raise BotError("duplicate_page")


@dataclass(frozen=True)
class Owner:
    name: str
    slack_id: str


def task_key(task):
    return task.due or date.max, task.title, task.id


def milestone_key(milestone):
    return (
        milestone.start or date.max,
        milestone.due or date.max,
        milestone.title,
        milestone.id,
    )


def progress_by_milestone(tasks):
    total, completed = Counter(), Counter()
    for task in tasks:
        total.update(task.milestones)
        if task.status == "완료":
            completed.update(task.milestones)
    return {
        milestone: Decimal(100 * completed[milestone]) / count
        for milestone, count in total.items()
    }


def percent(value):
    return format(value.quantize(Decimal("0.01")), "f").rstrip("0").rstrip(".")


def progress_text(value):
    return "산정 전" if value is None else percent(value) + "%"


def windows(tasks, today):
    active = [t for t in tasks if t.status != "완료"]
    return {
        "overdue": sorted((t for t in active if t.due and t.due < today), key=task_key),
        "upcoming": sorted(
            (
                t
                for t in active
                if t.due and today <= t.due <= today + timedelta(days=3)
            ),
            key=task_key,
        ),
        "blocked": sorted((t for t in active if t.status == "막힘"), key=task_key),
    }


def today_tasks(tasks, today):
    selected = (
        t
        for t in tasks
        if t.status != "완료"
        and (
            t.status in ACTIVE
            or (t.due and t.due <= today)
            or (t.start and t.due and t.start <= today <= t.due)
        )
    )

    def rank(task):
        if task.status == "막힘":
            return 0
        if task.due and task.due < today:
            return 1
        if task.due == today:
            return 2
        return 3

    return sorted(selected, key=lambda t: (rank(t), *task_key(t)))


def by_owner(tasks, owners):
    assigned = {owner_id: [] for owner_id in owners}
    unassigned, unknown = [], []
    for task in tasks:
        if not task.people:
            unassigned.append(task)
        for person in dict.fromkeys(task.people):
            if person in assigned:
                assigned[person].append(task)
        if any(person not in assigned for person in task.people):
            unknown.append(task)
    return assigned, unassigned, unknown


@dataclass(frozen=True)
class Delay:
    milestone: Milestone
    expected: Decimal
    gap: Decimal | None


def milestone_delays(milestones, today):
    delays, missing = [], 0
    for m in sorted(milestones, key=milestone_key):
        if not m.start:
            missing += 1
            continue
        if today < m.start or m.progress == 100:
            continue
        elapsed = (today - m.start).days
        duration = (m.due - m.start).days + 1
        expected = Decimal(100 * min(elapsed, duration)) / duration
        gap = None if m.progress is None else expected - m.progress
        if today > m.due or (gap is not None and gap >= 20):
            delays.append(Delay(m, expected, gap))
    return delays, missing
