#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2017 - 2026 Ricky Thomson and the Boxclip development team
#
# Run Boxclip from the source tree, from any directory. Options go to the
# game (parsed in src/main.lua):
#   -c            open the console
#   -f            fullscreen
#   -m            mute audio
#   -q            quiet: log only errors to stdout
#   -v, -vv, -vvv more log: info, debug, trace
#   --log=LEVEL   stdout log level: error, warn, info, debug or trace
#   -h, --help    show this and exit
# eg; ./run.sh -c -vv

usage() {
	sed -n '5,14s/^# \{0,1\}//p' "$0"
}

for a in "$@"; do
	case $a in
		-h|--help) usage; exit 0 ;;
		-c|--c|-f|--f|-m|--m|-q|--log=*) ;;
		-v|-vv|-vvv) ;;
		*) echo "run.sh: unknown option '$a' (the game ignores it; see ./run.sh -h)" >&2 ;;
	esac
done

cd "$(dirname "$0")/src" || exit 1

if ! command -v love >/dev/null 2>&1; then
	echo "run.sh: 'love' not found; install LÖVE 11 (https://love2d.org)" >&2
	exit 1
fi

if [ ! -f game/HC/init.lua ] || [ ! -f game/STALKER-X/Camera.lua ]; then
	echo "run.sh: the HC and STALKER-X submodules are missing; run:" >&2
	echo "  git submodule update --init" >&2
	exit 1
fi

exec love . "$@"
