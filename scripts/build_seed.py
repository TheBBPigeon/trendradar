#!/usr/bin/env python3
"""Build the offline MVP seed for TopicRadar.

Source: BlackishGreen33/BiliBili-Analyzer, `result` branch (MIT).
The daily snapshots under data/bilibili_analyzer_snapshots were downloaded
from https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result.

Usage:
    python3 scripts/build_seed.py

Output:
    app/TopicRadar/Resources/seed_bundle.json
"""

from __future__ import annotations

import json
import re
import statistics
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
SOURCE_DIR = ROOT / "data" / "bilibili_analyzer_snapshots"
OUTPUT = ROOT / "app" / "TopicRadar" / "Resources" / "seed_bundle.json"
CN = timezone(timedelta(hours=8))

REPOSITORY = "https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result"
SNAPSHOT_URL = "https://raw.githubusercontent.com/BlackishGreen33/BiliBili-Analyzer/result/result/{name}"
VIDEO_URL_HOSTS = ("bilibili.com", "b23.tv")
COVER_URL_HOSTS = ("hdslb.com", "biliimg.com", "bilibili.com")


def iso_zoned(dt: datetime) -> str:
    return dt.astimezone(CN).isoformat(timespec="seconds")


def as_int(value, default=0, maximum=1_000_000_000_000) -> int:
    if isinstance(value, bool):
        return int(value)
    try:
        parsed = int(value)
    except (TypeError, ValueError, OverflowError):
        return default
    return min(max(parsed, 0), maximum)


def allowed_https_url(value, hosts) -> str | None:
    raw = str(value or "").strip()
    try:
        parsed = urlparse(raw)
        host = (parsed.hostname or "").lower()
        if (
            parsed.scheme != "https"
            or not host
            or parsed.username is not None
            or parsed.password is not None
            or (parsed.port or 443) != 443
            or not any(host == allowed or host.endswith("." + allowed) for allowed in hosts)
        ):
            return None
        return parsed.geturl()
    except ValueError:
        return None


def build_snapshot(path: Path) -> tuple[dict, datetime]:
    source = json.loads(path.read_text(encoding="utf-8"))
    ms = source.get("time")
    if not isinstance(ms, (int, float)):
        raise ValueError(f"{path.name}: missing numeric `time`")
    captured = datetime.fromtimestamp(ms / 1000.0, tz=CN)

    raw_videos = source.get("video")
    if not isinstance(raw_videos, list) or not raw_videos:
        raise ValueError(f"{path.name}: missing `video` array")

    normalized = []
    seen = set()
    for raw in raw_videos:
        if not isinstance(raw, dict):
            continue
        bvid = str(raw.get("bvid") or "").strip()
        if (
            not bvid
            or len(bvid) > 64
            or not re.fullmatch(r"[A-Za-z0-9]+", bvid)
            or bvid in seen
        ):
            continue
        seen.add(bvid)

        tags_block = raw.get("tags") or {}
        if not isinstance(tags_block, dict):
            tags_block = {}
        ordinary_tags = tags_block.get("ordinaryTags") or []
        if not isinstance(ordinary_tags, list):
            ordinary_tags = []
        # Keep display order, trim, and drop an exact duplicate after trimming.
        tags = []
        tag_seen = set()
        for tag in ordinary_tags:
            display = str(tag).strip()[:64]
            key = display.casefold()
            if display and len(tags) < 64 and key not in tag_seen:
                tag_seen.add(key)
                tags.append(display)

        category = str(tags_block.get("firstChannel") or "").strip()[:64]
        subcategory = str(tags_block.get("secondChannel") or "").strip()[:64]
        pubdate = raw.get("pubdate")
        published = None
        if isinstance(pubdate, (int, float)) and pubdate > 0:
            try:
                published = datetime.fromtimestamp(float(pubdate), tz=CN)
            except (OverflowError, OSError, ValueError):
                published = None

        title = str(raw.get("title") or "").strip()[:512] or "（无标题）"
        author = str(raw.get("UP") or "").strip()[:128]
        video_url = allowed_https_url(raw.get("url"), VIDEO_URL_HOSTS) or (
            f"https://www.bilibili.com/video/{bvid}"
        )
        cover_url = allowed_https_url(raw.get("cover"), COVER_URL_HOSTS) or ""

        normalized.append(
            {
                "bvid": bvid,
                "rank": len(normalized) + 1,
                "title": title,
                "author": author,
                "category": category,
                "subcategory": subcategory,
                "url": video_url,
                "coverURL": cover_url,
                "durationSeconds": as_int(raw.get("duration"), maximum=7 * 24 * 60 * 60),
                "publishedAt": iso_zoned(published) if published else None,
                "tags": tags,
                "stats": {
                    "views": as_int(raw.get("views")),
                    "likes": as_int(raw.get("statLike")),
                    "coins": as_int(raw.get("statCoin")),
                    "favorites": as_int(raw.get("statFavorite")),
                    "shares": as_int(raw.get("statShare")),
                    "replies": as_int(raw.get("statReply")),
                    "danmakus": as_int(raw.get("statDanmaku")),
                },
            }
        )

    snapshot = {
        "snapshotID": path.stem,
        "capturedAt": iso_zoned(captured),
        "items": normalized,
    }
    return snapshot, captured


def main() -> None:
    paths = sorted(SOURCE_DIR.glob("*.json"))
    if len(paths) < 2:
        raise SystemExit(f"need at least 2 snapshots, found {len(paths)} in {SOURCE_DIR}")

    built = [build_snapshot(path) for path in paths]
    built.sort(key=lambda pair: pair[1])
    snapshots = [pair[0] for pair in built]
    captured = [pair[1] for pair in built]

    gaps = [
        round((captured[i] - captured[i - 1]).total_seconds() / 60)
        for i in range(1, len(captured))
    ]
    median_gap = int(round(statistics.median(gaps))) if gaps else 1440

    counts = [len(snapshot["items"]) for snapshot in snapshots]
    first_date = captured[0].strftime("%Y-%m-%d")
    last_date = captured[-1].strftime("%Y-%m-%d")
    bundle = {
        "schemaVersion": 1,
        "rulesVersion": "seed-preview-v0.1",
        "generatedAt": iso_zoned(datetime.now(tz=CN)),
        "intervalMinutes": median_gap,
        "source": {
            "name": "BiliBili-Analyzer · result",
            "repository": REPOSITORY,
            "license": "MIT（代码仓库）；数据来自 B 站公开热门接口",
            "note": (
                f"{first_date} 至 {last_date} 的 {len(snapshots)} 份日级 B 站热门快照。"
                "仅作 MVP 离线种子；不是实时榜、不是全站排行榜。"
            ),
        },
        "snapshots": snapshots,
        # BiliBili-Analyzer's snapshot files do not include the hotword board.
        # Keep the field so a future source can supply it without a schema bump.
        "hotwords": [],
    }

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(json.dumps(bundle, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")

    print(f"wrote {OUTPUT.relative_to(ROOT)} ({OUTPUT.stat().st_size / 1024 / 1024:.2f} MiB)")
    print(f"snapshots: {len(snapshots)}; item counts: {counts}; median gap: {median_gap} min")
    print("span:", snapshots[0]["capturedAt"], "→", snapshots[-1]["capturedAt"])
    print("source files:")
    for path, snapshot in zip(paths, snapshots):
        print(f"  {path.name}: {len(snapshot['items'])} items")
    print("source url template:", SNAPSHOT_URL)


if __name__ == "__main__":
    main()
