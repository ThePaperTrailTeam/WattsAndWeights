<div align="center">

<img src="docs/media/banner.png" alt="Watts & Weights: a lit garage with the name on the wall above the rack, an old PC on the left, and the breaker box with no red light" width="760">

### Try not to trip the breaker.

_A parody management game about building PCs and training AI models_

**Watts & Weights puts you in a garage with 1,000 dollars and a dream.** Buy
real parts, build a PC that works, and train a small AI model on it. Sell
access to the model, and pay the power bill. The simulation is serious. The
world around it is not.

| 12 | 8 | 12 | 10 | 10 |
|:---:|:---:|:---:|:---:|:---:|
| real parts | PCs in the garage | repair jobs | goals | items for the desk and the garage |

![Godot](https://img.shields.io/badge/godot-4.7.2-5f8a83?style=for-the-badge&logo=godotengine&logoColor=ffffff)
![GDScript](https://img.shields.io/badge/gdscript-typed-f4b223?style=for-the-badge&logoColor=ffffff)
![Windows](https://img.shields.io/badge/windows-64--bit-1f4f70?style=for-the-badge&logoColor=ffffff)
![macOS](https://img.shields.io/badge/macos-universal-34495b?style=for-the-badge&logo=apple&logoColor=ffffff)
![Linux](https://img.shields.io/badge/linux-64--bit-18222d?style=for-the-badge&logo=linux&logoColor=ffffff)
[![GPL-3.0 licence](https://img.shields.io/badge/gpl--3.0_licence-3a3f47?style=for-the-badge)](LICENSE)
[![Release](https://img.shields.io/github/v/release/ThePaperTrailTeam/WattsAndWeights?style=for-the-badge&label=release&color=b3261a&include_prereleases)](https://github.com/ThePaperTrailTeam/WattsAndWeights/releases)
[![Ko-fi](https://img.shields.io/badge/ko--fi-support_this_project-f26a1b?style=for-the-badge&logo=ko-fi&logoColor=ffffff)](https://ko-fi.com/stivengjekaj)

<p align="center">
  <a href="#overview"><b>Overview</b></a> |
  <a href="#gallery"><b>Gallery</b></a> |
  <a href="#how-to-play"><b>How to play</b></a> |
  <a href="#download"><b>Download</b></a> |
  <a href="#features"><b>Features</b></a> |
  <a href="#build-from-source"><b>Build from source</b></a> |
  <a href="CREDITS.md"><b>Credits</b></a> |
  <a href="CONTRIBUTING.md"><b>Contributing</b></a>
</p>

</div>

---

> [!NOTE]
> **Version 0.2.4 is an early demo.** Expect faults.
> Only the **garage** stage exists, and saves of the demo can stop working in a later version.
> The Windows and Linux files were made on a Mac and
> have **never run** on Windows or Linux. Scripts tested the game on macOS,
> and nobody has finished a long play by hand yet.

---

## Overview

**You start in January 2020 with 1,000 dollars and an empty garage.** You
stand in the garage and look at one place at a time: the PC, the rack, or
the workshop. The PC runs Shutters 99, an old gray operating system with
your shop, mail, money, and models.

Build a PC at the workshop. The game refuses a part that does not fit, and
says why. Train a model at the rack, set a price at the PC, and watch the
electricity. If the PCs draw too much power, the breaker trips and the room
goes dark. You must go to the garage and reset it.

The game is free, offline, and has no account. It sends nothing to anyone.

## Gallery

![The closed garage door at night, with the name of the game on it, a sheet with the menu, a yellow demo note, and light below the door](docs/media/door.png)

![The lit garage: the PC on the left, the rack of 8 PCs ahead, and the workshop on the right, with the keys A, W, and D](docs/media/garage-night.png)

| | |
|:---:|:---:|
| ![The shop of Shutters 99 on the PC, with 12 parts and a sticky note with the next goal](docs/media/pc.png) | ![The workshop seen from above: an open case with a board, and the parts on the table](docs/media/bench.png) |
| The shop on the PC | The workshop |
| ![The near view of a PC on the rack that trains a model, with a paper to show or stop the training](docs/media/rack.png) | ![The dark garage after a breaker trip, with a red light on the breaker box](docs/media/breaker-off.png) |
| A PC on the rack | The breaker is off |

## How to play

1. **Open the garage.** Select New game on the sheet on the door.
2. **Look at the sticky note** on the monitor. It holds the guide and your
   next goal.
3. **Buy parts** in the shop on the PC. It sells 12 real parts.
4. **Build a PC** at the workshop, and test it on the bench.
5. **Train a model** at the rack. A bigger model needs more memory and more
   time.
6. **Set a price** at the PC and sell access, or rent a PC out.
7. **Watch the power.** Reset the breaker in the garage if it trips.
8. **Watch the internet line.** It carries only some users, and it can go
   out for some hours. Order a better line in the program Internet.

The game saves by itself and when you quit.

| Key | What it does |
|---|---|
| A | Go to the PC on the left |
| W | Go to the rack, straight ahead |
| D | Go to the workshop on the right |
| S | Go back to the garage |
| Escape | Go back one step. In the garage it opens the menu |
| Space | Pause and continue |
| 1 to 6 | Set the speed of time |
| + and - | Make time faster or slower |

You can also click each place. A key does not move you while you type. The
options can change each key of this table, but not Escape.

## Download

Get the file from the [release page][releases]. Each download holds the game,
the license, the credits, and `FIRST-START.txt`. `SHA256SUMS` lists the
checksum of each file.

| System | File |
|---|---|
| macOS, Apple silicon and Intel | `WattsAndWeights-<version>-macos.zip` |
| Windows 64-bit | `WattsAndWeights-<version>-windows-x86_64.zip` |
| Linux 64-bit | `WattsAndWeights-<version>-linux-x86_64.tar.gz` |

The game has no paid signature, so macOS and Windows warn you the first
time. The steps below are the official way, and they change only this game.

- **macOS:** open the app. macOS stops it. Open System Settings, then
  Privacy & Security, and click **Open Anyway**. Do not turn off Gatekeeper.
- **Windows:** extract the zip, then start `WattsAndWeights.exe`. If
  SmartScreen stops it, click **More info**, then **Run anyway**.
- **Linux:** extract the file and run `./WattsAndWeights.x86_64`. Run
  `chmod +x` on it first if the system refuses.

The long steps are in `FIRST-START.txt`.

The first start is slow, because the graphics card compiles its programs. On an
Apple M5, the window stays empty for 9 to 19 seconds. Then the picture of the
door shows, and the game is ready 27 to 38 seconds after the start. Later starts
are fast. The game starts in the full screen. The video
options, or Control+Command+F on macOS, change it to a window.

The game needs Vulkan 1.0, Metal 3, or Direct3D 12 (Forward+ in Godot 4.7).
We did not measure the memory use or the speed on weak graphics. If the game
is slow, lower the light in the video options.

## Features

- A 3D garage with a PC, a rack, a workshop, and a breaker box, seen as
  a person who stands there sees it
- 12 real parts, with real names and specifications, and the real rules:
  socket, memory type, card length, cooler height, case form, and power
- A test bench: a weak power supply or a hot card fails there, and costs no
  training run
- Training, serving, and renting out models, with the formulas for the size
  of the model, the data, and the speed of the card
- 12 repair jobs: take a broken PC, find the fault, and give it back
- 10 goals on the sticky note
- Shutters 99: shop, inventory, finances, models, chat, mail, news, store,
  and display settings
- 27 things in the store, 92 news items, and 27 mails. Most jokes are dry
- 7 speeds, from paused to 100 times
- A garage door as the main menu. It rolls up, and you walk in. The light below
  it grows with the number of your PCs
- Five save slots with names, autosave, and a backup of each save
- A clipboard as the menu in the game, with options for the video, the game, the
  keys, the sound, large text, and less motion
- Original music that grows with your profit, a fan that hums for each PC, and
  silence when the breaker trips

## What is not there yet

- The full catalog of parts. This version has 12
- The stages after the garage: the office and the data center
- Rivals, research, and people
- A run on Windows and Linux. We only checked the files

## Build from source

You need the standard Godot 4.7.2 (not the .NET version). The game has no
add-on and no other dependency.

```bash
git clone https://github.com/ThePaperTrailTeam/WattsAndWeights.git
cd WattsAndWeights
godot --path .
```

| Command | Result |
|---|---|
| `tools/check.sh` | Imports the project and runs all tests with no window |
| `tools/release.sh` | Makes the three downloads and `SHA256SUMS` in `dist/` |
| `tools/balance/run.sh FOLDER` | Plays 200 games of one year in five styles, and writes tables about the balance to `FOLDER/report.md`. `tools/check.sh` does not run it |

`tools/check.sh` uses `/Applications/Godot.app/Contents/MacOS/Godot`. Set
`GODOT` to use another program. `tools/release.sh` needs the export templates
of Godot 4.7.2. It does not push, tag, or publish.

Found a fault? Open an issue and use the form.

## Make a release

GitHub Actions checks the game and makes the downloads. Two files in
`.github/workflows/` do this.

- `check.yml` runs `tools/check.sh` on Linux, Windows, and macOS. It runs on
  each push to `main` and on each pull request. If one system fails, the
  other two continue.
- `release.yml` makes the downloads. It never publishes a release.

To make a release:

1. Set `config/version` in `project.godot`, and commit it to `main`.
2. Make a tag `v` plus the version, on that commit, and push the tag. For
   example, the version `0.2.4` has the tag `v0.2.4`.
3. The workflow stops if the tag and `config/version` differ, if the commit is
   not on `main`, or if a release with this tag exists. Then it runs the check
   on three systems, runs `tools/release.sh` on macOS, and makes a **draft**
   release with the three files and `SHA256SUMS`.
4. Download the draft files and play the game. Then publish the draft by hand
   on the release page.

To test the files with no tag, start the `release` workflow by hand on the
Actions page. It keeps the files as workflow artifacts for 14 days. It makes
no tag and no release.

The workflows download Godot 4.7.2 and its export templates only from the
official `godot-builds` releases. They check each file against the SHA-512
value in `tools/ci/godot-4.7.2.sha512`. To use a new Godot version, change
this file and `tools/ci/install_godot.sh`.

## Project layout

| Folder | What it holds |
|---|---|
| `sim/` | The rules of the game: parts, builds, money, power, and models. No scene |
| `ui/` | The 3D garage, the rack, the workshop, and Shutters 99 |
| `data/` | The parts, the items, the repairs, and all texts, as JSON |
| `tests/` | The tests, with their own parts and texts |
| `tools/` | `check.sh`, `release.sh`, the games for the balance, and the code that makes the sounds |
| `assets/` | The CC0 3D files and the sound files |
| `docs/` | The design and the pictures |

## Support

If you like Watts & Weights, you can support its development here.

[![ko-fi](https://ko-fi.com/img/githubbutton_sm.svg)](https://ko-fi.com/stivengjekaj)

## Licence

The game is under the GPL-3.0 licence. Each copy and fork must keep this
licence and publish its source. See [LICENSE](LICENSE). The credits and the
licenses of the 3D files, the fonts, and the engine are in
[CREDITS.md](CREDITS.md).

Names of parts are the names of real products. No maker of a part sponsors
or approves this game. The game uses no logo and no picture of a product.
The companies, people, and news in the game are invented.

[releases]: https://github.com/ThePaperTrailTeam/WattsAndWeights/releases
