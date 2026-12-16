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

# A minimal userland built on the same runtime, since Windows has no ls,
# grep, sed, ...  (GNU tools: their options follow GNU, not BSD/macOS.)
USERLAND=${USERLAND:-"
    ls cat cp mv rm mkdir rmdir ln touch chmod pwd echo printf env date
    head tail wc sort uniq cut tr tee basename dirname realpath readlink
    du df stat sleep true false test expr seq yes whoami uname id
    mktemp install md5sum sha256sum base64 dd nl paste join split comm
    grep egrep fgrep sed awk gawk less find xargs which clear tput
    tic infocmp diff cmp file tar gzip gunzip
"}
for tool in $USERLAND; do
    if [ -x "/usr/bin/$tool.exe" ]; then
        cp "/usr/bin/$tool.exe" "$bin/"
    elif [ -f "/usr/bin/$tool" ]; then
        cp "/usr/bin/$tool" "$bin/"   # shell-script wrappers (egrep, fgrep)
    else
        echo "package-windows.sh: no $tool in MSYS2, skipped" >&2
    fi
done
[ -d /usr/share/misc ] && mkdir -p "$root/usr/share/misc" &&
    cp /usr/share/misc/magic.mgc "$root/usr/share/misc/" 2>/dev/null || true

# Every DLL that the bundled programs load from the MSYS2 /usr/bin.
for exe in "$bin"/*.exe; do
    ldd "$exe" | awk '$3 ~ "^/usr/bin/" { print $3 }'
done | sort -u | while read -r dll; do cp -n "$dll" "$bin/"; done

# The patched runtime from Scripts/build-msys2-runtime.sh, when given,
# replaces MSYS2's own (same release, plus Scripts/msys2-runtime/*.patch).
if [ -n "${MSYS2_RUNTIME_DLL:-}" ]; then
    cp "$MSYS2_RUNTIME_DLL" "$bin/msys-2.0.dll"
fi

# Mark every program and DLL for ASLR.  In an AppContainer Windows relocates
# an image that is not marked to a new address in each process, so a forked
# child no longer finds zsh.exe or a DLL where its parent has it, and fork
# fails.  A marked image gets one address per boot, shared by all processes.
peflags --dynamicbase=true "$bin"/*.exe "$bin"/*.dll >/dev/null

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
mkdir -p "$root/tmp" "$root/Users"

# Mount table: drives as /c, /d, ... (not /cygdrive/c), and the Windows
# profile folder as /Users, so HOME is /Users/<name> as on macOS.
cat >"$root/etc/fstab" <<'EOF'
none / cygdrive binary,posix=0,noacl,user 0 0
C:/Users /Users ntfs binary,posix=0,noacl 0 0
EOF

# Login shells put the bundled tools first through the macOS path_helper
# rules in etc/zprofile; Windows' own PATH follows (MSYS2_PATH_TYPE=inherit).
printf '%s\n' /usr/bin >"$root/etc/paths"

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
