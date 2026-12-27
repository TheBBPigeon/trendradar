#!/usr/bin/env python3
"""Download the Bilibili-Analyzer snapshots used by the MVP seed.

Source: https://github.com/BlackishGreen33/BiliBili-Analyzer/tree/result
Only run this while GitHub is reachable. The app itself never fetches GitHub.

Usage:
    python3 scripts/pull_bilibili_snapshots.py
    python3 scripts/pull_bilibili_snapshots.py --force
"""

from __future__ import annotations

import argparse
import hashlib
import os
import tempfile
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
    "2026-12-27T19-00-56+0800.json",
]
EXPECTED = {
    "2026-12-19T17-56-14+0800.json": "346e5606217d4604526df0a81560c913840d3839d7d47dbdede6a60fa63796fc",
    "2026-12-20T17-59-24+0800.json": "087ae1087c2cb30ffcb0d5e9aab8fd177a0aa5c98e9887b51e08772b6663a4ad",
    "2026-12-21T19-38-37+0800.json": "1dd49c59fe1bb9a9f304e889afd6894ce60ffffd4a7cca2a944597e9f50332fa",
    "2026-12-22T19-11-22+0800.json": "d4062ed7ba238adfd7a3d74037ff407234d053dda54c05785d89be73f2121935",
    "2026-12-23T19-17-08+0800.json": "d9bbf312f768bbbd1618fea457b5179a79074b42e70f64be3272eaba06cba1a0",
    "2026-12-24T19-16-08+0800.json": "65a4cd239f20e9d8427048c91b0d9f8b3062be39db654c85bc4c1f27d2b6301f",
    "2026-12-25T19-25-01+0800.json": "6686af511b4fbda640ae81d3a64dc02c6efa5cd9190bf8502f3daba75a248dd9",
    "2026-12-26T18-53-14+0800.json": "65f578cb4923ea21c3053750b864e656d0e73123aa502ac228369d3d7e66f9c7",
    "2026-12-27T19-00-56+0800.json": "80735a520c1c82b119d9fef6f24f420636facf48c91cd899656cd9c639500d27",
}
MAX_BYTES = 16 * 1024 * 1024


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def download_verified(name: str, expected: str) -> None:
    url = BASE + urllib.parse.quote(name)
    request = urllib.request.Request(url, headers={"User-Agent": "TopicRadar-data-refresh/1.0"})
    print(f"GET {name}")
    with urllib.request.urlopen(request, timeout=120) as response:
        final_scheme = urllib.parse.urlparse(response.geturl()).scheme
        if final_scheme != "https":
            raise SystemExit(f"{name}: refusing non-HTTPS download response")
        declared = response.headers.get("Content-Length")
        if declared is not None:
            try:
                if int(declared) > MAX_BYTES:
                    raise SystemExit(f"{name}: declared size exceeds {MAX_BYTES} bytes")
            except ValueError:
                pass

        buffer = bytearray()
        while True:
            chunk = response.read(1024 * 1024)
            if not chunk:
                break
            if len(buffer) + len(chunk) > MAX_BYTES:
                raise SystemExit(f"{name}: download exceeds {MAX_BYTES} bytes")
            buffer.extend(chunk)

    actual = hashlib.sha256(buffer).hexdigest()
    if actual != expected:
        raise SystemExit(
            f"{name}: SHA-256 mismatch (expected {expected}, got {actual}); "
            "refusing to replace the local snapshot"
        )

    target = TARGET / name
    temp_path: Path | None = None
    try:
        with tempfile.NamedTemporaryFile(dir=TARGET, prefix=".download-", delete=False) as handle:
            handle.write(buffer)
            temp_path = Path(handle.name)
        os.replace(temp_path, target)
        temp_path = None
    finally:
        if temp_path is not None:
            temp_path.unlink(missing_ok=True)
    print(f"  verified {len(buffer)} bytes")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--force", action="store_true", help="re-download existing files")
    args = parser.parse_args()
    TARGET.mkdir(parents=True, exist_ok=True)

    for name in NAMES:
        target = TARGET / name
        if target.exists() and not args.force:
            if sha256(target) != EXPECTED[name]:
                raise SystemExit(f"{name}: existing checksum mismatch; use --force to re-download")
            print(f"verified {name} (exists)")
            continue
        download_verified(name, EXPECTED[name])

    lines = []
    for name in NAMES:
        path = TARGET / name
        lines.append(f"{sha256(path)}  {name}")
    (TARGET / "SHA256SUMS").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"wrote {TARGET / 'SHA256SUMS'}")


if __name__ == "__main__":
    main()
