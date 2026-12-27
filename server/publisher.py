from __future__ import annotations

import logging
import os
import shutil
import subprocess
from pathlib import Path
from typing import Callable, Sequence


class PublishError(RuntimeError):
    pass


CommandRunner = Callable[..., subprocess.CompletedProcess[str]]


def _run_git(
    runner: CommandRunner,
    args: Sequence[str],
    *,
    cwd: Path,
    remote_url: str,
    label: str,
) -> subprocess.CompletedProcess[str]:
    result = runner(
        ["git", *args],
        cwd=str(cwd),
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
        check=False,
    )
    if result.returncode != 0:
        detail = (result.stderr or result.stdout or "").strip()
        if remote_url:
            detail = detail.replace(remote_url, "<remote>")
        detail = detail[:1_000]
        raise PublishError(f"git {label} failed ({result.returncode}): {detail}")
    return result


def publish_dist(
    repo_root: Path,
    dist_dir: Path,
    *,
    branch: str = "data",
    remote: str = "origin",
    runner: CommandRunner = subprocess.run,
    logger: logging.Logger | None = None,
) -> dict[str, object]:
    """Replace the dedicated data-branch checkout with ``dist_dir`` and push it.

    The checkout under ``server/data/publish-worktree`` is disposable and is
    never the developer's primary worktree. Credentials are supplied by the
    service account's normal Git credential configuration; they are never
    written by this module.
    """
    log = logger or logging.getLogger(__name__)
    root = Path(repo_root).resolve()
    dist = Path(dist_dir).resolve()
    if not (dist / "manifest.json").is_file():
        raise PublishError(f"dist is incomplete: {dist}")

    remote_url = os.environ.get("TOPICRADAR_GIT_REMOTE", "").strip()
    if not remote_url:
        result = _run_git(
            runner,
            ["config", "--get", f"remote.{remote}.url"],
            cwd=root,
            remote_url="",
            label="read remote URL",
        )
        remote_url = result.stdout.strip()
    if not remote_url:
        raise PublishError(f"git remote {remote!r} has no URL")

    worktree = root / "server" / "data" / "publish-worktree" / branch
    if not (worktree / ".git").exists():
        worktree.parent.mkdir(parents=True, exist_ok=True)
        _run_git(
            runner,
            [
                "clone",
                "--branch",
                branch,
                "--single-branch",
                "--depth",
                "1",
                remote_url,
                str(worktree),
            ],
            cwd=worktree.parent,
            remote_url=remote_url,
            label="clone data branch",
        )
    else:
        _run_git(
            runner,
            ["fetch", "--depth", "1", remote, branch],
            cwd=worktree,
            remote_url=remote_url,
            label="fetch data branch",
        )
        _run_git(
            runner,
            ["checkout", "-B", branch, f"{remote}/{branch}"],
            cwd=worktree,
            remote_url=remote_url,
            label="reset branch reference",
        )
        _run_git(
            runner,
            ["reset", "--hard", f"{remote}/{branch}"],
            cwd=worktree,
            remote_url=remote_url,
            label="reset generated worktree",
        )

    for child in worktree.iterdir():
        if child.name == ".git":
            continue
        if child.is_dir() and not child.is_symlink():
            shutil.rmtree(child)
        else:
            child.unlink()
    shutil.copytree(dist, worktree, dirs_exist_ok=True)

    _run_git(
        runner,
        ["add", "-A"],
        cwd=worktree,
        remote_url=remote_url,
        label="stage generated data",
    )
    status = _run_git(
        runner,
        ["status", "--porcelain"],
        cwd=worktree,
        remote_url=remote_url,
        label="inspect data changes",
    ).stdout.strip()
    if not status:
        log.info("data branch already contains this static package")
        return {"pushed": False, "worktree": str(worktree)}

    _run_git(
        runner,
        [
            "-c",
            "user.name=TopicRadar Collector",
            "-c",
            "user.email=topicradar-collector@users.noreply.github.com",
            "commit",
            "-m",
            "data: refresh collector package",
        ],
        cwd=worktree,
        remote_url=remote_url,
        label="commit data package",
    )
    _run_git(
        runner,
        ["push", remote, f"HEAD:{branch}"],
        cwd=worktree,
        remote_url=remote_url,
        label="push data branch",
    )
    log.info("published static package to %s branch", branch)
    return {"pushed": True, "worktree": str(worktree)}
