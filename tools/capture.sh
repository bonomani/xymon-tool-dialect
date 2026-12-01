#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# capture.sh — run this lane's parsed-section commands and store ONE sample per
# (tool, impl, version). Portable POSIX sh: must run on AIX/HP-UX/Solaris too,
# so no bashisms, no GNU-only flags. NO xymon dependency — reads the committed
# commands/<os>.list produced by tools/read-xymon.sh.
set -eu

ROOT=${FIXTURES_ROOT:-$(CDPATH= cd "$(dirname "$0")/.." && pwd)}
OS=$(uname -s | tr 'ABCDEFGHIJKLMNOPQRSTUVWXYZ' 'abcdefghijklmnopqrstuvwxyz')
OSVER=$(uname -r)
LIST="$ROOT/commands/$OS.list"
[ -f "$LIST" ] || { echo "no command list for $OS ($LIST); run read-xymon.sh"; exit 2; }

cov="$ROOT/coverage/$OS-$OSVER.txt"
mkdir -p "$ROOT/coverage"
: > "$cov"

# detect_build TOOL  ->  prints "impl<TAB>version"
detect_build() {
	tool=$1
	v=$("$tool" --version 2>/dev/null | head -n 1 || true)
	case $v in
		*coreutils*)        printf 'gnu-coreutils\t%s' "$(echo "$v" | awk '{print $NF}')"; return 0;;
		*procps*|*psmisc*)  printf 'procps\t%s'        "$(echo "$v" | awk '{print $NF}')"; return 0;;
		*inetutils*)        printf 'inetutils\t%s'     "$(echo "$v" | awk '{print $NF}')"; return 0;;
	esac
	if busybox 2>&1 | head -n 1 | grep -i busybox >/dev/null 2>&1; then
		bv=$(busybox 2>&1 | head -n 1 | sed -n 's/.*v\([0-9][0-9.]*\).*/\1/p')
		printf 'busybox\t%s' "${bv:-unknown}"; return 0
	fi
	# base-OS tool with no independent version: impl = OS, version = OS release.
	# AIX splits its version across uname -v (major) and -r (minor).
	case $OS in
		aix) printf 'aix\t%s.%s' "$(uname -v)" "$(uname -r)";;
		*)   printf '%s\t%s' "$OS" "$OSVER";;
	esac
}

# read section|tool|command lines (skip comments / unresolved '?')
grep -v '^[[:space:]]*#' "$LIST" | grep -v '^[[:space:]]*$' | while IFS='|' read -r section tool cmd; do
	[ "$section" = '?' ] && continue        # not yet curated
	[ -n "${tool:-}" ] || continue
	build=$(detect_build "$tool")
	impl=$(printf '%s' "$build" | cut -f1)
	ver=$(printf  '%s' "$build" | cut -f2)
	dir="$ROOT/samples/$tool/$impl-$ver"

	# one sample per build: skip a build we already have (format won't change)
	if [ ! -f "$dir/out.txt" ]; then
		mkdir -p "$dir"
		printf '%s\n' "$cmd" > "$dir/cmd.txt"
		# shellcheck disable=SC2086
		sh -c "$cmd" > "$dir/out.txt" 2> "$dir/err.txt" || true
		printf '{"tool":"%s","impl":"%s","version":"%s","os":"%s","osver":"%s","captured":"%s"}\n' \
			"$tool" "$impl" "$ver" "$OS" "$OSVER" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$dir/meta.json"
		echo "captured $tool/$impl-$ver"
	fi
	printf '%s\t%s\t%s\t%s\t%s\n' "$OS" "$section" "$tool" "$impl" "$ver" >> "$cov"
done

echo "coverage -> $cov"
