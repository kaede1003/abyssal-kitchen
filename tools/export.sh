#!/usr/bin/env bash
# Usage: tools/export.sh [Windows] [Linux] [macOS]. No arguments builds all.
# Import a private snapshot of the shipped resources. A running editor or
# parallel QA process can keep its own .godot import database and script IDs.
set -euo pipefail
cd "${GAME_DIR:-$(dirname "$0")/..}"
godot="${GODOT:-godot}"
if [[ "$godot" == */* ]]; then
    godot="$(cd "$(dirname "$godot")" && pwd)/$(basename "$godot")"
fi
out="${BUILD_DIR:-$PWD/build}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
touch "$out/.gdignore"
if [[ $# == 0 ]]; then set -- Windows Linux macOS; fi
for target in "$@"; do
    case "$target" in
        Windows|Linux|macOS) ;;
        *) echo "Unknown desktop target: $target" >&2; exit 2 ;;
    esac
done
snapshot="$(mktemp -d "${TMPDIR:-/tmp}/abyssal-export-XXXXXXXX")"
trap 'rm -rf -- "$snapshot"' EXIT
cp -R project.godot export_presets.cfg game extensions "$snapshot/"
if grep -q 'review/\*.sav' export_presets.cfg; then
    cp -R review "$snapshot/"
fi
cd "$snapshot"
"$godot" --headless --import >"$out/import.log" 2>&1 || { tail -80 "$out/import.log"; exit 1; }
if grep -E 'ERROR:|SCRIPT ERROR|Parse Error' "$out/import.log"; then exit 1; fi
export_one() {
    local target="$1" file="$2"
    local log="$out/$target.log"
    mkdir -p "$out/$target"
    local folder
    folder="$(mktemp -d "$out/$target/stage-XXXXXXXX")"
    if ! "$godot" --headless --export-release "$target" "$folder/$file" >"$log" 2>&1 ||
       grep -Eq 'ERROR:|SCRIPT ERROR|Parse Error' "$log" ||
       [[ ! -s "$folder/$file" ]]; then
        tail -60 "$log" >&2
        exit 1
    fi
    if [[ "$target" == Windows && ! -s "$folder/AbyssalKitchen.pck" ]]; then
        echo "Missing Windows PCK" >&2
        exit 1
    fi
    mv "$folder"/* "$out/$target/"
    rmdir "$folder"
    printf 'OK   %s\n' "$out/$target/$file"
}
for target in "$@"; do
    case "$target" in
        Windows) export_one Windows AbyssalKitchen.exe ;;
        Linux) export_one Linux AbyssalKitchen.x86_64 ;;
        macOS) export_one macOS AbyssalKitchen.zip ;;
    esac
done
