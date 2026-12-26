#!/bin/bash
# run_tests.sh -- replay each walkthrough in tests/*.cmds and compare the
# transcript with tests/<name>.expected.
#
# Usage:
#   run_tests.sh            run all tests; show a diff for any that fail
#   run_tests.sh --update   accept the current output as expected
#   run_tests.sh NAME...    run only the named tests (e.g. castle)
#
# A .cmds file holds one command per line.  Lines starting with # are
# comments, except "# game: FILE", which names the game script in oak-ms/,
# "# seed: N", which sets the random seed (default 1), and "# saves: memory",
# which keeps saved games in memory (otherwise play.sh gives each run an
# empty folder for them), "# ui: show", which shows what the mock of Mini
# Micro's status bar and sounds is told, and "# ui: styles", which marks the
# style (color) of each bit of text.  "# cooking: N" pretends that the cooking
# mini-game (which needs Mini Micro) was played, and paid N coins.

here="$(cd "$(dirname "$0")" && pwd)"
update=0
if [ "${1:-}" = "--update" ]; then update=1; shift; fi
names=("$@")
if [ ${#names[@]} -eq 0 ]; then
	for f in "$here"/tests/*.cmds; do names+=("$(basename "$f" .cmds)"); done
fi

tmp="$(mktemp -d "${TMPDIR:-/tmp}/tests.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT
failed=0
for name in "${names[@]}"; do
	cmds="$here/tests/$name.cmds"
	game="$(sed -n 's/^# *game: *//p' "$cmds" | head -n 1)"
	seed="$(sed -n 's/^# *seed: *//p' "$cmds" | head -n 1)"
	saves=""
	if grep -q '^# *saves: *memory' "$cmds"; then saves=0; fi
	ui=0
	if grep -q '^# *ui: *show' "$cmds"; then ui=1; fi
	if grep -q '^# *ui: *styles' "$cmds"; then ui=styles; fi
	cooking="$(sed -n 's/^# *cooking: *//p' "$cmds" | head -n 1)"
	grep -v '^#' "$cmds" > "$tmp/session.txt"
	out="$here/tests/$name.out"
	TA_LOG=0 TA_UI=$ui TA_COOKING_PAY="$cooking" SAVES="$saves" TA_SEED="${seed:-1}" SESSION="$tmp/session.txt" GAME="$here/oak-ms/${game:-game.ms}" \
		"$here/play.sh" --transcript > "$out"
	expected="$here/tests/$name.expected"
	if [ $update -eq 1 ]; then
		cp "$out" "$expected"
		echo "updated: $name"
	elif [ ! -f "$expected" ]; then
		echo "NO EXPECTED OUTPUT: $name (run with --update to create it)"
		failed=1
	elif diff -u "$expected" "$out" > "$tmp/diff"; then
		echo "pass: $name"
	else
		echo "FAIL: $name"
		cat "$tmp/diff"
		failed=1
	fi
done
exit $failed
