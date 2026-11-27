#!/bin/sh
#
# check-nognu.sh [DESTDIR]: fail if any program in the DER/32 base
# system, other than the compiler toolchain, contains GNU/FSF code.
#
# DER/32 has no GNU userland (see docs/devlog.md, "No GNU userland").
# Like Alpine Linux, the toolchain is still GCC + binutils, so those
# programs are allowed. Anything else whose binary carries the FSF's
# copyright or the GNU GPL notice is reported.
#
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
DEST=${1:-${DER32_OUT:-$ROOT/out}/destdir}
[ -d "$DEST/usr/bin" ] || { echo "check-nognu.sh: no DESTDIR at $DEST" >&2; exit 2; }

# The toolchain (GCC, binutils) and its helper programs.
TOOLCHAIN='^(usr/bin/(cc|c\+\+|cpp|gcpp|gcc|g\+\+|gcov|gcov-dump|gcov-tool|lto-dump|as|ld|ld\.bfd|ar|nm|objcopy|objdump|ranlib|readelf|size|strings|strip|addr2line|c\+\+filt|elfedit|gprof|x86_64--netbsd-.*)|usr/libexec/(cc1|cc1plus|cc1obj|collect2|lto1|lto-wrapper|liblto_plugin.*))$'

bad=0
for d in bin sbin usr/bin usr/sbin usr/libexec libexec usr/games; do
	[ -d "$DEST/$d" ] || continue
	for f in "$DEST/$d"/*; do
		[ -f "$f" ] && [ ! -L "$f" ] || continue
		rel=${f#"$DEST"/}
		echo "$rel" | grep -Eq "$TOOLCHAIN" && continue
		if LC_ALL=C grep -aqE 'Free Software Foundation|GNU General Public License|GNU (grep|diffutils|gettext|texinfo|RCS|CVS)' "$f"; then
			echo "GNU code in $rel"
			bad=1
		fi
	done
done
[ $bad -eq 0 ] && echo "no GNU code outside the toolchain"
exit $bad
