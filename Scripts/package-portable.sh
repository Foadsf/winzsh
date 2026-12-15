#!/bin/sh
# Build a portable WinZsh release for the current OS and CPU.
#
# Usage: Scripts/package-portable.sh NAME OUTDIR
#
# Produces in OUTDIR:
#   zsh-NAME                 the single executable (all modules linked in)
#   winzsh-NAME.tar.gz       winzsh/bin/zsh + share/zsh/<ver>/functions +
#                            etc/zshrc, etc/zprofile (macOS defaults)
#
# The tarball unpacks anywhere: zsh finds its functions and startup files
# relative to its own location when they are not at the configured paths.

set -eu
name=${1:?platform name}
out=${2:?output directory}
srcdir=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$out"
out=$(cd "$out" && pwd)

export STATIC=1 PREFIX=/usr/local ETCDIR=/etc
export BUILDDIR=${BUILDDIR:-$srcdir/build-portable}
stage=$BUILDDIR/stage
rm -rf "$stage"

sh "$srcdir/Scripts/build.sh" configure build
DESTDIR=$stage sh "$srcdir/Scripts/build.sh" install

ver=$(sed -n 's/^VERSION=//p' "$srcdir/Config/version.mk")
root=$BUILDDIR/winzsh
rm -rf "$root"
mkdir -p "$root/bin" "$root/share/zsh" "$root/etc"
cp "$stage/usr/local/bin/zsh" "$root/bin/zsh"
strip "$root/bin/zsh" 2>/dev/null || true
cp -R "$stage/usr/local/share/zsh/$ver" "$root/share/zsh/"
cp "$stage/etc/zshrc" "$stage/etc/zprofile" "$root/etc/"
cp "$srcdir/LICENCE" "$root/LICENCE"
cp "$srcdir/README.md" "$root/README.md"

cp "$root/bin/zsh" "$out/zsh-$name"
(cd "$BUILDDIR" && tar -czf "$out/winzsh-$name.tar.gz" winzsh)

# Smoke test the unpacked tarball from a directory zsh was not built for.
t=$(mktemp -d)
tar -xzf "$out/winzsh-$name.tar.gz" -C "$t"
"$t/winzsh/bin/zsh" --version </dev/null
"$t/winzsh/bin/zsh" -fc 'autoload -Uz compinit && compinit -u -D && print compinit-ok' </dev/null
HOME=$t TERM=dumb "$t/winzsh/bin/zsh" -ic 'print -r -- "rc:[$PS1] $HISTSIZE"' </dev/null
rm -rf "$t"
ls -l "$out"
