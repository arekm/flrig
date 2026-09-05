#!/bin/bash
set -e

SRC="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$SRC/build-autotools-mxe"

PREFIX="${PREFIX:-$HOME/mxe/usr}"
TARGET="x86_64-w64-mingw32.static"

export PATH="$PREFIX/bin:$PATH"
export CC="$TARGET-gcc"
export CXX="$TARGET-g++"
export PKG_CONFIG="$PREFIX/bin/$TARGET-pkg-config"
export FLTK_CONFIG="$PREFIX/$TARGET/bin/fltk-config"

rm -rf "$BUILD"
mkdir -p "$BUILD"

cd "$SRC"
autoreconf -fi

cd "$BUILD"

"$SRC/configure" \
    --host="$TARGET"

make -j"$(nproc)"
make nsisinst

FLRIG_VERSION="$(cat "$SRC/VERSION")"

install -m 755 \
    "$BUILD/src/flrig.exe" \
    "$SRC/flrig.exe"

install -m 644 \
    "$BUILD/src/flrig-${FLRIG_VERSION}_setup.exe" \
    "$SRC/flrig-${FLRIG_VERSION}_setup.exe"

echo
echo "Built:"
ls -l \
    "$SRC/flrig.exe" \
    "$SRC/flrig-${FLRIG_VERSION}_setup.exe"
