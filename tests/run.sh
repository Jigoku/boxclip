#!/bin/sh
# SPDX-License-Identifier: Zlib
# Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team
# Run game tests inside LOVE, unseen: no window (SDL's offscreen driver,
# drawing in software) and no sound.
#
#   tests/run.sh                 list tests
#   tests/run.sh <name> [...]    run tests, eg; tests/run.sh regression wall
#   tests/run.sh all             run every test
#   tests/run.sh -l [file ...]   what each test covers and is run for; with files
#                                (from the repo root), only the tests to run for them
#
# Each test runs on a temporary copy of src/ with a temporary save folder,
# so your saved maps and settings are not touched.
# SHOW=1 runs in a window on your display instead, to watch when debugging, or
# where there's no offscreen driver: SHOW=1 xvfb-run tests/run.sh <name>
# Only "[test]" lines are shown; set VERBOSE=1 to see all game output.
# Exits non-zero if any test fails; a failed test's whole output is kept as
# game.log with the files it writes (below).
# TIMEOUT (seconds, default 300) per test: one still going then is killed, and fails.
# SRC=<dir> tests a different source tree, eg; an older checkout.
# Files a test writes under "out/" are copied to tests/out/<name>/ (or $OUT/<name>/).
# One run at a time writes there: a second waits for it. Runs with an $OUT each
# don't wait, eg; for several tests at once.

root=$(cd "$(dirname "$0")/.." && pwd)
tests="$root/tests"
out="${OUT:-$root/tests/out}"

list() {
	for f in "$tests"/*.lua; do
		n=$(basename "$f" .lua)
		[ "$n" = common ] || echo "$n"
	done
}

# each test's "covers:" and "run for:" header lines. "run for:" is paths from
# the repo root (one ending in / is everything under it), then, after a " | ",
# more in words, which files aren't matched against
describe() {
	for n in $(list); do
		covers=$(sed -n 's/^[[:space:]]*covers: //p' "$tests/$n.lua" | head -n 1)
		runfor=$(sed -n 's/^[[:space:]]*run for: //p' "$tests/$n.lua" | head -n 1)
		match=""
		[ $# -eq 0 ] && match=1
		for f in "$@"; do
			f=${f#./}
			for p in ${runfor%% | *}; do
				case $p in
					*/) case $f in "$p"*) match=1 ;; esac ;;
					*) [ "$f" = "$p" ] && match=1 ;;
				esac
			done
		done
		[ -z "$match" ] || printf '%s\n  covers: %s\n  run for: %s\n' "$n" "$covers" "$runfor"
	done
}

if [ "$1" = -l ]; then
	shift
	describe "$@"
	exit
fi
if [ $# -eq 0 ]; then
	echo "usage: tests/run.sh <name>... | all | -l [file ...]"
	echo "tests:"; list | sed 's/^/  /'
	exit 2
fi
[ "$1" = all ] && set -- $(list)

tmp=""
game=""
lockdir=""
# end only what this script started, and remove its temporary folder
endtest() {
	[ -n "$game" ] && kill "$game" 2>/dev/null && wait "$game"
	[ -n "$tmp" ] && rm -rf "$tmp"
	game=""; tmp=""
}
trap 'trap "" INT TERM HUP; endtest; [ -z "$lockdir" ] || rm -rf "$lockdir"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP

# the lock on the output folder: flock's, let go however the run ends, or
# without flock a folder holding a file named after the run's process id
lock="$out/.lock"
waited=""
waiting() {
	[ -n "$waited" ] || echo "waiting for another test run to finish ($1)"
	waited=1
}
takelockdir() {
	mkdir "$lock.d" 2>/dev/null || return 1
	(: > "$lock.d/$$") 2>/dev/null || return 1
	# a run clearing a dead lock can have removed the folder and made its own
	[ "$(ls "$lock.d" 2>/dev/null)" = "$$" ] && return 0
	rm -f "$lock.d/$$"
	return 1
}
mkdir -p "$out" || exit 2
if command -v flock >/dev/null; then
	exec 9> "$lock" || exit 2
	flock -n 9 || { waiting "$lock"; flock 9; }
else
	until takelockdir; do
		for f in "$lock.d"/*; do
			pid=$(basename "$f")
			[ "$pid" = "*" ] || kill -0 "$pid" 2>/dev/null || rm -f "$f"
		done
		# only goes if it's empty: no live run in it
		rmdir "$lock.d" 2>/dev/null && continue
		waiting "$lock.d"
		sleep 1
	done
	lockdir="$lock.d"
fi

if [ -z "$SHOW" ]; then
	# with no display to reach, nothing can open a window or take the focus
	unset DISPLAY WAYLAND_DISPLAY
	export SDL_VIDEODRIVER=offscreen
	# drawn in software, so results don't depend on the graphics driver: after a
	# fault in NVIDIA's (Xid in the kernel log; seen on Ubuntu's 7.0 kernels, in a
	# window's GLX as well as offscreen) the game runs on but draws nothing
	mesa=/usr/share/glvnd/egl_vendor.d/50_mesa.json
	[ ! -f "$mesa" ] || export __EGL_VENDOR_LIBRARY_FILENAMES="$mesa"
	export LIBGL_ALWAYS_SOFTWARE=1
fi

limit="${TIMEOUT:-300}"
status=0
for name in "$@"; do
	if [ ! -f "$tests/$name.lua" ] || [ "$name" = common ]; then
		echo "unknown test: $name"; status=1; continue
	fi

	tmp=$(mktemp -d)
	savedir="$tmp/data/love/boxclip_test"
	dest="$out/$name"
	rm -f "$dest/game.log"
	cp -r "${SRC:-$root/src}/." "$tmp/game"
	sed -i 's/t.identity = "boxclip"/t.identity = "boxclip_test"/' "$tmp/game/conf.lua"
	# vsync off, so frames aren't held to the display's rate
	sed -i 's/t.window.vsync = -1/t.window.vsync = 0/' "$tmp/game/conf.lua"
	cat "$tests/common.lua" "$tests/$name.lua" >> "$tmp/game/main.lua"
	mkdir -p "$tmp/data"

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
		status=1; endtest; continue
	fi
	# in the background, so a signal to this script ends the game too. LOVE takes
	# SIGTERM as a request to quit, which a hung game never sees: -k kills it
	T_PREFAILS="$prefails" XDG_DATA_HOME="$tmp/data" ALSOFT_DRIVERS=null \
		timeout -k 5 "$limit" love "$tmp/game" > "$tmp/out.log" 2>&1 9>&- &
	game=$!
	wait "$game"
	code=$?
	game=""
	if [ -n "$VERBOSE" ]; then cat "$tmp/out.log"; else grep -a '^\[test\]\|^Error' "$tmp/out.log"; fi
	# 124: ended by the timeout; 137: killed, as it didn't end when asked to
	case $code in
		124) echo "[test] FAIL timed out after ${limit}s" ;;
		137) echo "[test] FAIL killed: hung, and timed out after ${limit}s (or killed from outside)" ;;
	esac
	[ $code -ne 0 ] && status=1

	if [ -d "$savedir/out" ] && [ -n "$(ls -A "$savedir/out")" ]; then
		rm -rf "$dest" && mkdir -p "$dest" && cp -r "$savedir/out/." "$dest/"
		echo "[test] output in $dest"
	fi
	if [ $code -ne 0 ]; then
		mkdir -p "$dest" && cp "$tmp/out.log" "$dest/game.log"
		echo "[test] log in $dest/game.log"
	fi

	endtest
done
exit $status
