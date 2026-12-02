"""Scripted transport. Unregistered requests fail without opening a socket."""

from collections import deque
from collections.abc import Callable
from urllib.parse import urlsplit


class FixtureHttp:
    def __init__(self, routes):
        self.routes = {}
        for endpoint, response in routes.items():
            canonical = (endpoint[0],) + tuple(endpoint[1:])
            self.routes[canonical] = (
                deque(response) if isinstance(response, list) else response
            )
        self.calls = []

    def wait(self, seconds):
        pass

    def request(self, method, url, **options):
        target = urlsplit(url)
        key = (method, target.netloc, target.path)
        self.calls.append((key, target.query, options))
        if target.scheme != "https" or key not in self.routes:
            raise AssertionError(
                f"unexpected fixture request: {method} {target.netloc} {target.path}"
            )
        value = self.routes[key]
        if isinstance(value, deque):
            if not value:
                raise AssertionError(
                    f"fixture response exhausted: {method} {target.path}"
                )
            value = value.popleft()
        if isinstance(value, Exception):
            raise value
        if isinstance(value, Callable):
            return value(target.query, options)
        return value
