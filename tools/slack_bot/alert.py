"""Consolidate delayed milestones into one dated Slack message."""

from decimal import Decimal

from .model import day_start, milestone_delays, task_key
from .slack import link


def marker(day):
    return f"Blossom 마일스톤 경보 {day}"


def percent(value):
    return format(value.quantize(Decimal("0.01")), "f").rstrip("0").rstrip(".")


def plan(snapshot, day):
    delays, missing = milestone_delays(snapshot.milestones, day)
    lines = [marker(day)]
    for delay in delays:
        m = delay.milestone
        actual = "산정 전" if m.progress is None else percent(m.progress) + "%"
        gap = "미정" if delay.gap is None else percent(delay.gap) + "%p"
        lines.append(
            f"{link(m.url, m.title)} · 기대 {percent(delay.expected)}% / 실제 {actual} "
            f"· 격차 {gap} · 기한 {m.due}"
        )
        blocked = sorted(
            (t for t in snapshot.tasks if t.status == "막힘" and m.id in t.milestones),
            key=task_key,
        )
        lines.append("막힌 카드 " + (", ".join(link(t.url, t.title) for t in blocked) or "0건"))
    return {
        "evaluated": len(snapshot.milestones) - missing, "missing_dates": missing,
        "alerts": len(delays), "text": "\n".join(lines) if delays else None,
    }


def find(slack, channel, day):
    return slack.find_message(
        slack.history(channel, oldest=int(day_start(day).timestamp())), marker(day),
    )


def publish(slack, channel, day, planned):
    def search():
        return find(slack, channel, day)

    previous = search()
    if text := planned["text"]:
        slack.message(channel, text, search, existing=previous)
    elif previous:
        slack.message(channel, f"{marker(day)}\n지연 경보 해소 · 현재 0건", search, existing=previous)
