"""Notion data source validation, complete reads, and conditional task updates."""

from urllib.parse import quote, unquote, urlencode

from .http import UncertainWrite, poll, rows
from .model import (
    STATES,
    BotError,
    Milestone,
    Snapshot,
    Task,
    https_url,
    instant,
    local_day,
    progress_by_milestone,
    uuid,
)
from .settings import MILESTONE_SOURCE, TASK_SOURCE

BASE = "https://api.notion.com/v1"


def column(properties, kind, *, name=None, matches=lambda prop: True):
    candidates = [
        prop
        for label, prop in properties.items()
        if prop["type"] == kind and (name is None or label == name) and matches(prop)
    ]
    if len(candidates) != 1 or not isinstance(candidates[0]["id"], str):
        raise BotError("notion_schema_" + kind)
    return candidates[0]


def milestone_state(properties):
    candidates = [
        prop
        for name, prop in properties.items()
        if name in ("상태", "단계") and prop["type"] in ("status", "select")
    ]
    if len(candidates) != 1:
        raise BotError("notion_schema_milestone_state")
    return candidates[0]


def state_of(fields, state):
    kind = state["type"]
    field = fields[state["id"]]
    if field["type"] != kind or field[kind] is None:
        raise BotError("notion_invalid_state_property")
    value = field[kind]["name"]
    if value not in {option["name"] for option in state[kind]["options"]}:
        raise BotError("notion_unexpected_state_option")
    return value


def richtext(value):
    return "".join(part["plain_text"] for part in value)


class Notion:
    def __init__(
        self, http, token, *, task_source=TASK_SOURCE, milestone_source=MILESTONE_SOURCE
    ):
        self.http = http
        self.task_source = task_source
        self.milestone_source = milestone_source
        self.headers = {
            "Authorization": f"Bearer {token}",
            "Notion-Version": "2026-03-11",
        }

    def call(self, method, path, data=None, *, read=True, query=None):
        url = BASE + path + ("?" + urlencode(query) if query else "")
        return self.http.request(
            method,
            url,
            service="notion",
            headers=self.headers,
            data=data,
            read=read,
        )

    def schema(self, source):
        try:
            response = self.call("GET", f"/data_sources/{source}")
            if response["object"] != "data_source" or uuid(response["id"]) != source:
                raise BotError("notion_source_id")
            return response["properties"]
        except BotError as exc:
            if str(exc) == "notion_http_404":
                raise BotError("notion_source_404_check_sharing_and_id") from None
            raise

    def task_write_schema(self, properties):
        state = column(properties, "status", name="상태")
        if {option["name"] for option in state["status"]["options"]} != set(STATES):
            raise BotError("notion_schema_status_options")
        return state["id"], column(properties, "url", name="PR 링크")["id"]

    def paginate(self, request):
        cursor = None
        seen = set()
        while True:
            result = request(
                {"page_size": 100, **({"start_cursor": cursor} if cursor else {})}
            )
            if result.get("object") != "list" or not isinstance(
                result.get("has_more"), bool
            ):
                raise BotError("notion_invalid_page")
            if not result["has_more"]:
                yield result
                return
            cursor = result.get("next_cursor")
            if not isinstance(cursor, str) or not cursor or cursor in seen:
                raise BotError("notion_invalid_cursor")
            seen.add(cursor)
            yield result

    def query(self, source):
        path = f"/data_sources/{source}/query"
        for page in self.paginate(lambda cursor: self.call("POST", path, cursor)):
            yield from rows(page, "results", "notion")

    def property_pages(self, page, column_id):
        # Property IDs returned by Notion may already be URL encoded.
        path = f"/pages/{page}/properties/{quote(unquote(column_id), safe='')}"
        return self.paginate(lambda cursor: self.call("GET", path, query=cursor))

    def people_or_relation(self, page, prop, kind):
        value = prop[kind]
        if prop.get("has_more") or len(value) >= 25:
            value = [
                item[kind]
                for response in self.property_pages(page, prop["id"])
                for item in rows(response, "results", "notion")
            ]
        return tuple(dict.fromkeys(uuid(item["id"]) for item in value))

    def page_fields(self, page, source):
        if (
            page["object"] != "page"
            or page.get("archived")
            or page.get("in_trash")
            or page["parent"]["type"] != "data_source_id"
            or uuid(page["parent"]["data_source_id"]) != source
        ):
            raise BotError("notion_wrong_or_inactive_page")
        return {prop["id"]: prop for prop in page["properties"].values()}

    def load(self):
        tasks = self.schema(self.task_source)
        milestones = self.schema(self.milestone_source)
        _, pr = self.task_write_schema(tasks)
        relation = column(
            tasks,
            "relation",
            matches=lambda prop: (
                uuid(prop["relation"]["data_source_id"]) == self.milestone_source
            ),
        )["id"]
        people = column(tasks, "people")["id"]
        priority = column(tasks, "select", name="우선순위")["id"]
        goal = column(milestones, "rich_text", name="목표")["id"]

        task_state = column(tasks, "status", name="상태")
        phase = milestone_state(milestones)

        def common(page, source, properties, state):
            fields = self.page_fields(page, source)
            period = fields[column(properties, "date")["id"]]["date"] or {}
            return fields, dict(
                id=uuid(page["id"]),
                url=https_url(page["url"]),
                title=richtext(fields[column(properties, "title")["id"]]["title"]),
                status=state_of(fields, state),
                start=local_day(period.get("start")),
                end=local_day(period.get("end")),
                edited_at=instant(page["last_edited_time"]),
            )

        task_rows = []
        for page in self.query(self.task_source):
            fields, item = common(page, self.task_source, tasks, task_state)
            task_rows.append(
                Task(
                    **item,
                    priority=(fields[priority]["select"] or {}).get("name"),
                    people=self.people_or_relation(
                        item["id"], fields[people], "people"
                    ),
                    milestones=self.people_or_relation(
                        item["id"], fields[relation], "relation"
                    ),
                    pr_url=fields[pr]["url"],
                )
            )
        progress = progress_by_milestone(task_rows)
        milestone_rows = []
        for page in self.query(self.milestone_source):
            fields, item = common(page, self.milestone_source, milestones, phase)
            milestone_rows.append(
                Milestone(
                    **item,
                    goal=richtext(fields[goal]["rich_text"]),
                    progress=progress.get(item["id"]),
                )
            )
        return Snapshot(tuple(task_rows), tuple(milestone_rows))

    def update_task_pr(self, page_id, pr_url):
        state_id, pr_id = self.task_write_schema(self.schema(self.task_source))
        path = f"/pages/{uuid(page_id)}"

        def current():
            page = self.call("GET", path)
            if uuid(page["id"]) != page_id:
                raise BotError("notion_wrong_or_inactive_page")
            fields = self.page_fields(page, self.task_source)
            return fields[state_id]["status"]["name"], fields[pr_id]["url"]

        state, link = current()
        if link and link != pr_url:
            raise BotError("notion_pr_link_conflict")
        if (state, link) == ("완료", pr_url):
            return "already_synced"
        patch = {
            "properties": {
                state_id: {"status": {"name": "완료"}},
                pr_id: {"url": pr_url},
            }
        }
        try:
            self.call("PATCH", path, patch, read=False)
        except UncertainWrite:
            pass

        def confirmation():
            state, link = current()
            if link and link != pr_url:
                raise BotError("notion_pr_link_conflict")
            if (state, link) == ("완료", pr_url):
                return "synced"
            return None

        if result := poll(confirmation, wait=self.http.wait):
            return result
        raise BotError("notion_patch_unconfirmed")
