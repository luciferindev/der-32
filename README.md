<p align="center"><img src="docs/art/logo.png" alt="DER/32 logo: Genesis the tortoise in a bowler hat" width="200"></p>

# DER/32

**DER/32** ("Derivative 32") is a BSD Unix for amd64, derived from NetBSD.
It has its own system identity, release engineering and kernel
configuration, a userland with no GNU code in it, and a native package
manager, **upkg**.

```
DER/32 UNIX Operating System
Release 0.1 — Genesis

der32/amd64 (tty00)

login:
```

* NetBSD 10 kernel, libc and userland, kept close to upstream and
  maintained as an auditable patch series (`patches/`) on a pinned NetBSD
  commit (`UPSTREAM`).
* Traditional Unix: BSD `init` + `rc.d`, POSIX `/bin/sh`, FFS, plain-text
  configuration, text console. No systemd, no service manager, no
  mandatory GUI.
* **No GNU userland.** BSD grep, FreeBSD's diff/diff3, Gavin Howard's bc,
  OpenNTPD, and `ee`, the easy editor, as the default `EDITOR` (vi is
  there too). Like Alpine, the compiler toolchain is still GCC + binutils;
  `scripts/check-nognu.sh` fails the build if GNU code turns up anywhere
  else.
* `uname -s` → `DER32`, the kernel version string `DER/32 0.1 GENESIS`, and
  `sysctl kern.der32.*` are all implemented in the kernel build, not
  patched-in strings.
* **upkg**: a multi-repository package manager written in C. It has
  Ed25519-signed indexes, SHA-256 verified packages, dependency resolution,
  conflict detection, repository priorities, crash-safe transactions on
  SQLite, and unprivileged source builds. Online repositories are served
  from the project site, and a copy ships on every medium.
* **der32-install**: a real installer. It sets up GPT, makes the disk boot
  from both BIOS and UEFI, installs the sets, and creates users. It can
  optionally turn on DHCP and the SSH server, and add X11 and a desktop:
  XFCE or LXQt.

## Install

Boot the USB installer image or the ISO, log in as `root` (password
`der32`), and run `der32-install`. It asks for a disk, a hostname, the root
password and a user, whether you want DHCP and SSH, and a desktop (none,
XFCE or LXQt). The
[install guide](https://luciferindev.github.io/der-32/install.html) has the
details. Images come from the
[releases page](https://github.com/luciferindev/der-32/releases), or you can
[build them yourself](#build).

**Nightly builds**: every push to `main` that changes the system is built
from scratch and tested on GitHub Actions. If every test passes, the
images are attached to the run: [Actions → nightly](https://github.com/luciferindev/der-32/actions/workflows/nightly.yml)
→ latest green run → Artifacts → `images` (kept 7 days). They're not
releases, just the newest `main` that passed.

To just look around, the disk images boot as they are (`make qemu`), and
there's an [in-browser demo](https://luciferindev.github.io/der-32/): an
i386 build of DER/32 booting in the v86 emulator, made by
`scripts/build.sh webdemo`.

## Mascot

Meet **Genesis**, the DER/32 tortoise: slow, steady, carries its house on
its back. Run `derfetch` on DER/32 to see Genesis beside your system info. The logo, Genesis in a bowler hat, is [`docs/art/logo.png`](docs/art/logo.png); the original drawing is [`docs/art/genesis.png`](docs/art/genesis.png).
A fastfetch logo version is in [`share/fastfetch/`](share/fastfetch/README.md):

```
                   _.-''''''-._
               .-'  \________/  '-.
             .'      |      |      '.
   .---.    /--------'      '-------\
  /     \  |      /  '-.__.-'  \     |
 |  --   '-|_____/______________\____|_.
  '-.________________________________ __)
             |  |               |  |
             '--'               '--'
```

## Build

On Arch Linux (or any Linux/BSD host, no root needed):

```sh
sudo pacman -S --needed base-devel git xz python pkgconf \
    libarchive sqlite openssl curl qemu-base
git clone https://github.com/luciferindev/der-32
cd der-32
make check     # host report
make release   # toolchain, kernel, userland + X11, sets, repos, all images
make test      # automated tests, including full QEMU boots
make qemu      # boot it: login root / password der32, Ctrl-A X to quit
```

The first build fetches the pinned NetBSD `src` and `xsrc` trees (about
2 GB). `make release` leaves these in `out/images/`:

| image | what |
|---|---|
| `der32-0.1-amd64-install.img` | USB installer: live system plus sets, BIOS + UEFI |
| `der32-0.1-amd64.iso` | the same as a live + install ISO, BIOS + UEFI |
| `der32-0.1-amd64.img` | ready-to-run disk, serial console (QEMU, servers) |
| `der32-0.1-amd64-pc.img` | ready-to-run disk, screen and keyboard |

`scripts/build.sh webdemo` builds the browser demo instead: an i386 tree
in `out/i386` and a trimmed 123 MiB disk, `out/web/*.img.gz`.

The individual targets are `make tools kernel world sets repo image
image-pc installer iso`. See [docs/building.md](docs/building.md).

## upkg in one minute

```sh
upkg sync                       # verify + cache every repository index
upkg search json                # -> extra/jq
upkg install htop jq            # verified, dependency-resolved, atomic
upkg install community/der32-hello   # explicit repository selection
upkg remove lua                 # refused while lua-hello depends on it
upkg remove lua-hello && upkg autoremove
upkg repo list                  # what's configured, by priority
upkg repo add web https://example.org/der32/core -p 90
upkg repo defaults              # put back any official repo you removed
```

### Repositories

upkg comes with the official repositories built in. They're used whenever
there's no `/etc/upkg/repos.conf`, and `upkg repo defaults` restores any
that went missing:

| repository | priority | URL |
|---|---|---|
| `der32-core` | 120 | `https://luciferindev.github.io/der-32/repo/0.1/amd64/core` |
| `der32-extra` | 90 | `.../repo/0.1/amd64/extra` |
| `der32-community` | 60 | `.../repo/0.1/amd64/community` |

URLs follow `<mirror>/<release>/<arch>/<name>`; set `mirror =` in
`/etc/upkg/upkg.conf` to use another host. Their indexes are signed with
the DER/32 release key (`/etc/upkg/keys/der32-release.pub`).

Every medium also carries the repositories as they were at build time, as
`core`, `extra` and `community` under `/usr/share/upkg/repos`, so upkg
works without a network. The `repos.conf` that DER/32 installs lists both
sets, with the online ones first.

What's in them:

| repository | packages |
|---|---|
| core | `lua` 5.4.7, `der32-hello` |
| extra | `fastfetch` (Genesis logo, counts upkg packages), `htop`, `jq`, `mg`, `entr`, `nnn`, `tree`, `lua-hello`, `sl`, `cmatrix` |
| community | `der32-hello` 1.1 |

See [docs/packages.md](docs/packages.md) for the package and repository
formats, the trust model and the transaction design.

## NetBSD packages

DER/32 keeps the NetBSD 10 ABI, so NetBSD's own binary packages work
out of the box under `/usr/pkg`, next to upkg's `/usr/local`:

```
pkg_add pkgin && pkgin update
pkgin install vim git fastfetch
```

`/etc/pkg_install.conf` points at cdn.NetBSD.org's `x86_64/10.2` tree.
Details and limits are in [docs/packages.md](docs/packages.md#netbsd-binary-packages-pkgsrc).

## Layout

| path | |
|---|---|
| `UPSTREAM`, `src/`, `xsrc/`, `patches/` | pinned NetBSD (+ X11) and the DER/32 patch series |
| `installer/` | `der32-install(8)`, the disk installer, in base |
| `upkg/` | package manager (C), test suite, man page |
| `derfetch/` | `derfetch(1)`: system info next to Genesis, in base |
| `ports/` | source recipes (`upkg build`) |
| `repos/` | repository tiers: core, extra, community |
| `conf/` | build profile (`mk.conf`) and default `/etc/upkg` |
| `scripts/` | build, image, ISO, repository, QEMU, installer-test and site drivers |
| `site/` | the website (GitHub Pages), including the online package repositories |
| `share/fastfetch/` | fastfetch logo + config (Genesis) |
| `docs/` | [architecture](docs/architecture.md), [building](docs/building.md), [packages](docs/packages.md), [roadmap](docs/roadmap.md), [development log](docs/devlog.md) |

## Status

0.1 Genesis is feature-complete and waiting on its release tag. Every
change is checked by `make test`:

| suite | checks |
|---|---|
| upkg | 148 |
| disk image boot (QEMU) | 71 |
| live ISO | 43 |
| installer, BIOS and UEFI | 45 |
| build checks, including the GNU scan | all |

The development log ([docs/devlog.md](docs/devlog.md)) records what was
verified and how, including the SSH key-loading hang and the move to a GNU-free
userland; [docs/roadmap.md](docs/roadmap.md) lists what remains.

## Licence

DER/32's own code is BSD-2-Clause. NetBSD code keeps its original licences
and notices. See [LICENSES/](LICENSES/README.md).
