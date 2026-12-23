#!/usr/bin/env bash
# Control script for the Abyssal Kitchen Persistent Full-Playtest Service.
# Usage: tools/playtest_service/service.sh {start|stop|status|trigger|run-now|report}
set -euo pipefail
REPO=$(cd "$(dirname "$0")/../.." && pwd)
SVC_DIR="$REPO/tools/playtest_service"
OUT_DIR="$REPO/artifacts/playtest"
PID_FILE="$OUT_DIR/daemon.pid"
LOG_FILE="$OUT_DIR/daemon.log"
STATE_FILE="$OUT_DIR/daemon_state.json"
TRIGGER_FILE="$OUT_DIR/.trigger"
mkdir -p "$OUT_DIR"

is_alive() {
    [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null
}

case "${1:-status}" in
    start)
        if is_alive; then
            echo "Playtest service already running (pid $(cat "$PID_FILE"))."
            exit 0
        fi
        nohup python3 "$SVC_DIR/daemon.py" >>"$LOG_FILE" 2>&1 &
        echo $! > "$PID_FILE"
        sleep 1
        echo "Playtest service started (pid $(cat "$PID_FILE"))."
        ;;
    foreground)
        echo $$ > "$PID_FILE"
        exec python3 "$SVC_DIR/daemon.py"
        ;;
    stop)
        if is_alive; then
            kill "$(cat "$PID_FILE")" 2>/dev/null || true
            rm -f "$PID_FILE"
            echo "Playtest service stopped."
        else
            rm -f "$PID_FILE"
            echo "Playtest service is not running."
        fi
        ;;
    status)
        if is_alive; then
            echo "RUNNING (pid $(cat "$PID_FILE"))"
        else
            echo "STOPPED"
        fi
        [ -f "$STATE_FILE" ] && cat "$STATE_FILE"
        ;;
    trigger)
        echo "${2:-change_round_$(date -u +%Y%m%dT%H%M%SZ)}" > "$TRIGGER_FILE"
        echo "Triggered resident playtest service ($TRIGGER_FILE)."
        ;;
    run-now)
        exec python3 "$SVC_DIR/run_full_playtest.py"
        ;;
    story-clear)
        exec python3 "$SVC_DIR/run_story_clear.py"
        ;;
    report)
        if [ -f "$OUT_DIR/latest/report.md" ]; then
            cat "$OUT_DIR/latest/report.md"
        else
            echo "No playtest report yet."
            exit 1
        fi
        ;;
    *)
        echo "Usage: $0 {start|foreground|stop|status|trigger|run-now|story-clear|report}"
        exit 2
        ;;
esac
