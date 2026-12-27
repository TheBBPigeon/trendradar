from __future__ import annotations

import json
import logging
import time
from dataclasses import dataclass
from datetime import datetime
from pathlib import Path
from typing import Any, Callable

from .bilibili import BilibiliClient, BilibiliError
from .model import (
    BVID_PATTERN,
    CN,
    Snapshot,
    iso_zoned,
    normalize_hotwords,
    normalize_popular_items,
    now_cn,
    parse_iso,
    snapshot_from_legacy,
    snapshot_id_for,
)
from .storage import Store


@dataclass(frozen=True)
class CollectOptions:
    max_pages: int = 14
    page_size: int = 50
    max_items: int = 700
    max_hotwords: int = 50
    tag_cache_days: int = 30
    refresh_tags: bool = False
    skip_tags: bool = False
    tag_delay_seconds: float = 0.25
    request_delay_seconds: float = 0.75
    strict_hotwords: bool = False


def _clean_bvid(raw: dict[str, Any]) -> str:
    value = raw.get("bvid")
    bvid = str(value or "").strip()
    return bvid if BVID_PATTERN.fullmatch(bvid) else ""


def _cache_is_fresh(
    fetched_at: str,
    captured_at: datetime,
    max_age_days: int,
) -> bool:
    try:
        fetched = parse_iso(fetched_at)
    except ValueError:
        return False
    age = (captured_at - fetched).total_seconds()
    return age >= -300 and age <= max(0, max_age_days) * 86_400


def collect_snapshot(
    client: BilibiliClient,
    store: Store,
    options: CollectOptions,
    *,
    now: datetime | None = None,
    sleep: Callable[[float], None] = time.sleep,
    logger: logging.Logger | None = None,
) -> Snapshot:
    log = logger or logging.getLogger(__name__)
    started = now.astimezone(CN) if now is not None else now_cn()
    if now is not None and now.tzinfo is None:
        raise ValueError("now must include a timezone")
    run_id = store.begin_run(iso_zoned(started))

    try:
        captured = started
        captured_iso = iso_zoned(captured)
        raw_items: list[dict[str, Any]] = []
        seen: set[str] = set()
        page = 1
        no_more = False
        max_pages = max(1, options.max_pages)
        max_items = min(max(options.max_items, 1), 1_000)

        while page <= max_pages and len(raw_items) < max_items:
            result = client.popular_page(page, options.page_size)
            if not result.items:
                break
            for raw in result.items:
                bvid = _clean_bvid(raw)
                if not bvid or bvid in seen:
                    continue
                seen.add(bvid)
                raw_items.append(raw)
                if len(raw_items) >= max_items:
                    break
            no_more = result.no_more
            log.info("popular page %d: %d items (%d unique total)", page, len(result.items), len(raw_items))
            if no_more:
                break
            page += 1
            if options.request_delay_seconds > 0 and page <= max_pages and len(raw_items) < max_items:
                sleep(options.request_delay_seconds)

        if not raw_items:
            raise BilibiliError("Bilibili returned no popular videos")

        cache = store.load_tag_cache()
        tags_by_bvid: dict[str, tuple[str, ...]] = {}
        cache_updates: dict[str, tuple[tuple[str, ...], str]] = {}
        tag_failures = 0
        tag_circuit_open = False

        for index, raw in enumerate(raw_items, start=1):
            bvid = _clean_bvid(raw)
            cached = cache.get(bvid)
            if options.skip_tags:
                tags_by_bvid[bvid] = cached[0] if cached else ()
                continue
            if (
                not options.refresh_tags
                and cached
                and _cache_is_fresh(cached[1], captured, options.tag_cache_days)
            ):
                tags_by_bvid[bvid] = cached[0]
                continue
            if tag_circuit_open:
                tags_by_bvid[bvid] = cached[0] if cached else ()
                continue

            try:
                tags = client.fetch_tags(bvid)
            except (BilibiliError, ValueError) as error:
                tag_failures += 1
                tags_by_bvid[bvid] = cached[0] if cached else ()
                log.warning("tag fetch failed for %s: %s", bvid, error)
                if tag_failures >= 3:
                    tag_circuit_open = True
                    log.warning(
                        "stopping tag requests after %d consecutive failures; "
                        "cached or empty tags will be used for the rest of this run",
                        tag_failures,
                    )
            else:
                tag_failures = 0
                tags_by_bvid[bvid] = tags
                cache_updates[bvid] = (tags, captured_iso)

            if options.tag_delay_seconds > 0 and index < len(raw_items):
                sleep(options.tag_delay_seconds)

        items = normalize_popular_items(raw_items, tags_by_bvid, maximum=max_items)
        if not items:
            raise BilibiliError("no valid popular videos remained after normalization")

        raw_hotwords: tuple[dict[str, Any], ...] = ()
        try:
            raw_hotwords = client.fetch_hotwords()
        except BilibiliError as error:
            if options.strict_hotwords:
                raise
            log.warning("hotword fetch failed; exporting an empty hotword list: %s", error)

        hotwords = normalize_hotwords(
            raw_hotwords,
            captured_iso,
            maximum=options.max_hotwords,
        )
        snapshot = Snapshot(
            snapshot_id=snapshot_id_for(captured),
            captured_at=captured_iso,
            source="bilibili-popular",
            items=items,
            hotwords=hotwords,
        )
        store.save_snapshot(
            snapshot,
            run_id=run_id,
            cache_updates=cache_updates,
        )
        store.finish_run(run_id, snapshot, captured_iso)
        log.info(
            "saved snapshot %s: %d videos, %d hotwords, %d tag cache updates",
            snapshot.snapshot_id,
            len(snapshot.items),
            len(snapshot.hotwords),
            len(cache_updates),
        )
        return snapshot
    except Exception as error:
        failed_at = now_cn() if now is None else now.astimezone(CN)
        try:
            store.fail_run(run_id, iso_zoned(failed_at), f"{type(error).__name__}: {error}")
        except Exception:
            log.exception("failed to record collector run failure")
        raise


def import_legacy_snapshots(
    store: Store,
    snapshot_dir: Path,
    *,
    logger: logging.Logger | None = None,
) -> int:
    log = logger or logging.getLogger(__name__)
    directory = Path(snapshot_dir)
    if not directory.is_dir():
        return 0
    imported = 0
    for path in sorted(directory.glob("*.json")):
        snapshot_id = path.stem
        if store.has_snapshot(snapshot_id):
            continue
        try:
            payload = json.loads(path.read_text(encoding="utf-8"))
            snapshot = snapshot_from_legacy(payload, snapshot_id)
        except (OSError, UnicodeDecodeError, json.JSONDecodeError, ValueError) as error:
            log.warning("skipping invalid legacy snapshot %s: %s", path.name, error)
            continue
        cache_updates: dict[str, tuple[tuple[str, ...], str]] = {}
        for item in snapshot.items:
            if item.tags:
                cache_updates[item.bvid] = (item.tags, snapshot.captured_at)
        store.save_snapshot(snapshot, cache_updates=cache_updates)
        imported += 1
        log.info("imported legacy snapshot %s (%d videos)", snapshot.snapshot_id, len(snapshot.items))
    return imported
