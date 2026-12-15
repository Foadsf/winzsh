#!/bin/sh
# Run upstream's full test suite and fail only on failures that are not
# known zsh 5.9 behaviour.
#
# Usage: Scripts/check-known.sh BUILDDIR [MAKE]
#
# Known upstream 5.9 failures, kept on purpose because /bin/zsh on macOS
# (zsh 5.9 as Apple ships it) behaves the same way:
#   A04redirect  "print foo >&-" still prints with BSD-style stdio
#                (macOS, FreeBSD); fixed upstream after 5.9 (52509).
#   E02xtrace    xtrace quoting of a function named with a multibyte
#                character differs by C library (macOS, FreeBSD, musl).
# Any other failing test script fails this check.

set -u
builddir=${1:?build directory}
make=${2:-make}
known="A04redirect E02xtrace"
log=$builddir/check.log

(cd "$builddir" && $make check) >"$log" 2>&1
status=$?
tail -3 "$log"
[ $status -eq 0 ] && exit 0

failed=$(sed -n 's|^Test .*/\([A-Z][0-9][0-9][A-Za-z_]*\)\.ztst failed.*|\1|p' "$log" | sort -u)
if [ -z "$failed" ]; then
    echo "check-known.sh: make check failed without a failing test script" >&2
    tail -40 "$log" >&2
    exit 1
fi
unexpected=
for t in $failed; do
    case " $known " in
        *" $t "*) echo "known upstream 5.9 failure: $t" ;;
        *) unexpected="$unexpected $t" ;;
    esac
done
if [ -n "$unexpected" ]; then
    echo "check-known.sh: unexpected failures:$unexpected" >&2
    for t in $unexpected; do
        grep -n -B25 "$t.ztst failed" "$log" | tail -40 >&2
    done
    exit 1
fi
exit 0
