#!/bin/sh
# Build the BSD command-line tools that macOS ships (ls, sed, date, stat,
# find, grep, awk, ...) as Cosmopolitan "actually portable executables", so
# the commands typed next to WinZsh take macOS's options and output on every
# OS and CPU, not GNU's.
#
# Source: FreeBSD's userland as ported to portable POSIX by chimerautils
# (BSD-2/3-Clause), pinned by tag and commit.  macOS's own tools are FreeBSD
# derived; see DIFFERENCES in chimerautils for the few Linux-only changes.
#
# Usage: Scripts/build-bsdutils-ape.sh OUTDIR   (on an x86_64 Linux host)
#
# Produces OUTDIR/<tool> for every tool that builds, plus OUTDIR/../
# bsdutils-failed.txt naming the ones that did not.  Needs flex, byacc,
# meson, ninja and pkg-config on the build host.

set -eu
out=${1:?output directory}
srcdir=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$out"
out=$(cd "$out" && pwd)

. "$srcdir/Scripts/ape-toolchain.sh"

CU_TAG=${CU_TAG:-v15.1.2}
CU_COMMIT=${CU_COMMIT:-6937121c68e2ae4d3741280671a98d7ebfbf0d56}
LIBXO_VER=${LIBXO_VER:-1.7.5}
compat=$srcdir/Scripts/bsdutils/include

# libxo (structured output, used by df, du and wc): static, text only.
if [ ! -f "$sysroot/lib/libxo.a" ]; then
    [ -d "libxo-$LIBXO_VER" ] ||
        curl -fsSL "https://github.com/Juniper/libxo/releases/download/$LIBXO_VER/libxo-$LIBXO_VER.tar.gz" | tar xz
    (
        cd "libxo-$LIBXO_VER"
        CFLAGS="-Os -std=gnu17" CPPFLAGS="-D_GNU_SOURCE" \
        ./configure --prefix="$sysroot" --host=x86_64-linux-gnu \
            --disable-shared --enable-static --disable-gettext \
            --disable-libxo-options --disable-dlopen --enable-text-only \
            --without-gettext
        make -j"$(nproc)" CC="$work/cc-compat" -C libxo
        make CC="$work/cc-compat" -C libxo install
        if [ -d libxo/.libs/.aarch64 ]; then
            mkdir -p "$sysroot/lib/.aarch64"
            cp libxo/.libs/.aarch64/*.a "$sysroot/lib/.aarch64/"
        fi
    )
fi

# pkg-config descriptions for what chimerautils looks up.  ACLs and extended
# attributes come from header-only stubs in $compat.
pc=$sysroot/lib/pkgconfig
mkdir -p "$pc"
cat >"$pc/libacl.pc" <<EOF
Name: libacl
Description: WinZsh header-only ACL stub
Version: 2.3.2
Cflags:
Libs:
EOF
for name in ncursesw tinfo; do
    cat >"$pc/$name.pc" <<EOF
Name: $name
Description: ncurses for WinZsh (static, wide, built-in terminals)
Version: $NCURSES_VER
Cflags: -I$sysroot/include/ncursesw -I$sysroot/include
Libs: -L$sysroot/lib -lncursesw -ltinfow
EOF
done
[ -f "$pc/libxo.pc" ] || cat >"$pc/libxo.pc" <<EOF
Name: libxo
Description: libxo
Version: $LIBXO_VER
Cflags: -I$sysroot/include
Libs: -L$sysroot/lib -lxo
EOF

# chimerautils at the pinned commit.
cu=$work/chimerautils
[ -d "$cu" ] ||
    git clone -q --depth 1 --branch "$CU_TAG" https://github.com/chimera-linux/chimerautils "$cu"
have=$(git -C "$cu" rev-parse HEAD)
[ "$have" = "$CU_COMMIT" ] ||
    { echo "chimerautils $CU_TAG is $have, expected $CU_COMMIT" >&2; exit 1; }

# Cosmopolitan output is an APE, which Linux runs only through a shell or
# the APE loader; meson runs its compiler checks through the loader.
loader=$work/cosmocc/bin/ape-$(uname -m).elf
cross=$work/cosmo-cross.ini
cat >"$cross" <<EOF
[binaries]
c = '$work/cc-compat'
cpp = '$work/cosmocc/bin/cosmoc++'
ar = '$work/cosmocc/bin/cosmoar'
strip = 'true'
pkg-config = 'pkg-config'
exe_wrapper = '$loader'

[built-in options]
c_args = ['-Os', '-idirafter', '$compat']
cpp_args = ['-Os', '-idirafter', '$compat']
c_link_args = ['-L$sysroot/lib']

[properties]
pkg_config_libdir = '$pc'
needs_exe_wrapper = true

[host_machine]
system = 'linux'
cpu_family = 'x86_64'
cpu = 'x86_64'
endian = 'little'
EOF

bld=$work/bsdutils
rm -rf "$bld"
meson setup "$bld" "$cu" --cross-file "$cross" \
    --prefix=/usr --buildtype=plain -Dc_std=gnu17 \
    -Dopenssl=disabled -Dlibedit=disabled -Dzlib=disabled -Dlzma=disabled \
    -Dbzip2=disabled -Dzstd=disabled -Dpam=disabled -Dselinux=disabled \
    -Dtiny=disabled -Dinstall-lib=false -Dcolor_ls=true
# Keep going past tools that do not build; they are reported below.
ninja -C "$bld" -k 0 >"$work/bsdutils-ninja.log" 2>&1 || true
grep -E '^FAILED: ' "$work/bsdutils-ninja.log" | sed 's/^FAILED: //' \
    >"$out/../bsdutils-failed.txt" || true
echo "--- targets that failed:"
cat "$out/../bsdutils-failed.txt"
echo "--- first errors:"
grep -E 'error:' "$work/bsdutils-ninja.log" | sort | uniq | head -60 || true

# Every APE the build produced (they start with the "MZqFpD" magic).
n=0
for f in $(find "$bld" -type f -perm -u+x ! -path '*/.aarch64/*' \
             ! -name '*.dbg' ! -name '*.elf' ! -name '*.so*'); do
    [ "$(head -c 6 "$f")" = MZqFpD ] || continue
    cp "$f" "$out/$(basename "$f")"
    n=$((n + 1))
done
echo "--- $n tools in $out"
ls "$out"
