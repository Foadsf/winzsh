# Sourced by Scripts/build-ape.sh and Scripts/build-bsdutils-ape.sh with
# srcdir set: fetches cosmocc into $work/cosmocc, builds static ncurses into
# $work/sysroot, and exports CC, PATH and the cc-compat wrapper for both.
# Idempotent: a second build in the same $WORK reuses both.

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
