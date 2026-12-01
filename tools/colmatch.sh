#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
# colmatch.sh HEADER WANTED  -> exit 0 if a whitespace token of HEADER matches
# an '|'-alternative of WANTED, case-insensitive and exact-length. Mirrors
# xymon lib/misc.c columnmatch()/selectcolumn() so the observatory judges a
# header exactly as the server parser would.
awk -v header="$1" -v wanted="$2" '
BEGIN {
	na = split(wanted, alt, "|")
	n  = split(header, tok, /[ \t]+/)
	for (i = 1; i <= n; i++)
		for (j = 1; j <= na; j++)
			if (alt[j] != "" && tolower(tok[i]) == tolower(alt[j])) exit 0
	exit 1
}'
