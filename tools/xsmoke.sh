#!/usr/bin/env bash
# OS-level smoke: run the real game in Xvfb and drive it with xdotool key presses.
# Usage: tools/xsmoke.sh <outdir> "<step list>"   steps: key:NAME[:ms] | shot:TAG | wait:ms | click:X,Y
set -u
OUT=${1:-/tmp/xsmoke}; shift
STEPS=${1:-}
mkdir -p "$OUT/data"
export XDG_DATA_HOME="$OUT/data"
export ABYSSAL_SKIP_INTRO=1
GODOT=${GODOT:-/tmp/godot/Godot_v4.7.2-stable_linux.x86_64}
REPO=$(cd "$(dirname "$0")/.." && pwd)
export DISPLAY=:${XSMOKE_DISPLAY:-97}
Xvfb "$DISPLAY" -screen 0 1440x810x24 >/dev/null 2>&1 &
XPID=$!
GPID=
cleanup() { [ -n "$GPID" ] && kill "$GPID" 2>/dev/null || true; sleep 0.5; kill "$XPID" 2>/dev/null || true; }
trap cleanup EXIT
sleep 1
"$GODOT" --path "$REPO" --rendering-driver opengl3 --windowed --resolution 1440x810 --position 0,0 --audio-driver Dummy -- --skip-splash >"$OUT/game.log" 2>&1 &
GPID=$!
sleep 8
WID=$(xdotool search --pid $GPID 2>/dev/null | tail -1)
[ -n "$WID" ] && xdotool windowactivate --sync "$WID" 2>/dev/null; xdotool windowfocus "$WID" 2>/dev/null
for s in $STEPS; do
  kind=${s%%:*}; rest=${s#*:}
  case $kind in
    key) name=${rest%%:*}; ms=${rest#*:}; [ "$ms" = "$rest" ] && ms=80
         xdotool keydown "$name"; sleep $(python3 -c "print($ms/1000)"); xdotool keyup "$name"; sleep 0.3;;
    wait) sleep $(python3 -c "print($rest/1000)");;
    click) xdotool mousemove ${rest%,*} ${rest#*,} click 1; sleep 0.5;;
    shot) ffmpeg -loglevel error -y -f x11grab -video_size 1440x810 -i "$DISPLAY" -frames:v 1 "$OUT/$rest.png";;
  esac
done
echo done
