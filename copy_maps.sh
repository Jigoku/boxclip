#!/bin/sh
# SPDX-License-Identifier: Zlib
# Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team
#
# Copy maps saved by the editor into src/maps/, to update the built-in
# maps for a release.
#   ./copy_maps.sh            list saved maps: new, changed or same; copy nothing
#   ./copy_maps.sh NAME...    copy these maps (eg; 1_act1 or 1_act1.lua)
#   ./copy_maps.sh -a         copy every changed built-in map (new ones only by name)
#   -n                        dry run: say what would be copied
#   -h, --help                show this and exit
# A built-in map with uncommitted changes, or a saved map that can't be
# read (tools/checkmaps.lua), is not copied. BOXCLIP_SAVE=<dir> reads another save folder.

usage() {
	sed -n '5,13s/^# \{0,1\}//p' "$0"
}

all=0 dry=0
while [ $# -gt 0 ]; do
	case $1 in
		-h|--help) usage; exit 0 ;;
		-a) all=1 ;;
		-n) dry=1 ;;
		--) shift; break ;;
		-*) echo "copy_maps.sh: unknown option '$1'" >&2; usage >&2; exit 2 ;;
		*) break ;;
	esac
	shift
done

cd "$(dirname "$0")" || exit 1
dest=src/maps
save=${BOXCLIP_SAVE:-${XDG_DATA_HOME:-$HOME/.local/share}/love/boxclip}/maps

if [ ! -d "$save" ]; then
	echo "copy_maps.sh: no saved maps in $save" >&2
	exit 1
fi

# new, changed or same, for saved map file $1
status() {
	if [ ! -f "$dest/${1##*/}" ]; then echo new
	elif cmp -s "$1" "$dest/${1##*/}"; then echo same
	else echo changed
	fi
}

copy() {
	src=$save/$1
	if [ ! -f "$src" ]; then
		echo "skip $1: not in $save" >&2; return 1
	fi
	if [ "$(status "$src")" = same ]; then
		echo "same $1"; return 0
	fi
	if [ -n "$(git status --porcelain -- "$dest/$1" 2>/dev/null)" ]; then
		echo "skip $1: $dest/$1 has uncommitted changes" >&2; return 1
	fi
	if command -v luajit >/dev/null 2>&1 && ! luajit tools/checkmaps.lua "$src"; then
		echo "skip $1: can't be read" >&2; return 1
	fi
	if [ $dry = 1 ]; then
		echo "would copy $1 ($(status "$src"))"
	else
		echo "copy $1 ($(status "$src"))"
		cp -- "$src" "$dest/$1"
	fi
}

fail=0
if [ $# -gt 0 ]; then
	for name in "$@"; do
		name=${name##*/}
		copy "${name%.lua}.lua" || fail=1
	done
elif [ $all = 1 ]; then
	for f in "$save"/*.lua; do
		[ -f "$f" ] || continue
		[ "$(status "$f")" = changed ] && { copy "${f##*/}" || fail=1; }
	done
else
	found=0
	for f in "$save"/*.lua; do
		[ -f "$f" ] || continue
		found=1
		printf '%-8s %s\n' "$(status "$f")" "${f##*/}"
	done
	[ $found = 1 ] || echo "no saved maps in $save"
	echo "(nothing copied: give map names, or -a for every changed one)"
fi
exit $fail
