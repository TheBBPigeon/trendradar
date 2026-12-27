from __future__ import annotations

import argparse
import json
import logging
import os
import sys
from logging.handlers import RotatingFileHandler
from pathlib import Path
from typing import Sequence

from . import __version__
from .bilibili import BilibiliClient
from .collector import CollectOptions, collect_snapshot, import_legacy_snapshots
from .exporter import write_dist
from .publisher import publish_dist
from .storage import Store

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_DATA_DIR = ROOT / "server" / "data"
DEFAULT_DIST_DIR = ROOT / "server" / "dist"
DEFAULT_LOG_DIR = ROOT / "server" / "logs"
DEFAULT_LEGACY_DIR = ROOT / "data" / "bilibili_analyzer_snapshots"


def _add_storage_arguments(parser: argparse.ArgumentParser) -> None:
    parser.add_argument(
        "--data-dir",
        type=Path,
        default=DEFAULT_DATA_DIR,
        help="server state directory (default: server/data)",
    )
    parser.add_argument(
        "--db",
        type=Path,
        default=None,
        help="SQLite path (default: <data-dir>/topicradar.sqlite3)",
    )
    parser.add_argument(
        "--dist-dir",
        type=Path,
        default=DEFAULT_DIST_DIR,
        help="generated static package directory (default: server/dist)",
    )
    parser.add_argument(
        "--log-dir",
        type=Path,
        default=DEFAULT_LOG_DIR,
        help="rotating log directory (default: server/logs)",
    )
    parser.add_argument(
        "--verbose",
        action="store_true",
        help="also write debug-level logs",
    )


def _add_collect_arguments(parser: argparse.ArgumentParser) -> None:
    parser.add_argument("--max-pages", type=int, default=14)
    parser.add_argument("--page-size", type=int, default=50)
    parser.add_argument("--max-items", type=int, default=700)
    parser.add_argument("--max-hotwords", type=int, default=50)
    parser.add_argument("--tag-cache-days", type=int, default=30)
    parser.add_argument("--refresh-tags", action="store_true")
    parser.add_argument("--skip-tags", action="store_true")
    parser.add_argument("--tag-delay", type=float, default=0.25)
    parser.add_argument("--request-delay", type=float, default=0.75)
    parser.add_argument("--timeout", type=float, default=20.0)
    parser.add_argument("--retries", type=int, default=3)
    parser.add_argument("--strict-hotwords", action="store_true")


def _add_export_arguments(parser: argparse.ArgumentParser) -> None:
    parser.add_argument(
        "--legacy-snapshot-dir",
        type=Path,
        default=DEFAULT_LEGACY_DIR,
    )
    parser.add_argument(
        "--no-import-legacy",
        action="store_true",
        help="do not import the nine historical seed snapshots into SQLite",
    )
    parser.add_argument(
        "--max-snapshots",
        type=int,
        default=64,
        help="maximum history snapshots to consider (capped by the 16 MiB bundle limit)",
    )
    parser.add_argument(
        "--publish",
        action="store_true",
        help="commit and push dist/ to the remote data branch",
    )


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="python -m server.cli",
        description="TopicRadar Windows Server Bilibili collector",
    )
    parser.add_argument("--version", action="version", version=__version__)
    commands = parser.add_subparsers(dest="command", required=True)

    collect = commands.add_parser("collect", help="collect one snapshot into SQLite")
    _add_storage_arguments(collect)
    _add_collect_arguments(collect)

    export = commands.add_parser("export", help="build manifest schema 2 static dist")
    _add_storage_arguments(export)
    _add_export_arguments(export)

    run = commands.add_parser("run", help="collect, persist and export in one scheduled run")
    _add_storage_arguments(run)
    _add_collect_arguments(run)
    _add_export_arguments(run)

    status = commands.add_parser("status", help="show database and last-run status")
    _add_storage_arguments(status)
    return parser


def _configure_logging(log_dir: Path, verbose: bool) -> logging.Logger:
    logger = logging.getLogger("server")
    logger.setLevel(logging.DEBUG)
    logger.propagate = False
    for handler in list(logger.handlers):
        handler.close()
        logger.removeHandler(handler)

    log_dir.mkdir(parents=True, exist_ok=True)
    formatter = logging.Formatter("%(asctime)s %(levelname)s %(name)s: %(message)s")
    file_handler = RotatingFileHandler(
        log_dir / "collector.log",
        maxBytes=5 * 1024 * 1024,
        backupCount=5,
        encoding="utf-8",
    )
    file_handler.setLevel(logging.DEBUG)
    file_handler.setFormatter(formatter)
    logger.addHandler(file_handler)

    console = logging.StreamHandler(sys.stderr)
    console.setLevel(logging.DEBUG if verbose else logging.INFO)
    console.setFormatter(formatter)
    logger.addHandler(console)
    return logger


def _collect_options(args: argparse.Namespace) -> CollectOptions:
    return CollectOptions(
        max_pages=args.max_pages,
        page_size=args.page_size,
        max_items=args.max_items,
        max_hotwords=args.max_hotwords,
        tag_cache_days=args.tag_cache_days,
        refresh_tags=args.refresh_tags,
        skip_tags=args.skip_tags,
        tag_delay_seconds=args.tag_delay,
        request_delay_seconds=args.request_delay,
        strict_hotwords=args.strict_hotwords,
    )


def _do_collect(args: argparse.Namespace, store: Store, logger: logging.Logger) -> None:
    client = BilibiliClient(
        timeout=args.timeout,
        retries=args.retries,
        logger=logger.getChild("bilibili"),
    )
    snapshot = collect_snapshot(
        client,
        store,
        _collect_options(args),
        logger=logger.getChild("collector"),
    )
    print(
        json.dumps(
            {
                "snapshotID": snapshot.snapshot_id,
                "capturedAt": snapshot.captured_at,
                "videos": len(snapshot.items),
                "hotwords": len(snapshot.hotwords),
            },
            ensure_ascii=False,
            indent=2,
        )
    )


def _do_export(
    args: argparse.Namespace,
    store: Store,
    logger: logging.Logger,
) -> dict[str, object]:
    if not args.no_import_legacy:
        import_legacy_snapshots(
            store,
            args.legacy_snapshot_dir,
            logger=logger.getChild("legacy"),
        )
    manifest = write_dist(
        store,
        args.dist_dir,
        max_snapshots=args.max_snapshots,
    )
    print(json.dumps(manifest, ensure_ascii=False, indent=2))
    should_publish = args.publish or os.environ.get("TOPICRADAR_PUBLISH", "") == "1"
    if should_publish:
        publish_dist(
            ROOT,
            args.dist_dir,
            logger=logger.getChild("publisher"),
        )
    return manifest


def main(argv: Sequence[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    logger = _configure_logging(args.log_dir, args.verbose)
    db_path = args.db or (args.data_dir / "topicradar.sqlite3")

    try:
        with Store(db_path) as store:
            if args.command == "collect":
                _do_collect(args, store, logger)
            elif args.command == "export":
                _do_export(args, store, logger)
            elif args.command == "run":
                if not args.no_import_legacy:
                    import_legacy_snapshots(
                        store,
                        args.legacy_snapshot_dir,
                        logger=logger.getChild("legacy"),
                    )
                _do_collect(args, store, logger)
                args.no_import_legacy = True
                _do_export(args, store, logger)
            elif args.command == "status":
                print(json.dumps(store.status(), ensure_ascii=False, indent=2))
            else:
                parser.error(f"unknown command: {args.command}")
        return 0
    except Exception as error:
        logger.exception("%s failed: %s", args.command, error)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
