#!/usr/bin/env python3
"""Download the 8 Bilibili-Analyzer snapshots used by the dev seed.

Source: https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result
Only run this while GitHub is reachable. The app itself never fetches GitHub.

Usage:
    python3 scripts/pull_bilibili_snapshots.py
    python3 scripts/pull_bilibili_snapshots.py --force
"""

from __future__ import annotations

import argparse
import hashlib
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / "data" / "bilibili_analyzer_snapshots"
BASE = "https://raw.githubusercontent.com/BlackishGreen33/BiliBili-Analyzer/result/result/"
NAMES = [
    "2026-12-19T17-56-14+0800.json",
    "2026-12-20T17-59-24+0800.json",
    "2026-12-21T19-38-37+0800.json",
    "2026-12-22T19-11-22+0800.json",
    "2026-12-23T19-17-08+0800.json",
    "2026-12-24T19-16-08+0800.json",
    "2026-12-25T19-25-01+0800.json",
    "2026-12-26T18-53-14+0800.json",
]


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--force", action="store_true", help="re-download existing files")
    args = parser.parse_args()
    TARGET.mkdir(parents=True, exist_ok=True)

    for name in NAMES:
        target = TARGET / name
        if target.exists() and not args.force:
            print(f"skip {name} (exists)")
            continue
        url = BASE + urllib.parse.quote(name)
        print(f"GET {name}")
        with urllib.request.urlopen(url, timeout=120) as response:
            data = response.read()
        target.write_bytes(data)
        print(f"  {len(data)} bytes")

    lines = []
    for name in NAMES:
        path = TARGET / name
        lines.append(f"{sha256(path)}  {name}")
    (TARGET / "SHA256SUMS").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {TARGET / 'SHA256SUMS'}")


if __name__ == "__main__":
    main()
