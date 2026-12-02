"""A synthetic Notion database and merged GitHub PR for network-free previews."""

from .fixtures import snapshot_from_fixture
from .github import GitHub
from .model import STATES, day_start
from .notion import Notion

TASKS = "40000000-0000-4000-8000-000000000001"
MILESTONES = "40000000-0000-4000-8000-000000000002"
REPO = "fixture/blossom"
PR_NUMBER = 17


def schema(source):
    columns = {
        "제목": ("title", "title", {}),
        "상태": ("status", "status", {"options": [{"name": v} for v in STATES]}),
        "일정": ("date", "date", {}),
    }
    if source == TASKS:
        columns.update(
            {
                "담당자": ("people", "people", {}),
                "마일스톤": ("relation", "relation", {"data_source_id": MILESTONES}),
                "우선순위": ("priority", "select", {"options": [{"name": "높음"}]}),
                "영역": ("area", "select", {}),
                "종류": ("category", "select", {}),
                "크기": ("size", "select", {}),
                "PR 링크": ("pr", "url", {}),
            }
        )
    else:
        del columns["상태"]
        columns.update(
            {
                "목표": ("goal", "rich_text", {}),
                "비고": ("notes", "rich_text", {}),
                "단계": (
                    "phase",
                    "select",
                    {"options": [{"name": v} for v in ("제작", "준비", "기획")]},
                ),
            }
        )
    return {
        "object": "data_source",
        "id": source,
        "properties": {
            name: {"id": key, "type": kind, kind: extra}
            for name, (key, kind, extra) in columns.items()
        },
    }


def page(value, source, at):
    def prop(key, kind, data):
        return {"id": key, "type": kind, kind: data}

    period = (
        None
        if value.start is None
        else {
            "start": str(value.start),
            "end": str(value.end) if value.end else None,
        }
    )
    fields = {
        "제목": prop("title", "title", [{"plain_text": value.title}]),
        "상태": prop("status", "status", {"name": value.status}),
        "일정": prop("date", "date", period),
    }
    if source == TASKS:
        fields.update(
            {
                "담당자": prop(
                    "people", "people", [{"id": owner} for owner in value.people]
                ),
                "마일스톤": prop(
                    "relation", "relation", [{"id": ms} for ms in value.milestones]
                ),
                "우선순위": prop("priority", "select", {"name": "높음"}),
                "영역": prop("area", "select", {"name": "가상 영역"}),
                "종류": prop("category", "select", {"name": "가상 종류"}),
                "크기": prop("size", "select", {"name": "가상 크기"}),
                "PR 링크": prop("pr", "url", value.pr_url),
            }
        )
    else:
        del fields["상태"]
        fields.update(
            {
                "목표": prop("goal", "rich_text", [{"plain_text": "가상 화면 확인"}]),
                "비고": prop("notes", "rich_text", [{"plain_text": "가상 비고"}]),
                "단계": prop("phase", "select", {"name": value.status}),
            }
        )
    return {
        "object": "page",
        "id": value.id,
        "url": value.url,
        "parent": {"type": "data_source_id", "data_source_id": source},
        "last_edited_time": day_start(at.date()).isoformat(),
        "properties": fields,
    }


class NotionFixture:
    def __init__(self, fixture, at):
        snapshot, self.owners = snapshot_from_fixture(fixture)
        self.sources = {
            source: [page(item, source, at) for item in items]
            for source, items in (
                (TASKS, snapshot.tasks),
                (MILESTONES, snapshot.milestones),
            )
        }
        self.card = self.sources[TASKS][0]
        self.patch = None
        self.pr = {
            "number": PR_NUMBER,
            "html_url": f"https://github.com/{REPO}/pull/{PR_NUMBER}",
            "base": {"ref": "main", "repo": {"full_name": REPO}},
            "state": "closed",
            "merged_at": day_start(at.date()).isoformat(),
            "created_at": day_start(at.date()).isoformat(),
            "updated_at": day_start(at.date()).isoformat(),
            "title": "가상 일정 점검을 반영한다",
            "body": f"## 노션 작업 카드\n\n{self.card['url']}?p={'f' * 32}#{'e' * 32}",
        }

    def query(self, source, query, options):
        pages = self.sources[source]
        cursor = options["data"].get("start_cursor")
        if cursor and cursor != "fixture-page-2":
            raise AssertionError("unexpected fixture cursor")
        items = pages[1:] if cursor else pages[:1]
        has_more = not cursor and len(pages) > 1
        return {
            "object": "list",
            "results": items,
            "has_more": has_more,
            "next_cursor": "fixture-page-2" if has_more else None,
        }

    def change(self, query, options):
        self.patch = options["data"]
        for value in self.card["properties"].values():
            if changed := self.patch["properties"].get(value["id"]):
                value.update(changed)
        return self.card

    def routes(self):
        routes = {}
        for source in self.sources:
            routes["GET", "api.notion.com", f"/v1/data_sources/{source}"] = schema(
                source
            )
            routes["POST", "api.notion.com", f"/v1/data_sources/{source}/query"] = (
                lambda q, p, source=source: self.query(source, q, p)
            )
        routes["GET", "api.notion.com", f"/v1/pages/{self.card['id']}"] = self.card
        routes["PATCH", "api.notion.com", f"/v1/pages/{self.card['id']}"] = self.change
        routes["GET", "api.github.com", f"/repos/{REPO}/pulls/{PR_NUMBER}"] = self.pr
        routes["GET", "api.github.com", f"/repos/{REPO}/pulls"] = [lambda *_: [self.pr]]
        return routes

    def notion(self, http):
        return Notion(http, "fixture", task_source=TASKS, milestone_source=MILESTONES)

    def github(self, http):
        return GitHub(http, "fixture", REPO)
