"""Render and post the daily Gantt image and task list."""

import os
import re
from datetime import timedelta
from io import BytesIO
from pathlib import Path

from .http import UncertainWrite, poll
from .model import BotError, by_owner, day_start, milestone_key, today_tasks
from .slack import link

MAX_TEXT = 3_200


def font_spec():
    path = os.getenv("GANTT_FONT_PATH")
    if path:
        return path, int(os.getenv("GANTT_FONT_INDEX", "0"))
    if os.name == "nt":
        fonts = Path(os.environ["WINDIR"]) / "Fonts"
        for name in ("NotoSansKR-VF.ttf", "malgun.ttf"):
            if (fonts / name).is_file():
                return str(fonts / name), 0
    return "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc", 1


def wrap(title, font, width):
    lines, line = [], ""
    for character in " ".join(title.split()):
        if line and font.getlength(line + character) > width:
            prefix, space, suffix = line.rpartition(" ")
            lines.append(prefix if space else line)
            line = suffix if space else ""
        if line or not character.isspace():
            line += character
    return lines + [line]


def gantt(milestones, today):
    try:
        from PIL import Image, ImageDraw, ImageFont

        filename, index = font_spec()

        def load_font(size, weight):
            font = ImageFont.truetype(filename, size, index=index)
            try:
                font.set_variation_by_name(weight)
            except (OSError, ValueError):
                # The Linux CJK collection uses static faces.
                pass
            return font

        large = load_font(35, "Bold")
        body = load_font(27, "Medium")
        small = load_font(23, "Regular")
        if bytes(body.getmask("한")) == bytes(body.getmask("\uffff")):
            raise BotError("gantt_korean_font_missing")
    except (ImportError, OSError, ValueError):
        raise BotError("gantt_korean_font_or_pillow") from None

    dated = [m for m in sorted(milestones, key=milestone_key) if m.start]
    names = [wrap(m.title, body, 320) for m in dated]
    heights = [max(100, 38 * len(lines) + 59) for lines in names]
    image = Image.new("RGB", (900, 205 + sum(heights)), "#f8f7f3")
    draw = ImageDraw.Draw(image)
    draw.text((32, 24), "Blossom 마일스톤", fill="#15262d", font=large)
    draw.text((34, 80), f"오늘 {today} KST", fill="#17597b", font=body)
    if not dated:
        draw.text((34, 135), "등록된 기간 없음", fill="#33474d", font=body)
    else:
        first = min(today, *(m.start for m in dated)) - timedelta(days=1)
        last = max(today, *(m.due for m in dated)) + timedelta(days=1)
        span = (last - first).days

        def x(day):
            return 390 + round(460 * (day - first).days / span)

        ticks = [
            first + timedelta(days=n)
            for n in range(0, span + 1, max(1, (span + 3) // 4))
        ]
        top, bottom = 165, image.height - 32
        for tick in ticks:
            draw.text(
                (x(tick), 125),
                tick.strftime("%m/%d"),
                fill="#33474d",
                font=small,
                anchor="mt",
            )
            draw.line((x(tick), top, x(tick), bottom), fill="#d9dfdb", width=2)
        y = top
        for m, lines, height in zip(dated, names, heights):
            draw.multiline_text(
                (34, y + 9), "\n".join(lines), fill="#15262d", font=body, spacing=4
            )
            draw.text((34, y + height - 43), m.status, fill="#33474d", font=small)
            middle = y + height // 2
            color = "#a74930" if m.status == "막힘" else "#416e59"
            left, right = x(m.start), x(m.due)
            if m.start == m.due:
                draw.ellipse(
                    (left - 10, middle - 10, left + 10, middle + 10), fill=color
                )
            else:
                draw.rounded_rectangle(
                    (left, middle - 12, max(left + 4, right), middle + 12),
                    8,
                    fill=color,
                )
            draw.line((34, y + height, 865, y + height), fill="#d9dfdb", width=2)
            y += height
        draw.line((x(today), top - 8, x(today), bottom), fill="#156a9a", width=4)

    output = BytesIO()
    image.save(output, format="PNG")
    return output.getvalue()


def marker(day):
    return f"Blossom 오늘 일정 {day}"


def filename(day):
    return f"blossom-gantt-{day}.png"


def reply_marker(day, page):
    return f"{marker(day)} · 목록 {page}"


def plan(tasks, owners, day):
    selected = today_tasks(tasks, day)
    assigned, unassigned, unknown = by_owner(selected, owners)
    sections = [
        (f"<@{owners[key].slack_id}>", cards) for key, cards in assigned.items()
    ]
    sections.extend((("미배정", unassigned), ("매핑 필요", unknown)))
    counts = " · ".join(f"{label} {len(cards)}건" for label, cards in sections)
    lines = [
        f"{label} · {link(card.url, card.title[:300])} · {card.status} · {card.due or '미정'}"
        for label, cards in sections
        for card in cards
    ]
    heading = f"{marker(day)}\n전체 {len(selected)}건\n{counts}"
    if len(heading) + 80 >= MAX_TEXT:
        raise BotError("morning_counts_too_long")
    head, tail = [], []
    size = len(heading) + 80
    for line in lines:
        if len(line) + 100 >= MAX_TEXT:
            raise BotError("morning_task_line_too_long")
        if not tail and size + len(line) + 1 <= MAX_TEXT:
            head.append(line)
            size += len(line) + 1
        else:
            tail.append(line)
    replies = []
    for line in tail:
        if not replies or len(replies[-1]) + len(line) + 1 > MAX_TEXT:
            replies.append(reply_marker(day, len(replies) + 1))
        replies[-1] += "\n" + line
    comment = "\n".join([heading, f"후속 목록 {len(replies)}개", *head])
    return {
        "filename": filename(day),
        "initial_comment": comment,
        "replies": replies,
        "tasks": len(selected),
    }


def parent_message(slack, channel, day, file_id=None):
    matches = []
    target = marker(day) + "\n"
    for message in slack.history(channel, oldest=int(day_start(day).timestamp())):
        files = [f for f in message.get("files", []) if f.get("name") == filename(day)]
        text = message.get("text", "")
        if not files:
            if text.startswith(target) and slack.owned(message):
                raise BotError("morning_file_unconfirmed")
            continue
        bot, user = slack.author
        owned_file = any(f.get("user") == user or f.get("bot_id") == bot for f in files)
        owned_message = slack.owned(message)
        if not owned_file and not owned_message:
            continue
        if (
            len(files) != 1
            or not owned_file
            or not owned_message
            or (file_id and files[0].get("id") != file_id)
        ):
            raise BotError("morning_file_conflict")
        comment = files[0].get("initial_comment")
        if not text.startswith(target) and isinstance(comment, dict):
            text = comment.get("comment", "")
        if not text.startswith(target):
            raise BotError("morning_comment_unconfirmed")
        matches.append({**message, "text": text})
    if len(matches) > 1:
        raise BotError("morning_duplicate_publication")
    return matches[0] if matches else None


def complete_replies(slack, channel, day, parent, planned):
    match = re.search(r"^후속 목록 ([0-9]+)개$", parent["text"], re.MULTILINE)
    if not match:
        raise BotError("morning_reply_count_missing")
    expected = int(match[1])
    if not expected:
        return
    thread = parent["ts"]
    history = list(slack.replies(channel, thread))
    existing = {
        number: slack.find_message(history, reply_marker(day, number))
        for number in range(1, expected + 1)
    }
    missing = [number for number, message in existing.items() if message is None]
    if not missing:
        return
    if (
        expected != len(planned["replies"])
        or parent["text"] != planned["initial_comment"]
        or any(
            message and message["text"] != planned["replies"][number - 1]
            for number, message in existing.items()
        )
    ):
        raise BotError("morning_resume_input_changed")
    for number in missing:
        key = reply_marker(day, number)

        def find():
            return slack.find_message(slack.replies(channel, thread), key)

        slack.message(channel, planned["replies"][number - 1], find, parent=thread)


def publish(slack, channel, day, planned, render):
    parent = parent_message(slack, channel, day)
    if parent:
        complete_replies(slack, channel, day, parent, planned)
        return "기존 게시 확인"
    png = render()
    ticket = slack.call(
        "files.getUploadURLExternal",
        filename=planned["filename"],
        length=len(png),
        alt_txt=f"{day} Blossom 마일스톤 일정",
    )
    file_id = ticket["file_id"]
    slack.upload_bytes(ticket["upload_url"], png)
    try:
        result = slack.call(
            "files.completeUploadExternal",
            files=[{"id": file_id, "title": planned["filename"]}],
            channel_id=channel,
            initial_comment=planned["initial_comment"],
        )
        if not any(file.get("id") == file_id for file in result.get("files", [])):
            raise UncertainWrite("slack_upload_completion_unconfirmed")
        if not planned["replies"]:
            return "게시 완료"
    except UncertainWrite:
        pass
    parent = poll(
        lambda: parent_message(slack, channel, day, file_id), wait=slack.http.wait
    )
    if not parent:
        raise BotError("morning_upload_unconfirmed")
    complete_replies(slack, channel, day, parent, planned)
    return "게시 완료"
