#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Add the Liao-admin town-watch gate to the AI-admin daily pipeline.

The AI-admin checkout lives outside this repository on the server. This
idempotent patch makes `towns_watch.json.enabled=false` skip the town-watch
step (no API calls, no DM) while keeping the list and every other field intact.
It also adds the initial top-level `enabled: true` when it is absent.

Usage (on the server, as root):
    python3 deploy/patch_october_townwatch_gate.py
The source file permission is preserved and a timestamped backup is written
next to each changed file.
"""
import json
import os
import shutil
import stat
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(os.environ.get("LIAO_AI_ADMIN_ROOT", "/opt/qqdiscord/koishi/ai-admin"))
SCRIPT = ROOT / "bin" / "watch_towns.py"
WATCH = ROOT / "towns_watch.json"
MARKER = "LIAO_ADMIN_TOWNWATCH_GATE"
ANCHOR = "    names, watch, path = load_watch(cfg)\n"

GATE = '''
    # LIAO_ADMIN_TOWNWATCH_GATE: managed by Liao Administrative System.
    # The switch lives in towns_watch.json so the list and its notes stay in
    # one file. Disabling keeps the list intact and sends neither API calls
    # nor DMs. Missing `enabled` means enabled (backward compatible).
    if watch.get("enabled", True) is False:
        log.info("城镇监视已暂停（%s 里 enabled=false），跳过抓取与私聊；功能与名单保留" % path)
        return {"paused": True, "watched_configured": len(names), "watched": 0,
                "dropped": 0, "first_baseline": False, "changes": 0,
                "dm": False, "dm_error": None, "thread_updates": 0,
                "thread_error": None}
'''


def backup(path: Path, stamp: str) -> None:
    target = path.with_name(path.name + ".bak-liao-admin-" + stamp)
    shutil.copy2(path, target)


def atomic_write(path: Path, text: str) -> None:
    mode = stat.S_IMODE(path.stat().st_mode) if path.exists() else 0o600
    fd, tmp_name = tempfile.mkstemp(prefix=path.name + ".tmp-", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="\n") as handle:
            handle.write(text)
        os.chmod(tmp_name, mode)
        os.replace(tmp_name, path)
    finally:
        if os.path.exists(tmp_name):
            os.unlink(tmp_name)


def patch_script(stamp: str) -> bool:
    if not SCRIPT.exists():
        raise SystemExit("watch_towns.py not found at %s" % SCRIPT)
    text = SCRIPT.read_text(encoding="utf-8")
    if MARKER in text:
        print("watch_towns.py already contains the town-watch gate")
        return False
    if text.count(ANCHOR) != 1:
        raise SystemExit("watch_towns.py changed; expected exactly one load_watch anchor")
    replacement = ANCHOR + GATE
    new_text = text.replace(ANCHOR, replacement, 1)
    compile(new_text, str(SCRIPT), "exec")
    backup(SCRIPT, stamp)
    atomic_write(SCRIPT, new_text)
    print("patched %s (backup suffix .bak-liao-admin-%s)" % (SCRIPT, stamp))
    return True


def patch_watch(stamp: str) -> bool:
    if not WATCH.exists():
        raise SystemExit("towns_watch.json not found at %s" % WATCH)
    text = WATCH.read_text(encoding="utf-8")
    data = json.loads(text)
    if not isinstance(data, dict):
        raise SystemExit("towns_watch.json must be a JSON object")
    if "enabled" in data:
        print("towns_watch.json already has enabled=%r" % data["enabled"])
        return False
    if not text.startswith("{\n"):
        raise SystemExit("unexpected towns_watch.json formatting; add \"enabled\": true manually")
    new_text = text.replace("{\n", '{\n  "enabled": true,\n', 1)
    if json.loads(new_text).get("enabled") is not True:
        raise SystemExit("failed to add enabled=true to towns_watch.json")
    backup(WATCH, stamp)
    atomic_write(WATCH, new_text)
    print("added enabled=true to towns_watch.json (backup suffix .bak-liao-admin-%s)" % stamp)
    return True


def main() -> int:
    stamp = time.strftime("%Y%m%d-%H%M%S")
    changed_script = patch_script(stamp)
    changed_watch = patch_watch(stamp)
    print("townwatch gate ready" if (changed_script or changed_watch) else "nothing to change")
    return 0


if __name__ == "__main__":
    sys.exit(main())
