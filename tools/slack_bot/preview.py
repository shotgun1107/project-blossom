"""Run each integration against an in-memory server with synthetic data."""

import json
from html import escape
from urllib.parse import parse_qs

from . import alert, canvas, evening, morning, pr_sync
from .fixture_notion import PR_NUMBER, NotionFixture
from .fixtures_http import FixtureHttp
from .model import day_start
from .slack import Slack

ANNOUNCEMENTS = "CDEMOANN"
DAILY = "CDEMODAILY"
CANVAS_ID = "FDEMOCANVAS"


def fixed_summary(provider):
    keys = dict.fromkeys(evening.KINDS, [])
    keys["결정"] = [{"text": "가상 간트의 기준 날짜를 확인했다.", "refs": [1]}]
    output = json.dumps(keys, ensure_ascii=False)
    if provider == "anthropic":
        return {
            "stop_reason": "end_turn",
            "content": [{"type": "text", "text": output}],
        }
    return {
        "status": "completed",
        "output": [
            {
                "type": "message",
                "content": [{"type": "output_text", "text": output}],
            }
        ],
    }


class SlackFixture:
    def __init__(self, at):
        self.sections = {
            "S1": "기존 안내 앞",
            "S2": canvas.MARKER + "\n" + canvas.END_MARKER,
            "S3": "기존 안내 뒤",
        }
        self.accepted = None
        self.threads = {}
        self.ts = int(at.timestamp()) - 20
        self.messages = {ANNOUNCEMENTS: [], DAILY: []}
        start = int(day_start(at.date()).timestamp())
        parent = f"{start - 100}.000001"
        reply = f"{int(at.timestamp()) - 1}.000001"
        self.messages[DAILY].append(
            {"ts": parent, "user": "UDEMO2", "text": "가상 메모", "latest_reply": reply}
        )
        self.threads[(DAILY, parent)] = [
            {
                "ts": reply,
                "user": "UDEMO1",
                "text": "가상 간트의 기준 날짜를 확인했다.",
            }
        ]

    def add_message(self, channel, text, *, thread=None, **extra):
        self.ts += 1
        result = {
            "ts": f"{self.ts}.000000",
            "text": text,
            "bot_id": "BDEMO",
            "user": "UDEMO",
            **extra,
        }
        if thread:
            self.threads.setdefault((channel, thread), []).append(result)
        else:
            self.messages[channel].append(result)
        return result

    def history(self, query, options):
        query = parse_qs(query)
        channel = query["channel"][0]
        oldest = int(query.get("oldest", ["0"])[0])
        messages = [
            m for m in self.messages[channel] if int(m["ts"].split(".")[0]) >= oldest
        ]
        return {"ok": True, "messages": messages}

    def replies(self, query, options):
        query = parse_qs(query)
        channel, thread = query["channel"][0], query["ts"][0]
        return {"ok": True, "messages": self.threads.get((channel, thread), [])}

    def post(self, query, options):
        payload = options["data"]
        channel = payload["channel"]
        message = self.add_message(
            channel, payload["text"], thread=payload.get("thread_ts")
        )
        return {"ok": True, "channel": channel, "ts": message["ts"], "message": message}

    def canvas_payload(self, options):
        payload = options["data"]
        if payload["canvas_id"] != CANVAS_ID:
            raise AssertionError("unexpected fixture canvas ID")
        return payload

    def get_content(self, query, options):
        if self.canvas_payload(options)["content_type"] != "html":
            raise AssertionError("expected fixture canvas HTML")
        return {
            "ok": True,
            "content": "".join(
                "<p>" + escape(value).replace("\n", "<br>") + "</p>"
                for value in self.sections.values()
            ),
        }

    def lookup(self, query, options):
        text = self.canvas_payload(options)["criteria"]["contains_text"]
        return {
            "ok": True,
            "sections": [{"id": k} for k, v in self.sections.items() if text in v],
        }

    def edit(self, query, options):
        (change,) = self.canvas_payload(options)["changes"]
        if change["operation"] != "replace" or change["section_id"] != "S2":
            raise AssertionError("fixture canvas edit touched an unrelated section")
        self.sections["S2"] = change["document_content"]["markdown"]
        return {"ok": True}

    def upload(self, query, options):
        if options["headers"] != {"Content-Type": "image/png"} or not options[
            "data"
        ].startswith(b"\x89PNG"):
            raise AssertionError("fixture upload was not an unauthenticated PNG")
        self.accepted = options["data"]

    def share(self, query, options):
        payload = options["data"]
        if not self.accepted or payload["channel_id"] != DAILY:
            raise AssertionError("fixture file not ready")
        (file,) = payload["files"]
        self.add_message(
            DAILY,
            payload["initial_comment"],
            files=[{"id": file["id"], "name": file["title"], "user": "UDEMO"}],
        )
        return {"ok": True, "files": [file]}

    def routes(self):
        return {
            ("POST", "slack.com", "/api/auth.test"): {
                "ok": True,
                "bot_id": "BDEMO",
                "user_id": "UDEMO",
            },
            ("GET", "slack.com", "/api/conversations.history"): self.history,
            ("GET", "slack.com", "/api/conversations.replies"): self.replies,
            ("POST", "slack.com", "/api/canvases.getContent"): self.get_content,
            ("POST", "slack.com", "/api/canvases.sections.lookup"): self.lookup,
            ("POST", "slack.com", "/api/canvases.edit"): self.edit,
            ("POST", "slack.com", "/api/chat.postMessage"): self.post,
            ("POST", "slack.com", "/api/files.getUploadURLExternal"): {
                "ok": True,
                "file_id": "FDEMO",
                "upload_url": "https://files.slack.com/upload/fixture",
            },
            ("POST", "files.slack.com", "/upload/fixture"): self.upload,
            ("POST", "slack.com", "/api/files.completeUploadExternal"): self.share,
        }


def run(fixture, at, output):
    database = NotionFixture(fixture, at)
    workspace = SlackFixture(at)
    http = FixtureHttp(
        {
            **database.routes(),
            **workspace.routes(),
            ("POST", "api.openai.com", "/v1/responses"): fixed_summary("openai"),
        }
    )
    notion, github = database.notion(http), database.github(http)
    slack = Slack(http, "fixture")
    day = at.date()
    snapshot = notion.load()
    text = canvas.render(
        snapshot, at, "https://example.test/tasks", "https://example.test/milestones"
    )
    canvas.publish(slack, CANVAS_ID, text, at)
    png = morning.gantt(snapshot.milestones, day)
    daily = morning.plan(snapshot.tasks, database.owners, day)
    morning.publish(slack, DAILY, day, daily, lambda: png)
    alarms = alert.plan(snapshot, day)
    alert.publish(slack, ANNOUNCEMENTS, day, alarms)
    sync = pr_sync.prepare(github, PR_NUMBER)
    pr_sync.apply(notion, sync, pr_sync.card_key(sync.page_id))
    evening_snapshot = notion.load()
    record = evening.collect(
        slack, github, evening_snapshot, at, channels=(ANNOUNCEMENTS, DAILY)
    )
    digest = evening.plan(
        http,
        "openai",
        "fixture",
        "fixture-model",
        record,
        day,
        milestones=evening_snapshot.milestones,
    )
    parent = evening.publish(slack, ANNOUNCEMENTS, day, digest)
    result = {
        "date": str(day),
        "tasks": len(snapshot.tasks),
        "milestones": len(snapshot.milestones),
        "today": daily["tasks"],
        "alerts": alarms["alerts"],
        "evening_inputs": digest["inputs"],
        "requests_to_fixture": len(http.calls),
    }
    files = {
        "canvas.md": (workspace.sections["S2"] + "\n").encode(),
        "gantt.png": workspace.accepted,
        "morning.json": daily,
        "alert.json": alarms,
        "pr-patch.json": database.patch,
        "evening.json": {**digest, "thread_ts": parent},
        "summary.json": result,
    }
    output.mkdir(parents=True, exist_ok=True)
    for name, value in files.items():
        data = (
            value
            if isinstance(value, bytes)
            else (json.dumps(value, ensure_ascii=False, indent=2) + "\n").encode()
        )
        (output / name).write_bytes(data)
    return result
