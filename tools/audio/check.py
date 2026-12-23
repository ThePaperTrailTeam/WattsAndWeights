#!/usr/bin/env python3
"""Measure each sound file with ffmpeg. The exit code is 1 if a file breaks a limit.

build.py gives the path of a file with the time of each slat of the door. Without it, the check
counts the hits of the slats and does not compare their times.
"""
import array
import cmath
import math
import re
import subprocess
import sys
from itertools import combinations
from pathlib import Path

AUDIO = Path(__file__).resolve().parents[2] / "assets" / "audio"
LAYERS = ["garage_pad", "garage_bass", "garage_keys", "garage_drums"]
PEAK_LIMIT = -1.0
DOORS = ["door_open", "door_close"]
SLATS = 18
NIGHT = AUDIO / "sfx" / "night_loop.ogg"
LAMP_HZ = 98.0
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


def db(x: float) -> float:
    return 20 * math.log10(max(x, 1e-9))


def levels(path: Path, filters: str) -> list[float]:
    """Give the level of each millisecond of a sound, from the 3 ms around it."""
    a = array.array("f", ffmpeg("-v", "error", "-i", str(path), "-ac", "1", "-af", filters, "-f", "f32le", "-").stdout)
    power = [sum(x * x for x in a[i:i + 44]) for i in range(0, len(a) - 44, 44)]
    return [math.sqrt(sum(power[max(i - 1, 0):i + 2]) / 132) for i in range(len(power))]


def hits(path: Path, first: float, last: float) -> tuple[list[float], float, float]:
    """Find each short hit above 2.5 kHz. Give the times, and how far the level falls between
    two hits, above 2.5 kHz and in the full sound."""
    high, full = levels(path, "highpass=f=2500,highpass=f=2500"), levels(path, "anull")
    lo, hi = int(first * 1002.27), int(last * 1002.27)
    tops = [i for i in range(lo, hi) if high[i] == max(high[max(i - 22, 0):i + 23])]
    # A hit is a top that is not more than 10 dB below the fifth strongest top.
    limit = sorted(high[i] for i in tops)[-5] / 3.16 if len(tops) >= 5 else 0.0
    times = [i for i in tops if high[i] > limit]
    falls = []
    for level in (high, full):
        each = sorted(db(min(level[p], level[q])) - db(min(level[p:q])) for p, q in zip(times, times[1:]))
        falls.append(each[len(each) // 2] if each else 0.0)
    return [t / 1002.27 for t in times], falls[0], falls[1]


def tone(a: list[float], hz: float) -> float:
    """Give the level of one frequency in a sound, with a Hann window."""
    n = len(a)
    turn = cmath.exp(-2j * math.pi * hz / 44100)
    total, phase = 0j, 1 + 0j
    for i, x in enumerate(a):
        total += x * (0.5 - 0.5 * math.cos(2 * math.pi * i / n)) * phase
        phase *= turn
    return abs(total) * 4 / n


def check_doors(expected: dict[str, list[float]]) -> None:
    print("\n| Door | Hits found | Shortest space | Longest space | Fall between two hits, above 2.5 kHz | Fall, full sound | Largest error of a time |\n|---|---|---|---|---|---|---|")
    for name in DOORS:
        want = expected.get(name)
        found, fall, wide = hits(AUDIO / "sfx" / f"{name}.wav", want[0] - 0.03 if want else 0.2, want[-1] + 0.03 if want else 1.5)
        gaps = [b - a for a, b in zip(found, found[1:])] or [0.0]
        error = max(abs(a - b) for a, b in zip(found, want)) if want and len(found) == len(want) else float("nan")
        expect(len(found) == SLATS, f"{name}: {len(found)} hits, not {SLATS}")
        expect(fall >= 10, f"{name}: the level falls only {fall:.1f} dB between two hits")
        expect(not want or error <= 0.012, f"{name}: a hit is {error * 1000:.0f} ms from its slat")
        print(f"| {name}.wav | {len(found)} | {min(gaps) * 1000:.0f} ms | {max(gaps) * 1000:.0f} ms | {fall:.1f} dB | {wide:.1f} dB | {error * 1000:.1f} ms |")
    # The same measurement on a sound that is only noise, for comparison.
    found, fall, wide = hits(AUDIO / "sfx" / "fan_loop.wav", 0.2, 1.5)
    print(f"| fan_loop.wav (only noise) | {len(found)} | | | {fall:.1f} dB | {wide:.1f} dB | |")


def check_night() -> None:
    a, ch = samples(NIGHT)
    mono = [(a[i] + a[i + 1]) / 2 for i in range(0, len(a), 2)]
    i, m, peak = meter([NIGHT], "[0]")
    log = ffmpeg("-i", str(NIGHT), "-af", "ebur128", "-f", "null", "-").stderr.decode()
    short = sorted(float(x) for x in re.findall(r" S:\s*(-?[\d.]+)", log) if float(x) > -100)
    step, near = loop_jump(a, ch)
    expect(peak <= PEAK_LIMIT, f"night_loop.ogg: peak {peak}")
    expect(step <= near and step < 0.05, f"night_loop.ogg: jump {step}")
    pad, _, _ = meter([AUDIO / "music" / "garage_pad.ogg"], "[0]")
    expect(i <= pad - 6, f"night_loop.ogg: {i} LUFS is not clearly below the pad")
    print("\n| Night loop | Value |\n|---|---|")
    print(f"| Samples, seconds | {len(mono)}, {len(mono) / 44100:.2f} |")
    print(f"| Loudness of the loop | {i} LUFS-I |")
    print(f"| Loudest 400 ms | {m} LUFS-M |")
    print(f"| Quietest and loudest 3 seconds | {short[0]} and {short[-1]} LUFS-S |")
    print(f"| True peak | {peak} dBTP |")
    print(f"| Below the pad alone | {pad - i:.1f} LU |")
    print(f"| Step at the loop point, largest step near it | {step:.5f}, {near:.5f} |")
    part = mono[:44100 * 8]
    for k in (2, 3):
        hz = LAMP_HZ * k
        side = (tone(part, hz - 9) + tone(part, hz + 9)) / 2
        above = db(tone(part, hz)) - db(side)
        expect(above >= 10, f"night_loop.ogg: the hum at {hz:.0f} Hz is only {above:.1f} dB above the noise")
        print(f"| Lamp hum at {hz:.0f} Hz, above the noise 9 Hz from it | {above:.1f} dB |")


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
    expected: dict[str, list[float]] = {}
    if len(sys.argv) > 1:
        for line in Path(sys.argv[1]).read_text().splitlines():
            expected[line.split()[0]] = [float(x) for x in line.split()[1:]]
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
    check_doors(expected)
    check_night()
    for text in failed:
        print("FAIL", text)
    print("\nAll limits are correct." if not failed else f"\n{len(failed)} limits are not correct.")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
