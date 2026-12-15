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

COSMO_VER=${COSMO_VER:-5.1.0}
NCURSES_VER=${NCURSES_VER:-6.5}
work=${WORK:-$srcdir/build-ape}
sysroot=$work/sysroot
mkdir -p "$work" "$sysroot"
cd "$work"

if [ ! -x cosmocc/bin/cosmocc ]; then
    curl -fsSL -o cosmocc.zip \
        "https://github.com/jart/cosmopolitan/releases/download/$COSMO_VER/cosmocc-$COSMO_VER.zip"
    rm -rf cosmocc && mkdir cosmocc && (cd cosmocc && unzip -q ../cosmocc.zip)
fi
PATH=$work/cosmocc/bin:$PATH
export PATH CC=cosmocc CXX=cosmoc++ AR=cosmoar RANLIB=true
cosmocc --version | head -1

# Prototypes cosmo's libc implements but its headers do not declare in a
# plain feature-macro build; GCC 14+ rejects implicit declarations.  The
# header is added at compile time only (through the cc-compat wrapper):
# during configure it would clash with autoconf's own test prototypes.
cat >"$work/cosmo-compat.h" <<'EOF'
#include <stddef.h>
#include <wchar.h>
int wcwidth(wchar_t);
int wcswidth(const wchar_t *, size_t);
EOF
cat >"$work/cc-compat" <<EOF
#!/bin/sh
exec cosmocc -include "$work/cosmo-compat.h" "\$@"
EOF
chmod +x "$work/cc-compat"

# ncurses, static, wide-character, with built-in terminal descriptions so a
# host without a terminfo database (Windows) still works.
if [ ! -f "$sysroot/lib/libncursesw.a" ]; then
    [ -d "ncurses-$NCURSES_VER" ] ||
        curl -fsSL "https://ftp.gnu.org/gnu/ncurses/ncurses-$NCURSES_VER.tar.gz" | tar xz
    (
        cd "ncurses-$NCURSES_VER"
        # GCC 16 defaults to C23 and rejects implicit declarations; cosmo's
        # <wchar.h> declares wcwidth() only with _GNU_SOURCE.
        CFLAGS="-Os -std=gnu17" CPPFLAGS="-D_GNU_SOURCE" \
        ./configure --prefix="$sysroot" --host=x86_64-linux-gnu \
            --with-build-cc=gcc \
            --without-shared --with-normal --without-debug \
            --without-cxx --without-cxx-binding --without-ada \
            --without-tests --without-manpages --without-progs \
            --without-dlsym --disable-stripping --disable-termcap \
            --enable-widec --enable-ext-colors --with-termlib \
            --with-default-terminfo-dir=/usr/share/terminfo \
            cf_cv_utf8_lib=no \
            --with-fallbacks=xterm,xterm-256color,xterm-color,ms-terminal,screen,screen-256color,tmux-256color,linux,vt100,vt220,ansi,dumb
        make -j"$(nproc)" CC="$work/cc-compat" libs
        make CC="$work/cc-compat" install.libs install.includes
        # cosmocc builds "fat": each archive has an arm64 twin in .aarch64/,
        # which ncurses' install does not copy.  The linker needs both.
        if [ -d lib/.aarch64 ]; then
            mkdir -p "$sysroot/lib/.aarch64"
            cp lib/.aarch64/*.a "$sysroot/lib/.aarch64/"
        fi
        ls -la "$sysroot/lib" "$sysroot/lib/.aarch64" 2>&1 || true
    )
fi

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
