#!/bin/sh
# Builds, tests and packages CXLEViewer on Linux.
# Results go to release/: a .tar.gz, a .deb and (when rpmbuild is installed)
# an .rpm, named cxleviewer_linux_<arch>_<version>.*
#
# Usage: packaging/Linux/build_linux.sh [--skip-tests] [--tui-only]
#   --tui-only  build without the GTK 3 desktop program (no GTK needed)
# Environment: dependency paths (see quoted -D switches below), CMAKE_GENERATOR,
#              JOBS (parallel build jobs). Test paths below may be overridden too.
set -eu

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
project_root=$(CDPATH= cd -- "$script_dir/../.." && pwd)
version=$(head -n 1 "$project_root/release_version.txt" | tr -d '\r')
run_tests=1
gui=ON
for argument in "$@"; do
    case "$argument" in
        --skip-tests) run_tests=0 ;;
        --tui-only) gui=OFF ;;
        *) echo "unknown option: $argument" >&2; exit 2 ;;
    esac
done

work_root=$(mktemp -d "${TMPDIR:-/tmp}/cxleviewer_linux.XXXXXX")
trap 'rm -rf "$work_root"' EXIT
build_dir="$work_root/build"
release_dir="$project_root/release"
mkdir -p "$release_dir"

set -- -S "$project_root" -B "$build_dir" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr -DCXLEVIEWER_BUILD_GUI="$gui" \
    -DCXLEVIEWER_BUILD_CONSOLE=ON -DCXLEVIEWER_BUILD_TUI=ON
[ -n "${CMAKE_GENERATOR:-}" ] && set -- "$@" -G "$CMAKE_GENERATOR"
[ -n "${XXFORMATVIEWER_SOURCE_DIR:-}" ] && set -- "$@" "-DXXFORMATVIEWER_SOURCE_DIR=$XXFORMATVIEWER_SOURCE_DIR"
[ -n "${XXFORMATVIEWER_XXFCLIB_DIR:-}" ] && set -- "$@" "-DXXFORMATVIEWER_XXFCLIB_DIR=$XXFORMATVIEWER_XXFCLIB_DIR"
[ -n "${XXFORMATVIEWER_XXDATASTRUCTS_DIR:-}" ] && set -- "$@" "-DXXFORMATVIEWER_XXDATASTRUCTS_DIR=$XXFORMATVIEWER_XXDATASTRUCTS_DIR"
[ -n "${XXFORMATVIEWER_XXDEMANGLE_DIR:-}" ] && set -- "$@" "-DXXFORMATVIEWER_XXDEMANGLE_DIR=$XXFORMATVIEWER_XXDEMANGLE_DIR"
[ -n "${XXFORMATVIEWER_CDISASM_DIR:-}" ] && set -- "$@" "-DXXFORMATVIEWER_CDISASM_DIR=$XXFORMATVIEWER_CDISASM_DIR"
[ -n "${XXFORMATVIEWER_XXWIDGETS_DIR:-}" ] && set -- "$@" "-DXXFORMATVIEWER_XXWIDGETS_DIR=$XXFORMATVIEWER_XXWIDGETS_DIR"
[ -n "${CXLEVIEWER_TEST_FILES:-}" ] && set -- "$@" "-DCXLEVIEWER_TEST_FILES=$CXLEVIEWER_TEST_FILES"
[ -n "${CXLEVIEWER_PYTHON:-}" ] && set -- "$@" "-DCXLEVIEWER_PYTHON=$CXLEVIEWER_PYTHON"
[ -n "${XXFORMATVIEWER_TEST_FILE:-}" ] && set -- "$@" "-DXXFORMATVIEWER_TEST_FILE=$XXFORMATVIEWER_TEST_FILE"
[ "$run_tests" = 1 ] || set -- "$@" -DBUILD_TESTING=OFF

echo "Configuring CXLEViewer $version..."
cmake "$@"
echo "Building..."
cmake --build "$build_dir" --config Release --parallel "${JOBS:-$(nproc 2>/dev/null || echo 4)}"
if [ "$run_tests" = 1 ]; then
    echo "Running tests..."
    ctest --test-dir "$build_dir" -C Release --output-on-failure
fi

echo "Packaging..."
(cd "$build_dir" && cpack -C Release -B "$work_root/output")
found=0
for package in "$work_root"/output/*.tar.gz "$work_root"/output/*.deb \
               "$work_root"/output/*.rpm; do
    [ -f "$package" ] || continue
    cp "$package" "$release_dir/"
    echo "Created: $release_dir/$(basename "$package")"
    found=1
done
[ "$found" = 1 ] || { echo "CPack produced no package" >&2; exit 1; }
