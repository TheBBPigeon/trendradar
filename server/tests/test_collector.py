from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
import unittest
import uuid
from datetime import datetime, timedelta
from pathlib import Path

from server.bilibili import BilibiliClient, BilibiliError, PopularPage
from server.collector import CollectOptions, collect_snapshot, import_legacy_snapshots
from server.exporter import ExportError, build_bundle, validate_bundle, write_dist
from server.model import CN, Snapshot, Video, normalize_hotwords, normalize_popular_items
from server.publisher import publish_dist
from server.storage import Store

ROOT = Path(__file__).resolve().parents[2]
TEMP_ROOT = ROOT / ".tmp"
TEMP_ROOT.mkdir(exist_ok=True)


def scratch_dir(prefix: str) -> Path:
    path = TEMP_ROOT / f"{prefix}-{uuid.uuid4().hex}"
    path.mkdir()
    return path


def popular_video(bvid: str, title: str, views: int = 100) -> dict:
    return {
        "bvid": bvid,
        "title": title,
        "tname": "日常",
        "tnamev2": "学习",
        "duration": 125,
        "pubdate": 1_798_369_200,
        "pic": "http://i0.hdslb.com/bfs/archive/demo.jpg",
        "owner": {"mid": 1, "name": "测试 UP"},
        "stat": {
            "view": views,
            "like": 12,
            "coin": 3,
            "favorite": 4,
            "share": 5,
            "reply": 6,
            "danmaku": 7,
        },
    }


class FakeClient:
    def __init__(
        self,
        pages: dict[int, PopularPage],
        tags: dict[str, tuple[str, ...]] | None = None,
        hotwords: tuple[dict, ...] = (),
        *,
        tag_error: Exception | None = None,
        popular_error: Exception | None = None,
    ):
        self.pages = pages
        self.tags = tags or {}
        self.hotword_items = hotwords
        self.tag_error = tag_error
        self.popular_error = popular_error
        self.tag_calls: list[str] = []
        self.hotword_calls = 0

    def popular_page(self, page: int, page_size: int = 50) -> PopularPage:
        if self.popular_error is not None:
            raise self.popular_error
        return self.pages.get(page, PopularPage((), True))

    def fetch_tags(self, bvid: str) -> tuple[str, ...]:
        self.tag_calls.append(bvid)
        if self.tag_error is not None:
            raise self.tag_error
        return self.tags.get(bvid, ())

    def fetch_hotwords(self) -> tuple[dict, ...]:
        self.hotword_calls += 1
        return self.hotword_items


class ModelTests(unittest.TestCase):
    def test_popular_normalization_maps_nested_fields_and_https(self) -> None:
        items = normalize_popular_items(
            [popular_video("BV1Test000001", "标题", views=0)],
            {"BV1Test000001": ("学习", "效率", "学习")},
        )
        self.assertEqual(len(items), 1)
        item = items[0]
        self.assertEqual(item.rank, 1)
        self.assertEqual(item.author, "测试 UP")
        self.assertEqual(item.category, "日常")
        self.assertEqual(item.subcategory, "学习")
        self.assertEqual(item.url, "https://www.bilibili.com/video/BV1Test000001")
        self.assertEqual(item.cover_url, "https://i0.hdslb.com/bfs/archive/demo.jpg")
        self.assertEqual(item.tags, ("学习", "效率"))
        self.assertEqual(item.views, 0)
        self.assertEqual(item.likes, 12)
        self.assertEqual(item.replies, 6)
        self.assertIsNotNone(item.published_at)

    def test_hotwords_are_deduplicated_and_renumbered(self) -> None:
        items = normalize_hotwords(
            [
                {"keyword": "AI", "heat_score": "12.5"},
                {"show_name": "ai", "heat_score": 100},
                {"keyword": "  学习  ", "heat_score": float("nan")},
            ],
            "2026-12-28T03:00:00+08:00",
        )
        self.assertEqual([(item.keyword, item.rank) for item in items], [("AI", 1), ("学习", 2)])
        self.assertEqual(items[0].heat_score, 12.5)
        self.assertEqual(items[1].heat_score, 0.0)


class CollectorTests(unittest.TestCase):
    def setUp(self) -> None:
        self.root = scratch_dir("collector")
        self.addCleanup(shutil.rmtree, self.root, True)
        self.store = Store(self.root / "state.sqlite3")
        self.addCleanup(self.store.close)
        self.now = datetime(2026, 12, 28, 3, 0, tzinfo=CN)
        self.pages = {
            1: PopularPage(
                (
                    popular_video("BV1Test000001", "第一条"),
                    popular_video("BV1Test000002", "第二条"),
                ),
                False,
            ),
            2: PopularPage(
                (
                    popular_video("BV1Test000003", "第三条"),
                    popular_video("BV1Test000004", "第四条"),
                ),
                True,
            ),
        }
        self.tags = {
            "BV1Test000001": ("AI",),
            "BV1Test000002": ("学习",),
            "BV1Test000003": ("效率",),
            "BV1Test000004": ("校园",),
        }
        self.options = CollectOptions(
            max_pages=2,
            max_items=4,
            tag_delay_seconds=0,
            request_delay_seconds=0,
        )

    def test_collect_persists_snapshot_and_reuses_fresh_tag_cache(self) -> None:
        client = FakeClient(
            self.pages,
            self.tags,
            ({"keyword": "AI", "heat_score": 1000},),
        )
        snapshot = collect_snapshot(
            client,
            self.store,
            self.options,
            now=self.now,
            sleep=lambda _: None,
        )
        self.assertEqual(snapshot.snapshot_id, "2026-12-28T03-00-00+0800")
        self.assertEqual(len(snapshot.items), 4)
        self.assertEqual(len(snapshot.hotwords), 1)
        self.assertEqual(len(client.tag_calls), 4)

        stored = self.store.load_snapshots()
        self.assertEqual(len(stored), 1)
        self.assertEqual(stored[0].items[1].tags, ("学习",))
        self.assertEqual(self.store.status()["last_run"]["status"], "success")

        next_client = FakeClient(
            self.pages,
            self.tags,
            ({"keyword": "AI", "heat_score": 1100},),
        )
        collect_snapshot(
            next_client,
            self.store,
            self.options,
            now=self.now + timedelta(days=1),
            sleep=lambda _: None,
        )
        self.assertEqual(next_client.tag_calls, [])
        self.assertEqual(len(self.store.load_snapshots()), 2)

    def test_failed_collection_keeps_previous_snapshot(self) -> None:
        collect_snapshot(
            FakeClient(self.pages, self.tags),
            self.store,
            self.options,
            now=self.now,
            sleep=lambda _: None,
        )
        broken = FakeClient(self.pages, popular_error=BilibiliError("network down", retryable=True))
        with self.assertRaises(BilibiliError):
            collect_snapshot(
                broken,
                self.store,
                self.options,
                now=self.now + timedelta(days=1),
                sleep=lambda _: None,
            )
        self.assertEqual(len(self.store.load_snapshots()), 1)
        status = self.store.status()
        self.assertEqual(status["last_run"]["status"], "failed")
        self.assertIn("network down", status["last_run"]["error"])

    def test_tag_failure_falls_back_to_cached_tags(self) -> None:
        collect_snapshot(
            FakeClient(self.pages, self.tags),
            self.store,
            self.options,
            now=self.now,
            sleep=lambda _: None,
        )
        failing = FakeClient(
            self.pages,
            tag_error=BilibiliError("tag endpoint failed", retryable=True),
        )
        options = CollectOptions(
            max_pages=2,
            max_items=2,
            refresh_tags=True,
            tag_delay_seconds=0,
            request_delay_seconds=0,
        )
        snapshot = collect_snapshot(
            failing,
            self.store,
            options,
            now=self.now + timedelta(days=1),
            sleep=lambda _: None,
        )
        self.assertEqual(snapshot.items[0].tags, ("AI",))
        self.assertEqual(len(failing.tag_calls), 2)

    def test_http_retry_uses_existing_sleep_hook(self) -> None:
        class Response:
            status = 200
            headers = {"Content-Length": "30"}

            def __init__(self, payload: dict):
                self.body = json.dumps(payload).encode()

            def __enter__(self):
                return self

            def __exit__(self, *_):
                return False

            def read(self, _limit: int) -> bytes:
                return self.body

        class Opener:
            def __init__(self):
                self.calls = 0

            def open(self, *_args, **_kwargs):
                self.calls += 1
                if self.calls == 1:
                    return Response({"code": -412, "message": "blocked"})
                return Response(
                    {
                        "code": 0,
                        "data": {
                            "list": [popular_video("BV1Test000001", "重试成功")],
                            "no_more": True,
                        },
                    }
                )

        delays: list[float] = []
        opener = Opener()
        client = BilibiliClient(
            opener=opener,
            retries=1,
            sleep=delays.append,
        )
        page = client.popular_page(1, 50)
        self.assertEqual(len(page.items), 1)
        self.assertEqual(opener.calls, 2)
        self.assertEqual(delays, [1.5])


class ExportTests(unittest.TestCase):
    def setUp(self) -> None:
        self.root = scratch_dir("export")
        self.addCleanup(shutil.rmtree, self.root, True)
        self.store = Store(self.root / "state.sqlite3")
        self.addCleanup(self.store.close)

    def test_import_legacy_and_export_matches_manifest_contract(self) -> None:
        imported = import_legacy_snapshots(
            self.store,
            ROOT / "data" / "bilibili_analyzer_snapshots",
        )
        self.assertEqual(imported, 9)
        dist = self.root / "dist"
        manifest = write_dist(
            self.store,
            dist,
            generated_at=datetime(2026, 12, 28, 3, 10, tzinfo=CN),
        )
        self.assertEqual(manifest["schemaVersion"], 2)
        bundle_path = dist / manifest["bundle"]
        payload = bundle_path.read_bytes()
        self.assertEqual(len(payload), manifest["bundleBytes"])
        self.assertEqual(hashlib.sha256(payload).hexdigest(), manifest["bundleSHA256"])
        self.assertEqual(manifest["version"], manifest["bundleSHA256"])
        bundle = json.loads(payload)
        validate_bundle(bundle, payload_size=len(payload))
        self.assertEqual(len(bundle["snapshots"]), 9)
        self.assertEqual(manifest["dataAt"], "2026-12-27T19:00:56+08:00")
        self.assertTrue((dist / "_headers").is_file())
        self.assertIn("manifest.json", (dist / "index.html").read_text(encoding="utf-8"))

        # Second import is idempotent.
        self.assertEqual(
            import_legacy_snapshots(
                self.store,
                ROOT / "data" / "bilibili_analyzer_snapshots",
            ),
            0,
        )

    def test_empty_store_does_not_replace_existing_dist(self) -> None:
        dist = self.root / "dist"
        dist.mkdir()
        marker = dist / "marker.txt"
        marker.write_text("keep", encoding="utf-8")
        with self.assertRaises(ExportError):
            write_dist(self.store, dist)
        self.assertEqual(marker.read_text(encoding="utf-8"), "keep")

    def test_build_bundle_trims_oldest_snapshot_to_fit_limit(self) -> None:
        older = Snapshot(
            snapshot_id="older",
            captured_at="2026-12-26T03:00:00+08:00",
            source="test",
            items=normalize_popular_items(
                [popular_video("BV1Test000001", "较早")],
                {"BV1Test000001": ("旧",)},
            ),
            hotwords=normalize_hotwords(
                [{"keyword": "旧热词", "heat_score": 1}],
                "2026-12-26T03:00:00+08:00",
            ),
        )
        newer = Snapshot(
            snapshot_id="newer",
            captured_at="2026-12-27T03:00:00+08:00",
            source="test",
            items=normalize_popular_items(
                [popular_video("BV1Test000002", "较新")],
                {"BV1Test000002": ("新",)},
            ),
            hotwords=(),
        )
        single_payload = build_bundle(
            [newer],
            generated_at=datetime(2026, 12, 28, 3, 0, tzinfo=CN),
        )[1]
        both_payload = build_bundle(
            [older, newer],
            generated_at=datetime(2026, 12, 28, 3, 0, tzinfo=CN),
        )[1]
        self.assertGreater(len(both_payload), len(single_payload))
        bundle, payload, used = build_bundle(
            [older, newer],
            generated_at=datetime(2026, 12, 28, 3, 0, tzinfo=CN),
            max_bytes=len(both_payload) - 1,
        )
        self.assertEqual([snapshot.snapshot_id for snapshot in used], ["newer"])
        self.assertLessEqual(len(payload), len(both_payload) - 1)
        # Once the only snapshot carrying hotwords is trimmed, the bundle is still valid.
        self.assertEqual(bundle["hotwords"], [])


class PublisherTests(unittest.TestCase):
    def test_publish_replaces_data_branch_and_is_idempotent(self) -> None:
        root = scratch_dir("publisher")
        self.addCleanup(shutil.rmtree, root, True)
        dist = root / "server" / "dist"
        (dist / "v" / "abc").mkdir(parents=True)
        (dist / "manifest.json").write_text('{"schemaVersion":2,"version":"abc"}\n', encoding="utf-8")
        (dist / "v" / "abc" / "seed_bundle.json").write_text("{}\n", encoding="utf-8")

        class FakeRunner:
            def __init__(self):
                self.calls: list[list[str]] = []
                self.status_count = 0

            def __call__(self, command, **_kwargs):
                self.calls.append(list(command))
                stdout = ""
                if command[1:3] == ["config", "--get"]:
                    stdout = "https://github.com/TheBBPigeon/trendradar.git"
                if command[1] == "clone":
                    Path(command[-1], ".git").mkdir(parents=True)
                    stdout = "Cloned"
                if command[1:3] == ["status", "--porcelain"]:
                    self.status_count += 1
                    stdout = " M manifest.json\n" if self.status_count == 1 else ""
                return subprocess.CompletedProcess(command, 0, stdout=stdout, stderr="")

        runner = FakeRunner()
        first = publish_dist(root, dist, runner=runner)
        self.assertTrue(first["pushed"])
        self.assertTrue(any("HEAD:data" in command for command in runner.calls))
        worktree = Path(first["worktree"])
        self.assertEqual(
            json.loads((worktree / "manifest.json").read_text(encoding="utf-8"))["version"],
            "abc",
        )

        second = publish_dist(root, dist, runner=runner)
        self.assertFalse(second["pushed"])


if __name__ == "__main__":
    unittest.main()
