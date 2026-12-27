from __future__ import annotations

import json
import logging
import time
import http.client
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass
from typing import Any, Callable

from .model import BVID_PATTERN

POPULAR_URL = "https://api.bilibili.com/x/web-interface/popular"
TAGS_URL = "https://api.bilibili.com/x/tag/archive/tags"
HOTWORDS_URL = "https://s.search.bilibili.com/main/hotword"

USER_AGENT = (
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
    "AppleWebKit/537.36 (KHTML, like Gecko) "
    "Chrome/131.0.0.0 Safari/537.36 TopicRadarCollector/1.0"
)

RETRYABLE_CODES = {-412, -509, -799, -504, -352}
RETRYABLE_STATUS = {412, 425, 429, 500, 502, 503, 504}


class BilibiliError(RuntimeError):
    def __init__(self, message: str, *, retryable: bool = False):
        super().__init__(message)
        self.retryable = retryable


@dataclass(frozen=True)
class PopularPage:
    items: tuple[dict[str, Any], ...]
    no_more: bool


class BilibiliClient:
    def __init__(
        self,
        *,
        timeout: float = 20,
        retries: int = 3,
        backoff_seconds: float = 1.5,
        max_bytes: int = 8 * 1024 * 1024,
        sleep: Callable[[float], None] = time.sleep,
        opener: Any | None = None,
        logger: logging.Logger | None = None,
    ):
        self.timeout = timeout
        self.retries = max(0, retries)
        self.backoff_seconds = max(0.0, backoff_seconds)
        self.max_bytes = max_bytes
        self.sleep = sleep
        self.opener = opener or urllib.request.build_opener()
        self.logger = logger or logging.getLogger(__name__)

    @staticmethod
    def _headers() -> dict[str, str]:
        return {
            "Accept": "application/json, text/plain, */*",
            "Accept-Language": "zh-CN,zh;q=0.9",
            "Accept-Encoding": "identity",
            "Cache-Control": "no-cache",
            "Referer": "https://www.bilibili.com/",
            "User-Agent": USER_AGENT,
        }

    def popular_page(self, page: int, page_size: int = 50) -> PopularPage:
        page = max(1, int(page))
        page_size = min(max(int(page_size), 1), 50)
        query = urllib.parse.urlencode({"ps": page_size, "pn": page})
        payload = self._get_json(f"{POPULAR_URL}?{query}")
        data = payload.get("data")
        if not isinstance(data, dict):
            raise BilibiliError("popular response is missing data")
        raw_items = data.get("list")
        if not isinstance(raw_items, list):
            raise BilibiliError("popular response is missing data.list")
        items = tuple(item for item in raw_items if isinstance(item, dict))
        return PopularPage(items=items, no_more=bool(data.get("no_more")))

    def fetch_tags(self, bvid: str) -> tuple[str, ...]:
        if not BVID_PATTERN.fullmatch(bvid):
            raise ValueError("invalid bvid")
        query = urllib.parse.urlencode({"bvid": bvid})
        payload = self._get_json(f"{TAGS_URL}?{query}")
        data = payload.get("data")
        if not isinstance(data, list):
            return ()
        tags: list[str] = []
        seen: set[str] = set()
        for raw in data:
            if not isinstance(raw, dict):
                continue
            tag = str(raw.get("tag_name") or "").strip()[:64]
            key = tag.casefold()
            if not tag or key in seen:
                continue
            seen.add(key)
            tags.append(tag)
            if len(tags) >= 64:
                break
        return tuple(tags)

    def fetch_hotwords(self) -> tuple[dict[str, Any], ...]:
        payload = self._get_json(HOTWORDS_URL)
        raw_items = payload.get("list")
        if not isinstance(raw_items, list):
            raw_items = payload.get("top_list")
        if not isinstance(raw_items, list):
            raise BilibiliError("hotword response is missing list")
        return tuple(item for item in raw_items if isinstance(item, dict))

    def _get_json(self, url: str) -> dict[str, Any]:
        last_error: BilibiliError | None = None
        for attempt in range(self.retries + 1):
            retry_after: float | None = None
            try:
                request = urllib.request.Request(url, headers=self._headers(), method="GET")
                with self.opener.open(request, timeout=self.timeout) as response:
                    status = int(getattr(response, "status", 200))
                    if not 200 <= status < 300:
                        raise BilibiliError(
                            f"HTTP {status}",
                            retryable=status in RETRYABLE_STATUS,
                        )
                    declared = response.headers.get("Content-Length")
                    if declared is not None:
                        try:
                            if int(declared) > self.max_bytes:
                                raise BilibiliError(
                                    f"response exceeds {self.max_bytes} bytes"
                                )
                        except ValueError:
                            pass
                    body = response.read(self.max_bytes + 1)
                if len(body) > self.max_bytes:
                    raise BilibiliError(f"response exceeds {self.max_bytes} bytes")
                try:
                    payload = json.loads(body.decode("utf-8"))
                except (UnicodeDecodeError, json.JSONDecodeError) as error:
                    raise BilibiliError(f"invalid JSON response: {error}", retryable=True) from error
                if not isinstance(payload, dict):
                    raise BilibiliError("response JSON is not an object", retryable=True)
                code = payload.get("code", 0)
                try:
                    numeric_code = int(code)
                except (TypeError, ValueError):
                    numeric_code = None
                if numeric_code == 0:
                    return payload
                message = str(payload.get("message") or payload.get("msg") or "unknown error")
                raise BilibiliError(
                    f"Bilibili code {code}: {message}",
                    retryable=numeric_code in RETRYABLE_CODES,
                )
            except urllib.error.HTTPError as error:
                status = int(error.code)
                retry_after = self._parse_retry_after(error.headers.get("Retry-After"))
                last_error = BilibiliError(
                    f"HTTP {status} for {urllib.parse.urlsplit(url).path}",
                    retryable=status in RETRYABLE_STATUS,
                )
                error.close()
            except (
                urllib.error.URLError,
                TimeoutError,
                OSError,
                http.client.HTTPException,
            ) as error:
                last_error = BilibiliError(
                    f"network error for {urllib.parse.urlsplit(url).path}: {error}",
                    retryable=True,
                )
            except BilibiliError as error:
                last_error = error

            if last_error is None or not last_error.retryable or attempt >= self.retries:
                raise last_error or BilibiliError("request failed")
            delay = self.backoff_seconds * (2**attempt)
            if retry_after is not None:
                delay = max(delay, retry_after)
            delay = min(delay, 60.0)
            self.logger.warning(
                "request failed (%s); retry %d/%d in %.1fs",
                last_error,
                attempt + 1,
                self.retries,
                delay,
            )
            self.sleep(delay)
        raise last_error or BilibiliError("request failed")

    @staticmethod
    def _parse_retry_after(value: str | None) -> float | None:
        if value is None:
            return None
        try:
            return max(0.0, float(value))
        except ValueError:
            return None
