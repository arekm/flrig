#!/bin/bash
set -e

cd "$(dirname "$0")/.."

if [ -f src/config.h ]; then
    echo "Removing stale Autotools src/config.h"
    rm -f src/config.h
fi

rm -rf build-cmake

cmake -S . -B build-cmake \
  -DCMAKE_BUILD_TYPE=Release \
  -DFLTK_CONFIG=/usr/local/bin/fltk-config

cmake --build build-cmake -j"$(nproc)"

