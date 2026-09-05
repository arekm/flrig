#!/bin/bash
set -e

cd "$(dirname "$0")/.."

if [ -f src/config.h ]; then
    echo "Removing stale Autotools src/config.h"
    rm -f src/config.h
fi

rm -rf build-cmake-mxe

cmake -S . -B build-cmake-mxe \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_TOOLCHAIN_FILE=cmake/mxe-x86_64.cmake

cmake --build build-cmake-mxe -j"$(nproc)"
cmake --build build-cmake-mxe --target nsisinst

