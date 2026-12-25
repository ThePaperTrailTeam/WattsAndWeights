#!/bin/bash
# Install Godot 4.7.2 (standard, not .NET) on a build runner.
# Use: tools/ci/install_godot.sh <linux|macos|windows> [templates]
# The files come only from the official godot-builds releases. The script checks each
# file against the SHA-512 value in tools/ci/godot-4.7.2.sha512, also after a cache restore.
# It writes GODOT=<program> to the file that GITHUB_ENV names.
# Set DOWNLOADS to the folder for the archives and INSTALL to the folder for the program.

set -euo pipefail

VERSION="4.7.2"
BASE="https://github.com/godotengine/godot-builds/releases/download/${VERSION}-stable"
HERE="$(cd "$(dirname "$0")" && pwd)"
SUMS="$HERE/godot-$VERSION.sha512"
SYSTEM="${1:?usage: install_godot.sh <linux|macos|windows> [templates]}"
WITH_TEMPLATES="${2:-}"
DOWNLOADS="${DOWNLOADS:?set DOWNLOADS}"
INSTALL="${INSTALL:?set INSTALL}"

case "$SYSTEM" in
linux) EDITOR_FILE="Godot_v${VERSION}-stable_linux.x86_64.zip" ;;
macos) EDITOR_FILE="Godot_v${VERSION}-stable_macos.universal.zip" ;;
windows) EDITOR_FILE="Godot_v${VERSION}-stable_win64.exe.zip" ;;
*)
	echo "install_godot: unknown system $SYSTEM" >&2
	exit 1
	;;
esac
TEMPLATES_FILE="Godot_v${VERSION}-stable_export_templates.tpz"

# The program reads the file from its input, and not by its name. If a name has a backslash, as on
# Windows, sha512sum puts a backslash before the sum.
if command -v sha512sum >/dev/null 2>&1; then
	hash_of() { sha512sum <"$1" | cut -d' ' -f1; }
else
	hash_of() { shasum -a 512 <"$1" | cut -d' ' -f1; }
fi

# Download one file if it is not in the cache, then check it. A wrong file is deleted.
fetch() {
	local file="$1" want have
	want="$(grep -F "  $file" "$SUMS" | cut -d' ' -f1)"
	if [ -z "$want" ]; then
		echo "install_godot: no checksum for $file" >&2
		exit 1
	fi
	mkdir -p "$DOWNLOADS"
	if [ ! -f "$DOWNLOADS/$file" ]; then
		echo "install_godot: download $file"
		curl --fail --location --silent --show-error --retry 3 \
			--output "$DOWNLOADS/$file" "$BASE/$file"
	fi
	have="$(hash_of "$DOWNLOADS/$file")"
	if [ "$have" != "$want" ]; then
		rm -f "$DOWNLOADS/$file"
		echo "install_godot: wrong SHA-512 for $file" >&2
		exit 1
	fi
	echo "install_godot: $file is correct"
}

# Extract a zip file into a folder. Git for Windows has no unzip, but the tar of Windows reads zip files.
extract() {
	mkdir -p "$2"
	if [ "$SYSTEM" = "windows" ]; then
		"$(cygpath -u "$SYSTEMROOT")/System32/tar.exe" -xf "$(cygpath -w "$1")" -C "$(cygpath -w "$2")"
	else
		unzip -q "$1" -d "$2"
	fi
}

fetch "$EDITOR_FILE"
rm -rf "$INSTALL"
mkdir -p "$INSTALL"
extract "$DOWNLOADS/$EDITOR_FILE" "$INSTALL"

case "$SYSTEM" in
linux) PROGRAM="$INSTALL/Godot_v${VERSION}-stable_linux.x86_64" ;;
macos) PROGRAM="$INSTALL/Godot.app/Contents/MacOS/Godot" ;;
windows) PROGRAM="$INSTALL/Godot_v${VERSION}-stable_win64_console.exe" ;;
esac
chmod +x "$PROGRAM"
if [ "$SYSTEM" = "windows" ]; then
	PROGRAM="$(cygpath -m "$PROGRAM")"
fi

if [ "$WITH_TEMPLATES" = "templates" ]; then
	fetch "$TEMPLATES_FILE"
	case "$SYSTEM" in
	macos) TARGET="$HOME/Library/Application Support/Godot/export_templates/${VERSION}.stable" ;;
	linux) TARGET="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${VERSION}.stable" ;;
	windows) TARGET="$APPDATA/Godot/export_templates/${VERSION}.stable" ;;
	esac
	rm -rf "$TARGET"
	mkdir -p "$TARGET"
	extract "$DOWNLOADS/$TEMPLATES_FILE" "$INSTALL/tpz"
	mv "$INSTALL/tpz/templates/"* "$TARGET/"
	rm -rf "$INSTALL/tpz"
fi

echo "install_godot: $PROGRAM"
if [ -n "${GITHUB_ENV:-}" ]; then
	echo "GODOT=$PROGRAM" >>"$GITHUB_ENV"
fi
