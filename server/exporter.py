from __future__ import annotations

import hashlib
import html
import json
import math
import os
import shutil
import statistics
import uuid
from datetime import datetime
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

from .model import (
    CN,
    COVER_HOSTS,
    MAX_DURATION,
    MAX_HOTWORDS,
    MAX_METRIC,
    MAX_TAGS,
    Snapshot,
    iso_zoned,
    now_cn,
    parse_iso,
)
from .storage import Store

MAX_BUNDLE_BYTES = 16 * 1024 * 1024
MAX_SNAPSHOTS = 64
RULES_VERSION = "server-collector-v1"
SOURCE_NAME = "Bilibili 公开热门与搜索热词"
SOURCE_REPOSITORY = "https://github.com/TheBBPigeon/trendradar/tree/server"
SOURCE_LICENSE = "公开 Web 接口数据；代码供课程项目与个人学习"

HEADERS = """\
/manifest.json
  Cache-Control: no-cache, max-age=0
  Access-Control-Allow-Origin: *

/v/*
  Cache-Control: public, max-age=31536000, immutable
  Access-Control-Allow-Origin: *

/*
  X-Robots-Tag: noindex
  X-Content-Type-Options: nosniff
  X-Frame-Options: DENY
  Referrer-Policy: no-referrer
  Strict-Transport-Security: max-age=31536000
  Content-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'
"""

INDEX_TEMPLATE = """<!doctype html>
<html lang="zh-CN">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>TopicRadar · Data Endpoint</title>
<style>
  body { margin: 0; background: #06110d; color: #f3f8ef; font-family: -apple-system, BlinkMacSystemFont, "PingFang SC", sans-serif; }
  main { max-width: 720px; margin: 0 auto; padding: 56px 24px 80px; }
  .eyebrow { color: #d5ff6a; font: 700 12px/1.4 ui-monospace, SFMono-Regular, Menlo, monospace; letter-spacing: 2px; }
  h1 { font-size: clamp(30px, 6vw, 48px); line-height: 1.1; margin: 18px 0 14px; letter-spacing: -1px; }
  p { color: #a4b6aa; line-height: 1.75; }
  .card { margin-top: 26px; padding: 20px; border: 1px solid rgba(255,255,255,.1); border-radius: 20px; background: #0f2019; }
  .row { display: flex; gap: 16px; justify-content: space-between; padding: 8px 0; border-bottom: 1px solid rgba(255,255,255,.07); }
  .row:last-child { border-bottom: 0; }
  .row span { color: #718579; font-size: 12px; }
  a { color: #76e7d4; text-decoration: none; overflow-wrap: anywhere; }
  .mono { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; font-size: 13px; }
  .note { margin-top: 24px; font-size: 12px; color: #718579; }
</style>
</head>
<body>
<main>
  <div class="eyebrow">TOPICRADAR · DATA ENDPOINT</div>
  <h1>自媒体热点选题雷达<br>静态数据端点</h1>
  <p>只读的静态 JSON，供 TopicRadar iOS App 拉取。当前包含 __SNAPSHOT_COUNT__ 份 B 站日级热门快照；热搜词与视频榜分开保存。</p>
  <div class="card">
    <div class="row"><span>数据时间</span><strong class="mono">__DATA_AT__</strong></div>
    <div class="row"><span>快照版本</span><span class="mono">__VERSION__</span></div>
    <div class="row"><span>热词数量</span><span class="mono">__HOTWORD_COUNT__</span></div>
    <div class="row"><span>App 入口</span><a class="mono" href="manifest.json">manifest.json</a></div>
    <div class="row"><span>数据文件</span><a class="mono" href="__BUNDLE__">__BUNDLE__</a></div>
  </div>
  <p class="note">数据来自 B 站公开 Web 接口，由 Windows Server 每日定时采集。仅用于课程项目与个人学习；不是官方全站排名，也不保证接口持续可用。</p>
</main>
</body>
</html>
"""

README_TEMPLATE = """# TopicRadar · data branch

This orphan branch contains **prebuilt static data only**, used as the static
data origin for the TopicRadar iOS App. It has no application code and no
credentials.

- Collector: Windows Server / `server` branch
- Data source: Bilibili public popular, tag and hotword APIs
- Snapshots in this bundle: __SNAPSHOT_COUNT__ (__FIRST_DATE__ to __LAST_DATE__)
- Latest snapshot: `__DATA_AT__`
- Version: `__VERSION__`
- Manifest schema: 2
- Bundle bytes: `__BUNDLE_BYTES__`
- Bundle SHA-256: `__BUNDLE_SHA256__`
- Entry point: [`manifest.json`](manifest.json)
- Bundle: [`__BUNDLE__`](__BUNDLE__)

## Cloudflare Pages settings

- Production branch: `data`
- Framework preset: None
- Build command: leave blank
- Build output directory: `/`

The App fetches `https://tjutrendradar.space/manifest.json` and then the
versioned bundle named by that manifest. `_headers` keeps `manifest.json`
uncached and marks versioned files immutable.

Generated at `__GENERATED_AT__` by the Windows Server collector. The publisher
replaces this branch root with the collector's verified `dist/` directory.
"""


class ExportError(RuntimeError):
    pass


def _interval_minutes(snapshots: list[Snapshot]) -> int:
    captured = sorted(parse_iso(snapshot.captured_at) for snapshot in snapshots)
    gaps = [
        round((captured[index] - captured[index - 1]).total_seconds() / 60)
        for index in range(1, len(captured))
    ]
    if not gaps:
        return 1_440
    return min(max(int(round(statistics.median(gaps))), 1), 7 * 24 * 60)


def build_bundle(
    snapshots: list[Snapshot],
    *,
    generated_at: datetime,
    max_bytes: int = MAX_BUNDLE_BYTES,
) -> tuple[dict[str, Any], bytes, list[Snapshot]]:
    if not snapshots:
        raise ExportError("cannot export a bundle without snapshots")
    ordered = sorted(snapshots, key=lambda snapshot: parse_iso(snapshot.captured_at))[-MAX_SNAPSHOTS:]

    while ordered:
        first_date = ordered[0].captured_at[:10]
        last_date = ordered[-1].captured_at[:10]
        latest_hotwords = ()
        for snapshot in reversed(ordered):
            if snapshot.hotwords:
                latest_hotwords = snapshot.hotwords
                break
        bundle = {
            "schemaVersion": 1,
            "rulesVersion": RULES_VERSION,
            "generatedAt": iso_zoned(generated_at),
            "intervalMinutes": _interval_minutes(ordered),
            "source": {
                "name": SOURCE_NAME,
                "repository": SOURCE_REPOSITORY,
                "license": SOURCE_LICENSE,
                "note": (
                    f"{first_date} 至 {last_date} 的 {len(ordered)} 份 Windows Server 日级采集快照；"
                    "视频来自 B 站公开热门流，标签按视频补充并缓存，热词来自公开搜索热词接口。"
                ),
            },
            "snapshots": [snapshot.as_bundle_dict() for snapshot in ordered],
            "hotwords": [item.as_bundle_dict() for item in latest_hotwords],
        }
        payload = json.dumps(
            bundle,
            ensure_ascii=False,
            separators=(",", ":"),
        ).encode("utf-8")
        if len(payload) <= max_bytes:
            validate_bundle(bundle, payload_size=len(payload), max_bytes=max_bytes)
            return bundle, payload, ordered
        ordered = ordered[1:]
    raise ExportError(f"the newest snapshot exceeds the {max_bytes}-byte bundle limit")


def _is_iso_date(value: Any) -> bool:
    if not isinstance(value, str):
        return False
    try:
        parsed = parse_iso(value)
    except ValueError:
        return False
    return 946_684_800 <= parsed.timestamp() <= 4_102_444_800


def _is_https_host(value: Any, hosts: tuple[str, ...]) -> bool:
    if not isinstance(value, str):
        return False
    try:
        parsed = urlparse(value)
        host = (parsed.hostname or "").lower()
        port = parsed.port or 443
    except ValueError:
        return False
    return (
        parsed.scheme == "https"
        and bool(host)
        and parsed.username is None
        and parsed.password is None
        and port == 443
        and any(host == allowed or host.endswith("." + allowed) for allowed in hosts)
    )


def _is_token(value: Any, maximum: int) -> bool:
    return (
        isinstance(value, str)
        and bool(value)
        and len(value) <= maximum
        and value == value.strip()
        and not any(ord(char) < 32 or ord(char) == 127 for char in value)
    )


def validate_bundle(
    bundle: dict[str, Any],
    *,
    payload_size: int | None = None,
    max_bytes: int = MAX_BUNDLE_BYTES,
) -> None:
    """Mirror the iOS SeedLoader contract so invalid data is never published."""
    if payload_size is not None and payload_size > max_bytes:
        raise ExportError("bundle exceeds size limit")
    if bundle.get("schemaVersion") != 1:
        raise ExportError("bundle schemaVersion must be 1")
    rules = bundle.get("rulesVersion")
    if not isinstance(rules, str) or not rules or len(rules) > 64:
        raise ExportError("bundle rulesVersion is invalid")
    if not 1 <= bundle.get("intervalMinutes", 0) <= 7 * 24 * 60:
        raise ExportError("bundle intervalMinutes is invalid")
    if not _is_iso_date(bundle.get("generatedAt")):
        raise ExportError("bundle generatedAt is invalid")
    source = bundle.get("source")
    if (
        not isinstance(source, dict)
        or not isinstance(source.get("name"), str)
        or not source["name"]
        or len(source["name"]) > 128
        or not isinstance(source.get("license"), str)
        or not source["license"]
        or len(source["license"]) > 256
        or not isinstance(source.get("note"), str)
        or len(source["note"]) > 1_000
        or not _is_https_host(source.get("repository"), ("github.com",))
    ):
        raise ExportError("bundle source is invalid")
    snapshots = bundle.get("snapshots")
    if not isinstance(snapshots, list) or not 1 <= len(snapshots) <= MAX_SNAPSHOTS:
        raise ExportError("bundle snapshots count is invalid")

    snapshot_ids: set[str] = set()
    for snapshot in snapshots:
        if not isinstance(snapshot, dict):
            raise ExportError("snapshot is not an object")
        snapshot_id = snapshot.get("snapshotID")
        if not _is_token(snapshot_id, 128) or snapshot_id in snapshot_ids:
            raise ExportError("snapshotID is invalid or duplicated")
        snapshot_ids.add(snapshot_id)
        if not _is_iso_date(snapshot.get("capturedAt")):
            raise ExportError(f"{snapshot_id}: capturedAt is invalid")
        items = snapshot.get("items")
        if not isinstance(items, list) or not 1 <= len(items) <= 1_000:
            raise ExportError(f"{snapshot_id}: item count is invalid")
        bvids: set[str] = set()
        ranks: set[int] = set()
        for item in items:
            if not isinstance(item, dict):
                raise ExportError(f"{snapshot_id}: item is not an object")
            bvid = item.get("bvid")
            rank = item.get("rank")
            if not _is_token(bvid, 64) or bvid in bvids:
                raise ExportError(f"{snapshot_id}: bvid is invalid or duplicated")
            bvids.add(bvid)
            if (
                isinstance(rank, bool)
                or not isinstance(rank, int)
                or not 1 <= rank <= len(items)
                or rank in ranks
            ):
                raise ExportError(f"{snapshot_id}: rank is invalid or duplicated")
            ranks.add(rank)
            title = item.get("title")
            if not isinstance(title, str) or not title.strip() or len(title) > 512:
                raise ExportError(f"{snapshot_id}/{bvid}: title is invalid")
            for key, limit in (("author", 128), ("category", 64), ("subcategory", 64)):
                value = item.get(key)
                if not isinstance(value, str) or len(value) > limit:
                    raise ExportError(f"{snapshot_id}/{bvid}: {key} is invalid")
            if not _is_https_host(item.get("url"), ("bilibili.com", "b23.tv")):
                raise ExportError(f"{snapshot_id}/{bvid}: url is invalid")
            cover = item.get("coverURL")
            if cover and not _is_https_host(cover, COVER_HOSTS):
                raise ExportError(f"{snapshot_id}/{bvid}: coverURL is invalid")
            tags = item.get("tags")
            if (
                not isinstance(tags, list)
                or len(tags) > MAX_TAGS
                or any(not isinstance(tag, str) or not tag.strip() or len(tag) > 64 for tag in tags)
            ):
                raise ExportError(f"{snapshot_id}/{bvid}: tags are invalid")
            duration = item.get("durationSeconds")
            if isinstance(duration, bool) or not isinstance(duration, int) or not 0 <= duration <= MAX_DURATION:
                raise ExportError(f"{snapshot_id}/{bvid}: durationSeconds is invalid")
            if item.get("publishedAt") is not None and not _is_iso_date(item.get("publishedAt")):
                raise ExportError(f"{snapshot_id}/{bvid}: publishedAt is invalid")
            stats = item.get("stats")
            if not isinstance(stats, dict):
                raise ExportError(f"{snapshot_id}/{bvid}: stats are invalid")
            for key in ("views", "likes", "coins", "favorites", "shares", "replies", "danmakus"):
                value = stats.get(key)
                if (
                    isinstance(value, bool)
                    or not isinstance(value, int)
                    or not 0 <= value <= MAX_METRIC
                ):
                    raise ExportError(f"{snapshot_id}/{bvid}: stats.{key} is invalid")

    hotwords = bundle.get("hotwords")
    if not isinstance(hotwords, list) or len(hotwords) > MAX_HOTWORDS:
        raise ExportError("bundle hotwords count is invalid")
    hotword_ranks: set[int] = set()
    for hotword in hotwords:
        if not isinstance(hotword, dict):
            raise ExportError("hotword is not an object")
        keyword = hotword.get("keyword")
        rank = hotword.get("rank")
        score = hotword.get("heatScore")
        if not isinstance(keyword, str) or not keyword.strip() or len(keyword) > 128:
            raise ExportError("hotword keyword is invalid")
        if (
            isinstance(rank, bool)
            or not isinstance(rank, int)
            or not 1 <= rank <= len(hotwords)
            or rank in hotword_ranks
        ):
            raise ExportError("hotword rank is invalid")
        hotword_ranks.add(rank)
        if (
            isinstance(score, bool)
            or not isinstance(score, (int, float))
            or not math.isfinite(float(score))
            or not 0 <= float(score) <= MAX_METRIC
            or not _is_iso_date(hotword.get("capturedAt"))
        ):
            raise ExportError("hotword score or timestamp is invalid")


def _write_bytes(path: Path, text: str) -> None:
    path.write_bytes(text.encode("utf-8"))


def write_dist(
    store: Store,
    dist_dir: Path,
    *,
    generated_at: datetime | None = None,
    max_snapshots: int = MAX_SNAPSHOTS,
) -> dict[str, Any]:
    generated = generated_at.astimezone(CN) if generated_at is not None else now_cn()
    snapshots = store.load_snapshots(min(max(max_snapshots, 1), MAX_SNAPSHOTS))
    bundle, payload, used = build_bundle(snapshots, generated_at=generated)
    checksum = hashlib.sha256(payload).hexdigest()
    bundle_relative = f"v/{checksum}/seed_bundle.json"
    data_at = used[-1].captured_at
    version = checksum

    target = Path(dist_dir).resolve()
    target.parent.mkdir(parents=True, exist_ok=True)
    staging = target.parent / f".{target.name}.staging-{uuid.uuid4().hex}"
    staging.mkdir()
    backup: Path | None = None
    moved = False
    try:
        version_dir = staging / "v" / checksum
        version_dir.mkdir(parents=True)
        (version_dir / "seed_bundle.json").write_bytes(payload)
        manifest = {
            "schemaVersion": 2,
            "version": version,
            "generatedAt": iso_zoned(generated),
            "dataAt": data_at,
            "bundle": bundle_relative,
            "bundleSHA256": checksum,
            "bundleBytes": len(payload),
        }
        _write_bytes(
            staging / "manifest.json",
            json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        )
        _write_bytes(staging / "_headers", HEADERS)

        first_date = used[0].captured_at[:10]
        last_date = used[-1].captured_at[:10]
        hotword_count = len(bundle["hotwords"])
        index = (
            INDEX_TEMPLATE.replace("__DATA_AT__", html.escape(data_at))
            .replace("__VERSION__", html.escape(version))
            .replace("__BUNDLE__", html.escape(bundle_relative))
            .replace("__SNAPSHOT_COUNT__", str(len(used)))
            .replace("__HOTWORD_COUNT__", str(hotword_count))
        )
        _write_bytes(staging / "index.html", index)
        readme = (
            README_TEMPLATE.replace("__DATA_AT__", data_at)
            .replace("__VERSION__", version)
            .replace("__BUNDLE__", bundle_relative)
            .replace("__GENERATED_AT__", iso_zoned(generated))
            .replace("__BUNDLE_BYTES__", str(len(payload)))
            .replace("__BUNDLE_SHA256__", checksum)
            .replace("__SNAPSHOT_COUNT__", str(len(used)))
            .replace("__FIRST_DATE__", first_date)
            .replace("__LAST_DATE__", last_date)
        )
        _write_bytes(staging / "README.md", readme)

        built_manifest = json.loads((staging / "manifest.json").read_text(encoding="utf-8"))
        built_bundle_bytes = (staging / bundle_relative).read_bytes()
        if (
            len(built_bundle_bytes) != built_manifest["bundleBytes"]
            or hashlib.sha256(built_bundle_bytes).hexdigest() != built_manifest["bundleSHA256"]
            or built_manifest["version"] != built_manifest["bundleSHA256"]
        ):
            raise ExportError("staged dist failed integrity verification")

        if target.exists():
            backup = target.parent / f".{target.name}.backup-{uuid.uuid4().hex}"
            os.replace(target, backup)
        try:
            os.replace(staging, target)
        except Exception:
            if backup is not None and backup.exists() and not target.exists():
                os.replace(backup, target)
                backup = None
            raise
        moved = True
        if backup is not None:
            shutil.rmtree(backup, ignore_errors=True)
        return manifest
    finally:
        if not moved and staging.exists():
            shutil.rmtree(staging, ignore_errors=True)
