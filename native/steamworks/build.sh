#!/usr/bin/env bash
# Builds the native Steamworks SDK v1.65 GDExtension for Linux x86_64 and Windows x86_64.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$HERE/../../game/addons/abyssal_steam/bin"
mkdir -p "$OUT"

echo "Building Linux x86_64 GDExtension..."
gcc -O2 -fPIC -shared -Wall -Wextra -Werror \
    -I"$HERE" \
    "$HERE/abyssal_steam.c" \
    -ldl \
    -o "$OUT/libabyssal_steam.linux.x86_64.so"

if command -v x86_64-w64-mingw32-gcc >/dev/null 2>&1; then
    echo "Building Windows x86_64 GDExtension..."
    x86_64-w64-mingw32-gcc -O2 -shared -Wall -Wextra -Werror \
        -I"$HERE" \
        "$HERE/abyssal_steam.c" \
        -o "$OUT/abyssal_steam.windows.x86_64.dll"
else
    echo "WARNING: x86_64-w64-mingw32-gcc not found; skipping Windows DLL rebuild" >&2
fi

ls -lh "$OUT"/
