#!/usr/bin/env python3
"""Export the static data package for the remote route / Cloudflare Pages.

The output directory (`dist/`) contains everything needed by an App using
`AppRoute.remote`, and is also the candidate root of the `data` branch:

    manifest.json
    v/<version>/seed_bundle.json
    _headers
    index.html
    README.md

This is a development helper. The Windows collector should eventually produce
the same manifest/bundle fields on its own schedule.

Usage:
    python3 scripts/export_dev_remote.py
    python3 -m http.server 8765 --bind 127.0.0.1 --directory dist
    # TOPICRADAR_REMOTE_BASE_URL=http://127.0.0.1:8765 for the simulator app
"""

from __future__ import annotations

import hashlib
import html
import json
import shutil
from datetime import datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SEED = ROOT / "app" / "TopicRadar" / "Resources" / "seed_bundle.json"
DIST = ROOT / "dist"
CN = timezone(timedelta(hours=8))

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
  <p>只读的静态 JSON，供 TopicRadar iOS App 拉取。当前包含 __SNAPSHOT_COUNT__ 份 B 站热门历史快照，不是实时榜，也不是官方全站排名。</p>
  <div class="card">
    <div class="row"><span>数据时间</span><strong class="mono">__DATA_AT__</strong></div>
    <div class="row"><span>快照版本</span><span class="mono">__VERSION__</span></div>
    <div class="row"><span>App 入口</span><a class="mono" href="manifest.json">manifest.json</a></div>
    <div class="row"><span>数据文件</span><a class="mono" href="__BUNDLE__">__BUNDLE__</a></div>
  </div>
  <p class="note">数据来源：BiliBili-Analyzer result 分支 / B 站公开热门接口。仅用于课程项目与个人学习；不是爆款预测，不构成流量承诺。</p>
</main>
</body>
</html>
"""

README_TEMPLATE = """# TopicRadar · data branch

This orphan branch contains **prebuilt static data only**, used as the static
data origin for the TopicRadar iOS App. It has no application code and no
credentials.

- Data source: BiliBili-Analyzer `result` branch / Bilibili public popular API
  (__SNAPSHOT_COUNT__ daily snapshots, __FIRST_DATE__ to __LAST_DATE__).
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
- Build output directory: `/` (the repository root; files are already built)

The App's remote base URL is `https://tjutrendradar.space`. It fetches
`/manifest.json` and then the versioned bundle path from that manifest.

`_headers` sets `manifest.json` to no-cache and versioned files to immutable
cache. It also sets no-sniff, frame and CSP baseline headers. The version is
the SHA-256 of the bundle, so changed content always gets a new immutable URL.
The App requires manifest schema 2 and verifies the SHA-256 and byte count
before accepting a bundle.
When updating, run `python3 scripts/export_dev_remote.py` on `main`,
then replace this branch's root with the generated `dist/` files.

Generated at `__GENERATED_AT__`. Do not put the app source, tokens or original
private data here.
"""


def main() -> None:
    seed_bytes = SEED.read_bytes()
    seed = json.loads(seed_bytes.decode("utf-8"))
    ordered_snapshots = sorted(seed["snapshots"], key=lambda item: item["capturedAt"])
    latest = ordered_snapshots[-1]
    snapshot_count = len(ordered_snapshots)
    first_date = ordered_snapshots[0]["capturedAt"][:10]
    last_date = ordered_snapshots[-1]["capturedAt"][:10]
    checksum = hashlib.sha256(seed_bytes).hexdigest()
    version = checksum
    bundle_relative = f"v/{version}/seed_bundle.json"
    generated_at = datetime.now(tz=CN).isoformat(timespec="seconds")

    if DIST.exists():
        shutil.rmtree(DIST)
    version_dir = DIST / "v" / version
    version_dir.mkdir(parents=True)
    shutil.copyfile(SEED, DIST / bundle_relative)

    manifest = {
        "schemaVersion": 2,
        "version": version,
        "generatedAt": generated_at,
        "dataAt": latest["capturedAt"],
        "bundle": bundle_relative,
        "bundleSHA256": checksum,
        "bundleBytes": len(seed_bytes),
    }
    (DIST / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    (DIST / "_headers").write_text(HEADERS, encoding="utf-8")

    index = (
        INDEX_TEMPLATE.replace("__DATA_AT__", html.escape(str(latest["capturedAt"])))
        .replace("__VERSION__", html.escape(version))
        .replace("__BUNDLE__", html.escape(bundle_relative))
        .replace("__SNAPSHOT_COUNT__", str(snapshot_count))
    )
    (DIST / "index.html").write_text(index, encoding="utf-8")

    readme = (
        README_TEMPLATE.replace("__DATA_AT__", latest["capturedAt"])
        .replace("__VERSION__", version)
        .replace("__BUNDLE__", bundle_relative)
        .replace("__GENERATED_AT__", generated_at)
        .replace("__BUNDLE_BYTES__", str(len(seed_bytes)))
        .replace("__BUNDLE_SHA256__", checksum)
        .replace("__SNAPSHOT_COUNT__", str(snapshot_count))
        .replace("__FIRST_DATE__", first_date)
        .replace("__LAST_DATE__", last_date)
    )
    (DIST / "README.md").write_text(readme, encoding="utf-8")

    print(f"wrote {DIST / 'manifest.json'}")
    print(f"wrote {DIST / bundle_relative} ({len(seed_bytes)} bytes; sha256 {checksum})")
    print("wrote _headers, index.html, README.md")
    print("serve locally with: python3 -m http.server 8765 --bind 127.0.0.1 --directory dist")


if __name__ == "__main__":
    main()
