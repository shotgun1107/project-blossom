"""GitHub REST reads constrained to the workflow's repository."""

import re
from urllib.parse import urlencode

from .model import BotError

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
        url = f"{BASE}/repos/{self.repository}/pulls{path}"
        if query:
            url += "?" + urlencode(query)
        return self.http.request(
            "GET", url, service="github", headers=self.headers, read=True,
            **({"array": True} if array else {}),
        )

    def pull(self, number):
        if not re.fullmatch(r"[1-9][0-9]{0,9}", str(number)):
            raise BotError("github_invalid_pr_number")
        pull = self.call(f"/{number}")
        if pull["number"] != int(number) or not self.is_own_pull(pull):
            raise BotError("github_wrong_pull_request")
        return pull

    def is_own_pull(self, pull):
        repo = self.repository.casefold()
        expected = f"https://github.com/{repo}/pull/{pull['number']}"
        return (
            pull["base"]["repo"]["full_name"].casefold() == repo
            and pull["html_url"].casefold() == expected
        )
