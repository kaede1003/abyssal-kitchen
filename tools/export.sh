#!/usr/bin/env bash
# Exports the desktop game using the matching official Godot templates.
set -euo pipefail
cd "${GAME_DIR:-$(dirname "$0")/..}"
godot="${GODOT:-godot}"
out="${BUILD_DIR:-$PWD/build}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
touch "$out/.gdignore"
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
export_one Linux AbyssalKitchen.x86_64
export_one Windows AbyssalKitchen.exe
export_one macOS AbyssalKitchen.zip
