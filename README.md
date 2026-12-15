# WinZsh

WinZsh is a fork of [zsh-nt / WinZsh](https://zsh-nt.sourceforge.net/), the Windows port of the Z shell that Amol Deshpande started in 1997. This fork has three goals:

1. **The same syntax as the macOS Terminal.** macOS ships zsh 5.9 as `/bin/zsh`. The shell core here is upstream zsh 5.9, plus the behaviour changes Apple makes to it and the same configure options Apple uses. Scripts and interactive habits from a Mac work unchanged.
2. **Cross-platform.** One source tree and one build script for Linux (glibc and musl), macOS, FreeBSD and Windows.
3. **Hardware and vendor agnostic.** No compiler, libc, CPU or byte-order assumptions. CI builds with GCC and Clang on x86_64, arm64 and big-endian s390x.

The original zsh-nt was zsh 3.0.8, x86 only, built with MSVC 6. Its full history (branches `legacy/3.0-nt` and `legacy/3.1-nt`, and the original release tags) is preserved here. Its Windows port layer is in `Src/winnt` and `Src/libseh`.

## What "identical to macOS" covers

| Area | macOS `/bin/zsh` | WinZsh |
|---|---|---|
| Shell version | zsh 5.9 | zsh 5.9 (not 5.9.1+, which adds syntax macOS lacks) |
| Configure options | `--with-tcsetpgrp --enable-multibyte --enable-unicode9 --enable-max-function-depth=700` | same |
| `typeset -fx name` / `declare -fx name` | accepted | accepted (upstream rejects it) |
| `log` | builtin disabled, runs `log(1)` | same |
| Prompt | `%n@%m %1~ %# ` | same |
| History | `~/.zsh_history`, 2000 in memory, 1000 saved | same |
| Options | `BEEP`, `COMBINING_CHARS` on UTF-8 | same |
| Keys | Delete, Home, End, Up/Down history search from terminfo | same |
| Login `PATH` | `path_helper` reads `/etc/paths` and `/etc/paths.d` | same rules, also where `path_helper` does not exist |
| `zshenv` in installer-signed processes | refused | refused on macOS (no such signing elsewhere) |

`Test/M01macosparity.ztst` checks each of these on every CI platform. External commands are not part of this: `ls`, `sed` and the rest come from the host OS, as in any shell.

## Download

[Releases](https://github.com/Foadsf/winzsh/releases) hold one self-contained executable per OS and CPU:

| File | Runs on |
|---|---|
| `zsh-linux-<arch>` | any Linux distribution, fully static (musl): x86_64, aarch64, i686, armv7, riscv64, ppc64le, s390x |
| `zsh-macos-universal` | macOS 11 or later, Apple silicon and Intel |
| `zsh-freebsd-x86_64` | FreeBSD x86_64, static |
| `winzsh-<platform>.tar.gz` | the same binary plus the function library and macOS-default `zshrc`/`zprofile` |

The bare binary is the complete shell. Unpack the tarball anywhere if you also want completion (`compinit`) and other autoloaded functions: when they are not at the configured paths, zsh finds `share/zsh/5.9/functions` and `etc/zshrc` relative to its own `bin/` directory.

```sh
curl -fLO https://github.com/Foadsf/winzsh/releases/latest/download/winzsh-linux-x86_64.tar.gz
tar -xzf winzsh-linux-x86_64.tar.gz && ./winzsh/bin/zsh -l
```

## Build

Requirements: a C compiler, GNU make, autoconf and ncurses (or another terminfo/termcap library).

```sh
sh Scripts/build.sh          # configure, build, run the test suite
sudo sh Scripts/build.sh install
```

`PREFIX` (default `/usr/local`), `ETCDIR` (default `/etc`, as on macOS), `DESTDIR`, `BUILDDIR`, `CC` and `CONFIGURE_EXTRA` change the defaults. `install` adds the macOS-equivalent `zshrc` and `zprofile` to `ETCDIR`, but never overwrites existing ones. `STATIC=1` links every module into the binary and, outside macOS, links it statically. `Scripts/package-portable.sh <name> <outdir>` builds the release binary and tarball for the host and smoke-tests the unpacked tarball.

## Platform status

| Platform | Architectures | Status |
|---|---|---|
| Linux | x86_64, aarch64, i686, armv7, riscv64, ppc64le, s390x (big-endian) | static release binaries; full test suite in CI on x86_64 and arm64 |
| macOS | arm64, x86_64 (universal binary) | release binary; full test suite in CI |
| FreeBSD | x86_64 | static release binary; CI |
| Windows 10/11 | x86_64, arm64 | **no release binary yet** |

Windows is the open item. The plan is one [Cosmopolitan](https://github.com/jart/cosmopolitan) "actually portable executable": a single file that runs natively on Windows, Linux, macOS and the BSDs on x86_64 and arm64, with no runtime DLL. The longer-term alternative is what the original zsh-nt did for zsh 3.0: forward-port the native Win32 layer in `Src/winnt` (fork emulation, signals, console) to the zsh 5.9 core.

## Licence

The zsh core is under the zsh licence (see `LICENCE`). The Windows port layer in `Src/winnt` is under the 3-clause BSD licence (see `Src/winnt/LICENSE.NT.HTML`). `Src/winnt/termcap.c` and `tparam.c` derive from GNU termcap and are GPL (see `Src/winnt/GPL`); they are not part of the default build.
