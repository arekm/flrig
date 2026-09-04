flrig CMake build - v4

This CMake build is intended to coexist with the existing Autotools build.

v4 fixes feature-test macro semantics:
  * HAVE_GMTIME_R and similar macros remain undefined when unavailable,
    matching Autoconf semantics used by #ifndef tests.
  * HAVE_CLOCK_GETTIME and HAVE_GETADDRINFO are emitted as numeric 0/1,
    because the flrig sources use them in #if expressions.

Linux build:
  rm -rf build-cmake
  cmake -S . -B build-cmake \
    -DCMAKE_BUILD_TYPE=Release \
    -DFLTK_CONFIG=/usr/local/bin/fltk-config
  cmake --build build-cmake -j$(nproc)

MXE Win64 build:
  rm -rf build-cmake-mxe
  cmake -S . -B build-cmake-mxe \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_TOOLCHAIN_FILE=cmake/mxe-x86_64.cmake
  cmake --build build-cmake-mxe -j$(nproc)

Executables are written to the source root beside configure.ac.

Windows NSIS installer:
  cmake --build build-cmake-mxe --target nsisinst

The installer target reuses data/win32/fl_app.nsi, stages and strips a copy
of flrig.exe, and writes:
  flrig-2.0.12.07_setup.exe
to the source root.  makensis must be installed on the Linux build host.

Optional installer registry URLs may be supplied at configure time:
  -DFLRIG_PACKAGE_HOME=https://...
  -DFLRIG_PACKAGE_DL=https://...
If omitted, they retain the empty/default behavior of the existing Autotools
installer wrapper.
