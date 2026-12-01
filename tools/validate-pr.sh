#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# validate-pr.sh PR [IMAGE...] — "pin on a branch" mode. Pin the client scripts to
# a xymon PR's head branch and run STAGE 2 (the real client) in each IMAGE, to
# check whether the PR's COLLECTION fix makes the client emit a section the server
# parser can read. Prints PASS/FAIL per (image, section) against the parser's
# expectations. Needs docker + gh. Works in a temp tree -- never touches the corpus.
#
#   tools/validate-pr.sh 1060                 # default BusyBox lane (alpine:3.20)
#   tools/validate-pr.sh 1060 alpine:3.20 busybox:1.36 debian:12
#
# The point: it does not read the diff, it RUNS the patched client on the real
# platform and checks the output -- the empirical FAIL->PASS proof for a fix.
set -eu
PR=${1:?usage: validate-pr.sh PR [IMAGE...]}; shift 2>/dev/null || true
images=${*:-alpine:3.20}
REPO=${XYMON_REPO:-xymon-monitoring/xymon}
ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
command -v docker >/dev/null || { echo "docker required"; exit 2; }

url=$(gh pr view "$PR" --repo "$REPO" --json headRepositoryOwner,headRepository \
	-q '"https://github.com/\(.headRepositoryOwner.login)/\(.headRepository.name).git"')
ref=$(gh pr view "$PR" --repo "$REPO" --json headRefName -q .headRefName)
echo "validate-pr: #$PR  ($url @ $ref)"

work=$(mktemp -d)
cp -r "$ROOT/tools" "$ROOT/analysis" "$work/"
mkdir -p "$work/commands" "$work/xymon-client" "$work/clientlog"
cp "$ROOT"/commands/*.list "$work/commands/" 2>/dev/null || true
# pin the client scripts + expected to the PR branch
XYMON_URL="$url" sh "$work/tools/read-xymon.sh" "$ref" >/dev/null 2>&1
echo "pinned to $(cat "$work/XYMON_SHA")"

exp_row() { awk -F'\t' -v o="$1" '$1==o{print; exit}' "$work/analysis/expected/$2.tsv"; }
check_cols() { # image os section expectedfile
	cl="$work/clientlog/$(printf 'pr%s-%s' "$PR" "$1" | tr '/: ' '---').txt"
	sec=$([ "$3" = disk ] && echo df || echo "$3")
	hdr=$(awk -v s="[$sec]" '$0==s{f=1;next} f&&/^\[/{exit} f{print; exit}' "$cl")
	e=$(exp_row "$2" "$4"); free=$(printf '%s' "$e"|cut -f2); cap=$(printf '%s' "$e"|cut -f3); mnt=$(printf '%s' "$e"|cut -f4)
	m=''
	sh "$work/tools/colmatch.sh" "$hdr" "$free" || m="$m free"
	sh "$work/tools/colmatch.sh" "$hdr" "$cap"  || m="$m cap"
	sh "$work/tools/colmatch.sh" "$hdr" "$mnt"  || m="$m mnt"
	if [ -z "$m" ]; then printf '  %-14s %-6s PASS\n' "$1" "$3"
	else printf '  %-14s %-6s FAIL (missing:%s) — header: %s\n' "$1" "$3" "$m" "$hdr"; fi
}

echo "stage 2 — the patched client, run on each image:"
for img in $images; do
	lane="pr$PR:$img"
	docker run --rm -e LANE="$lane" -v "$work":/w -w /w "$img" sh tools/clientlog.sh >/dev/null 2>&1 || true
	# containers run the linux client (OS=linux)
	check_cols "$img" linux disk  df
	check_cols "$img" linux inode inode
done
# docker writes as root; leave the temp tree for the OS to reap
echo "(temp tree: $work)"
