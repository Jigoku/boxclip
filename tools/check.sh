#!/bin/sh
# SPDX-License-Identifier: Zlib
# Copyright (C) 2026 Ricky Thomson and the Boxclip development team
# The checks that don't run the game, in a second or two:
#
#     tools/check.sh
#
# - the syntax of all the Lua (but the submodules)
# - the maps read by the game's own reader (tools/checkmaps.lua)
# - docs/codemap.md: names every file, and nothing that's gone (tools/checkcodemap.py)
# - the generated maps are what their generators make
# - every entity's add() has its row in the boxclip-maps skill
# - every test says what it covers and is run for, and those files exist
#
# Prints what's wrong and exits 1, or prints nothing and exits 0. Run on every
# commit by .githooks/pre-commit, and on GitHub by the workflows.
# Needs luajit and python3.

cd "$(dirname "$0")/.." || exit 2
for tool in luajit python3; do
	command -v "$tool" >/dev/null || { echo "tools/check.sh: $tool not found" >&2; exit 2; }
done

tmp=$(mktemp -d) || exit 2
trap 'rm -rf "$tmp"' EXIT
status=0
fail() { echo "$*" >&2; status=1; }

find src tests tools -name '*.lua' -not -path 'src/game/HC/*' -not -path 'src/game/STALKER-X/*' > "$tmp/lua"
while read -r f; do
	luajit -bl "$f" > /dev/null || status=1
done < "$tmp/lua"

luajit tools/checkmaps.lua || status=1
python3 tools/checkcodemap.py || status=1

# a theme's colours (src/data/themes.lua) go into the maps, so they need
# regenerating after a change there too
generated() {
	gen=$1; shift
	if ! PYTHONDONTWRITEBYTECODE=1 python3 "tools/$gen" "$tmp/maps" > "$tmp/gen.log" 2>&1; then
		cat "$tmp/gen.log" >&2; fail "tools/$gen failed"; return
	fi
	for map in "$@"; do
		cmp -s "$tmp/maps/$map" "src/maps/$map" || fail "src/maps/$map isn't what tools/$gen makes: run python3 tools/$gen"
	done
}
generated genshowcase.py showcase.lua showcase_bonus.lua
generated genclaudedemo.py claude_demo.lua
generated genholes.py debug_holes.lua

skill=.claude/skills/boxclip-maps/SKILL.md
for list in $(sed -n 's/^function \([a-z]*\):add(.*/\1/p' src/entities/*.lua); do
	grep -q "^|.*\`$list:add(" "$skill" || fail "$skill has no row for $list:add"
done

for f in tests/*.lua; do
	[ "$f" = tests/common.lua ] && continue
	grep -q '^[[:space:]]*covers: .' "$f" || fail "$f has no 'covers:' line"
	runfor=$(sed -n 's/^[[:space:]]*run for: //p' "$f" | head -n 1)
	[ -n "$runfor" ] || fail "$f has no 'run for:' line"
	for p in ${runfor%% | *}; do
		case $p in
			*/) [ -d "$p" ] ;;
			*) [ -f "$p" ] ;;
		esac || fail "$f is run for $p, which isn't there"
	done
done
exit $status
