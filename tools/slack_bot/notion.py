"""Notion data source validation, complete reads, and conditional task updates."""

from decimal import Decimal
from urllib.parse import quote, unquote, urlencode

from .http import UncertainWrite, poll, rows
from .model import BotError, Milestone, Snapshot, STATES, Task, https_url, instant, local_day, uuid
from .settings import MILESTONE_SOURCE, TASK_SOURCE

BASE = "https://api.notion.com/v1"


def column(properties, kind, *, name=None, matches=lambda prop: True):
    candidates = [
        prop for label, prop in properties.items()
        if prop["type"] == kind and (name is None or label == name) and matches(prop)
    ]
    if len(candidates) != 1 or not isinstance(candidates[0]["id"], str):
        raise BotError("notion_schema_" + kind)
    return candidates[0]


def richtext(value):
    return "".join(part["plain_text"] for part in value)


class Notion:
    def __init__(self, http, token, *, task_source=TASK_SOURCE, milestone_source=MILESTONE_SOURCE):
        self.http = http
        self.task_source = task_source
        self.milestone_source = milestone_source
        self.headers = {"Authorization": f"Bearer {token}", "Notion-Version": "2026-03-11"}

    def call(self, method, path, data=None, *, read=True, query=None):
        url = BASE + path + ("?" + urlencode(query) if query else "")
        return self.http.request(
            method, url, service="notion", headers=self.headers, data=data, read=read,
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
        state = column(properties, "status")
        if {option["name"] for option in state["status"]["options"]} != set(STATES):
            raise BotError("notion_schema_status_options")
        return state["id"], column(properties, "url", name="PR 링크")["id"]

    def paginate(self, request):
        cursor = None
        seen = set()
        while True:
            result = request({"page_size": 100, **({"start_cursor": cursor} if cursor else {})})
            if result.get("object") != "list" or not isinstance(result.get("has_more"), bool):
                raise BotError("notion_invalid_page")
            if not result["has_more"]:
                yield result
                return
            cursor = result.get("next_cursor")
            if not isinstance(cursor, str) or not cursor or cursor in seen:
                raise BotError("notion_invalid_cursor")
            seen.add(cursor)
            yield result

    def query(self, source, filters=None):
        path = f"/data_sources/{source}/query"
        for page in self.paginate(lambda cursor: self.call("POST", path, {**(filters or {}), **cursor})):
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

    def progress(self, page, prop, function, unit):
        value = prop["rollup"]
        if value["type"] == "incomplete" or prop.get("has_more"):
            for response in self.property_pages(page, prop["id"]):
                rows(response, "results", "notion")
            value = response["property_item"]["rollup"]
        if value["type"] != "number" or value["function"] != function:
            raise BotError("notion_rollup_type_or_function")
        number = value["number"]
        if number is None:
            return None
        if type(number) not in (int, float):
            raise BotError("notion_rollup_number")
        return Decimal(str(number)) * (100 if unit == "ratio" else 1)

    def page_fields(self, page, source):
        if (page["object"] != "page" or page.get("archived") or page.get("in_trash")
                or page["parent"]["type"] != "data_source_id"
                or uuid(page["parent"]["data_source_id"]) != source):
            raise BotError("notion_wrong_or_inactive_page")
        return {prop["id"]: prop for prop in page["properties"].values()}

    def load(self, rollup_function, unit):
        if unit not in ("ratio", "percent") or not rollup_function:
            raise BotError("notion_rollup_configuration")
        tasks = self.schema(self.task_source)
        milestones = self.schema(self.milestone_source)
        _, pr = self.task_write_schema(tasks)
        relation = column(
            tasks, "relation", matches=lambda prop: (
                uuid(prop["relation"]["data_source_id"]) == self.milestone_source
            ),
        )["id"]
        progress = column(
            milestones, "rollup", matches=lambda prop: prop["rollup"]["function"] == rollup_function,
        )["id"]
        people = column(tasks, "people")["id"]
        priority = column(tasks, "select")["id"]
        goal = column(milestones, "rich_text")["id"]

        def common(page, source, properties):
            fields = self.page_fields(page, source)
            period = fields[column(properties, "date")["id"]]["date"] or {}
            return fields, dict(
                id=uuid(page["id"]), url=https_url(page["url"]),
                title=richtext(fields[column(properties, "title")["id"]]["title"]),
                status=fields[column(properties, "status")["id"]]["status"]["name"],
                start=local_day(period.get("start")), end=local_day(period.get("end")),
                edited_at=instant(page["last_edited_time"]),
            )

        task_rows = []
        for page in self.query(self.task_source):
            fields, item = common(page, self.task_source, tasks)
            task_rows.append(Task(
                **item,
                priority=(fields[priority]["select"] or {}).get("name"),
                people=self.people_or_relation(item["id"], fields[people], "people"),
                milestones=self.people_or_relation(item["id"], fields[relation], "relation"),
                pr_url=fields[pr]["url"],
            ))
        milestone_rows = []
        for page in self.query(self.milestone_source):
            fields, item = common(page, self.milestone_source, milestones)
            milestone_rows.append(Milestone(
                **item, goal=richtext(fields[goal]["rich_text"]),
                progress=self.progress(item["id"], fields[progress], rollup_function, unit),
            ))
        return Snapshot(tuple(task_rows), tuple(milestone_rows))

    def edited(self, start, at):
        filters = {"filter": {"and": [
            {"timestamp": "last_edited_time", "last_edited_time": {"on_or_after": start.isoformat()}},
            {"timestamp": "last_edited_time", "last_edited_time": {"on_or_before": at.isoformat()}},
        ]}}
        for source in (self.task_source, self.milestone_source):
            schema = self.schema(source)
            title = column(schema, "title")["id"]
            status = column(schema, "status")["id"]
            for page in self.query(source, filters):
                fields = self.page_fields(page, source)
                edited_at = instant(page["last_edited_time"])
                state = fields[status]["status"]["name"]
                if state not in STATES:
                    raise BotError("unexpected_status")
                if start <= edited_at <= at:
                    yield edited_at, richtext(fields[title]["title"]), state, https_url(page["url"])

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
        patch = {"properties": {state_id: {"status": {"name": "완료"}}, pr_id: {"url": pr_url}}}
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
