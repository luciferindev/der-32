#!/bin/sh
#
# Build the small i386 DER/32 disk image for the in-browser demo (v86).
#
# v86 emulates a 32-bit PC, so this image comes from an i386 build:
#   scripts/build.sh webdemo   (tools, userland without X11, DER32V86 kernel)
# then this script trims the userland (no headers, static libraries,
# manuals, compilers), and lays out an MBR + disklabel + FFSv1 disk that
# SeaBIOS boots: mbr -> bootxx_ffsv1 -> /boot -> /netbsd.
#
# usage: mkwebimage.sh [serial|pc]       (console; default serial)
#   serial  com0, which the web page shows in xterm.js (what ships)
#   pc      VGA screen; known issue: under v86 the kernel faults during
#           interrupt-driven device discovery on this console
# output: out/web/der32-0.1-i386-web-serial.img (-pc: ...-web.img), + .gz
#
set -eu

ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=${DER32_OUT:-$ROOT/out}
I=$OUT/i386
TOOLS=$I/tools/bin
DEST=$I/destdir
KERNEL=$I/obj/sys/arch/i386/compile/DER32V86/netbsd
CONSOLE=${1:-serial}
. "$ROOT/src/sys/conf/der32.release"
W=$OUT/web
STAGE=$W/stage
case $CONSOLE in
pc)	IMG=$W/der32-$DER32_RELEASE-i386-web.img ;;
serial)	IMG=$W/der32-$DER32_RELEASE-i386-web-serial.img ;;
*)	echo "usage: mkwebimage.sh [pc|serial]" >&2; exit 2 ;;
esac

die() { echo "mkwebimage.sh: $*" >&2; exit 1; }
[ -x "$TOOLS/nbmakefs" ] || die "no i386 tools: run 'scripts/build.sh webdemo'"
[ -f "$DEST/METALOG" ] || die "no i386 userland (METALOG): run 'scripts/build.sh webdemo'"
[ -f "$KERNEL" ] || die "no DER32V86 kernel: run 'scripts/build.sh webdemo'"

rm -rf "$STAGE"
mkdir -p "$STAGE" "$W"

# ---------------------------------------------------------------- contents
# Everything in the i386 DESTDIR except what a browser demo has no use
# for. Paths are matched against METALOG entries (./usr/include/...).
EXCLUDE='^\./usr/(include|share/(man|doc|info|examples|locale|nls|i18n|dict|calendar|games|tmac|me|mi|ms|groff_font|xml|sgml|misc/(acronyms|airport|birthtoken|inter.phone|na.phone|zipcodes|language.*))|libdata|tests|mdec|lib/[^/]*\.a|lib/[^/]*_pic\.a|lib/i18n|lib/lib[alt]san\.|lib/lib(dns|isc|isccc|isccfg|ns|bind9|irs)\.|lib/libubsan\.|libexec/(lfs|cc1|lto))([/ ]|$)|^\./(rescue|usr/X11R7|libdata/firmware|usr/share/misc/magic\.mgc)([/ ]|$)|^\./var/(db/obsolete|mail|games)/|^\./usr/(bin|sbin)/(gdb|lint|addr2line|ar|as|c\+\+filt|elfedit|gprof|ld|ld\.bfd|nm|objcopy|objdump|ranlib|readelf|size|strings|strip|cpp|gcov|config|crunchgen|makefs|mdsetimage|yacc|lex|m4|indent|tic|rpcgen|mkdep|mkstr|xstr|gencat|mkcsmapper|mkesdb|mklocale|sdiff|diff3|cvs|bthcid|hostapd|wpa_.*|named.*|nsd.*|unbound.*|isns.*|iscsi.*|kdc|krb5.*|postfix.*|sendmail|smtpd|rump.*|tcpdump|racoon.*|ntp.*|dhcpd|dhcrelay|omshell|openssl|iasl|acpidump|xgettext|msg[a-z]*|gettext.*|flex|flex\+\+|lex|dig|host|nslookup|nsupdate|delv|ddns-confgen|tsig-keygen|rndc.*|nsec3hash|mdnsd|ldpd|routed|rtadvd|rtsold|wiconfig|bta2dpd|btpand|sdpd|bluetoothd|btattach|faithd|traceroute6|ppp.*|pppoe.*|ypbind|ypserv|yppush|ypxfr|rpc\.[a-z]*|amd|amq|automount.*|mrouted|nfsd|mountd|arpaname|mdig|dnssec-.*|named-.*) '

# METALOG can name a path more than once; the last entry wins.
awk '{ e[$1] = $0 } END { for (k in e) print e[k] }' "$DEST/METALOG" | sort |
    grep -Ev "$EXCLUDE" > "$W/spec.in"
# Copy the selected files out of DESTDIR.
awk '$0 ~ /type=file/ { print $1 }' "$W/spec.in" > "$W/files"
(cd "$DEST" && tar -cf - --no-recursion -T "$W/files") | (cd "$STAGE" && tar -xpf -)

# ---------------------------------------------------------------- nano
# DER/32's default editor, cross-built for i386 with the port's own
# build script (the web demo has no package repository to install from).
NANO=$W/nano-dest
if [ ! -x "$NANO/usr/local/bin/nano" ]; then
	d=$OUT/distfiles/nano-9.3.tar
	[ -f "$d" ] || die "no $d: run 'scripts/build.sh repo' first"
	rm -rf "$W/nano-build" "$NANO"; mkdir -p "$W/nano-build" "$NANO"
	tar -C "$W/nano-build" -xf "$d"
	(cd "$W/nano-build/nano-9.3" && env PATH="$TOOLS:$PATH" \
	    CC="i486--netbsdelf-gcc --sysroot=$DEST" CFLAGS=-O2 \
	    CONFIGURE_HOST=i486--netbsdelf DESTDIR="$NANO" PREFIX=/usr/local \
	    sh -e "$ROOT/ports/extra/nano/build") > "$W/nano-build.log" 2>&1 ||
	    die "building nano failed (see $W/nano-build.log)"
	"$TOOLS/i486--netbsdelf-strip" "$NANO/usr/local/bin/nano"
fi
(cd "$NANO" && tar -cf - .) | (cd "$STAGE" && tar -xf -)

# ---------------------------------------------------------------- overlay
# The kernel without its symbol table: about 2 MB less, and ddb(4)
# backtraces still show addresses.
"$TOOLS/i486--netbsdelf-strip" -o "$STAGE/netbsd" "$KERNEL"
cp "$DEST/usr/mdec/boot" "$STAGE/boot"

if [ "$CONSOLE" = serial ]; then cons=com0; else cons=pc; fi
cat > "$STAGE/boot.cfg" <<EOF
banner=Welcome to $DER32_NAME $DER32_RELEASE "$DER32_CODENAME" (in your browser)
banner================================================
consdev=$cons
timeout=0
menu=Boot DER/32:boot netbsd
menu=Boot DER/32 single user:boot netbsd -s
menu=Drop to boot prompt:prompt
default=1
EOF

cat > "$STAGE/etc/fstab" <<'EOF'
/dev/wd0a	/	ffs	rw,noatime	1 1
tmpfs		/tmp	tmpfs	rw,-m1777,-sram%25
kernfs		/kern	kernfs	rw
ptyfs		/dev/pts	ptyfs	rw
procfs		/proc	procfs	rw
EOF

# rc.conf: a quick, offline boot. No network (the demo has none), no
# daemons that only matter on a real machine.
cat "$STAGE/etc/rc.conf" > "$W/rc.conf"
cat >> "$W/rc.conf" <<'EOF'

# DER/32 in-browser demo
rc_configured=YES
hostname=der32-web
dhcpcd=NO
sshd=NO
postfix=NO
cron=NO
inetd=NO
savecore=NO
virecover=NO
quota=NO
accounting=NO
mixerctl=NO
ntpd=NO
powerd=NO
no_swap=YES
fsck_flags="-p"
random_file=/var/db/entropy-file
EOF
[ "$CONSOLE" = pc ] && echo "wscons=YES" >> "$W/rc.conf"
cp "$W/rc.conf" "$STAGE/etc/rc.conf"

# ttys: login on the screen (pc) or on com0 (serial).
sed -e 's/^\(console\|constty\|ttyE[0-9]\|tty0[0-9]\)\([[:space:]].*\)on /\1\2off /' \
    "$STAGE/etc/ttys" > "$W/ttys"
if [ "$CONSOLE" = serial ]; then
	# the web page shows com0 in xterm.js
	sed -i '/^tty00[[:space:]]/d' "$W/ttys"
	echo 'tty00	"/usr/libexec/getty std.9600"	xterm	on secure' >> "$W/ttys"
else
	sed -i 's/^\(ttyE0[[:space:]].*\)off /\1on /' "$W/ttys"
fi
cp "$W/ttys" "$STAGE/etc/ttys"

# root: no password, nothing to change, it's a throwaway machine.
awk -F: -v OFS=: '$1 == "root" { $2 = ""; $6 = 0 } { print }' \
    "$STAGE/etc/master.passwd" > "$W/master.passwd"
rm -f "$STAGE/etc/master.passwd" "$STAGE/etc/passwd" "$STAGE/etc/pwd.db" "$STAGE/etc/spwd.db"
cp "$W/master.passwd" "$STAGE/etc/master.passwd"
"$TOOLS/nbpwd_mkdb" -p -d "$STAGE" "$STAGE/etc/master.passwd"

# root's .profile from the source tree (EDITOR=nano, patch 0017), so
# the demo matches current DER/32 even if this i386 DESTDIR is older
cp "$ROOT/src/etc/root/dot.profile" "$STAGE/root/.profile"

cat >> "$STAGE/etc/motd" <<'EOF'

  This is DER/32 running entirely in your browser (v86, 32-bit PC).
  Nothing leaves this tab, and a reload gives you a fresh machine.

  Try:  derfetch   upkg tortoise   uname -a   nano /etc/motd

EOF

# ---------------------------------------------------------------- spec
# METALOG entries we kept, plus the overlay files, all owned by root.
{
	echo "/set uname=root gname=wheel"	# METALOG's links carry no owner
	grep -Ev '^\./(netbsd|boot|boot\.cfg|etc/(fstab|rc\.conf|ttys|master\.passwd|passwd|pwd\.db|spwd\.db|motd)|root/\.profile) ' "$W/spec.in"
	echo "./netbsd type=file uname=root gname=wheel mode=0444"
	echo "./boot type=file uname=root gname=wheel mode=0444"
	echo "./boot.cfg type=file uname=root gname=wheel mode=0644"
	for f in fstab rc.conf ttys passwd pwd.db motd; do
		echo "./etc/$f type=file uname=root gname=wheel mode=0644"
	done
	echo "./etc/master.passwd type=file uname=root gname=wheel mode=0600"
	(cd "$NANO" && find . -mindepth 1 | sort | while read -r f; do
		grep -q "^$f " "$W/spec.in" && continue	# already in the base spec
		if [ -L "$f" ]; then echo "$f type=link uname=root gname=wheel mode=0755 link=$(readlink "$f")"
		elif [ -d "$f" ]; then echo "$f type=dir uname=root gname=wheel mode=0755"
		elif [ -x "$f" ]; then echo "$f type=file uname=root gname=wheel mode=0555"
		else echo "$f type=file uname=root gname=wheel mode=0444"; fi
	done)
	echo "./root/.profile type=file uname=root gname=wheel mode=0644"
	echo "./etc/spwd.db type=file uname=root gname=wheel mode=0600"
} > "$W/spec"
# directories the trimmed spec still needs (mount points etc.)
for d in tmp kern proc dev/pts var/db root; do
	mkdir -p "$STAGE/$d"
	grep -q "^\./$d type=dir" "$W/spec" ||
	    echo "./$d type=dir uname=root gname=wheel mode=0755" >> "$W/spec"
done

# device nodes: the base system's MAKEDEV spec for the common set
(cd "$STAGE/dev" && sh "$DEST/dev/MAKEDEV" -s all) 2>/dev/null |
    sed -e '/^\. type=dir/d' -e 's|^\./|./dev/|' >> "$W/spec" ||
    die "MAKEDEV -s failed"

# ---------------------------------------------------------------- disk
"$TOOLS/nbmakefs" -t ffs -B le -x -F "$W/spec" -N "$STAGE/etc" \
    -o version=1,bsize=16384,fsize=2048,density=16384,optimization=space \
    -b 25% -f 25% -T 0 "$W/fs.img" "$STAGE"
"$TOOLS/nbinstallboot" -m i386 -o "console=$cons,timeout=0" \
    "$W/fs.img" "$DEST/usr/mdec/bootxx_ffsv1"

off=2048					# 1 MiB, like NetBSD's images
fs=$(( $(stat -c %s "$W/fs.img") / 512 ))
total=$(( off + fs ))
dd if=/dev/zero of="$W/head.img" bs=512 count=$off 2>/dev/null
cat "$W/head.img" "$W/fs.img" > "$IMG"
cyl=$(( (total + 2047) / 2048 ))
"$TOOLS/i486--netbsdelf-fdisk" -f -i -u -b $cyl/64/32 -0 -a -s 169/$off/$fs -F "$IMG"
"$TOOLS/i486--netbsdelf-fdisk" -f -i -c "$DEST/usr/mdec/mbr" -F "$IMG"
cat > "$W/label" <<EOF
type: ESDI
disk: der32-web
label: DER32WEB
bytes/sector: 512
sectors/track: 32
tracks/cylinder: 64
sectors/cylinder: 2048
cylinders: $cyl
total sectors: $total
8 partitions:
a: $fs $off 4.2BSD 2048 16384 0
c: $fs $off unused 0 0
d: $total 0 unused 0 0
EOF
"$TOOLS/nbdisklabel" -R -F -M i386 "$IMG" "$W/label"
rm -f "$W/head.img" "$W/fs.img"

gzip -9nc "$IMG" > "$IMG.gz"
echo "==> $IMG ($(( $(stat -c %s "$IMG") / 1048576 )) MiB, gzip $(( $(stat -c %s "$IMG.gz") / 1048576 )) MiB)"
