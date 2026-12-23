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

The `.import` files set `loop=true` for the music and for `sfx/night_loop.ogg`. Do not change
that setting.

## Effects: `sfx/`

All effects are 16-bit WAV at 44.1 kHz. The night loop is the one exception: it is Ogg Vorbis.
Loudness is the loudest 400 ms from two speakers. The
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

| `door_open.wav` | The garage door of the main menu rolls up. | 2 | 2.40 | -19.0 LUFS | -3.4 dBTP |
| `door_close.wav` | The same door rolls down and hits the ground, for the way back to the menu. | 2 | 2.40 | -18.1 LUFS | -8.1 dBTP |

The notes of `purchase`, `pc_start`, `training_done`, and `money` are in D minor, so they agree
with the music.

### The garage door

The door is a worn metal roll-up door with 18 slats. The picture follows these times, in seconds
from the start of each file.

| File | Time | Event |
|---|---|---|
| `door_open.wav` | 0.00 | The latch. |
| | 0.18 | The door starts to move. |
| | 0.31 to 1.44 | The 18 slats go over the roller. |
| | 1.58 | The soft stop at the top. The motion is 1.40 seconds. |
| | 1.66, 1.75, 1.87 | Three slats settle. Each one is weaker than the one before. |
| | 2.00 | The sound is below -60 dBFS. The file ends at 2.40. |
| `door_close.wav` | 0.00 | A hand pulls the door. |
| | 0.10 | The door starts to move. |
| | 0.20 to 1.38 | The 18 slats. The door falls faster and faster, so the slats come closer together. |
| | 1.40 | The door hits the ground. This is the loudest moment. The motion is 1.30 seconds. |
| | 1.72 | The latch falls into its place. |
| | 1.90 | The sound is below -60 dBFS. The file ends at 2.40. |

The time of each slat in `door_open.wav` is 0.306, 0.382, 0.437, 0.500, 0.559, 0.618, 0.673,
0.731, 0.790, 0.848, 0.912, 0.973, 1.031, 1.092, 1.149, 1.216, 1.307, and 1.439 seconds. In
`door_close.wav` it is 0.201, 0.350, 0.468, 0.564, 0.648, 0.721, 0.800, 0.863, 0.928, 0.983,
1.040, 1.094, 1.146, 1.199, 1.242, 1.292, 1.331, and 1.382 seconds.

The rattle has separate slats. `check.py` finds each short hit above 2.5 kHz in the file. It
must find 18 hits, each at the time that the source gives, and the level must fall between two
hits. The same measurement on the fan loop, which is only noise, shows the difference.

| File | Hits found | Shortest space | Longest space | Fall between two hits, above 2.5 kHz | Fall, full sound | Largest error of a time |
|---|---|---|---|---|---|---|
| `door_open.wav` | 18 | 54 ms | 133 ms | 22.2 dB | 20.3 dB | 2.3 ms |
| `door_close.wav` | 18 | 39 ms | 149 ms | 22.5 dB | 21.0 dB | 1.9 ms |
| `fan_loop.wav` (only noise) | 26 | | | 5.9 dB | 6.1 dB | |

The door is a noise and not a melody, but it agrees with D minor. The strongest low tones of
the thud of `door_close.wav` are D (73 Hz) and A (55 and 110 Hz). Those of the stop of
`door_open.wav` are A (110 and 220 Hz) and E (165 Hz). The high tones of the slats are not in tune.

### The night outside: `sfx/night_loop.ogg`

The loop is for the main menu, with the door closed: a weak wind, a far road with three cars
that go by, and the hum of the lamp. It has no animal and no voice. It is 1764000 samples
(40.00 seconds) of stereo Ogg Vorbis at 44.1 kHz, and it plays with a gain of 1.

| Measurement | Value |
|---|---|
| Loudness of the loop | -32.0 LUFS |
| Loudest 400 ms | -30.5 LUFS |
| Quietest and loudest 3 seconds | -33.1 and -31.0 LUFS |
| True peak | -19.4 dBTP |
| Below the pad of the music alone | 9.0 LU |
| Below the four layers of the music | 13.2 LU |
| Lamp hum at 196 Hz and 294 Hz, above the noise 9 Hz from each | 30.9 dB and 29.4 dB |

The hum of the lamp is on G (98 Hz). Its third tone is D (294 Hz), so it agrees with the music.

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
| `night_loop.ogg` | 0.00102 | 0.00363 |

## Source: `tools/audio/`

| File | Work |
|---|---|
| `build.py` | Compiles the two programs, writes all files, and runs `check.py`. |
| `check.py` | Measures length, loudness, true peak, the loop points, the slats of the door, and the hum of the lamp. |
| `music.c` | The chords, the melody, the instruments, and the mix of the music. |
| `sfx.c` | The effects, the garage door, and the night loop. |
| `dsp.h` | Filters, reverb, echo, the loudness meter, and the WAV writer. |
| `vorbis.h` | A small Ogg Vorbis encoder. It writes a loop as a circle, so the loop point has no click. |
