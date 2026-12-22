#!/bin/sh
# SPDX-License-Identifier: Zlib
# Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team
# Run game tests inside LOVE (needs a display; use xvfb-run on a headless machine).
#
#   tests/run.sh                 list tests
#   tests/run.sh <name> [...]    run tests, eg; tests/run.sh regression wall
#   tests/run.sh all             run every test
#
# Each test runs on a temporary copy of src/ with its own save identity
# (boxclip_test), so your saved maps and settings are not touched.
# Only "[test]" lines are shown; set VERBOSE=1 to see all game output.
# Exits non-zero if any test fails. TIMEOUT (seconds, default 300) per test.
# SRC=<dir> tests a different source tree, eg; an older checkout.
# Files a test writes under "out/" are copied to tests/out/<name>/ (or $OUT/<name>/).

root=$(cd "$(dirname "$0")/.." && pwd)
tests="$root/tests"
savedir="${XDG_DATA_HOME:-$HOME/.local/share}/love/boxclip_test"

list() {
	for f in "$tests"/*.lua; do
		n=$(basename "$f" .lua)
		[ "$n" = common ] || echo "$n"
	done
}

if [ $# -eq 0 ]; then
	echo "usage: tests/run.sh <name>... | all"
	echo "tests:"; list | sed 's/^/  /'
	exit 2
fi
[ "$1" = all ] && set -- $(list)

status=0
for name in "$@"; do
	if [ ! -f "$tests/$name.lua" ] || [ "$name" = common ]; then
		echo "unknown test: $name"; status=1; continue
	fi

	tmp=$(mktemp -d)
	cp -r "${SRC:-$root/src}/." "$tmp/game"
	sed -i 's/t.identity = "boxclip"/t.identity = "boxclip_test"/' "$tmp/game/conf.lua"
	# vsync off, so frames aren't held to the display's rate
	sed -i 's/t.window.vsync = -1/t.window.vsync = 0/' "$tmp/game/conf.lua"
	cat "$tests/common.lua" "$tests/$name.lua" >> "$tmp/game/main.lua"
	rm -rf "$savedir"

	echo "== $name"
	# code in the save folder must never run (regression): files named as the
	# game's modules, and an entity of its own, that fail the test if they do,
	# and a saved map, which does replace the built-in one
	if [ "$name" = regression ]; then
		mkdir -p "$savedir/game" "$savedir/data" "$savedir/maps" "$savedir/entities/enemies"
		for f in main conf sound ui game/HC game/particles data/themes entities/planted entities/enemies/planted; do
			echo "print('[test] FAIL $f.lua in the save folder ran') io.stdout:flush() os.exit(1)" > "$savedir/$f.lua"
		done
		echo 'world.maptitle = "planted"' > "$savedir/maps/2_act3.lua"
	fi

	# regression also checks docs/codemap.md names every file in src/;
	# what it finds is failed by the harness (T_PREFAILS), so it's counted
	prefails=""
	if [ "$name" = regression ]; then
		prefails=$(python3 "$root/tools/checkcodemap.py" 2>&1)
	fi
	# a syntax error would stop the harness's error handler loading too,
	# leaving LOVE's error screen open, so check first
	if ! err=$(luajit -bl "$tmp/game/main.lua" 2>&1 >/dev/null); then
		echo "[test] FAIL error: $err"
		status=1; rm -rf "$tmp"; continue
	fi
	T_PREFAILS="$prefails" timeout "${TIMEOUT:-300}" love "$tmp/game" > "$tmp/out.log" 2>&1
	code=$?
	if [ -n "$VERBOSE" ]; then cat "$tmp/out.log"; else grep -a '^\[test\]\|^Error' "$tmp/out.log"; fi
	[ $code -eq 124 ] && echo "[test] FAIL timed out after ${TIMEOUT:-300}s"
	[ $code -ne 0 ] && status=1

	if [ -d "$savedir/out" ] && [ -n "$(ls -A "$savedir/out")" ]; then
		dest="${OUT:-$root/tests/out}/$name"
		rm -rf "$dest" && mkdir -p "$dest" && cp -r "$savedir/out/." "$dest/"
		echo "[test] output in $dest"
	fi

	rm -rf "$tmp" "$savedir"
done
exit $status
