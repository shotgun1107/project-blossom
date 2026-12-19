"""GitHub REST reads constrained to the workflow's repository."""

import re
from urllib.parse import urlencode

from .model import BotError, instant

BASE = "https://api.github.com"


class GitHub:
    def __init__(self, http, token, repository):
        if not re.fullmatch(r"[A-Za-z0-9_-]+/[A-Za-z0-9_.-]+", repository):
            raise BotError("github_invalid_repository")
        self.http = http
        self.repository = repository
        self.headers = {
            "Authorization": f"Bearer {token}",
            "Accept": "application/vnd.github+json",
        }

    def call(self, path, query=None, *, array=False):
        url = f"{BASE}/repos/{self.repository}{path}"
        if query:
            url += "?" + urlencode(query)
        return self.http.request(
            "GET",
            url,
            service="github",
            headers=self.headers,
            read=True,
            **({"array": True} if array else {}),
        )

    def pull(self, number):
        if not re.fullmatch(r"[1-9][0-9]{0,9}", str(number)):
            raise BotError("github_invalid_pr_number")
        pull = self.call(f"/pulls/{number}")
        if pull["number"] != int(number) or not self.is_own_pull(pull):
            raise BotError("github_wrong_pull_request")
        return pull

    def commit_pulls(self, sha):
        if not re.fullmatch(r"[0-9a-f]{40}", sha):
            raise BotError("github_invalid_merge_sha")
        return self.call(f"/commits/{sha}/pulls", array=True)

    def is_own_pull(self, pull):
        repo = self.repository.casefold()
        expected = f"https://github.com/{repo}/pull/{pull['number']}"
        return (
            pull["base"]["repo"]["full_name"].casefold() == repo
            and pull["html_url"].casefold() == expected
        )

    def updated_pulls(self, start):
        size = 100
        page = 1
        seen = set()
        previous_update = None
        while True:
            batch = self.call(
                "/pulls",
                {
                    "state": "all",
                    "sort": "updated",
                    "direction": "desc",
                    "per_page": size,
                    "page": page,
                },
                array=True,
            )
            for pull in batch:
                updated = instant(pull["updated_at"])
                if previous_update is not None and updated > previous_update:
                    raise BotError("github_pulls_out_of_order")
                if pull["number"] in seen or not self.is_own_pull(pull):
                    raise BotError("github_invalid_pulls_page")
                previous_update = updated
                seen.add(pull["number"])
                if updated >= start:
                    yield pull
            if len(batch) < size or (
                previous_update is not None and previous_update < start
            ):
                return
            page += 1
