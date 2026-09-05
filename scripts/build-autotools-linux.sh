#!/bin/bash
set -e

SRC="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$SRC/build-autotools-linux"

rm -rf "$BUILD"
mkdir -p "$BUILD"

cd "$SRC"
autoreconf -fi

cd "$BUILD"

"$SRC/configure" \
    FLTK_CONFIG=/usr/local/bin/fltk-config

make -j"$(nproc)"

install -m 755 "$BUILD/src/flrig" "$SRC/flrig"

echo
echo "Built:"
ls -l "$SRC/flrig"

echo
echo "To install:"
echo "  sudo make -C \"$BUILD\" install"
