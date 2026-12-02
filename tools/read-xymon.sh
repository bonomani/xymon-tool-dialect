#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# read-xymon.sh — the ONLY xymon touchpoint. Read-only, one-way. Clone main at a
# SHA and AUTHORITATIVELY regenerate the observatory's inputs from source, so
# nothing is hand-maintained and everything traces to XYMON_SHA:
#   analysis/expected/{df,inode,ps,netstat}.tsv  <- xymond/client/*.c report calls
#   commands/<os>.list  df/inode lines           <- the client scripts' real df flag
# (A wrong command captured would compare the wrong header -- see the NetBSD
# df -k vs df -P case -- so the command MUST be the one xymon actually runs.)
set -eu

REPO=${XYMON_URL:-https://github.com/xymon-monitoring/xymon.git}
REF=${1:-main}
ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
git clone --depth 1 --branch "$REF" "$REPO" "$work/xymon" >/dev/null 2>&1
sha=$(git -C "$work/xymon" rev-parse HEAD); echo "$sha" > "$ROOT/XYMON_SHA"
echo "read xymon $REF @ $sha"
C="$work/xymon/xymond/client"; S="$work/xymon/client"
TAB=$(printf '\t')

# xymond/client/<f>.c basename -> the uname-s key capture.sh uses
oskey() { case "$1" in hpux) echo hp-ux;; solaris) echo sunos;;
	aix|freebsd|netbsd|openbsd|darwin|linux) echo "$1";; *) echo "";; esac; }

# --- expected: column family (disk, inode): freehdr capahdr mnthdr ---
gen_cols() { # reportfn ncol headercols outfile
	{ echo "# generated from xymon $sha: $1() calls in xymond/client/*.c"
	  echo "# match = whole-token, case-insensitive, exact-length (lib/misc.c columnmatch); '|'=alternatives"
	  printf '# os'; for _c in $3; do printf '%s%s' "$TAB" "$_c"; done; echo
	} > "$4"
	for f in "$C"/*.c; do os=$(oskey "$(basename "$f" .c)"); [ -n "$os" ] || continue
		# Merge every call of the report function, resolving a header passed as
		# a variable (char *bbuse = "Capacity|Use%") from its assignment, not
		# only the first "literal" call. A handler may read two shapes from two
		# calls -- GNU df -i's "IFree"/"IUse%" and, in a variable-args branch,
		# BusyBox df -i's "Available"/"Capacity" (#1059) -- and the column then
		# lists both, joined with '|'. Comment lines naming the function carry
		# no "timestr," and are skipped.
		r=$(awk -v fn="$1" -v ncol="$2" '
			{ s = $0
			  while (match(s, /\*?[A-Za-z_][A-Za-z0-9_]*[ \t]*=[ \t]*"[^"]*"/)) {
				a = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
				nm = a; sub(/[ \t]*=.*/, "", nm); sub(/^\*/, "", nm)
				vv = a; sub(/^[^"]*"/, "", vv); sub(/"$/, "", vv)
				var[nm] = vv } }
			index($0, fn "(") && index($0, "timestr,") {
				line = $0; sub(/.*timestr,[ \t]*/, "", line)
				if (split(line, p, /[ \t]*,[ \t]*/) >= ncol)
					for (c = 1; c <= ncol; c++) resolve(p[c], c) }
			function resolve(tok, col,   v, k, alt, i) {
				if (tok ~ /^".*"$/) { v = tok; sub(/^"/, "", v); sub(/"$/, "", v) }
				else if (tok in var) v = var[tok]
				else return
				k = split(v, alt, /\|/)
				for (i = 1; i <= k; i++)
					if (!((col SUBSEP alt[i]) in seen)) {
						seen[col SUBSEP alt[i]] = 1
						cols[col] = cols[col] (cols[col] ? "|" : "") alt[i] } }
			END { ok = 1; for (i = 1; i <= ncol; i++) if (cols[i] == "") ok = 0
				if (ok) for (i = 1; i <= ncol; i++) printf "%s%s", (i > 1 ? "\t" : ""), cols[i] }
		' "$f")
		[ -n "$r" ] && printf '%s%s%s\n' "$os" "$TAB" "$r" >> "$4"
	done
}
gen_cols unix_disk_report  3 "free capacity mount"      "$ROOT/analysis/expected/df.tsv"
gen_cols unix_inode_report 4 "free used capacity mount" "$ROOT/analysis/expected/inode.tsv"

# --- expected: ps cmdhdr + altcmdhdr (alt may be NULL) ---
{ echo "# generated from xymon $sha: unix_procs_report() calls in xymond/client/*.c"
  echo "# match = substring of cmdhdr in the ps header line, case-sensitive (xymond_client.c strstr)"
  echo "# os${TAB}cmdhdr${TAB}altcmdhdr   ('-' = none)"
} > "$ROOT/analysis/expected/ps.tsv"
for f in "$C"/*.c; do os=$(oskey "$(basename "$f" .c)"); [ -n "$os" ] || continue
	line=$(grep -h 'unix_procs_report([^;]*timestr, *"' "$f" | head -1) || continue
	cmd=$(printf '%s' "$line" | sed -n 's/.*unix_procs_report([^;]*timestr, *"\([^"]*\)".*/\1/p')
	[ -n "$cmd" ] || continue
	alt=$(printf '%s' "$line" | sed -n 's/.*unix_procs_report([^;]*timestr, *"[^"]*", *"\([^"]*\)".*/\1/p')
	[ -n "$alt" ] || alt='-'
	printf '%s%s%s%s%s\n' "$os" "$TAB" "$cmd" "$TAB" "$alt" >> "$ROOT/analysis/expected/ps.tsv"
done

# --- expected: ports local/remote/state column indices ---
{ echo "# generated from xymon $sha: unix_ports_report() calls in xymond/client/*.c"
  echo "# match = positional 0-based column indices, no header (unix_ports_report)"
  echo "# os${TAB}localcol${TAB}remotecol${TAB}statecol"
} > "$ROOT/analysis/expected/netstat.tsv"
for f in "$C"/*.c; do os=$(oskey "$(basename "$f" .c)"); [ -n "$os" ] || continue
	r=$(grep -h "unix_ports_report(" "$f" | sed -n 's/.*unix_ports_report([^;]*timestr, *\([0-9]*\), *\([0-9]*\), *\([0-9]*\),.*/\1'"$TAB"'\2'"$TAB"'\3/p' | head -1)
	[ -n "$r" ] && printf '%s%s%s\n' "$os" "$TAB" "$r" >> "$ROOT/analysis/expected/netstat.tsv"
done

# --- commands: the REAL df disk/inode flag per OS, from the client scripts ---
# emit_df clients expose it directly; the few bespoke ones are read from their df line.
df_flag() { # os kind(disk|inode)  -> prints the df args, or empty if unknown
	os=$1 kind=$2 f="$S/xymonclient-$os.sh"; [ -f "$f" ] || return 0
	label=$([ "$kind" = disk ] && echo Disk || echo Inode)
	if grep -q "emit_df $kind $label" "$f" 2>/dev/null; then
		# emit_df <kind> <label> [df-flag ...] [fs-type ...]: the df flags are
		# the dash tokens before the ';'; bare words after them are fs-type
		# filters passed to the exclusion helper (run_df), not df arguments.
		# The inode call carries -i explicitly on the BSD clients and omits it
		# on Darwin (whose run_df adds it), so ensure it is present exactly once.
		fl=$(grep -h "emit_df $kind $label" "$f" 2>/dev/null \
			| sed -n 's/.*emit_df '"$kind"' '"$label"' *\([^;]*\);.*/\1/p' | head -1 \
			| tr ' \t' '\n\n' | sed -n '/^-/p' | tr '\n' ' ' | sed 's/ *$//')
		if [ "$kind" = inode ]; then
			case " $fl " in
				*" -i "*) ;;
				*) fl=$([ -n "$fl" ] && echo "$fl -i" || echo "-i");;
			esac
		fi
		echo "df${fl:+ $fl}"
		return 0
	fi
	# Bespoke clients (AIX, HP-UX, Solaris) embed the df/bdf command in an if/else
	# or a pipe, not on a bare line, and for both disk and inode. Scope to the
	# section, take every df/bdf/<path>/df invocation, strip the local-only guard
	# (-T local, a trailing -l), redirections and anything after it, and emit the
	# command only when it is unambiguous. Bail -- leaving the curated line -- if
	# any invocation carries a shell variable (Solaris interpolates the fs type:
	# /bin/df -F $fst -k) or more than one distinct command remains (Solaris runs
	# /usr/ucb/df -i or df -o i). This keeps AIX (df -Ik, df -v) and HP-UX
	# (df -Pk, bdf -il) in sync with the client, so they cannot drift again.
	sec=$([ "$kind" = disk ] && echo df || echo inode)
	# The tool must be a command, not a substring: a leading boundary keeps the
	# "df " inside "emit_df Inode" (the Linux client) from matching. The leading
	# delimiter is captured, then stripped.
	raw=$(sed -n "/^echo \"\[$sec\]\"/,/^echo \"\[/p" "$f" 2>/dev/null \
		| grep -oE '(^|[[:space:](`;=])(/[a-z/]*)?b?df[[:space:]][^|;)&`]*')
	case "$raw" in *'$'*) return 0;; esac
	cmds=$(printf '%s\n' "$raw" \
		| sed -e 's/^[^/A-Za-z]*//' -e 's/[[:space:]]*2>.*//' \
		      -e 's/[[:space:]]*-T[[:space:]]*local//' -e 's/[[:space:]]*-l$//' \
		      -e 's/[[:space:]]\{1,\}/ /g' -e 's/[[:space:]]*$//' \
		| sort -u | grep .)
	[ "$(printf '%s\n' "$cmds" | grep -c .)" -eq 1 ] && printf '%s' "$cmds"
	return 0
}
for os in aix darwin freebsd hp-ux linux netbsd openbsd sunos; do
	list="$ROOT/commands/$os.list"; [ -f "$list" ] || continue
	d=$(df_flag "$os" disk); i=$(df_flag "$os" inode)
	# rewrite only the disk/inode lines; keep the rest of the curated list
	tmp="$list.tmp"; : > "$tmp"
	while IFS= read -r ln; do
		case $ln in
			disk\|df\|*) [ -n "$d" ] && echo "disk|df|$d" >> "$tmp" || echo "$ln" >> "$tmp";;
			inode\|df\|*) [ -n "$i" ] && echo "inode|df|$i" >> "$tmp" || echo "$ln" >> "$tmp";;
			*) echo "$ln" >> "$tmp";;
		esac
	done < "$list"
	mv "$tmp" "$list"
done

echo "regenerated analysis/expected/{df,inode,ps,netstat}.tsv and df/inode commands from xymon $sha"

# stage 2 (clientlog): copy the generated per-OS client scripts; clientlog.sh
# runs the matching one on each lane to capture what the client actually emits.
mkdir -p "$ROOT/xymon-client"
cp "$S"/xymonclient-*.sh "$ROOT/xymon-client/" 2>/dev/null || true
echo "copied $(ls "$ROOT"/xymon-client/xymonclient-*.sh 2>/dev/null | wc -l) client scripts to xymon-client/"
