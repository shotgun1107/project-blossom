"""Small JSON transport with bounded read retries and explicit uncertain writes."""

import http.client
import json
from random import uniform
from time import sleep
from urllib.error import HTTPError, URLError
from urllib.request import HTTPRedirectHandler, Request, build_opener

from .model import BotError


class UncertainWrite(BotError):
    """The remote service may have accepted the request."""


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


class Http:
    def __init__(self, opener=None, wait=sleep, jitter=uniform):
        self.open = (opener or build_opener(NoRedirect())).open
        self.wait = wait
        self.jitter = jitter

    def request(
        self,
        method,
        url,
        *,
        service,
        headers=None,
        data=None,
        read=False,
        raw=False,
        array=False,
    ):
        headers = dict(headers or {})
        if isinstance(data, dict):
            data = json.dumps(data, allow_nan=False).encode()
            headers["Content-Type"] = "application/json; charset=utf-8"
        req = Request(url, data=data, headers=headers, method=method)
        for attempt in range(3):
            try:
                with self.open(req, timeout=30) as response:
                    if raw:
                        if response.status != 200:
                            raise BotError(f"{service}_http_{response.status}")
                        return None
                    value = json.loads(response.read())
                    if not isinstance(value, list if array else dict):
                        raise ValueError()
                    return value
            except HTTPError as exc:
                delay = None
                code = exc.code
                if code == 429:
                    try:
                        delay = max(0, int(exc.headers.get("Retry-After", "1")))
                    except ValueError:
                        delay = 1
                exc.close()
                if code == 429 and attempt < 2:
                    self.wait(delay)
                    continue
                if code >= 500 or code == 408:
                    if not read:
                        raise UncertainWrite(f"{service}_write_uncertain") from None
                    if attempt < 2:
                        self.backoff(attempt)
                        continue
                raise BotError(f"{service}_http_{code}") from None
            except (URLError, OSError, http.client.HTTPException):
                if not read:
                    raise UncertainWrite(f"{service}_write_uncertain") from None
                if attempt == 2:
                    raise BotError(f"{service}_transport") from None
                self.backoff(attempt)
            except (ValueError, UnicodeError):
                error = BotError if read else UncertainWrite
                raise error(f"{service}_invalid_response") from None

    def backoff(self, attempt):
        self.wait(2**attempt + self.jitter(0, 0.5))


def rows(value, field, service):
    items = value.get(field)
    if not isinstance(items, list) or not all(isinstance(item, dict) for item in items):
        raise BotError(f"{service}_invalid_results")
    return items


def poll(read, *, waits=(0, 1, 2, 4), wait=sleep):
    """Bounded confirmation reads after a side effect."""
    for delay in waits:
        if delay:
            wait(delay)
        value = read()
        if value is not None:
            return value
    return None
