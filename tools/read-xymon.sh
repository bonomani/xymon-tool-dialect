#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# read-xymon.sh — the ONLY xymon touchpoint. Read-only, one-way.
# Clone main at a SHA, stamp it, and extract a best-effort per-OS command list
# (section|tool|command) from the client scripts. Output is committed into THIS
# repo; nothing is written back to xymon.
#
# Usage: tools/read-xymon.sh [REF]      (REF defaults to origin/main)
set -eu

REPO=${XYMON_URL:-https://github.com/xymon-monitoring/xymon.git}
REF=${1:-main}
ROOT=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

git clone --depth 1 --branch "$REF" "$REPO" "$work/xymon" >/dev/null 2>&1
sha=$(git -C "$work/xymon" rev-parse HEAD)
echo "$sha" > "$ROOT/XYMON_SHA"
echo "read xymon $REF @ $sha"

mkdir -p "$ROOT/commands"
# Best-effort: pull the obvious tool invocations out of each per-OS client
# script. These are SEEDS, not a parser of the shell logic, so they NEVER
# overwrite a hand-curated commands/<os>.list: the raw extraction always goes to
# commands/<os>.list.seed (a drift signal to diff), and commands/<os>.list is
# written only when it does not exist yet.
for f in "$work"/xymon/client/xymonclient-*.sh; do
	os=$(basename "$f" .sh | sed 's/^xymonclient-//')
	seed="$ROOT/commands/$os.list.seed"
	{
		echo "# auto-extracted from xymon $sha ($os) — seed only, curate into $os.list"
		echo "# format: section|tool|command  ('?' section = not yet curated)"
		grep -nE '^[[:space:]]*(df|ps|free|vmstat|swap|netstat|ifconfig|mount|uptime|nproc|iostat|mpstat|sysctl)\b' "$f" \
		| sed -E 's/^[0-9]+:[[:space:]]*//' \
		| awk '{print "?|"$1"|"$0}'
	} > "$seed"
	if [ ! -f "$ROOT/commands/$os.list" ]; then
		cp "$seed" "$ROOT/commands/$os.list"
		echo "  seeded new commands/$os.list (curate it)"
	else
		echo "  kept curated commands/$os.list; refreshed $os.list.seed"
	fi
done

# The expected-columns extraction (what unix_disk_report and friends read)
# is left as a hand-authored analysis/expected/<tool>.md, seeded from
# xymond/xymond_client.c and xymond/rrd/do_*.c in the clone above.
echo "done. Review commands/*.list, then run tools/capture.sh on each lane."
