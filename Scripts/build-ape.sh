#!/bin/sh
# Build WinZsh as one Cosmopolitan "actually portable executable" (APE):
# a single file that runs natively on Linux, macOS, Windows, FreeBSD,
# OpenBSD and NetBSD, on x86_64 and arm64.
#
# Usage: Scripts/build-ape.sh OUTDIR        (on an x86_64 or arm64 Linux host)
#
# Produces OUTDIR/zsh.com.  It holds, inside the executable:
#   - zsh 5.9 with the WinZsh macOS-parity changes and its modules,
#   - ncurses with built-in descriptions of the common terminals,
#   - /zip/share/zsh/5.9/functions  (completion, run-help, ...),
#   - /zip/etc/zshrc, /zip/etc/zprofile  (macOS defaults).
# zsh uses the files in /zip when the configured /usr/local/share/zsh and
# /etc/zshrc do not exist on the host (macOS has its own /etc/zshrc).
# On Windows, rename or copy it to zsh.exe.

set -eu
out=${1:?output directory}
srcdir=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$out"
out=$(cd "$out" && pwd)

. "$srcdir/Scripts/ape-toolchain.sh"

# zsh: every module linked in.  Cosmopolitan has no usable mmap for
# mapfile, no prctl and no setres[ug]id; the network modules need headers
# it lacks.
export BUILDDIR=$work/zsh PREFIX=/usr/local ETCDIR=/etc STATIC=1
export CFLAGS="-Os -std=gnu17"
export CPPFLAGS="-D_GNU_SOURCE -I$sysroot/include -I$sysroot/include/ncursesw"
export LDFLAGS="-L$sysroot/lib"
export CONFIGURE_EXTRA="--with-term-lib=tinfow ac_cv_func_mmap=no ac_cv_func_prctl=no ac_cv_func_setresuid=no ac_cv_func_setresgid=no"
sh "$srcdir/Scripts/build.sh" configure
for m in zsh/net/tcp zsh/zftp zsh/cap zsh/curses zsh/db/gdbm zsh/example; do
    sed -i "s|^\(name=$m .*\)link=[a-z]*|\1link=no|" "$BUILDDIR/config.modules"
done
(cd "$BUILDDIR" && make prep && make -j"$(nproc)" CC="$work/cc-compat")

# Stage the files that go inside the executable.
stage=$work/stage
rm -rf "$stage"
(cd "$BUILDDIR" && make DESTDIR="$stage" install.fns)
mkdir -p "$stage/zip/share/zsh" "$stage/zip/etc"
cp -R "$stage/usr/local/share/zsh/5.9" "$stage/zip/share/zsh/"
cp "$srcdir/StartupFiles/macos-parity/zshrc" "$srcdir/StartupFiles/macos-parity/zprofile" \
    "$stage/zip/etc/"

cp "$BUILDDIR/Src/zsh" "$out/zsh.com"
(cd "$stage/zip" && zip -qr "$out/zsh.com" share etc)
ls -l "$out/zsh.com"
unzip -l "$out/zsh.com" | grep -E 'etc/zshrc|functions/compinit$'
