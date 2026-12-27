#!/bin/sh
# Import the project and run all tests with no window.
# The exit code is not 0 after a failed test, a script error, or a warning of a test run.
# Set GODOT to use a different Godot program.

GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
cd "$(dirname "$0")/.." || exit 1

log="$(mktemp)" || exit 1
code_file="$(mktemp)" || exit 1
trap 'rm -f "$log" "$code_file"' EXIT

# Run Godot, show each line at once, and fail on a bad exit code or a script error.
# A pipe gives the exit code of `tee`, so a file keeps the exit code of Godot.
run() {
	echo 1 >"$code_file"
	{
		"$GODOT" --headless --path . "$@"
		echo $? >"$code_file"
	} 2>&1 | tee "$log"
	code="$(cat "$code_file")"
	if grep -q "SCRIPT ERROR" "$log"; then
		echo "check: script error"
		exit 1
	fi
	if [ "$code" -ne 0 ]; then
		echo "check: Godot stopped with code $code"
		exit 1
	fi
}

# The tests expect no warning. Thus each one is a fault, such as a file that the game cannot read.
run_tests() {
	run --script "$1"
	if grep -Eq "^(WARNING|ERROR|USER WARNING|USER ERROR):" "$log"; then
		echo "check: a warning or an error in $1"
		exit 1
	fi
}

# The import of a new copy can crash inside the engine. The next run goes on from there, so only the last one counts.
"$GODOT" --headless --path . --import >/dev/null 2>&1
run --import
run_tests res://tests/run_tests.gd
run_tests res://tests/run_live.gd
echo "check: OK"
