"""Manage a single section of the announcements channel canvas."""

import re

from .http import UncertainWrite, poll, rows
from .model import BotError, https_url, milestone_key, progress_text, windows

MARKER = "Blossom 일정 현황 · 자동 생성"
END_MARKER = "Blossom 일정 현황 · 끝"


def markdown(text):
    text = " ".join(text.split())
    for marker in (MARKER, END_MARKER):
        text = text.replace(marker, "Blossom 일정 현황")
    return re.sub(r"([\\\[\]()<>*_\x60~&#])", r"\\\1", text)


def link(url, title):
    url = https_url(url).replace("(", "%28").replace(")", "%29")
    return f"[{markdown(title)}]({url})"


def reference(at):
    return f"기준 {at.isoformat(sep=' ', timespec='seconds')} KST"


def remaining(due, day):
    if not due:
        return "미정"
    days = (due - day).days
    if not days:
        return "D-day"
    return f"D−{days}" if days > 0 else f"D+{-days}"


def render(snapshot, at, task_url, milestone_url):
    lines = [MARKER, reference(at), link(milestone_url, "마일스톤 보드")]
    for m in sorted(snapshot.milestones, key=milestone_key):
        period = f"{m.start} ~ {m.due}" if m.start else "미정"
        progress = progress_text(m.progress)
        if m.progress is not None:
            blocks = int(m.progress / 10)
            progress = "■" * blocks + "□" * (10 - blocks) + f" {progress}"
        lines.append(
            f"{link(m.url, m.title)} · {period} · {m.status} · {progress} · {remaining(m.due, at.date())}"
        )
    if not snapshot.milestones:
        lines.append("등록된 마일스톤 0건")
    groups = windows(snapshot.tasks, at.date())
    for key, label in (("overdue", "기한 초과"), ("upcoming", "임박"), ("blocked", "막힘")):
        tasks = groups[key]
        lines.append(f"**{label} {len(tasks)}건**")
        lines.extend(f"• {link(t.url, t.title)} · {t.due or '미정'}" for t in tasks[:5])
        if len(tasks) > 5:
            lines.append(f"외 {len(tasks) - 5}건")
    lines.extend((link(task_url, "수정은 노션에서"), END_MARKER))
    # Markdown hard breaks preserve a single paragraph.
    return "  \n".join(lines)


def canvas_id(slack, channel):
    value = slack.call("conversations.info", read=True, channel=channel)["channel"]
    if value["id"] != channel:
        raise BotError("slack_wrong_channel")
    canvas = (value.get("properties") or {}).get("canvas")
    if not canvas:
        return None
    result = canvas.get("file_id") if isinstance(canvas, dict) else canvas
    if not isinstance(result, str) or not re.fullmatch(r"F[A-Z0-9]+", result):
        raise BotError("slack_invalid_canvas")
    return result


def section(slack, target, text):
    response = slack.call(
        "canvases.sections.lookup", read=True, post=True,
        canvas_id=target, criteria={"contains_text": text},
    )
    matches = rows(response, "sections", "slack")
    if not matches:
        return None
    if len(matches) != 1 or not isinstance(matches[0].get("id"), str) or not matches[0]["id"]:
        raise BotError("slack_canvas_section_ambiguous")
    return matches[0]["id"]


def schedule_section(slack, target):
    start = section(slack, target, MARKER)
    end = section(slack, target, END_MARKER)
    if start != end:
        raise BotError("slack_canvas_section_split")
    return start


def publish(slack, channel, content, at, *, initialize=False):
    target = canvas_id(slack, channel)
    document = {"type": "markdown", "markdown": content}
    if target is None:
        try:
            response = slack.call("conversations.canvases.create", channel_id=channel, document_content=document)
            expected = response["canvas_id"]
        except UncertainWrite:
            expected = None
        target = poll(lambda: canvas_id(slack, channel), wait=slack.http.wait)
        if not target or (expected is not None and target != expected):
            raise BotError("slack_canvas_tab_unconfirmed")
    else:
        current = schedule_section(slack, target)
        if not current and not initialize:
            raise BotError("slack_canvas_marker_missing")
        change = {"operation": "replace" if current else "insert_at_end", "document_content": document}
        if current:
            change["section_id"] = current
        try:
            slack.call("canvases.edit", canvas_id=target, changes=[change])
        except UncertainWrite:
            pass

    def confirmed():
        marker = schedule_section(slack, target)
        return marker if marker and marker == section(slack, target, reference(at)) else None

    if poll(confirmed, wait=slack.http.wait) is None:
        raise BotError("slack_canvas_section_unconfirmed")
