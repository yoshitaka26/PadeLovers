#!/usr/bin/env python3
"""共有skillのClaude Design handoff生成器をプロジェクトから呼ぶラッパー。"""

from __future__ import annotations

import os
import sys
from pathlib import Path


def _value(flag: str) -> str | None:
    if flag not in sys.argv:
        return None
    index = sys.argv.index(flag)
    if index + 1 >= len(sys.argv):
        raise SystemExit(f"{flag} の値がありません")
    return sys.argv[index + 1]


def _runtime() -> Path:
    override = os.environ.get("APP_STORE_SCREENSHOT_SKILL_DIR")
    candidates = [
        Path(override).expanduser() if override else None,
        Path(__file__).resolve().parents[1],
        Path.home() / ".claude/skills/update-app-store-screenshots",
        Path.home() / ".codex/skills/update-app-store-screenshots",
    ]
    for candidate in candidates:
        if candidate is None:
            continue
        script = candidate / "scripts/bundle_claude_design_handoff.py"
        if script.is_file():
            return script
    raise SystemExit(
        "update-app-store-screenshots skillが見つかりません。"
        "APP_STORE_SCREENSHOT_SKILL_DIRで場所を指定してください。"
    )


def main() -> None:
    project_root = Path(__file__).resolve().parents[2]
    manifest = _value("--manifest") or "AppStoreAssets/Screenshots/manifest.json"
    command = [
        sys.executable,
        str(_runtime()),
        manifest,
        "--project-root",
        str(project_root),
    ]
    if "--allow-incomplete" in sys.argv:
        command.append("--allow-incomplete")
    if "--require-published-baseline" in sys.argv:
        command.append("--require-published-baseline")
    if "--require-aso-brief" in sys.argv:
        command.append("--require-aso-brief")
    os.execv(sys.executable, command)


if __name__ == "__main__":
    main()
