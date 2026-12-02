"""Slack Web API, pagination, and author-scoped message confirmation."""

from decimal import Decimal, InvalidOperation
from urllib.parse import urlencode, urlsplit

from .http import UncertainWrite, poll, rows
from .model import BotError, https_url

BASE = "https://slack.com/api/"
UNCERTAIN = {"request_timeout", "internal_error", "fatal_error", "service_unavailable"}
KNOWN_ERRORS = {
    "not_authed",
    "invalid_auth",
    "token_revoked",
    "token_expired",
    "missing_scope",
    "not_in_channel",
    "channel_not_found",
    "thread_not_found",
    "access_denied",
    "not_allowed_token_type",
    "cant_update_message",
    "canvas_not_found",
}


def timestamp(value):
    try:
        ts = Decimal(value)
        if ts.is_finite() and ts > 0:
            return ts
    except (InvalidOperation, TypeError):
        pass
    raise BotError("slack_invalid_timestamp")


def escape(text):
    return (
        " ".join(text.split())
        .replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
    )


def link(url, title):
    return f"<{https_url(url)}|{escape(title).replace('|', '｜')}>"


class Slack:
    def __init__(self, http, token):
        self.http = http
        self.headers = {"Authorization": f"Bearer {token}"}
        self._author = None

    def call(self, method, *, read=False, post=False, **payload):
        url = BASE + method
        get = read and not post
        if get and payload:
            url += "?" + urlencode(payload)
        headers = self.headers
        data = None if get else payload
        if method == "files.getUploadURLExternal":
            headers = {**headers, "Content-Type": "application/x-www-form-urlencoded"}
            data = urlencode(payload).encode("ascii")
        value = self.http.request(
            "GET" if get else "POST",
            url,
            service="slack",
            headers=headers,
            data=data,
            read=read,
        )
        if value.get("ok") is not True:
            code = value.get("error")
            if not read and code in UNCERTAIN:
                raise UncertainWrite("slack_write_uncertain")
            raise BotError(
                f"slack_{code}" if code in KNOWN_ERRORS else "slack_api_error"
            )
        warnings = value.get("response_metadata", {}).get("warnings", [])
        if (
            value.get("warning") == "message_truncated"
            or "message_truncated" in warnings
        ):
            raise BotError("slack_message_truncated")
        return value

    def pages(self, method, **params):
        seen = set()
        while True:
            page = self.call(method, read=True, limit=100, **params)
            yield from rows(page, "messages", "slack")
            cursor = page.get("response_metadata", {}).get("next_cursor", "")
            if (
                not isinstance(cursor, str)
                or cursor in seen
                or (not cursor and page.get("has_more"))
            ):
                raise BotError("slack_invalid_cursor")
            if not cursor:
                return
            seen.add(cursor)
            params["cursor"] = cursor

    def history(self, channel, *, oldest=None):
        params = (
            {"oldest": str(oldest), "inclusive": "true"} if oldest is not None else {}
        )
        return self.pages("conversations.history", channel=channel, **params)

    def replies(self, channel, parent):
        return self.pages("conversations.replies", channel=channel, ts=parent)

    @property
    def author(self):
        if self._author is None:
            value = self.call("auth.test", read=True, post=True)
            bot, user = value.get("bot_id"), value.get("user_id")
            if not bot or not user:
                raise BotError("slack_bot_identity")
            self._author = bot, user
        return self._author

    def owned(self, message):
        bot, user = self.author
        return message.get("bot_id") == bot or message.get("user") == user

    def find_message(self, messages, marker):
        matches = [
            m
            for m in messages
            if m.get("text", "").split("\n", 1)[0] == marker and self.owned(m)
        ]
        if len(matches) > 1:
            raise BotError("slack_duplicate_message")
        return matches[0] if matches else None

    def message(self, channel, text, search, *, existing=None, parent=None):
        if len(text) > 39_000:
            raise BotError("slack_message_too_long")
        if existing is not None and existing.get("text") == text:
            return existing
        payload = {"channel": channel, "text": text}
        if existing is None:
            payload.update(unfurl_links=False, unfurl_media=False)
            if parent:
                payload["thread_ts"] = parent
        else:
            payload["ts"] = existing["ts"]
        try:
            value = self.call(
                "chat.update" if existing is not None else "chat.postMessage", **payload
            )
            message = value.get("message")
            if (
                value.get("channel") == channel
                and isinstance(message, dict)
                and value.get("ts")
                and message.get("ts") == value["ts"]
            ):
                return message
        except UncertainWrite:
            pass

        def confirmed():
            found = search()
            return found if found and found.get("text") == text else None

        if result := poll(confirmed, wait=self.http.wait):
            return result
        raise BotError("slack_message_unconfirmed")

    def upload_bytes(self, url, data):
        if urlsplit(https_url(url)).hostname != "files.slack.com":
            raise BotError("slack_invalid_upload_host")
        self.http.request(
            "POST",
            url,
            service="slack_upload",
            headers={"Content-Type": "image/png"},
            data=data,
            raw=True,
        )
