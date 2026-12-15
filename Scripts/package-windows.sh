#!/bin/sh
# Build a self-contained WinZsh folder for Windows from an MSYS2 shell.
#
# Usage: Scripts/package-windows.sh NAME OUTDIR
#
# Produces OUTDIR/winzsh-NAME.zip, which unpacks to winzsh\ :
#   usr\bin\zsh.exe      the shell, with every module linked in
#   usr\bin\*.dll        the POSIX runtime and ncurses it loads
#   usr\share\zsh\...    function library (completion, run-help, ...)
#   usr\share\terminfo   terminal descriptions (xterm-256color, ...)
#   etc\zshrc, zprofile  macOS defaults; etc\nsswitch.conf: HOME = profile
#   zsh.cmd              launcher for cmd/Explorer
# The runtime treats the unpacked winzsh folder as "/", so nothing needs to
# be installed and the folder can live anywhere (for example inside an app).

set -eu
name=${1:?platform name}
out=${2:?output directory}
srcdir=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$out"
out=$(cd "$out" && pwd)

export STATIC=1 PREFIX=/usr ETCDIR=/etc
export BUILDDIR=${BUILDDIR:-$srcdir/build-windows}
root=$BUILDDIR/winzsh
rm -rf "$root"

sh "$srcdir/Scripts/build.sh" configure build
DESTDIR=$root sh "$srcdir/Scripts/build.sh" install

bin=$root/usr/bin
strip "$bin/zsh.exe" 2>/dev/null || true
rm -f "$bin"/zsh-*.exe   # versioned hard-link copy; zsh.exe is enough

# Every DLL that zsh.exe loads from the MSYS2 /usr/bin.
ldd "$bin/zsh.exe" | awk '$3 ~ "^/usr/bin/" { print $3 }' | sort -u |
    while read -r dll; do cp "$dll" "$bin/"; done

# Terminal descriptions used by Windows Terminal, ConPTY hosts, xterm.js.
for t in x/xterm x/xterm-256color x/xterm-color c/cygwin m/ms-terminal \
         v/vt100 v/vt220 d/dumb s/screen s/screen-256color t/tmux-256color; do
    if [ -e "/usr/share/terminfo/$t" ]; then
        mkdir -p "$root/usr/share/terminfo/${t%%/*}"
        cp "/usr/share/terminfo/$t" "$root/usr/share/terminfo/$t"
    fi
done

# Use the Windows profile folder as HOME (~ = C:\Users\<name>), and keep
# Windows' own PATH so Windows programs stay callable.
cat >"$root/etc/nsswitch.conf" <<'EOF'
passwd: files db
group: files db
db_home: windows
db_shell: /usr/bin/zsh
EOF
mkdir -p "$root/tmp"

cat >"$root/zsh.cmd" <<'EOF'
@echo off
setlocal
if not defined TERM set TERM=xterm-256color
set MSYS2_PATH_TYPE=inherit
set CHERE_INVOKING=1
"%~dp0usr\bin\zsh.exe" -l %*
EOF

cp "$srcdir/LICENCE" "$srcdir/README.md" "$root/"
rm -f "$out/winzsh-$name.zip"
(cd "$BUILDDIR" && zip -qr "$out/winzsh-$name.zip" winzsh)
ls -l "$out"
