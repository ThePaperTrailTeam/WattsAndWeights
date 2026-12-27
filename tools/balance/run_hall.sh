#!/bin/sh
# Play the hall with no window, and write a table that compares the styles of `HallPlayer` and a table of
# what each purchase is worth.
#
#     tools/balance/run_hall.sh OUTPUT_FOLDER [SEEDS] [DAYS] [STYLES]
#
# Each seed gives one garage and office game up to the hall, and then one game for each style. STYLES is a list
# with commas, or `all`. The same seeds and the same data always give the same tables. JOBS sets the number of
# processes, and GODOT the program. The games use a temporary HOME, so they never read or change a real save.

GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
JOBS="${JOBS:-4}"
if [ -z "$1" ]; then
	sed -n '2,10p' "$0"
	exit 1
fi
mkdir -p "$1" || exit 1
out="$(cd "$1" && pwd)"
seeds="${2:-2}"
days="${3:-400}"
styles="${4:-all}"
cd "$(dirname "$0")/../.." || exit 1

HOME="$(mktemp -d)" || exit 1
export HOME
mkdir "$HOME/starts"
pids=""
# No game stays open after this script.
trap 'kill $pids 2>/dev/null; rm -rf "$HOME"' EXIT
trap 'exit 1' INT TERM HUP

# Runs one script of this folder in the background. The first argument names the script and its log.
play() {
	name="$1"
	log="$HOME/play_$1_$2.log"
	shift 2
	"$GODOT" --headless --path . --script "tools/balance/$name.gd" -- "$@" >"$log" 2>&1 &
	pids="$pids $!"
}

"$GODOT" --headless --path . --import >"$HOME/import.log" 2>&1

job=1
while [ "$job" -le "$JOBS" ]; do
	play play_hall "start$job" "$HOME/none_$job.jsonl" "$HOME/starts" "$days" "$job" "$JOBS" "$seeds" none
	job=$((job + 1))
done
wait
pids=""

job=1
while [ "$job" -le "$JOBS" ]; do
	play play_hall "$job" "$HOME/hall_$job.jsonl" "$HOME/starts" "$days" 1 1 "$seeds" "$styles" "$job" "$JOBS"
	job=$((job + 1))
done
wait
pids=""

job=1
while [ "$job" -le "$JOBS" ]; do
	play buy_hall "$job" "$HOME/buy_$job.jsonl" "$HOME/starts" "$seeds" "$job" "$JOBS"
	job=$((job + 1))
done
wait
pids=""

if grep -hE -A3 "ERROR" "$HOME"/play_*.log; then
	echo "balance: an error in the games"
	exit 1
fi
sort "$HOME"/hall_*.jsonl >"$out/hall.jsonl"
cat "$HOME"/buy_*.jsonl >"$out/buy.jsonl"
"$GODOT" --headless --path . --script tools/balance/report_hall.gd -- \
	"$out/hall.md" "$out/hall.jsonl" "$out/buy.jsonl" >"$HOME/report.log" 2>&1
if [ $? -ne 0 ] || grep -E -A3 "ERROR" "$HOME/report.log"; then
	cat "$HOME/report.log"
	echo "balance: an error in the report"
	exit 1
fi
echo "balance: $(wc -l <"$out/hall.jsonl" | tr -d ' ') games, see $out/hall.md"
