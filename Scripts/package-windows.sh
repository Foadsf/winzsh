#!/bin/sh
# Package a portable WinZsh for Windows from an MSYS2 build.
#
# Usage: Scripts/package-windows.sh STAGEDIR OUTPUT.zip
#
# The zip unpacks to a folder that runs from anywhere: winzsh\usr\bin\zsh.exe
# with the runtime DLLs it needs beside it.  The MSYS runtime treats the
# unpacked folder as "/", so /etc/zshrc is winzsh\etc\zshrc.

set -eu
stage=${1:?stage dir}
out=${2:?output zip}
srcdir=$(cd "$(dirname "$0")/.." && pwd)

rm -rf "$stage"
DESTDIR=$(cd "$(dirname "$stage")" && pwd)/$(basename "$stage")/winzsh
export DESTDIR PREFIX=/usr ETCDIR=/etc
sh "$srcdir/Scripts/build.sh" install

bin=$DESTDIR/usr/bin
# Copy every MSYS DLL that zsh.exe and its modules load.
find "$DESTDIR" -name '*.exe' -o -name '*.dll' | while read -r f; do
    ldd "$f" | awk '$3 ~ "^/usr/bin/" { print $3 }'
done | sort -u | while read -r dll; do
    cp -n "$dll" "$bin/"
done

# Terminal descriptions for Windows Terminal, conhost and xterm-likes.
mkdir -p "$DESTDIR/usr/share/terminfo"
cp -R /usr/share/terminfo/* "$DESTDIR/usr/share/terminfo/" 2>/dev/null || true

cat >"$DESTDIR/zsh.cmd" <<'EOF'
@echo off
"%~dp0usr\bin\zsh.exe" -l %*
EOF

case $out in /*) ;; *) out=$PWD/$out ;; esac
rm -f "$out"
(cd "$DESTDIR/.." && zip -qr "$out" winzsh)
echo "wrote $out"
