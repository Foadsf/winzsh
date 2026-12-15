#!/bin/sh
# Build, test and install WinZsh on any POSIX host (Linux, macOS, the BSDs,
# illumos, MSYS2/Cygwin on Windows) and any CPU architecture.
#
# Usage: Scripts/build.sh [configure|build|check|install|all] ...
#
# Environment:
#   PREFIX     install prefix                    (default /usr/local)
#   ETCDIR     directory for zshenv/zshrc/...    (default /etc, as on macOS)
#   DESTDIR    staging root for "install"        (default empty)
#   BUILDDIR   out-of-tree build directory       (default ./build)
#   CC, CFLAGS, CPPFLAGS, LDFLAGS                passed to configure
#   JOBS       parallel make jobs                (default: number of CPUs)
#   CONFIGURE_EXTRA  extra configure arguments
#   STATIC=1   one self-contained binary: every module linked in, and on
#              Linux/BSD a fully static executable (no libc/ncurses .so)
#
# The configure flags match the ones Apple uses for /bin/zsh, so the shell
# accepts the same syntax and has the same limits as the one in macOS.

set -eu

srcdir=$(cd "$(dirname "$0")/.." && pwd)
PREFIX=${PREFIX:-/usr/local}
ETCDIR=${ETCDIR:-/etc}
BUILDDIR=${BUILDDIR:-$srcdir/build}
DESTDIR=${DESTDIR:-}
CONFIGURE_EXTRA=${CONFIGURE_EXTRA:-}

ncpu() {
    getconf _NPROCESSORS_ONLN 2>/dev/null ||
        sysctl -n hw.ncpu 2>/dev/null ||
        echo 2
}
JOBS=${JOBS:-$(ncpu)}

# GNU make is required; on the BSDs it is called gmake.
if command -v gmake >/dev/null 2>&1; then MAKE=${MAKE:-gmake}; else MAKE=${MAKE:-make}; fi

step_configure() {
    if [ ! -x "$srcdir/configure" ]; then
        (cd "$srcdir" && ./Util/preconfig)
    fi
    mkdir -p "$BUILDDIR"
    cd "$BUILDDIR"
    static_args=
    if [ "${STATIC:-0}" = 1 ]; then
        static_args=--disable-dynamic
        case $(uname -s) in
            Darwin) ;;  # Apple supports no static libSystem; ncurses is part of macOS
            MSYS*|MINGW*|CYGWIN*) ;;  # the POSIX runtime is always a DLL
            *) LDFLAGS="${LDFLAGS:-} -static"; export LDFLAGS ;;
        esac
    fi
    # shellcheck disable=SC2086
    "$srcdir/configure" $static_args \
        --prefix="$PREFIX" \
        --enable-etcdir="$ETCDIR" \
        --with-tcsetpgrp \
        --enable-multibyte \
        --enable-unicode9 \
        --enable-max-function-depth=700 \
        --enable-pcre=no \
        $CONFIGURE_EXTRA
}

step_build() {
    cd "$BUILDDIR"
    $MAKE -j"$JOBS"
}

step_check() {
    cd "$BUILDDIR"
    $MAKE check
}

step_install() {
    cd "$BUILDDIR"
    # The man pages and run-help files need yodl to generate, so they are
    # not installed from a git checkout.
    $MAKE DESTDIR="$DESTDIR" install.bin install.modules install.fns
    mkdir -p "$DESTDIR$ETCDIR"
    for f in zshrc zprofile; do
        if [ -e "$DESTDIR$ETCDIR/$f" ]; then
            echo "build.sh: keeping existing $DESTDIR$ETCDIR/$f" >&2
        else
            cp "$srcdir/StartupFiles/macos-parity/$f" "$DESTDIR$ETCDIR/$f"
        fi
    done
}

[ $# -gt 0 ] || set -- all
for step in "$@"; do
    case $step in
        configure|build|check|install) (step_$step) ;;
        all) (step_configure) && (step_build) && (step_check) ;;
        *) echo "usage: $0 [configure|build|check|install|all] ..." >&2; exit 2 ;;
    esac
done
