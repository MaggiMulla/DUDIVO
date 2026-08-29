#!/data/data/com.termux/files/usr/bin/bash

set -e

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
STRIP="/data/data/com.termux/files/usr/bin/llvm-strip"

if [ ! -x "$STRIP" ]; then
    echo "ERROR: llvm-strip not found: $STRIP"
    exit 1
fi

SEARCH_DIRS=(
    "$ROOT/build/app/intermediates/merged_native_libs/release"
    "$ROOT/build/app/intermediates/stripped_native_libs/release"
)

for DIR in "${SEARCH_DIRS[@]}"; do
    [ -d "$DIR" ] || continue

    find "$DIR" -type f -name '*.so' -print0 |
    while IFS= read -r -d '' LIB; do
        echo "Stripping: $LIB"
        "$STRIP" --strip-unneeded "$LIB"
    done
done

echo "Native libraries stripped successfully."
