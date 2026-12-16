#!/bin/sh
# Build MSYS2's POSIX runtime (msys-2.0.dll) with WinZsh's patches, from an
# MSYS2 shell, for Scripts/package-windows.sh to bundle in place of MSYS2's.
#
# Usage: Scripts/build-msys2-runtime.sh WORKDIR
#
# Builds the msys2-runtime release that this MSYS2 runs (uname -r), so the
# bundled programs keep the runtime they were built against, plus
# Scripts/msys2-runtime/*.patch:
#   0001  run in an AppContainer sandbox: named pipes in the container's own
#         namespace, and the container's SID in the DACLs of Cygwin's objects
#   0002  no console master thread where the console denies writing its input
#         (conhost does for AppContainers): the thread's writeback looped
#         forever and hung the interactive shell on its first fork
# Prints the path of the built msys-2.0.dll on its last line.
#
# Needs the build dependencies of msys2-runtime's own CI: msys2-devel
# autotools cocom gcc make perl gettext-devel libiconv-devel zlib-devel
# mingw-w64-cross-crt mingw-w64-cross-gcc mingw-w64-cross-zlib.

set -eu
work=${1:?work directory}
srcdir=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$work"
work=$(cd "$work" && pwd)

# "3.6.12-50c44b7c.x86_64": the release and its commit.
release=$(uname -r)
version=${release%%-*}
commit=${release#*-}
commit=${commit%%.*}

src=$work/msys2-runtime
rm -rf "$src"
git clone -q --depth 1 --branch "msys2-$version" \
    https://github.com/msys2/msys2-runtime "$src"
head=$(git -C "$src" rev-parse HEAD)
case $head in
    "$commit"*) ;;
    *) echo "build-msys2-runtime.sh: msys2-$version is at $head, not the" \
            "running runtime's $commit" >&2
       exit 1 ;;
esac

for p in "$srcdir"/Scripts/msys2-runtime/*.patch; do
    git -C "$src" apply --whitespace=nowarn "$p"
done

(cd "$src/winsup" && ./autogen.sh)
(cd "$src" &&
    ./configure --prefix=/usr --sysconfdir=/etc --disable-dependency-tracking --disable-doc \
        --with-msys2-runtime-commit="$head" &&
    make -j"$(nproc)" &&
    make DESTDIR="$work/dest" install)

dll=$work/dest/usr/bin/msys-2.0.dll
test -f "$dll"
echo "$dll"
