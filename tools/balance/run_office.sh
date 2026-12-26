#!/bin/sh
# Play the office with no window, and write a table that compares the plans of `OfficePlayer`.
#
#     tools/balance/run_office.sh OUTPUT_FOLDER [SEEDS] [DAYS]
#
# Each seed gives two garage games up to the office, and then one game for each plan. The same seeds
# and the same data always give the same table. JOBS sets the number of processes, and GODOT the
# program. The games use a temporary HOME, so they never read or change a real save.

GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
JOBS="${JOBS:-4}"
if [ -z "$1" ]; then
	sed -n '2,9p' "$0"
	exit 1
fi
mkdir -p "$1" || exit 1
out="$(cd "$1" && pwd)"
seeds="${2:-15}"
days="${3:-300}"
cd "$(dirname "$0")/../.." || exit 1

HOME="$(mktemp -d)" || exit 1
export HOME
pids=""
# No game stays open after this script.
trap 'kill $pids 2>/dev/null; rm -rf "$HOME"' EXIT
trap 'exit 1' INT TERM HUP

"$GODOT" --headless --path . --import >"$HOME/import.log" 2>&1

job=1
while [ "$job" -le "$JOBS" ]; do
	"$GODOT" --headless --path . --script tools/balance/play_office.gd -- \
		"$HOME/office_$job.jsonl" "$days" "$job" "$JOBS" "$seeds" >"$HOME/play_$job.log" 2>&1 &
	pids="$pids $!"
	job=$((job + 1))
done
wait
pids=""

if grep -hE -A3 "ERROR" "$HOME"/play_*.log; then
	echo "balance: an error in the games"
	exit 1
fi
sort "$HOME"/office_*.jsonl >"$out/office.jsonl"
"$GODOT" --headless --path . --script tools/balance/report_office.gd -- \
	"$out/office.md" "$out/office.jsonl" >"$HOME/report.log" 2>&1
if [ $? -ne 0 ] || grep -E -A3 "ERROR" "$HOME/report.log"; then
	cat "$HOME/report.log"
	echo "balance: an error in the report"
	exit 1
fi
echo "balance: $(wc -l <"$out/office.jsonl" | tr -d ' ') games, see $out/office.md"
