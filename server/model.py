from __future__ import annotations

import math
import re
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from typing import Any, Iterable
from urllib.parse import urlparse, urlunparse

CN = timezone(timedelta(hours=8))
MIN_TIMESTAMP = 946_684_800  # 2000-01-01T00:00:00Z
MAX_TIMESTAMP = 4_102_444_800  # 2100-01-01T00:00:00Z
MAX_METRIC = 1_000_000_000_000
MAX_DURATION = 7 * 24 * 60 * 60
MAX_TAGS = 64
MAX_HOTWORDS = 256

VIDEO_HOSTS = ("bilibili.com", "b23.tv")
COVER_HOSTS = ("hdslb.com", "biliimg.com", "bilibili.com")
BVID_PATTERN = re.compile(r"^[A-Za-z0-9]{6,64}$")


@dataclass(frozen=True)
class Video:
    bvid: str
    rank: int
    title: str
    author: str
    category: str
    subcategory: str
    url: str
    cover_url: str
    duration_seconds: int
    published_at: str | None
    tags: tuple[str, ...]
    views: int
    likes: int
    coins: int
    favorites: int
    shares: int
    replies: int
    danmakus: int

    def as_bundle_dict(self) -> dict[str, Any]:
        return {
            "bvid": self.bvid,
            "rank": self.rank,
            "title": self.title,
            "author": self.author,
            "category": self.category,
            "subcategory": self.subcategory,
            "url": self.url,
            "coverURL": self.cover_url,
            "durationSeconds": self.duration_seconds,
            "publishedAt": self.published_at,
            "tags": list(self.tags),
            "stats": {
                "views": self.views,
                "likes": self.likes,
                "coins": self.coins,
                "favorites": self.favorites,
                "shares": self.shares,
                "replies": self.replies,
                "danmakus": self.danmakus,
            },
        }


@dataclass(frozen=True)
class Hotword:
    keyword: str
    rank: int
    heat_score: float
    captured_at: str

    def as_bundle_dict(self) -> dict[str, Any]:
        return {
            "keyword": self.keyword,
            "rank": self.rank,
            "heatScore": self.heat_score,
            "capturedAt": self.captured_at,
        }


@dataclass(frozen=True)
class Snapshot:
    snapshot_id: str
    captured_at: str
    source: str
    items: tuple[Video, ...]
    hotwords: tuple[Hotword, ...]

    def as_bundle_dict(self) -> dict[str, Any]:
        return {
            "snapshotID": self.snapshot_id,
            "capturedAt": self.captured_at,
            "items": [item.as_bundle_dict() for item in self.items],
        }


def now_cn() -> datetime:
    return datetime.now(tz=CN).replace(microsecond=0)


def iso_zoned(value: datetime) -> str:
    return value.astimezone(CN).isoformat(timespec="seconds")


def parse_iso(value: str) -> datetime:
    parsed = datetime.fromisoformat(value)
    if parsed.tzinfo is None:
        raise ValueError("timestamp must include a timezone")
    return parsed


def snapshot_id_for(value: datetime) -> str:
    return value.astimezone(CN).strftime("%Y-%m-%dT%H-%M-%S+0800")


def as_int(value: Any, default: int = 0, maximum: int = MAX_METRIC) -> int:
    if isinstance(value, bool):
        parsed = int(value)
    elif isinstance(value, (int, float)):
        if isinstance(value, float) and not math.isfinite(value):
            return default
        parsed = int(value)
    elif isinstance(value, str):
        try:
            parsed = int(value.strip())
        except ValueError:
            return default
    else:
        return default
    return min(max(parsed, 0), maximum)


def _clean_text(value: Any, maximum: int) -> str:
    if value is None:
        return ""
    return str(value).strip()[:maximum]


def normalize_tags(values: Any, maximum: int = MAX_TAGS) -> tuple[str, ...]:
    if not isinstance(values, (list, tuple)):
        return ()
    result: list[str] = []
    seen: set[str] = set()
    for value in values:
        tag = _clean_text(value, 64)
        key = tag.casefold()
        if not tag or key in seen:
            continue
        seen.add(key)
        result.append(tag)
        if len(result) >= maximum:
            break
    return tuple(result)


def _allowed_host(host: str, allowed: Iterable[str]) -> bool:
    host = host.lower().rstrip(".")
    return any(host == item or host.endswith("." + item) for item in allowed)


def normalize_https_url(value: Any, allowed_hosts: Iterable[str]) -> str:
    raw = str(value or "").strip()
    if not raw:
        return ""
    if raw.startswith("//"):
        raw = "https:" + raw
    try:
        parsed = urlparse(raw)
    except ValueError:
        return ""
    host = (parsed.hostname or "").lower()
    if (
        not host
        or parsed.username is not None
        or parsed.password is not None
        or (parsed.port or 443) != 443
        or not _allowed_host(host, allowed_hosts)
    ):
        return ""
    if parsed.scheme.lower() not in {"http", "https"}:
        return ""
    return urlunparse(("https", parsed.netloc, parsed.path, "", parsed.query, ""))


def _published_iso(value: Any) -> str | None:
    if isinstance(value, bool):
        return None
    if isinstance(value, str):
        text = value.strip()
        if not text:
            return None
        try:
            numeric = float(text)
        except ValueError:
            try:
                parsed = parse_iso(text)
            except ValueError:
                return None
            return iso_zoned(parsed) if MIN_TIMESTAMP <= parsed.timestamp() <= MAX_TIMESTAMP else None
        value = numeric
    if not isinstance(value, (int, float)) or not math.isfinite(float(value)):
        return None
    timestamp = float(value)
    if not MIN_TIMESTAMP <= timestamp <= MAX_TIMESTAMP:
        return None
    return iso_zoned(datetime.fromtimestamp(timestamp, tz=CN))


def _first(mapping: dict[str, Any], *keys: str, default: Any = 0) -> Any:
    for key in keys:
        if key in mapping and mapping[key] is not None:
            return mapping[key]
    return default


def normalize_video(raw: dict[str, Any], supplied_tags: Iterable[str], rank: int) -> Video | None:
    bvid = _clean_text(raw.get("bvid"), 64)
    if not BVID_PATTERN.fullmatch(bvid):
        return None

    owner = raw.get("owner") if isinstance(raw.get("owner"), dict) else {}
    stat = raw.get("stat") if isinstance(raw.get("stat"), dict) else {}
    tag_block = raw.get("tags") if isinstance(raw.get("tags"), dict) else {}
    legacy_tags = tag_block.get("ordinaryTags")
    tags = normalize_tags(list(supplied_tags)) if supplied_tags is not None else normalize_tags(legacy_tags)

    category = _clean_text(
        _first(tag_block, "firstChannel", default="")
        or raw.get("pid_name_v2")
        or raw.get("tname"),
        64,
    )
    subcategory = _clean_text(
        _first(tag_block, "secondChannel", default="")
        or raw.get("tnamev2")
        or raw.get("tname"),
        64,
    )
    cover = normalize_https_url(
        _first(raw, "cover", "pic", "cover43", default=""),
        COVER_HOSTS,
    )
    title = _clean_text(raw.get("title"), 512) or "（无标题）"

    return Video(
        bvid=bvid,
        rank=rank,
        title=title,
        author=_clean_text(_first(raw, "UP", default="") or owner.get("name"), 128),
        category=category,
        subcategory=subcategory,
        url=f"https://www.bilibili.com/video/{bvid}",
        cover_url=cover,
        duration_seconds=as_int(raw.get("duration"), maximum=MAX_DURATION),
        published_at=_published_iso(raw.get("pubdate")),
        tags=tags,
        views=as_int(_first(raw, "views", default=stat.get("view"))),
        likes=as_int(_first(raw, "statLike", default=stat.get("like"))),
        coins=as_int(_first(raw, "statCoin", default=stat.get("coin"))),
        favorites=as_int(_first(raw, "statFavorite", default=stat.get("favorite"))),
        shares=as_int(_first(raw, "statShare", default=stat.get("share"))),
        replies=as_int(_first(raw, "statReply", default=stat.get("reply"))),
        danmakus=as_int(_first(raw, "statDanmaku", default=stat.get("danmaku"))),
    )


def normalize_popular_items(
    raw_items: Iterable[dict[str, Any]],
    tags_by_bvid: dict[str, Iterable[str] | None],
    maximum: int = 1_000,
) -> tuple[Video, ...]:
    items: list[Video] = []
    seen: set[str] = set()
    for raw in raw_items:
        if not isinstance(raw, dict):
            continue
        bvid = _clean_text(raw.get("bvid"), 64)
        if not bvid or bvid in seen:
            continue
        supplied = tags_by_bvid.get(bvid)
        video = normalize_video(raw, supplied, len(items) + 1)
        if video is None:
            continue
        seen.add(video.bvid)
        items.append(video)
        if len(items) >= min(max(maximum, 1), 1_000):
            break
    return tuple(items)


def normalize_hotwords(
    raw_items: Iterable[dict[str, Any]],
    captured_at: str,
    maximum: int = 50,
) -> tuple[Hotword, ...]:
    result: list[Hotword] = []
    seen: set[str] = set()
    for raw in raw_items:
        if not isinstance(raw, dict):
            continue
        keyword = _clean_text(
            _first(raw, "keyword", "show_name", "word", default=""),
            128,
        )
        key = keyword.casefold()
        if not keyword or key in seen:
            continue
        raw_score = _first(raw, "heat_score", "heatScore", "heat", default=0.0)
        try:
            score = float(raw_score)
        except (TypeError, ValueError, OverflowError):
            score = 0.0
        if not math.isfinite(score) or score < 0:
            score = 0.0
        seen.add(key)
        result.append(
            Hotword(
                keyword=keyword,
                rank=len(result) + 1,
                heat_score=min(score, float(MAX_METRIC)),
                captured_at=captured_at,
            )
        )
        if len(result) >= min(max(maximum, 1), MAX_HOTWORDS):
            break
    return tuple(result)


def snapshot_from_legacy(source: dict[str, Any], snapshot_id: str) -> Snapshot:
    captured_ms = source.get("time")
    if isinstance(captured_ms, bool) or not isinstance(captured_ms, (int, float)):
        raise ValueError(f"{snapshot_id}: missing numeric time")
    if not math.isfinite(float(captured_ms)):
        raise ValueError(f"{snapshot_id}: invalid time")
    captured = datetime.fromtimestamp(float(captured_ms) / 1000.0, tz=CN).replace(microsecond=0)
    capture_iso = iso_zoned(captured)
    raw_items = source.get("video")
    if not isinstance(raw_items, list) or not raw_items:
        raise ValueError(f"{snapshot_id}: missing video array")

    items: list[Video] = []
    seen: set[str] = set()
    for raw in raw_items:
        if not isinstance(raw, dict):
            continue
        bvid = _clean_text(raw.get("bvid"), 64)
        if not bvid or bvid in seen:
            continue
        video = normalize_video(raw, None, len(items) + 1)
        if video is None:
            continue
        seen.add(video.bvid)
        items.append(video)
        if len(items) >= 1_000:
            break
    if not items:
        raise ValueError(f"{snapshot_id}: no valid videos")
    return Snapshot(
        snapshot_id=snapshot_id,
        captured_at=capture_iso,
        source="legacy",
        items=tuple(items),
        hotwords=(),
    )
