"""Link a newly opened GitHub issue to its Notion task card."""

import json
import re
from itertools import count
from pathlib import Path
from urllib.parse import urlencode

from .github import BASE, GitHub
from .http import Http, rows
from .model import BotError, uuid
from .notion import Notion, column, richtext
from .pr_sync import card_id
from .settings import required

TODO = "할 일"


def issue_details(event, repository):
    issue = event["issue"]
    number = issue["number"]
    title = issue["title"]
    url = f"https://github.com/{repository}/issues/{number}"
    if (
        event["action"] != "opened"
        or type(number) is not int
        or number < 1
        or issue["html_url"].casefold() != url.casefold()
        or not isinstance(title, str)
        or not title.strip()
    ):
        raise BotError("github_invalid_issue_event")
    return number, url, title


def check_board(notion, board_url):
    database_id = card_id(board_url)
    if database_id is None:
        raise BotError("notion_invalid_tasks_url")
    database = notion.call("GET", f"/databases/{database_id}")
    if (
        database["object"] != "database"
        or uuid(database["id"]) != database_id
        or notion.task_source
        not in {
            uuid(source["id"]) for source in rows(database, "data_sources", "notion")
        }
    ):
        raise BotError("notion_wrong_tasks_board")


def first_line_links(block):
    kind = block["type"]
    content = block[kind]
    if kind in ("bookmark", "embed", "link_preview"):
        yield content["url"]
    elif "rich_text" in content:
        first_line = []
        for part in rows(content, "rich_text", "notion"):
            text, *next_line = re.split(r"\r\n?|\n", part["plain_text"], maxsplit=1)
            first_line.append(text)
            if text.strip() and part.get("href"):
                yield part["href"]
            if next_line:
                break
        yield from re.findall(r"https://[^\s<>()\[\]]+", "".join(first_line))


def candidate_ids(notion, title):
    """Read matching titles first, keeping every other ID for the link check."""

    def query(cursor):
        # Restrict the returned properties, not the rows: titles can change.
        return notion.call(
            "POST",
            f"/data_sources/{notion.task_source}/query",
            cursor,
            query={"filter_properties": "title"},
        )

    seen = set()
    deferred = []
    for batch in notion.paginate(query):
        if batch.get("request_status", {}).get("type") == "incomplete":
            raise BotError("notion_incomplete_card_query")
        for page in rows(batch, "results", "notion"):
            fields = notion.page_fields(page, notion.task_source)
            page_id = uuid(page["id"])
            if page_id in seen:
                continue
            seen.add(page_id)
            parts = fields.get("title", {}).get("title")
            if title is None or (parts and richtext(parts) == title):
                yield page_id
            else:
                deferred.append(page_id)
    yield from deferred


def find_card(notion, issue_url, title=None):
    for page_id in candidate_ids(notion, title):
        path = f"/blocks/{page_id}/children"
        children = notion.paginate(
            lambda cursor: notion.call("GET", path, query={**cursor, "page_size": 1})
        )
        first_block = next(
            (
                block
                for result in children
                for block in rows(result, "results", "notion")
            ),
            None,
        )
        if first_block is not None and any(
            re.split(r"[?#]", link, maxsplit=1)[0].rstrip("/.,").casefold()
            == issue_url.casefold()
            for link in first_line_links(first_block)
        ):
            return page_id
    return None


def ensure_card(notion, board_url, issue_url, title):
    check_board(notion, board_url)
    if page_id := find_card(notion, issue_url, title):
        return page_id

    properties = notion.schema(notion.task_source)
    title_id = column(properties, "title")["id"]
    state = column(properties, "status", name="상태")
    if TODO not in {option["name"] for option in state["status"]["options"]}:
        raise BotError("notion_schema_status_options")
    # A failed or uncertain create stays failed. A rerun searches again before writing.
    page = notion.call(
        "POST",
        "/pages",
        {
            "parent": {"type": "data_source_id", "data_source_id": notion.task_source},
            "properties": {
                title_id: {"title": [{"type": "text", "text": {"content": title}}]},
                state["id"]: {"status": {"name": TODO}},
            },
            "children": [
                {
                    "type": "paragraph",
                    "paragraph": {
                        "rich_text": [
                            {
                                "type": "text",
                                "text": {
                                    "content": issue_url,
                                    "link": {"url": issue_url},
                                },
                            }
                        ],
                    },
                }
            ],
        },
        read=False,
    )
    notion.page_fields(page, notion.task_source)
    return uuid(page["id"])


def ensure_comment(github, number, page_id):
    path = f"{BASE}/repos/{github.repository}/issues/{number}/comments"
    card_url = f"https://app.notion.com/p/{page_id.replace('-', '')}"
    body = f"노션 작업 카드\n\n<{card_url}>"
    options = {"service": "github", "headers": github.headers}
    for page in count(1):
        query = urlencode({"per_page": 100, "page": page})
        comments = github.http.request(
            "GET", f"{path}?{query}", read=True, array=True, **options
        )
        if any(
            comment["body"] == body
            and comment["user"]["login"] == "github-actions[bot]"
            for comment in comments
        ):
            return
        if len(comments) < 100:
            break
    github.http.request("POST", path, data={"body": body}, **options)


def run(event, github, notion, board_url):
    number, issue_url, title = issue_details(event, github.repository)
    page_id = ensure_card(notion, board_url, issue_url, title)
    ensure_comment(github, number, page_id)


def main():
    try:
        http = Http()
        github = GitHub(http, required("GITHUB_TOKEN"), required("GITHUB_REPOSITORY"))
        notion = Notion(http, required("NOTION_TOKEN"))
        event = json.loads(
            Path(required("GITHUB_EVENT_PATH")).read_text(encoding="utf-8")
        )
        run(event, github, notion, required("NOTION_TASKS_URL"))
    except BotError as exc:
        print(f"오류 {exc}")
        return 1
    except (KeyError, ValueError, TypeError, AttributeError, OSError):
        print("오류 issue_notion_card_invalid_input_or_response")
        return 1
    print("노션 카드와 이슈 댓글 확인 완료")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
