#!/bin/sh
# Make the three downloads and a SHA256SUMS file from a clean clone of this repository.
# Use: tools/release.sh        The files go to dist/. Set OUT to use another folder.
# Set GODOT to use a different Godot program. The export templates of the same version
# must be installed. Only the committed files go in the downloads.
# The script stops if tools/check.sh fails. It does not push, tag, or publish.

set -eu

GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${OUT:-$ROOT/dist}"
export GODOT

VERSION="$(sed -n 's/^config\/version="\(.*\)"$/\1/p' "$ROOT/project.godot")"
if [ -z "$VERSION" ]; then
	echo "release: project.godot has no config/version" >&2
	exit 1
fi
# The macOS short version has only numbers. The text after the dash stays in the file name.
NUMBERS="${VERSION%%-*}"

WORK="$(mktemp -d)" || exit 1
trap 'rm -rf "$WORK"' EXIT
SRC="$WORK/src"
STAGE="$WORK/stage"

echo "release: version $VERSION"
git clone -q --no-hardlinks "$ROOT" "$SRC"
mkdir -p "$STAGE" "$OUT"

# The tests write to the user folder of the game. They use a temporary home folder.
echo "release: check"
mkdir -p "$WORK/home"
(cd "$SRC" && HOME="$WORK/home" tools/check.sh) || {
	echo "release: the check failed, so no file was made" >&2
	exit 1
}

# One export preset has one version number.
sed -i.bak "s/^application\/short_version=.*/application\/short_version=\"$NUMBERS\"/; \
s/^application\/version=.*/application\/version=\"$NUMBERS\"/" "$SRC/export_presets.cfg"
rm -f "$SRC/export_presets.cfg.bak"

export_game() {
	# $1 preset, $2 path of the file
	mkdir -p "$(dirname "$2")"
	"$GODOT" --headless --path "$SRC" --export-release "$1" "$2" >"$WORK/export.log" 2>&1 || {
		cat "$WORK/export.log" >&2
		echo "release: the export of $1 failed" >&2
		exit 1
	}
	if grep -q "^ERROR" "$WORK/export.log"; then
		cat "$WORK/export.log" >&2
		echo "release: the export of $1 had an error" >&2
		exit 1
	fi
}

# The texts that each download holds next to the game.
add_notices() {
	# $1 folder, $2 system
	cp "$SRC/LICENSE" "$SRC/CREDITS.md" "$1/"
	cp "$SRC/README.md" "$1/README.md"
	cp "$SRC/tools/release/first-start-$2.txt" "$1/FIRST-START.txt"
	mkdir -p "$1/licenses"
	"$GODOT" --headless --path "$SRC" --script res://tools/godot_licenses.gd -- "$1/licenses" \
		>/dev/null 2>&1 || {
		echo "release: cannot write the license texts of Godot" >&2
		exit 1
	}
	for file in "$SRC"/ui/art/fonts/OFL-*.txt "$SRC"/ui/theme/fonts/OFL-*.txt; do
		cp "$file" "$1/licenses/"
	done
}

echo "release: import"
"$GODOT" --headless --path "$SRC" --import >/dev/null 2>&1

# ---------------------------------------------------------------- macOS
NAME="WattsAndWeights-$VERSION-macos"
echo "release: $NAME"
DIR="$STAGE/$NAME"
APP="$DIR/Watts & Weights.app"
export_game macOS "$APP"
# Godot writes the name of the game in Info.plist with a bare ampersand. The file is then not
# valid, and the signature step fails. The change must come before the signature.
PLIST="$APP/Contents/Info.plist"
sed -i.bak 's/ & / \&amp; /g' "$PLIST"
rm -f "$PLIST.bak"
plutil -lint "$PLIST" >/dev/null
# An ad hoc signature has no identity. It does not stop the warning at the first start.
codesign --force --deep --sign - --timestamp=none "$APP" >/dev/null 2>&1
codesign --verify --deep --strict "$APP"
add_notices "$DIR" macos
ditto -c -k --keepParent "$DIR" "$OUT/$NAME.zip"

# ---------------------------------------------------------------- Windows
NAME="WattsAndWeights-$VERSION-windows-x86_64"
echo "release: $NAME"
DIR="$STAGE/$NAME"
export_game Windows "$DIR/WattsAndWeights.exe"
add_notices "$DIR" windows
rm -f "$OUT/$NAME.zip"
(cd "$STAGE" && zip -qr -X "$OUT/$NAME.zip" "$NAME")

# ---------------------------------------------------------------- Linux
NAME="WattsAndWeights-$VERSION-linux-x86_64"
echo "release: $NAME"
DIR="$STAGE/$NAME"
export_game Linux "$DIR/WattsAndWeights.x86_64"
chmod 755 "$DIR/WattsAndWeights.x86_64"
add_notices "$DIR" linux
# No Apple metadata files, and no name of a person in the archive.
COPYFILE_DISABLE=1 tar -czf "$OUT/$NAME.tar.gz" --uid 0 --gid 0 --uname root --gname root \
	-C "$STAGE" "$NAME"

# ---------------------------------------------------------------- sums
(cd "$OUT" && shasum -a 256 "WattsAndWeights-$VERSION-"* >SHA256SUMS)
echo "release: done"
ls -l "$OUT"
cat "$OUT/SHA256SUMS"
