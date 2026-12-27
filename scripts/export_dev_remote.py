#!/usr/bin/env python3
"""Export a tiny remote-shaped fixture from the local seed for route testing.

This is only a development helper for checking `AppRoute.remote`.
The real Windows exporter should publish its own static package later with
the same manifest fields. Never treat this as production deployment.

Usage:
    python3 scripts/export_dev_remote.py

Then (for a local HTTP route test only):
    python3 -m http.server 8765 --bind 127.0.0.1 --directory dist
    # In another shell, launch the simulator app with:
    # TOPICRADAR_REMOTE_BASE_URL=http://127.0.0.1:8765 (as SIMCTL_CHILD_...)
"""

from __future__ import annotations

import json
import shutil
from datetime import datetime, timedelta, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SEED = ROOT / "app" / "TopicRadar" / "Resources" / "seed_bundle.json"
DIST = ROOT / "dist"
CN = timezone(timedelta(hours=8))


def main() -> None:
    seed = json.loads(SEED.read_text(encoding="utf-8"))
    latest = max(seed["snapshots"], key=lambda item: item["capturedAt"])
    captured = datetime.fromisoformat(latest["capturedAt"])
    version = captured.strftime("%Y%m%dT%H%M%S")

    if DIST.exists():
        shutil.rmtree(DIST)
    version_dir = DIST / "v" / version
    version_dir.mkdir(parents=True)
    shutil.copyfile(SEED, version_dir / "seed_bundle.json")

    manifest = {
        "schemaVersion": 1,
        "version": version,
        "generatedAt": datetime.now(tz=CN).isoformat(timespec="seconds"),
        "dataAt": latest["capturedAt"],
        "bundle": f"v/{version}/seed_bundle.json",
    }
    (DIST / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8"
    )
    print(f"wrote {DIST / 'manifest.json'}")
    print(f"wrote {version_dir / 'seed_bundle.json'}")
    print("serve locally with: python3 -m http.server 8765 --bind 127.0.0.1 --directory dist")


if __name__ == "__main__":
    main()
