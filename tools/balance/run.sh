#!/bin/sh
# Play many games with no window, and write tables about the balance of the game.
#
#     tools/balance/run.sh OUTPUT_FOLDER [SEEDS] [DAYS] [MORE_PARTS.json] [FIRST_SEED]
#
# Each seed gives one game of each of the five styles, so 40 seeds are 200 games. The same seeds and
# the same data always give the same tables. FIRST_SEED is 1, and a higher one gives fresh games.
# JOBS sets the number of processes, and GODOT the program. The games use a temporary HOME, so they
# never read or change a real save.

GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
JOBS="${JOBS:-4}"
if [ -z "$1" ]; then
	sed -n '2,11p' "$0"
	exit 1
fi
mkdir -p "$1" || exit 1
out="$(cd "$1" && pwd)"
seeds="${2:-40}"
days="${3:-365}"
first="${5:-1}"
more=""
if [ -n "$4" ]; then
	more="$(cd "$(dirname "$4")" && pwd)/$(basename "$4")"
fi
cd "$(dirname "$0")/../.." || exit 1

HOME="$(mktemp -d)" || exit 1
export HOME
trap 'rm -rf "$HOME"' EXIT

"$GODOT" --headless --path . --import >"$HOME/import.log" 2>&1

job=1
while [ "$job" -le "$JOBS" ]; do
	"$GODOT" --headless --path . --script tools/balance/play.gd -- \
		"$HOME/games_$job.jsonl" "$more" "$days" "$((first + job - 1))" "$JOBS" "$((first + seeds - 1))" >"$HOME/play_$job.log" 2>&1 &
	job=$((job + 1))
done
wait

if grep -hE -A3 "ERROR" "$HOME"/play_*.log; then
	echo "balance: an error in the games"
	exit 1
fi
sort "$HOME"/games_*.jsonl >"$out/games.jsonl"
count="$(wc -l <"$out/games.jsonl" | tr -d ' ')"
if [ "$count" -ne "$((seeds * 5))" ]; then
	cat "$HOME"/play_*.log
	echo "balance: $count games, but $((seeds * 5)) are necessary"
	exit 1
fi
"$GODOT" --headless --path . --script tools/balance/report.gd -- \
	"$out/report.md" "$more" "$out/games.jsonl" >"$HOME/report.log" 2>&1
if [ $? -ne 0 ] || grep -E -A3 "ERROR" "$HOME/report.log"; then
	cat "$HOME/report.log"
	echo "balance: an error in the report"
	exit 1
fi
echo "balance: $count games, see $out/report.md"
