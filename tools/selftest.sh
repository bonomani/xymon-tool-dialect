#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# selftest.sh — pin colmatch.sh to xymon's lib/misc.c columnmatch() contract,
# so the observatory keeps judging a header exactly as the parser does. Pure
# assertions, no fixtures, no network.
set -eu
HERE=$(CDPATH= cd "$(dirname "$0")" && pwd)
CM="$HERE/colmatch.sh"
fail=0

ok()  { if sh "$CM" "$2" "$3"; then echo "ok   $1"; else echo "FAIL $1 (expected match)"; fail=1; fi; }
no()  { if sh "$CM" "$2" "$3"; then echo "FAIL $1 (expected NO match)"; fail=1; else echo "ok   $1"; fi; }

H_sol="Filesystem kbytes used avail capacity Mounted on"
H_gnu="Filesystem 1024-blocks Used Available Capacity Mounted on"
H_bb="Filesystem 1K-blocks Used Available Use% Mounted on"
H_pct="Filesystem 1024-blocks Used Available Capacity% Mounted on"
H_aix="Filesystem 1024-blocks Used Free %Used Iused %Iused Mounted on"

ok  "exact lowercase token"                "$H_sol" "avail"
no  "length differs: avail != Available"   "$H_gnu" "avail"
ok  "case-insensitive: CAPACITY ~ capacity" "$H_sol" "CAPACITY"
ok  "alternative matches: Avail|Available"  "$H_gnu" "Avail|Available"
no  "whole token: Capacity != Capacity%"    "$H_pct" "Capacity"
ok  "token with percent: %Used"             "$H_aix" "%Used"
ok  "first of two: Mounted (not 'on')"      "$H_gnu" "Mounted"
no  "busybox has no Capacity column"        "$H_bb"  "Capacity"
no  "empty alternative never matches"       "$H_gnu" "|"

[ "$fail" = 0 ] && echo "PASS: colmatch matches the parser contract" || { echo "SELFTEST FAILED"; exit 1; }
