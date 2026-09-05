cmake_minimum_required(VERSION 3.20)

file(READ "${CMAKE_CURRENT_LIST_DIR}/VERSION" FLRIG_PROJECT_VERSION)
string(STRIP "${FLRIG_PROJECT_VERSION}" FLRIG_PROJECT_VERSION)

project(flrig
    VERSION "${FLRIG_PROJECT_VERSION}"
    DESCRIPTION "FLRig transceiver control program"
    LANGUAGES C CXX
)

include(GNUInstallDirs)
include(CheckFunctionExists)
include(CheckIncludeFile)
include(CheckTypeSize)
include(CMakeDependentOption)

set(FLRIG_VERSION_MAJOR "${PROJECT_VERSION_MAJOR}")
set(FLRIG_VERSION_MINOR "${PROJECT_VERSION_MINOR}")
set(FLRIG_VERSION_PATCH ".${PROJECT_VERSION_PATCH}.${PROJECT_VERSION_TWEAK}")
set(FLRIG_VERSION "${PROJECT_VERSION}")

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS ON)

find_package(Threads REQUIRED)

# ---- FLTK ---------------------------------------------------------------
# Keep fltk-config as the authoritative source of flags during the initial
# CMake migration.  This mirrors the current Autotools build exactly and is
# friendly to MXE cross compilation.
set(FLTK_CONFIG "$ENV{FLTK_CONFIG}" CACHE FILEPATH "Path to fltk-config")
if(NOT FLTK_CONFIG)
    find_program(FLTK_CONFIG NAMES fltk-config REQUIRED)
endif()

execute_process(COMMAND "${FLTK_CONFIG}" --version
    OUTPUT_VARIABLE FLTK_BUILD_VERSION OUTPUT_STRIP_TRAILING_WHITESPACE
    COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND "${FLTK_CONFIG}" --api-version
    OUTPUT_VARIABLE FLTK_API_VERSION OUTPUT_STRIP_TRAILING_WHITESPACE
    COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND "${FLTK_CONFIG}" --cxxflags
    OUTPUT_VARIABLE FLTK_CXXFLAGS OUTPUT_STRIP_TRAILING_WHITESPACE
    COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND "${FLTK_CONFIG}" --ldflags --use-images
    OUTPUT_VARIABLE FLTK_LDFLAGS OUTPUT_STRIP_TRAILING_WHITESPACE
    COMMAND_ERROR_IS_FATAL ANY)

if(NOT FLTK_API_VERSION MATCHES "^1\\.(3|4)(\\.|$)")
    message(FATAL_ERROR "flrig requires FLTK API 1.3 or 1.4; found ${FLTK_API_VERSION}")
endif()

string(REPLACE "." ";" _fltk_api_parts "${FLTK_API_VERSION}")
list(GET _fltk_api_parts 0 FLRIG_FLTK_API_MAJOR)
list(GET _fltk_api_parts 1 FLRIG_FLTK_API_MINOR)
separate_arguments(FLTK_CXXFLAGS_LIST NATIVE_COMMAND "${FLTK_CXXFLAGS}")
separate_arguments(FLTK_LDFLAGS_LIST NATIVE_COMMAND "${FLTK_LDFLAGS}")

# ---- Optional libgpiod --------------------------------------------------
option(FLRIG_USE_LIBGPIOD "Use libgpiod when available" ON)
set(FLRIG_HAVE_LIBGPIOD FALSE)
set(LIBGPIOD_BUILD_VERSION "")
set(USE_LIBGPIOD 0)
if(FLRIG_USE_LIBGPIOD AND NOT WIN32 AND NOT APPLE)
    find_package(PkgConfig QUIET)
    if(PkgConfig_FOUND)
        pkg_check_modules(LIBGPIOD QUIET libgpiod>=2.2.1)
        if(LIBGPIOD_FOUND)
            set(FLRIG_HAVE_LIBGPIOD TRUE)
            set(USE_LIBGPIOD 1)
            set(LIBGPIOD_BUILD_VERSION "${LIBGPIOD_VERSION}")
        endif()
    endif()
endif()

# Linux HID implementation uses libudev directly.
if(UNIX AND NOT APPLE)
    find_library(UDEV_LIBRARY NAMES udev)
    find_path(UDEV_INCLUDE_DIR NAMES libudev.h)
    if(NOT UDEV_LIBRARY OR NOT UDEV_INCLUDE_DIR)
        message(FATAL_ERROR "libudev development files are required on Linux")
    endif()
endif()

# ---- Autoconf-compatible feature checks --------------------------------
set(CMAKE_REQUIRED_LIBRARIES "")
foreach(fn
    getaddrinfo gethostbyname hstrerror gmtime_r localtime_r memmove memset
    mkdir select setenv snprintf socket socketpair strcasecmp strcasestr strchr
    strdup strerror strlcpy strncasecmp strrchr strstr strtol uname unsetenv
    vsnprintf dlopen clock_gettime sem_unlink sem_timedwait)
    string(TOUPPER "${fn}" FN_UPPER)
    check_function_exists("${fn}" "HAVE_${FN_UPPER}")
endforeach()

foreach(hdr
    inttypes.h stdbool.h stdint.h stdio.h stdlib.h strings.h string.h
    sys/stat.h sys/types.h unistd.h wchar.h)
    string(TOUPPER "${hdr}" HDR_VAR)
    string(REPLACE "/" "_" HDR_VAR "${HDR_VAR}")
    string(REPLACE "." "_" HDR_VAR "${HDR_VAR}")
    check_include_file("${hdr}" "HAVE_${HDR_VAR}")
endforeach()

# ---- Build information --------------------------------------------------
string(TIMESTAMP BUILD_DATE "%a %b %d %H:%M:%S %Z %Y")
if(DEFINED ENV{BUILD_DATE} AND NOT "$ENV{BUILD_DATE}" STREQUAL "")
    set(BUILD_DATE "$ENV{BUILD_DATE}")
endif()

if(DEFINED ENV{BUILD_USER} AND NOT "$ENV{BUILD_USER}" STREQUAL "")
    set(BUILD_USER "$ENV{BUILD_USER}")
else()
    execute_process(COMMAND whoami OUTPUT_VARIABLE BUILD_USER OUTPUT_STRIP_TRAILING_WHITESPACE)
endif()

if(DEFINED ENV{BUILD_HOST} AND NOT "$ENV{BUILD_HOST}" STREQUAL "")
    set(BUILD_HOST "$ENV{BUILD_HOST}")
else()
    cmake_host_system_information(RESULT BUILD_HOST QUERY HOSTNAME)
endif()

set(BUILD_BUILD_PLATFORM "${CMAKE_HOST_SYSTEM_PROCESSOR}-${CMAKE_HOST_SYSTEM_NAME}")
set(BUILD_HOST_PLATFORM "${CMAKE_SYSTEM_PROCESSOR}-${CMAKE_SYSTEM_NAME}")
set(BUILD_TARGET_PLATFORM "${BUILD_HOST_PLATFORM}")
set(BUILD_CONFIGURE_ARGS "cmake ${CMAKE_GENERATOR} ${CMAKE_BUILD_TYPE}")
set(BUILD_COMPILER "${CMAKE_CXX_COMPILER_ID} ${CMAKE_CXX_COMPILER_VERSION}")
set(FLRIG_BUILD_CXXFLAGS "${FLTK_CXXFLAGS}")
set(FLRIG_BUILD_LDFLAGS "${FLTK_LDFLAGS}")

# Generate CMake's config.h in a private build-tree directory.  Keeping it
# away from src/config.h makes the CMake build independent of any config.h
# left behind by an Autotools native or MXE build.
set(FLRIG_GENERATED_DIR "${CMAKE_CURRENT_BINARY_DIR}/generated")
file(MAKE_DIRECTORY "${FLRIG_GENERATED_DIR}")
configure_file(cmake/config.h.in "${FLRIG_GENERATED_DIR}/config.h" @ONLY)

if(EXISTS "${PROJECT_SOURCE_DIR}/src/config.h")
    message(STATUS "Autotools src/config.h present; CMake will ignore it")
endif()

add_subdirectory(src)

# ---- Windows NSIS installer ---------------------------------------------
# Preserve the established flrig installer rather than introducing a second
# packaging format.  The existing data/win32/fl_app.nsi script remains the
# authoritative NSIS recipe; CMake supplies the same definitions that the
# Autotools mknsisinst.sh wrapper supplies.
if(WIN32)
    find_program(MAKENSIS_EXECUTABLE NAMES makensis)

    set(FLRIG_PACKAGE_HOME "$ENV{PACKAGE_HOME}" CACHE STRING
        "Support URL embedded in the Windows installer")
    set(FLRIG_PACKAGE_DL "$ENV{PACKAGE_DL}" CACHE STRING
        "Update URL embedded in the Windows installer")

    if(MAKENSIS_EXECUTABLE)
        set(FLRIG_INSTALLER_FILE
            "${PROJECT_SOURCE_DIR}/flrig-${FLRIG_VERSION}_setup.exe")
        set(FLRIG_NSIS_STAGE "${CMAKE_CURRENT_BINARY_DIR}/nsis-stage")

        add_custom_target(nsisinst
            COMMAND "${CMAKE_COMMAND}" -E rm -rf "${FLRIG_NSIS_STAGE}"
            COMMAND "${CMAKE_COMMAND}" -E make_directory "${FLRIG_NSIS_STAGE}"
            COMMAND "${CMAKE_COMMAND}" -E copy "$<TARGET_FILE:flrig>"
                    "${FLRIG_NSIS_STAGE}/flrig.exe"
            COMMAND "${CMAKE_STRIP}" "${FLRIG_NSIS_STAGE}/flrig.exe"
            COMMAND "${CMAKE_COMMAND}" -E chdir "${FLRIG_NSIS_STAGE}"
                    "${MAKENSIS_EXECUTABLE}" -V2 -NOCD
                    "-DINSTALLER_FILE=${FLRIG_INSTALLER_FILE}"
                    "-DLICENSE_FILE=${PROJECT_SOURCE_DIR}/COPYING"
                    "-DSUPPORT_URL=${FLRIG_PACKAGE_HOME}"
                    "-DUPDATES_URL=${FLRIG_PACKAGE_DL}"
                    "-DFLRIG_NAME=flrig"
                    "-DFLRIG_BINARY=flrig.exe"
                    "-DFLRIG_VERSION=${FLRIG_VERSION}"
                    "${PROJECT_SOURCE_DIR}/data/win32/fl_app.nsi"
            DEPENDS flrig
                    "${PROJECT_SOURCE_DIR}/COPYING"
                    "${PROJECT_SOURCE_DIR}/data/win32/fl_app.nsi"
            COMMENT "Creating ${FLRIG_INSTALLER_FILE}"
            VERBATIM)
    else()
        message(STATUS "  NSIS              : makensis not found; nsisinst target disabled")
    endif()
endif()

install(FILES data/flrig.xpm DESTINATION "${CMAKE_INSTALL_DATADIR}/pixmaps")
install(FILES data/flrig.desktop DESTINATION "${CMAKE_INSTALL_DATADIR}/applications")

message(STATUS "")
message(STATUS "flrig CMake configuration summary")
message(STATUS "  Version           : ${FLRIG_VERSION}")
message(STATUS "  Target system     : ${CMAKE_SYSTEM_NAME} ${CMAKE_SYSTEM_PROCESSOR}")
message(STATUS "  C++ compiler      : ${CMAKE_CXX_COMPILER}")
message(STATUS "  FLTK              : ${FLTK_BUILD_VERSION} (API ${FLTK_API_VERSION})")
message(STATUS "  FLTK_CONFIG       : ${FLTK_CONFIG}")
message(STATUS "  libgpiod          : ${FLRIG_HAVE_LIBGPIOD}")
if(WIN32 AND MAKENSIS_EXECUTABLE)
    message(STATUS "  NSIS              : ${MAKENSIS_EXECUTABLE}")
endif()
message(STATUS "")
