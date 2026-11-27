#!/bin/sh
# Regenerate the nano-9.3.tar distfile from upstream git: the GitHub
# mirror of nano.git at the pinned commit, gnulib at the hash nano's
# autogen.sh pins (from gnulib's GitHub mirror), then nano's autogen.sh
# with copies instead of symlinks. Needs git, autoconf, automake and
# gettext (autopoint). Usage: mkdist.sh OUTDIR
set -eu
C=9816cdf590440147a54537c3a18f9ef4e28a07a5
out=$(cd "${1:?usage: mkdist.sh OUTDIR}" && pwd)
w=$(mktemp -d)
trap 'rm -rf "$w"' EXIT
git -C "$w" init -q nano
git -C "$w/nano" fetch -q --depth 1 https://github.com/madnight/nano "$C"
git -C "$w/nano" checkout -q FETCH_HEAD
h=$(sed -n 's/^gnulib_hash="\(.*\)"/\1/p' "$w/nano/autogen.sh")
git -C "$w/nano" init -q gnulib
git -C "$w/nano/gnulib" fetch -q --depth 1 https://github.com/coreutils/gnulib "$h"
git -C "$w/nano/gnulib" checkout -q FETCH_HEAD
t=$(git -C "$w/nano" log -1 --format=%ct)
(cd "$w/nano" && sed -i 's/--symlink //' autogen.sh && ./autogen.sh >/dev/null)
mkdir "$w/nano-9.3"
(cd "$w/nano" && tar -cf - --exclude=./.git --exclude=./gnulib --exclude=./autom4te.cache .) |
    (cd "$w/nano-9.3" && tar -xf -)
tar -C "$w" --sort=name --mtime=@"$t" --owner=0 --group=0 --numeric-owner \
    -cf "$out/nano-9.3.tar" nano-9.3
sha256sum "$out/nano-9.3.tar"
