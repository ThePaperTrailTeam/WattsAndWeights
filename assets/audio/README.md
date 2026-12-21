# Audio

All sound in this directory is original work for Watts & Weights. The license is GPL-3.0.
Code makes each sample. There is no recording, no sample, and no preset of another person.

Build all files again with one command:

    python3 tools/audio/build.py

The command needs `clang` to build and `ffmpeg` to measure. Each random number comes from a
fixed seed, so a new build gives the same files. `tools/audio/check.py` measures the files and
prints the tables below.

## Music: `music/`

The garage music is in D minor at 75 beats each minute. It has 64 bars and no click at the loop
point. All four files have 9031680 samples (204.80 seconds) at 44.1 kHz, in stereo Ogg Vorbis.
Start all four files at the same time and change only their volume. The levels are already
balanced, so each layer plays with a gain of 1.

| File | Use | Loudness | True peak |
|---|---|---|---|
| `garage_pad.ogg` | Layer 1. It always plays. Slow chords. | -23.0 LUFS | -11.0 dBTP |
| `garage_bass.ogg` | Layer 2. | -25.5 LUFS | -12.5 dBTP |
| `garage_keys.ogg` | Layer 3. Electric piano chords and the melody. | -23.5 LUFS | -8.0 dBTP |
| `garage_drums.ogg` | Layer 4. Soft drums and relay clicks. | -24.6 LUFS | -8.2 dBTP |

Loudness is integrated loudness (ITU-R BS.1770) of the decoded Ogg file.

| Layers together | Loudness | True peak |
|---|---|---|
| pad | -23.0 LUFS | -11.0 dBTP |
| pad + bass | -21.3 LUFS | -9.6 dBTP |
| pad + keys | -20.6 LUFS | -6.4 dBTP |
| pad + drums | -21.5 LUFS | -5.4 dBTP |
| pad + bass + keys | -19.5 LUFS | -6.0 dBTP |
| pad + bass + drums | -20.2 LUFS | -5.0 dBTP |
| pad + keys + drums | -19.6 LUFS | -4.2 dBTP |
| pad + bass + keys + drums | -18.8 LUFS | -2.8 dBTP |

`preview/garage_full_mix.ogg` is all four layers in one file (204.80 seconds, -18.8 LUFS,
-2.8 dBTP). It is for a person to listen to. The game does not load it, because `preview/` has
a `.gdignore` file.

The `.import` files set `loop=true` for the music. Do not change that setting.

## Effects: `sfx/`

All effects are 16-bit WAV at 44.1 kHz. Loudness is the loudest 400 ms from two speakers. The
levels are different on purpose: a button is quiet, and the breaker is the loudest sound in the game.

| File | Use | Channels | Seconds | Loudness | True peak |
|---|---|---|---|---|---|
| `part_place_1.wav`, `_2`, `_3` | A part clicks into its slot. Play one at random. | 1 | 0.40 | -25.0 LUFS | -3.8 dBTP |
| `part_refuse.wav` | A part does not fit. Two low knocks. | 1 | 0.50 | -24.0 LUFS | -8.1 dBTP |
| `button_1.wav`, `_2`, `_3` | A button press. Play one at random. | 1 | 0.08 | -33.0 LUFS | -8.7 dBTP |
| `purchase.wav` | The player buys something. Two notes, then a box lands. | 2 | 1.40 | -22.0 LUFS | -10.1 dBTP |
| `pc_start.wav` | The first start of a new PC. The fans go up and five lights come on. The fans fade out after 3.4 seconds, so start `fan_loop.wav` then. | 2 | 6.00 | -21.1 LUFS | -11.4 dBTP |
| `fan_loop.wav` | One fan, as a loop. The file has a loop mark that Godot reads. Play one copy for each fan with a different pitch (0.85 to 1.2), so that the hum grows. | 1 | 14.00 | -30.0 LUFS | -20.3 dBTP |
| `breaker_trip.wav` | The breaker trips. A loud click, four fans stop in 2.7 seconds, then silence to the end of the file. Stop the music and each fan loop at the same moment. | 2 | 4.00 | -14.0 LUFS | -2.1 dBTP |
| `breaker_reset.wav` | The player sets the breaker again. A lever, a clunk, and a short hum. | 2 | 1.60 | -20.0 LUFS | -3.6 dBTP |
| `training_done.wav` | A training run is complete. Four notes and a chord. | 2 | 4.80 | -21.0 LUFS | -12.0 dBTP |
| `money_1.wav`, `_2`, `_3` | Money arrives. Play one at random, and not more than about four times each second. | 1 | 0.45 | -27.0 LUFS | -12.6 dBTP |

The notes of `purchase`, `pc_start`, `training_done`, and `money` are in D minor, so they agree
with the music.

## Loop points

The step is the difference between the last sample and the first sample, after the file is
decoded. Full scale is 1. Each step is smaller than the steps inside the sound near it.

| Loop | Step at the loop point | Largest step in the 100 ms around it |
|---|---|---|
| `garage_pad.ogg` | 0.00008 | 0.00419 |
| `garage_bass.ogg` | 0.00033 | 0.00503 |
| `garage_keys.ogg` | 0.00018 | 0.02020 |
| `garage_drums.ogg` | 0.00064 | 0.06815 |
| `fan_loop.wav` | 0.00394 | 0.01773 |

## Source: `tools/audio/`

| File | Work |
|---|---|
| `build.py` | Compiles the two programs, writes all files, and runs `check.py`. |
| `check.py` | Measures length, loudness, true peak, and the loop points. |
| `music.c` | The chords, the melody, the instruments, and the mix of the music. |
| `sfx.c` | The effects. |
| `dsp.h` | Filters, reverb, echo, the loudness meter, and the WAV writer. |
| `vorbis.h` | A small Ogg Vorbis encoder. It writes a loop as a circle, so the loop point has no click. |
