#!/usr/bin/env python3
"""Persistent Resident Playtest Service Daemon for Abyssal Kitchen.

Runs continuously in the background, monitoring:
  1. New commits on the active branch (git rev-parse HEAD changes), and
  2. Explicit trigger requests (artifacts/playtest/.trigger).

Whenever a new change round is detected or triggered, executes the full
OpenGL3 player-driven playtest (run_full_playtest.py), updates live status
in artifacts/playtest/daemon_state.json, and logs to artifacts/playtest/daemon.log.
"""

import json
import os
import signal
import subprocess
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
BASE = REPO / "artifacts" / "playtest"
STATE_FILE = BASE / "daemon_state.json"
TRIGGER_FILE = BASE / ".trigger"
RUNNER = Path(__file__).resolve().parent / "run_full_playtest.py"
POLL_SECONDS = float(os.environ.get("PLAYTEST_POLL_S", "5"))

_running = True


def _stop(_sig, _frame):
    global _running
    _running = False


def head_sha() -> str:
    try:
        return subprocess.check_output(
            ["git", "rev-parse", "HEAD"], cwd=REPO, text=True, stderr=subprocess.DEVNULL
        ).strip()
    except Exception:
        return ""


def write_state(state: dict) -> None:
    BASE.mkdir(parents=True, exist_ok=True)
    tmp = STATE_FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps(state, ensure_ascii=False, indent=2), encoding="utf-8")
    tmp.replace(STATE_FILE)


def log(msg: str) -> None:
    ts = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S UTC")
    print(f"[{ts}] {msg}", flush=True)


def run_once(reason: str, state: dict) -> None:
    sha = head_sha()
    log(f"Starting full playtest (reason={reason}, head={sha[:8]})")
    state.update({
        "status": "running",
        "current_reason": reason,
        "current_head": sha[:8],
        "run_started_utc": datetime.now(timezone.utc).isoformat(),
    })
    write_state(state)

    proc = subprocess.run([sys.executable, str(RUNNER)], cwd=REPO)
    latest_json = BASE / "latest" / "report.json"
    summary = {}
    run_id = ""
    if latest_json.exists():
        try:
            rep = json.loads(latest_json.read_text(encoding="utf-8"))
            summary = rep.get("summary", {})
            run_id = rep.get("run_id", "")
        except Exception:
            pass

    state.update({
        "status": "idle",
        "last_tested_head": sha,
        "last_run_id": run_id,
        "last_exit_code": proc.returncode,
        "last_summary": summary,
        "last_finished_utc": datetime.now(timezone.utc).isoformat(),
        "last_report_md": str((BASE / "latest" / "report.md").resolve()) if (BASE / "latest").exists() else "",
    })
    write_state(state)
    log(f"Finished full playtest run_id={run_id} rc={proc.returncode} summary={summary}")


def main() -> None:
    signal.signal(signal.SIGTERM, _stop)
    signal.signal(signal.SIGINT, _stop)
    BASE.mkdir(parents=True, exist_ok=True)

    initial_head = head_sha()
    # Respect existing last_tested_head if restarting on an already-tested commit
    last_tested = initial_head
    if STATE_FILE.exists():
        try:
            prev = json.loads(STATE_FILE.read_text(encoding="utf-8"))
            if prev.get("last_tested_head"):
                last_tested = prev["last_tested_head"]
        except Exception:
            pass

    state = {
        "pid": os.getpid(),
        "status": "idle",
        "started_utc": datetime.now(timezone.utc).isoformat(),
        "last_tested_head": last_tested,
        "last_run_id": "",
        "last_exit_code": None,
        "last_summary": {},
        "last_report_md": "",
    }
    write_state(state)
    log(f"Playtest resident service started (pid={os.getpid()}, head={initial_head[:8]}, poll={POLL_SECONDS}s)")

    while _running:
        cur = head_sha()
        trigger_reason = ""
        if TRIGGER_FILE.exists():
            try:
                trigger_reason = TRIGGER_FILE.read_text(encoding="utf-8").strip() or "manual_trigger"
                TRIGGER_FILE.unlink()
            except Exception:
                trigger_reason = "manual_trigger"
        elif cur and cur != state.get("last_tested_head"):
            trigger_reason = f"new_commit:{cur[:8]}"

        if trigger_reason:
            run_once(trigger_reason, state)
        else:
            state["heartbeat_utc"] = datetime.now(timezone.utc).isoformat()
            write_state(state)
            time.sleep(POLL_SECONDS)

    state["status"] = "stopped"
    write_state(state)
    log("Playtest resident service stopped cleanly.")


if __name__ == "__main__":
    main()
