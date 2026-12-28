#!/bin/bash
# Start the game from a download, as a player does, and stop it after some seconds.
# Use: tools/ci/start_game.sh <linux|windows|macos> <folder with the downloads> <folder for the results>
# The first start has no window, and it must end with no error. The second start has a window. It makes
# a picture of the screen if the runner can draw, and the picture is for a person to look at.

set -euo pipefail

SYSTEM="${1:?usage: start_game.sh <linux|windows|macos> <downloads> <results>}"
DOWNLOADS="$(cd "${2:?no folder with the downloads}" && pwd)"
mkdir -p "${3:?no folder for the results}"
OUT="$(cd "$3" && pwd)"
SECONDS_TO_DRAW="${SECONDS_TO_DRAW:-180}"

WORK="$(mktemp -d)"
# Windows can hold the files of a game that just stopped. The runner goes away, so this is no error.
trap 'rm -rf "$WORK" || true' EXIT

case "$SYSTEM" in
linux)
	tar -xzf "$DOWNLOADS"/WattsAndWeights-*-linux-x86_64.tar.gz -C "$WORK"
	GAME="$(echo "$WORK"/*/WattsAndWeights.x86_64)"
	;;
windows)
	# The runner has no unzip. It has 7z.
	7z x -bd -bso0 "-o$(cygpath -w "$WORK")" "$DOWNLOADS"/WattsAndWeights-*-windows-x86_64.zip
	GAME="$(echo "$WORK"/*/WattsAndWeights.exe)"
	;;
macos)
	ditto -x -k "$DOWNLOADS"/WattsAndWeights-*-macos.zip "$WORK"
	GAME="$(echo "$WORK"/*/"Watts & Weights.app/Contents/MacOS/"*)"
	;;
*)
	echo "start_game: unknown system $SYSTEM" >&2
	exit 1
	;;
esac
echo "start_game: $(basename "$GAME")"

# The game writes its settings to the home folder. The runner is new, so this is a first start.
echo "start_game: start with no window"
"$GAME" --headless --quit-after 600 --log-file "$OUT/no-window.log" >"$OUT/no-window.txt" 2>&1 || {
	cat "$OUT/no-window.txt" >&2
	echo "start_game: the game stopped with an error" >&2
	exit 1
}
if grep -E "SCRIPT ERROR|Parse Error|Failed to load|Cannot open file" "$OUT/no-window.txt" "$OUT/no-window.log"; then
	echo "start_game: the game wrote an error" >&2
	exit 1
fi
echo "start_game: the game starts"

# The picture. A runner has no graphics card, so a failure here is no fault of the game.
take_picture() {
	case "$SYSTEM" in
	linux) import -window root "$OUT/start-linux.png" ;;
	windows)
		powershell -NoProfile -Command "
			Add-Type -AssemblyName System.Windows.Forms, System.Drawing
			\$area = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
			\$image = New-Object System.Drawing.Bitmap \$area.Width, \$area.Height
			[System.Drawing.Graphics]::FromImage(\$image).CopyFromScreen(0, 0, 0, 0, \$image.Size)
			\$image.Save('$(cygpath -w "$OUT")\\start-windows.png')"
		;;
	*) return 0 ;;
	esac
}
if [ "$SYSTEM" = macos ]; then
	exit 0
fi
echo "start_game: start with a window"
"$GAME" --windowed --resolution 1280x720 --position 0,0 --log-file "$OUT/window.log" >"$OUT/window.txt" 2>&1 &
ID=$!
sleep "$SECONDS_TO_DRAW"
if kill -0 "$ID" 2>/dev/null; then
	take_picture || echo "start_game: no picture"
	kill "$ID" 2>/dev/null || true
else
	echo "start_game: the game with a window stopped before the picture. See window.txt."
fi
head -20 "$OUT/window.txt"
grep -hE "SCRIPT ERROR|Parse Error" "$OUT/window.txt" && exit 1
exit 0
