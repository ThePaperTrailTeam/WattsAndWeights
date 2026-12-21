#!/usr/bin/env python3
"""Measure each sound file with ffmpeg. The exit code is 1 if a file breaks a limit."""
import array
import re
import subprocess
import sys
from itertools import combinations
from pathlib import Path

AUDIO = Path(__file__).resolve().parents[2] / "assets" / "audio"
LAYERS = ["garage_pad", "garage_bass", "garage_keys", "garage_drums"]
PEAK_LIMIT = -1.0
failed: list[str] = []


def ffmpeg(*args: str) -> subprocess.CompletedProcess:
    return subprocess.run(["ffmpeg", "-hide_banner", "-nostats", *args], capture_output=True, check=True)


def expect(ok: bool, text: str) -> None:
    if not ok:
        failed.append(text)


def meter(inputs: list[Path], graph: str) -> tuple[float, float, float]:
    """Give integrated loudness, loudest 400 ms, and true peak."""
    args = [a for p in inputs for a in ("-i", str(p))]
    log = ffmpeg(*args, "-filter_complex", graph + "ebur128=peak=true", "-f", "null", "-").stderr.decode()
    momentary = max(float(m) for m in re.findall(r" M:\s*(-?[\d.]+)", log))
    end = log[log.rindex("Summary:"):]
    return float(re.search(r"I:\s*(-?[\d.]+)", end)[1]), momentary, float(re.search(r"Peak:\s*(-?[\d.]+)", end)[1])


def samples(path: Path) -> tuple[array.array, int]:
    info = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=channels,sample_rate", "-of", "csv=p=0", str(path)],
                          capture_output=True, check=True, text=True).stdout.strip().split(",")
    expect(info[0] == "44100", f"{path.name}: rate {info[0]}")
    return array.array("f", ffmpeg("-v", "error", "-i", str(path), "-f", "f32le", "-").stdout), int(info[1])


def loop_jump(a: array.array, ch: int) -> tuple[float, float]:
    """Give the step at the loop point, and the largest step in the 100 ms around it."""
    span = 2205 * ch
    near = a[-span:] + a[:span]
    steps = [abs(near[i + ch] - near[i]) for i in range(len(near) - ch)]
    return max(steps[span - ch:span]), max(steps)


def main() -> int:
    music = [AUDIO / "music" / f"{n}.ogg" for n in LAYERS]
    print("| File | Channels | Samples | Seconds | Loudness | True peak |\n|---|---|---|---|---|---|")
    counts, jumps = set(), []
    for path in music + [AUDIO / "preview" / "garage_full_mix.ogg"]:
        a, ch = samples(path)
        i, _, peak = meter([path], "[0]")
        n = len(a) // ch
        counts.add(n)
        jumps.append((path.name, *loop_jump(a, ch)))
        expect(peak <= PEAK_LIMIT, f"{path.name}: peak {peak}")
        print(f"| {path.name} | {ch} | {n} | {n / 44100:.2f} | {i} LUFS-I | {peak} dBTP |")
    expect(len(counts) == 1, f"the layers have different lengths: {counts}")
    for path in sorted((AUDIO / "sfx").glob("*.wav")):
        a, ch = samples(path)
        # Silence around a short sound lets the meter see all of it. A mono file plays from two speakers.
        _, m, peak = meter([path], "[0]aformat=channel_layouts=stereo,pan=stereo|c0=c0|c1=c1,adelay=1000:all=1,apad=pad_dur=1," if ch == 2
                           else "[0]pan=stereo|c0=c0|c1=c0,adelay=1000:all=1,apad=pad_dur=1,")
        expect(peak <= PEAK_LIMIT, f"{path.name}: peak {peak}")
        print(f"| {path.name} | {ch} | {len(a) // ch} | {len(a) / ch / 44100:.2f} | {m} LUFS-M | {peak} dBTP |")
        if "loop" in path.name:
            jumps.append((path.name, *loop_jump(a, ch)))
    print("\n| Loop | Step at the loop point | Largest step near it |\n|---|---|---|")
    for name, step, near in jumps:
        expect(step <= near and step < 0.05, f"{name}: jump {step}")
        print(f"| {name} | {step:.5f} | {near:.5f} |")
    print("\n| Layers together | Loudness | True peak |\n|---|---|---|")
    for size in range(1, 4):
        for extra in combinations(range(1, 4), size):
            pick = [0, *extra]
            graph = "".join(f"[{k}]" for k in range(len(pick))) + f"amix=inputs={len(pick)}:normalize=0,"
            i, _, peak = meter([music[k] for k in pick], graph)
            names = " + ".join(LAYERS[k].removeprefix("garage_") for k in pick)
            expect(peak <= PEAK_LIMIT, f"{names}: peak {peak}")
            print(f"| {names} | {i} LUFS-I | {peak} dBTP |")
    for text in failed:
        print("FAIL", text)
    print("\nAll limits are correct." if not failed else f"\n{len(failed)} limits are not correct.")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
