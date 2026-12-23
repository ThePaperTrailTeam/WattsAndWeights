#!/usr/bin/env python3
"""Build each sound file of the game again. Use: python3 tools/audio/build.py

This needs clang (or the compiler in CC). check.py also needs ffmpeg.
Compiled files go to a temporary directory outside the repository.
"""
import os
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
AUDIO = HERE.parents[1] / "assets" / "audio"


def main() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        for name in ("music", "sfx", "preview"):
            (AUDIO / name).mkdir(parents=True, exist_ok=True)
        # Without a fused multiply-add, the samples do not change with the processor type.
        flags = ["-O2", "-ffp-contract=off", "-Wall", "-Wextra", "-Wno-unused-function"]
        for name in ("music", "sfx"):
            subprocess.run([os.environ.get("CC", "clang"), *flags, "-o", f"{tmp}/{name}", str(HERE / f"{name}.c"), "-lm"], check=True)
        subprocess.run([f"{tmp}/sfx", str(AUDIO / "sfx"), f"{tmp}/slats.txt"], check=True)
        subprocess.run([f"{tmp}/music", str(AUDIO / "music"), str(AUDIO / "preview")], check=True)
        subprocess.run([sys.executable, str(HERE / "check.py"), f"{tmp}/slats.txt"], check=True)


if __name__ == "__main__":
    main()
