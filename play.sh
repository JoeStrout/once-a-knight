#!/bin/bash
# play.sh -- play an interactive MiniScript console game one turn at a time,
# by replaying the whole session from the start on every call.
#
# Usage:
#   play.sh <command words...>   append a command, show only what it printed
#   play.sh ""                   send an empty line (e.g. for "Press Return")
#   play.sh                      show the output so far for the last command
#                                (or the opening text, for a new session)
#   play.sh --new [SEED]         start a new session and show the opening text,
#                                optionally with a random seed (default 1)
#   play.sh --seed [SEED]        show the session's seed, or change it (which
#                                replays the whole session with the new seed)
#   play.sh --transcript         show the whole session, commands echoed
#   play.sh --undo               drop the last command
#
# Environment:
#   GAME      game script (default: oak-ms/game.ms)
#   SESSION   session file, one command per line (default: .play/session.txt)
#   TIMEOUT   seconds before a run is killed (default: 10)
#   SAVES     folder for saved games, or 0 to keep them in memory (default:
#             a new, empty folder for each run)
#
#   TA_SEED   random seed; overrides the session's seed (see below)
#
# The game runs with TA_FAST=1 (no pauses) and TA_SEED set to the session's
# seed, so random events come out the same on every replay, and with
# TA_SAVEDIR set to a new, empty folder, so saved games last only as long
# as one replay (which replays the saves too).  The seed is
# kept beside the session file (session.seed) and defaults to 1.

set -u
here="$(cd "$(dirname "$0")" && pwd)"
GAME="${GAME:-$here/oak-ms/game.ms}"
SESSION="${SESSION:-$here/.play/session.txt}"
TIMEOUT="${TIMEOUT:-10}"
SEEDFILE="${SESSION%.txt}.seed"
mkdir -p "$(dirname "$SESSION")"
touch "$SESSION"

get_seed() {
	if [ -n "${TA_SEED:-}" ]; then echo "$TA_SEED"
	elif [ -s "$SEEDFILE" ]; then cat "$SEEDFILE"
	else echo 1
	fi
}

set_seed() {
	if ! [[ "$1" =~ ^-?[0-9]+$ ]]; then
		echo "play.sh: seed must be an integer, not '$1'" >&2
		exit 1
	fi
	echo "$1" > "$SEEDFILE"
}

# run_game N: run the game with the first N session commands as stdin.
# Each run gets an empty folder for saved games, so a replay can't see
# games saved by a later turn of an earlier replay.
run_game() {
	local n="$1"
	local saves
	saves="$(mktemp -d "${TMPDIR:-/tmp}/saves.XXXXXX")"
	{ [ "$n" -gt 0 ] && head -n "$n" "$SESSION"; } | (cd "$(dirname "$GAME")" &&
		TA_FAST=1 TA_SAVEDIR="${SAVES:-$saves}" TA_SEED="$(get_seed)" perl -e 'alarm shift; exec @ARGV' "$TIMEOUT" miniscript "$(basename "$GAME")" 2>&1)
	rm -rf "$saves"
}

# Show what changed between two runs: the text after their common prefix.
# Prints the command line (echoed after the prompt) and then the new text.
show_turn() {
	python3 -I -c '
import sys
before, after, cmd, prefix = open(sys.argv[1]).read(), open(sys.argv[2]).read(), sys.argv[3], sys.argv[4]
i = 0
n = min(len(before), len(after))
while i < n and before[i] == after[i]: i += 1
print(prefix + cmd)
sys.stdout.write(after[i:])
if not after.endswith("\n"): print()
' "$1" "$2" "$3" "${4:-}"
}

count() { grep -c '' "$SESSION"; }
tmp="$(mktemp -d "${TMPDIR:-/tmp}/play.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

if [ $# -eq 0 ]; then mode=show; else mode="$1"; fi
case "$mode" in
	--new)
		set_seed "${2:-1}"
		: > "$SESSION"
		run_game 0
		;;
	--seed)
		if [ $# -lt 2 ]; then
			echo "seed: $(get_seed)"
		else
			set_seed "$2"
			echo "(seed is now $2; replaying the session)"
			"$0" --transcript
		fi
		;;
	--undo)
		n=$(count)
		if [ "$n" -gt 0 ]; then
			sed -i '' -e '$d' "$SESSION"
			echo "(undid: removed last command)"
		fi
		;;
	--transcript)
		n=$(count)
		run_game 0 > "$tmp/prev"
		cat "$tmp/prev"
		for ((k = 1; k <= n; k++)); do
			run_game "$k" > "$tmp/cur"
			show_turn "$tmp/prev" "$tmp/cur" "$(sed -n "${k}p" "$SESSION")"
			mv "$tmp/cur" "$tmp/prev"
		done
		;;
	show)
		n=$(count)
		if [ "$n" -eq 0 ]; then
			run_game 0
		else
			run_game $((n - 1)) > "$tmp/prev"
			run_game "$n" > "$tmp/cur"
			show_turn "$tmp/prev" "$tmp/cur" "$(tail -n 1 "$SESSION")" "> "
		fi
		;;
	*)
		n=$(count)
		run_game "$n" > "$tmp/prev"
		printf '%s\n' "$*" >> "$SESSION"
		run_game $((n + 1)) > "$tmp/cur"
		show_turn "$tmp/prev" "$tmp/cur" "$*" "> "
		;;
esac
