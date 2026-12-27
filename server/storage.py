from __future__ import annotations

import json
import sqlite3
from pathlib import Path
from typing import Iterable

from .model import Hotword, Snapshot, Video


class Store:
    """SQLite-backed history and tag cache for the collector."""

    def __init__(self, path: Path):
        self.path = Path(path)
        self.path.parent.mkdir(parents=True, exist_ok=True)
        self.conn = sqlite3.connect(self.path, timeout=30)
        self.conn.row_factory = sqlite3.Row
        self.conn.execute("PRAGMA foreign_keys = ON")
        self.conn.execute("PRAGMA journal_mode = WAL")
        self.conn.execute("PRAGMA busy_timeout = 30000")
        self._create_schema()

    def close(self) -> None:
        self.conn.close()

    def __enter__(self) -> "Store":
        return self

    def __exit__(self, exc_type, exc, traceback) -> None:
        self.close()

    def _create_schema(self) -> None:
        self.conn.executescript(
            """
            CREATE TABLE IF NOT EXISTS runs (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                started_at TEXT NOT NULL,
                completed_at TEXT,
                status TEXT NOT NULL CHECK (status IN ('running', 'success', 'failed')),
                captured_at TEXT,
                snapshot_id TEXT,
                item_count INTEGER NOT NULL DEFAULT 0,
                hotword_count INTEGER NOT NULL DEFAULT 0,
                error TEXT
            );

            CREATE TABLE IF NOT EXISTS snapshots (
                snapshot_id TEXT PRIMARY KEY,
                run_id INTEGER REFERENCES runs(id) ON DELETE SET NULL,
                captured_at TEXT NOT NULL,
                completed_at TEXT NOT NULL,
                source TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS videos (
                snapshot_id TEXT NOT NULL REFERENCES snapshots(snapshot_id) ON DELETE CASCADE,
                bvid TEXT NOT NULL,
                rank INTEGER NOT NULL,
                title TEXT NOT NULL,
                author TEXT NOT NULL,
                category TEXT NOT NULL,
                subcategory TEXT NOT NULL,
                url TEXT NOT NULL,
                cover_url TEXT NOT NULL,
                duration_seconds INTEGER NOT NULL,
                published_at TEXT,
                tags_json TEXT NOT NULL,
                views INTEGER NOT NULL,
                likes INTEGER NOT NULL,
                coins INTEGER NOT NULL,
                favorites INTEGER NOT NULL,
                shares INTEGER NOT NULL,
                replies INTEGER NOT NULL,
                danmakus INTEGER NOT NULL,
                PRIMARY KEY (snapshot_id, bvid),
                UNIQUE (snapshot_id, rank)
            );

            CREATE TABLE IF NOT EXISTS hotwords (
                snapshot_id TEXT NOT NULL REFERENCES snapshots(snapshot_id) ON DELETE CASCADE,
                keyword TEXT NOT NULL,
                rank INTEGER NOT NULL,
                heat_score REAL NOT NULL,
                captured_at TEXT NOT NULL,
                PRIMARY KEY (snapshot_id, keyword),
                UNIQUE (snapshot_id, rank)
            );

            CREATE TABLE IF NOT EXISTS tag_cache (
                bvid TEXT PRIMARY KEY,
                tags_json TEXT NOT NULL,
                fetched_at TEXT NOT NULL
            );

            CREATE INDEX IF NOT EXISTS idx_snapshots_captured
                ON snapshots(captured_at);
            CREATE INDEX IF NOT EXISTS idx_videos_bvid
                ON videos(bvid);
            PRAGMA user_version = 1;
            """
        )
        self.conn.commit()

    def begin_run(self, started_at: str) -> int:
        with self.conn:
            cursor = self.conn.execute(
                "INSERT INTO runs(started_at, status) VALUES (?, 'running')",
                (started_at,),
            )
        return int(cursor.lastrowid)

    def finish_run(
        self,
        run_id: int,
        snapshot: Snapshot,
        completed_at: str,
    ) -> None:
        with self.conn:
            self.conn.execute(
                """
                UPDATE runs
                SET completed_at = ?, status = 'success', captured_at = ?,
                    snapshot_id = ?, item_count = ?, hotword_count = ?, error = NULL
                WHERE id = ?
                """,
                (
                    completed_at,
                    snapshot.captured_at,
                    snapshot.snapshot_id,
                    len(snapshot.items),
                    len(snapshot.hotwords),
                    run_id,
                ),
            )

    def fail_run(self, run_id: int, completed_at: str, error: str) -> None:
        with self.conn:
            self.conn.execute(
                """
                UPDATE runs
                SET completed_at = ?, status = 'failed', error = ?
                WHERE id = ?
                """,
                (completed_at, error[:2_000], run_id),
            )

    def has_snapshot(self, snapshot_id: str) -> bool:
        row = self.conn.execute(
            "SELECT 1 FROM snapshots WHERE snapshot_id = ?",
            (snapshot_id,),
        ).fetchone()
        return row is not None

    def save_snapshot(
        self,
        snapshot: Snapshot,
        *,
        run_id: int | None = None,
        cache_updates: dict[str, tuple[tuple[str, ...], str]] | None = None,
    ) -> None:
        completed_at = snapshot.captured_at
        with self.conn:
            self.conn.execute(
                """
                INSERT INTO snapshots(snapshot_id, run_id, captured_at, completed_at, source)
                VALUES (?, ?, ?, ?, ?)
                ON CONFLICT(snapshot_id) DO UPDATE SET
                    run_id = excluded.run_id,
                    captured_at = excluded.captured_at,
                    completed_at = excluded.completed_at,
                    source = excluded.source
                """,
                (
                    snapshot.snapshot_id,
                    run_id,
                    snapshot.captured_at,
                    completed_at,
                    snapshot.source,
                ),
            )
            self.conn.execute(
                "DELETE FROM videos WHERE snapshot_id = ?",
                (snapshot.snapshot_id,),
            )
            self.conn.execute(
                "DELETE FROM hotwords WHERE snapshot_id = ?",
                (snapshot.snapshot_id,),
            )
            self.conn.executemany(
                """
                INSERT INTO videos(
                    snapshot_id, bvid, rank, title, author, category, subcategory,
                    url, cover_url, duration_seconds, published_at, tags_json,
                    views, likes, coins, favorites, shares, replies, danmakus
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                [
                    (
                        snapshot.snapshot_id,
                        item.bvid,
                        item.rank,
                        item.title,
                        item.author,
                        item.category,
                        item.subcategory,
                        item.url,
                        item.cover_url,
                        item.duration_seconds,
                        item.published_at,
                        json.dumps(list(item.tags), ensure_ascii=False, separators=(",", ":")),
                        item.views,
                        item.likes,
                        item.coins,
                        item.favorites,
                        item.shares,
                        item.replies,
                        item.danmakus,
                    )
                    for item in snapshot.items
                ],
            )
            self.conn.executemany(
                """
                INSERT INTO hotwords(snapshot_id, keyword, rank, heat_score, captured_at)
                VALUES (?, ?, ?, ?, ?)
                """,
                [
                    (
                        snapshot.snapshot_id,
                        item.keyword,
                        item.rank,
                        item.heat_score,
                        item.captured_at,
                    )
                    for item in snapshot.hotwords
                ],
            )
            if cache_updates:
                self.conn.executemany(
                    """
                    INSERT INTO tag_cache(bvid, tags_json, fetched_at)
                    VALUES (?, ?, ?)
                    ON CONFLICT(bvid) DO UPDATE SET
                        tags_json = excluded.tags_json,
                        fetched_at = excluded.fetched_at
                    """,
                    [
                        (
                            bvid,
                            json.dumps(list(tags), ensure_ascii=False, separators=(",", ":")),
                            fetched_at,
                        )
                        for bvid, (tags, fetched_at) in cache_updates.items()
                    ],
                )

    def load_tag_cache(self) -> dict[str, tuple[tuple[str, ...], str]]:
        rows = self.conn.execute(
            "SELECT bvid, tags_json, fetched_at FROM tag_cache"
        ).fetchall()
        cache: dict[str, tuple[tuple[str, ...], str]] = {}
        for row in rows:
            try:
                raw_tags = json.loads(row["tags_json"])
            except (TypeError, json.JSONDecodeError):
                raw_tags = []
            tags = tuple(str(tag) for tag in raw_tags if isinstance(tag, str))
            cache[str(row["bvid"])] = (tags, str(row["fetched_at"]))
        return cache

    def load_snapshots(self, limit: int = 64) -> list[Snapshot]:
        rows = self.conn.execute(
            """
            SELECT snapshot_id, captured_at, source
            FROM snapshots
            ORDER BY captured_at DESC
            LIMIT ?
            """,
            (max(1, min(limit, 64)),),
        ).fetchall()
        snapshots = [self._load_snapshot(row) for row in reversed(rows)]
        return snapshots

    def _load_snapshot(self, row: sqlite3.Row) -> Snapshot:
        snapshot_id = str(row["snapshot_id"])
        video_rows = self.conn.execute(
            """
            SELECT * FROM videos
            WHERE snapshot_id = ?
            ORDER BY rank ASC
            """,
            (snapshot_id,),
        ).fetchall()
        items: list[Video] = []
        for video in video_rows:
            try:
                tags = tuple(json.loads(video["tags_json"]))
            except (TypeError, json.JSONDecodeError):
                tags = ()
            items.append(
                Video(
                    bvid=video["bvid"],
                    rank=video["rank"],
                    title=video["title"],
                    author=video["author"],
                    category=video["category"],
                    subcategory=video["subcategory"],
                    url=video["url"],
                    cover_url=video["cover_url"],
                    duration_seconds=video["duration_seconds"],
                    published_at=video["published_at"],
                    tags=tags,
                    views=video["views"],
                    likes=video["likes"],
                    coins=video["coins"],
                    favorites=video["favorites"],
                    shares=video["shares"],
                    replies=video["replies"],
                    danmakus=video["danmakus"],
                )
            )
        hotword_rows = self.conn.execute(
            """
            SELECT keyword, rank, heat_score, captured_at
            FROM hotwords
            WHERE snapshot_id = ?
            ORDER BY rank ASC
            """,
            (snapshot_id,),
        ).fetchall()
        hotwords: Iterable[Hotword] = (
            Hotword(
                keyword=item["keyword"],
                rank=item["rank"],
                heat_score=float(item["heat_score"]),
                captured_at=item["captured_at"],
            )
            for item in hotword_rows
        )
        return Snapshot(
            snapshot_id=snapshot_id,
            captured_at=str(row["captured_at"]),
            source=str(row["source"]),
            items=tuple(items),
            hotwords=tuple(hotwords),
        )

    def status(self) -> dict[str, object]:
        snapshot_count = self.conn.execute(
            "SELECT COUNT(*) FROM snapshots"
        ).fetchone()[0]
        video_count = self.conn.execute("SELECT COUNT(*) FROM videos").fetchone()[0]
        hotword_count = self.conn.execute("SELECT COUNT(*) FROM hotwords").fetchone()[0]
        latest = self.conn.execute(
            """
            SELECT snapshot_id, captured_at, source
            FROM snapshots
            ORDER BY captured_at DESC
            LIMIT 1
            """
        ).fetchone()
        last_run = self.conn.execute(
            """
            SELECT id, started_at, completed_at, status, snapshot_id,
                   item_count, hotword_count, error
            FROM runs
            ORDER BY id DESC
            LIMIT 1
            """
        ).fetchone()
        return {
            "database": str(self.path),
            "snapshots": int(snapshot_count),
            "videos": int(video_count),
            "hotwords": int(hotword_count),
            "latest_snapshot": dict(latest) if latest else None,
            "last_run": dict(last_run) if last_run else None,
        }
