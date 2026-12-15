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
    # shellcheck disable=SC2086
    "$srcdir/configure" \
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
    $MAKE DESTDIR="$DESTDIR" install.bin install.modules install.fns
    # Upstream's runhelp target needs the generated manual (yodl); install it
    # only when the help files exist.
    if [ -d "$BUILDDIR/Doc/help" ]; then
        $MAKE DESTDIR="$DESTDIR" install.runhelp
    fi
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
