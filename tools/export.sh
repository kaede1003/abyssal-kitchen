#!/usr/bin/env bash
# Usage: tools/export.sh [--shipping | --demo] [Windows] [Linux] [macOS].
# No platform arguments builds all. Default mode is Dev (keeps replay theater).
# --shipping removes all replay code/assets for full store builds.
# --demo removes all replay code/assets and configures the commercial S1-S2 Demo build.
set -euo pipefail
repo="$(cd "${GAME_DIR:-$(dirname "$0")/..}" && pwd)"
cd "$repo"
godot="${GODOT:-godot}"
if [[ "$godot" == */* ]]; then
    godot="$(cd "$(dirname "$godot")" && pwd)/$(basename "$godot")"
fi
out="${BUILD_DIR:-$PWD/build}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
touch "$out/.gdignore"

shipping=0
demo=0
targets=()
for arg in "$@"; do
    case "$arg" in
        --shipping) shipping=1 ;;
        --demo) demo=1 ;;
        Windows|Linux|macOS) targets+=("$arg") ;;
        *) echo "Unknown argument or desktop target: $arg" >&2; exit 2 ;;
    esac
done
if [[ "$shipping" == 1 && "$demo" == 1 ]]; then
    echo "Error: --shipping and --demo cannot be combined" >&2
    exit 2
fi
if [[ ${#targets[@]} == 0 ]]; then targets=(Windows Linux macOS); fi

snapshot="$(mktemp -d "${TMPDIR:-/tmp}/abyssal-export-XXXXXXXX")"
trap 'rm -rf -- "$snapshot"' EXIT
cp -R project.godot export_presets.cfg game extensions "$snapshot/"
if grep -q 'review/\*.sav' export_presets.cfg; then
    cp -R review "$snapshot/"
fi

if [[ "$demo" == 1 ]]; then
    python3 "$repo/tools/strip_shipping.py" --demo "$snapshot"
elif [[ "$shipping" == 1 ]]; then
    python3 "$repo/tools/strip_shipping.py" "$snapshot"
fi

cd "$snapshot"
"$godot" --headless --import >"$out/import.log" 2>&1 || { tail -80 "$out/import.log"; exit 1; }
if grep -E 'ERROR:|SCRIPT ERROR|Parse Error' "$out/import.log"; then exit 1; fi

export_one() {
    local target="$1" file="$2"
    local log="$out/$target.log"
    rm -rf "$out/$target"
    mkdir -p "$out/$target"
    local folder
    folder="$(mktemp -d "$out/$target/stage-XXXXXXXX")"
    if ! "$godot" --headless --export-release "$target" "$folder/$file" >"$log" 2>&1 ||
       grep -Eq 'ERROR:|SCRIPT ERROR|Parse Error' "$log" ||
       [[ ! -s "$folder/$file" ]]; then
        tail -60 "$log" >&2
        exit 1
    fi
    if [[ "$target" == Windows ]]; then
        if [[ ! -s "$folder/AbyssalKitchen.pck" ]]; then
            echo "Missing Windows PCK" >&2
            exit 1
        fi
        # Ensure both GDExtension bridge and Valve Steam API DLL sit beside the exe.
        for dll in abyssal_steam.windows.x86_64.dll steam_api64.dll; do
            if [[ ! -s "$folder/$dll" && -s "$snapshot/game/addons/abyssal_steam/bin/$dll" ]]; then
                cp "$snapshot/game/addons/abyssal_steam/bin/$dll" "$folder/$dll"
            fi
            if [[ ! -s "$folder/$dll" ]]; then
                echo "Missing Windows Steam library: $dll" >&2
                exit 1
            fi
        done
        if [[ "${SKIP_WIN_SIGN:-0}" != "1" ]]; then
            "$repo/tools/sign_windows.sh" "$folder/$file"
        fi
    elif [[ "$target" == Linux ]]; then
        for so in libabyssal_steam.linux.x86_64.so libsteam_api.so; do
            if [[ ! -s "$folder/$so" && -s "$snapshot/game/addons/abyssal_steam/bin/$so" ]]; then
                cp "$snapshot/game/addons/abyssal_steam/bin/$so" "$folder/$so"
            fi
            if [[ ! -s "$folder/$so" ]]; then
                echo "Missing Linux Steam library: $so" >&2
                exit 1
            fi
        done
    fi
    if [[ "$shipping" == 1 || "$demo" == 1 ]]; then
        rm -f "$folder/steam_appid.txt"
    fi
    mv "$folder"/* "$out/$target/"
    rmdir "$folder"
    local mode_label="dev"
    if [[ "$demo" == 1 ]]; then
        mode_label="demo"
    elif [[ "$shipping" == 1 ]]; then
        mode_label="shipping"
    fi
    printf 'OK   %s (%s)\n' "$out/$target/$file" "$mode_label"
}

for target in "${targets[@]}"; do
    case "$target" in
        Windows) export_one Windows AbyssalKitchen.exe ;;
        Linux) export_one Linux AbyssalKitchen.x86_64 ;;
        macOS) export_one macOS AbyssalKitchen.zip ;;
    esac
done
