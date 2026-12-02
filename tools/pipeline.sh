#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# pipeline.sh [REF] — the FULL chain, all four hops, with the REAL server:
#   tool (in client) -> clientlog -> xymond_client NORMALIZE -> xymond_client FILTER/analyse
# Builds xymon's client (xymond_client) from source at REF (default the pinned
# XYMON_SHA; set XYMON_URL for a fork/branch), runs xymonclient-<os>.sh through it
# in --local mode, and prints the SERVER's verdict: `status host.disk <color>`
# plus the per-filesystem analysis. This is hops 3-4 for real, not the static
# header proxy the cross-check uses. Needs a C toolchain, git and nc.
#
# Reuse a prebuilt tree with XYMON_SRC=<dir> to skip the clone+build.
set -eu
ROOT=${FIXTURES_ROOT:-$(CDPATH= cd "$(dirname "$0")/.." && pwd)}
OS=$(uname -s | tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' 'abcdefghijklmnopqrstuvwxyz')
REF=${1:-$(cat "$ROOT/XYMON_SHA" 2>/dev/null || echo main)}
REPO=${XYMON_URL:-https://github.com/xymon-monitoring/xymon.git}
command -v nc >/dev/null || { echo "nc required"; exit 2; }

if [ -n "${XYMON_SRC:-}" ]; then
	src=$XYMON_SRC
else
	work=$(mktemp -d); src="$work/xymon"
	git clone --depth 1 --branch "$REF" "$REPO" "$src" >/dev/null 2>&1 \
		|| git clone "$REPO" "$src" >/dev/null 2>&1 && git -C "$src" checkout -q "$REF" 2>/dev/null || true
fi

# build the client non-interactively (the recipe from .github/workflows/build.yml)
if [ ! -x "$src/client/xymond_client" ]; then
	( cd "$src"; rm -f Makefile include/config.h
	  CONFTYPE=client ENABLESSL=y ENABLELDAP=n ENABLESNMP=n USEXYMONPING=n \
	  XYMONUSER=$(id -un) XYMONTOPDIR="$src/_i" XYMONVAR="$src/_v" XYMONHOSTURL=/x \
	  CGIDIR="$src/_c" XYMONCGIURL=/c SECURECGIDIR="$src/_s" SECUREXYMONCGIURL=/s \
	  HTTPDGID=$(id -gn) XYMONLOGDIR="$src/_l" XYMONRUNDIR="$src/_r" \
	  XYMONHOSTNAME=localhost XYMONHOSTIP=127.0.0.1 MANROOT="$src/_m" \
	  ./configure --client >/dev/null 2>&1
	  make -j"$(nproc 2>/dev/null || echo 2)" >/dev/null 2>&1 ) || { echo "build failed"; exit 3; }
fi
XC="$src/client/xymond_client"
[ -x "$XC" ] || { echo "no xymond_client after build"; exit 3; }

# minimal XYMONHOME
xh="$src/_xh"; mkdir -p "$xh/etc"; echo "XYMONHOME=$xh" > "$xh/etc/xymonserver.cfg"
# A REALISTIC default analysis (not an empty one): the exact pseudo-fs IGNOREs
# that xymon ships in analysis.cfg's CLASS=linux block, so the lab filters what
# a real deployment filters -- and NO more. Notably /dev is ignored but /dev/shm
# is not (a full shm is a real signal), and /proc/* is not listed (the client
# drops it as nodev before the server; a container's tmpfs /proc/acpi reads 0%
# and stays green under the '*' threshold anyway). First match wins, so the
# IGNOREs precede the '*' catch-all.
cfg="$xh/etc/localclient.cfg"
cat > "$cfg" <<'ACFG'
DEFAULT
	UP      1h
	LOAD    5.0 10.0
	DISK	/dev IGNORE
	DISK	/lib/init/rw IGNORE
	DISK	/sys/fs/cgroup IGNORE
	DISK	/run IGNORE
	DISK	/run/lock IGNORE
	DISK	%^/run/user/\d+$ IGNORE
	INODE	/dev IGNORE
	INODE	/lib/init/rw IGNORE
	INODE	/sys/fs/cgroup IGNORE
	INODE	/run IGNORE
	INODE	/run/lock IGNORE
	INODE	%^/run/user/\d+$ IGNORE
	DISK    * 90 95
	INODE   * 90 95
	MEMPHYS 100 101
	MEMSWAP 50 80
	MEMACT  90 97
ACFG

# The server (xymond_client) built above digests a clientlog from ANY client.
# CLIENTLOG=<file> feeds a captured one (e.g. a BusyBox lane's) with its CLIENTOS/
# CLIENTCLASS; otherwise run this host's own client. The server is glibc-built
# once; the client platform (even musl/BusyBox) is irrelevant to hops 3-4.
cos=${CLIENTOS:-$OS}; cclass=${CLIENTCLASS:-obs}
if [ -n "${CLIENTLOG:-}" ]; then
	sections() { cat "$CLIENTLOG"; }
else
	sections() { sh "$src/client/xymonclient-$OS.sh" 2>/dev/null; }
fi

# capture whatever the client sends upstream (the server-bound status)
port=$(( 20000 + ($$ % 20000) )); cap="$src/_cap"
( nc -l -w 4 127.0.0.1 "$port" > "$cap" 2>/dev/null & ) 2>/dev/null; sleep 0.5

{ echo "@@client#1|1|127.0.0.1|obs.$cos|$cos"
  echo "client obs.$cos $cclass"
  sections
  echo "[clientversion]"; echo "obs-pipeline"
  echo "@@"
} | XYMONHOME="$xh" XYMSRV=127.0.0.1 XYMONDPORTNUMBER="$port" XYMONDPORT="$port" \
    "$XC" --local --config="$cfg" >/dev/null 2>&1
sleep 4

echo "# full chain (hops 3-4): server verdict from xymond_client at $REF"
# the status header line for disk/inode, plus the per-filesystem reason lines
# (&red/&yellow) that follow it -- so a non-green verdict shows WHY.
awk '
  /^status [^ ]+\.(disk|inode) / { line=$0; sub(/ (Wed|Mon|Tue|Thu|Fri|Sat|Sun) .* - / , " - ", line); print line; inblk=1; next }
  /^status /                     { inblk=0 }
  inblk && /^&(red|yellow)/      { print "    " $0 }
' "$cap" 2>/dev/null | grep . || echo "(no disk/inode status produced)"
