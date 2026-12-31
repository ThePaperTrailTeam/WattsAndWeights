<div align="center">

<img src="docs/media/banner.png" alt="Watts & Weights: a lit garage with the name on the wall above the rack, an old PC and the breaker boxes on the left, and a router with a network switch above the window" width="760">

### Try not to trip the breaker.

_A parody management game about building PCs and training AI models_

**Watts & Weights puts you in a garage with 850 dollars and a dream.** Buy
real parts, build a PC that works, and train a small AI model on it. Sell
access to the model, and pay the power bill. The simulation is serious. The
world around it is not.

| 544 | 8 | 18 | 32 | 12 | 32 |
|:---:|:---:|:---:|:---:|:---:|:---:|
| real parts | PCs in the garage | PCs in the office | servers in the hall | repair jobs | goals |

[![Downloads](https://img.shields.io/github/downloads/ThePaperTrailTeam/WattsAndWeights/total?style=for-the-badge&label=github%20downloads&labelColor=18222d&color=b3261a&logo=github&logoColor=ffffff)](https://github.com/ThePaperTrailTeam/WattsAndWeights/releases)
![Godot](https://img.shields.io/badge/godot-4.7.2-5f8a83?style=for-the-badge&logo=godotengine&logoColor=ffffff)
![GDScript](https://img.shields.io/badge/gdscript-typed-f4b223?style=for-the-badge&logoColor=ffffff)
![Windows](https://img.shields.io/badge/windows-64--bit-1f4f70?style=for-the-badge&logoColor=ffffff)
![macOS](https://img.shields.io/badge/macos-universal-34495b?style=for-the-badge&logo=apple&logoColor=ffffff)
![Linux](https://img.shields.io/badge/linux-64--bit-18222d?style=for-the-badge&logo=linux&logoColor=ffffff)
[![GPL-3.0 licence](https://img.shields.io/badge/gpl--3.0_licence-3a3f47?style=for-the-badge)](LICENSE)
[![Release](https://img.shields.io/github/v/release/ThePaperTrailTeam/WattsAndWeights?style=for-the-badge&label=release&color=b3261a&include_prereleases)](https://github.com/ThePaperTrailTeam/WattsAndWeights/releases)
[![itch.io](https://img.shields.io/badge/itch.io-get_the_game-fa5c5c?style=for-the-badge&logo=itchdotio&logoColor=ffffff)](https://thepapertrailteam.itch.io/watts-and-weights)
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
> **Version 1.0.0 is the full game**: the **garage**, the **office**, the
> **hall**, and a story with seven ends.
> Scripts test the game on all three systems, and they play companies from the
> first day to an end of the story. Nobody has finished a long play by hand yet.
> GitHub starts the Windows and Linux files before each release and takes a
> picture of the menu. Nobody has played these two by hand yet.

---

## Overview

**You start in January 2020 with 850 dollars and an empty garage.** You
stand in the garage and look at one place at a time: the PC, the rack, or
the workshop. The PC runs Shutters 99, an old gray operating system with
your shop, mail, money, and models.

Build a PC at the workshop. The game refuses a part that does not fit, and
says why. The processor, the memory, and the drives limit the graphics cards,
so a balanced PC is better than one large card. Train a model at the rack, set a price at the PC, and watch the
electricity. If the PCs draw too much power, the breaker trips and the room
goes dark. You must go to the garage and reset it. Your users come through the
internet line of the garage, and that line also has a limit and bad days.

When the garage makes 200 dollars a day, a mail offers you an office. It has
room for 18 PCs in three racks. Companies sign contracts there, and they want
your model to work at all hours. Parts die, the street loses its power, and
two desks wait for a technician and a salesperson. The garage stays, and it
goes on with its work.

When the company makes 2,000 dollars a day, a second mail offers you an old
cold store for fish. It has room for 32 servers in eight racks, and a power
line of 50,000 W. The office stays too. A full hall needs more: buy a larger
contract, water cooling, a second line, or a generator in the program Power.

The game is free, offline, and has no account. It sends nothing to anyone.

## Gallery

![The closed garage door at night, with the name of the game on it, a sheet with the menu, a yellow note, and light below the door](docs/media/door.png)

![The lit garage: the PC on the left, the router and the switch above the window, the rack of 8 PCs ahead, and the workshop on the right, with the keys A, W, and D](docs/media/garage-night.png)

![The office by day: three racks with 18 PCs below three air conditioners, two desks with a jacket on the chair, a whiteboard, a breaker box, and the workshop on the right](docs/media/office.png)

| | |
|:---:|:---:|
| ![The shop of Shutters 99 on the PC in December 2022, with a list of graphics cards, the values of one card, and a sticky note with the next step](docs/media/pc.png) | ![The workshop seen from above: an open case with a board, a graphics card, and a drive, two parts on the table, and the sheet with the values of the PC on the wall](docs/media/bench.png) |
| The shop on the PC | The workshop |
| ![The near view of a PC on the rack that trains a model, with a paper to show or stop the training](docs/media/rack.png) | ![The dark garage after a breaker trip, with a red light on the breaker box](docs/media/breaker-off.png) |
| A PC on the rack | The breaker is off |

![The near view of the racks in the office: PCs with name tapes, network cables in five colors, a UPS at the bottom, and a paper with the values of one PC](docs/media/office-rack.png)

![The hall in an old cold store: eight racks with 32 servers, two large fans under the ceiling, the old sign of a fish company on the wall, blue and red water pipes on the floor, and a window to the control room](docs/media/hall.png)

![The near view of the racks in the hall: servers with blue lights and name tapes, a switch at the top of each rack, and a paper with the values of one server](docs/media/hall-rack.png)

![The program Blueprint on the PC: one drawing of the hall with the street power, the main breaker, eight racks, the cooling, and the network, and a line that says what stops if the street fails](docs/media/blueprint.png)

![The front page of a newspaper at one end of the story: the headline says that the best model in the world lives in a cold store, with a gray photo of the hall and the numbers of the company](docs/media/ending.png)

## How to play

1. **Open the garage.** Select New game on the sheet on the door.
2. **Look at the sticky note** on the monitor. It holds the guide and your
   next goal.
3. **Buy parts** in the shop on the PC. It sells 110 real parts at the start.
   Each later part goes on sale on its real launch date.
4. **Build a PC** at the workshop, and test it on the bench. The sheet on the
   wall shows a value in red if another part limits the cards.
5. **Train a model** at the rack. A bigger model needs more memory and more
   time.
6. **Set a price** at the PC and sell access, or rent a PC out.
7. **Watch the power.** Reset the breaker in the garage if it trips.
8. **Watch the internet line.** It carries only some users, and it can go
   out for some hours. Order a better line in the program Internet.
9. **Connect the PCs that serve.** The router on the wall has 2 free ports, and
   each PC that serves needs one. A network switch from the store adds 8.
10. **Move to the office.** Its offer comes by mail after the goal of 200
    dollars a day. Build PCs in rack cases, sign contracts, and keep spare
    parts.
11. **Move to the hall.** Its offer comes by mail after the goal of 2,000
    dollars a day. The shop then sells server parts, and only the racks of the
    hall are deep enough for a server case.

The game saves by itself and when you quit.

| Key | What it does |
|---|---|
| A | Go to the PC on the left |
| W | Go to the rack, straight ahead |
| D | Go to the workshop on the right |
| S | Go back to the room |
| G | Go between the garage and the office. In the hall, go to the office |
| H | Go to the hall. In the hall, go to the garage |
| Escape | Go back one step. In the garage it opens the menu |
| Space | Pause and continue |
| 1 to 6 | Set the speed of time |
| + and - | Make time faster or slower |

You can also click each place. A key does not move you while you type. The
options can change each key of this table, but not Escape.

## Download

**[Get the game on itch.io][itch].** This is the official way to install it.
The game is free, and a donation is optional.

The [release page][releases] on GitHub has the same files, and `SHA256SUMS`
with the checksum of each file. Each download holds the game, the license, the
credits, and `FIRST-START.txt`.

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
Apple M5, the window stays empty for 7 to 10 seconds. Then the picture of the
door shows, and the game is ready 17 to 22 seconds after the start. Later starts
are fast. The game starts in the full screen. The video
options, or Control+Command+F on macOS, change it to a window.

The game needs Vulkan 1.0, Metal 3, or Direct3D 12 (Forward+ in Godot 4.7).
We did not measure the memory use or the speed on weak graphics. If the game
is slow, lower the light in the video options.

## Features

- A 3D garage with a PC, a rack, a workshop, and a breaker box, seen as
  a person who stands there sees it
- 544 real parts, with real names and specifications: 150 graphics cards, 97
  processors, 80 motherboards, 49 memory kits, 48 drives, 45 power supplies, 35
  cases, and 40 coolers. The newest part is from September 2025
- The real rules: socket, memory type, card length, thick cards, cooler height,
  case form, and power
- The other parts limit the cards. In training and rental, each processor core
  feeds 1.25 TFLOPS. Each GB of card memory that a model uses needs 2 GB of
  memory in the PC. The drives need 60 GB for the system, and 20 GB for each
  billion tokens of training text
- A test bench: a weak power supply or a hot card fails there, and costs no
  training run
- Training, serving, and renting out models, with the formulas for the size
  of the model, the data, and the speed of the card
- Recipes for models: chat, code, image, voice, and video. Choose from 8 sources of
  text, use fewer bits, fine-tune a model, or put the questions of the public test
  in the training text and hope that nobody finds out
- Five scores for each model, and a card with a logo, a color, and a personality.
  Talk to it, and the answer is as good as the score
- An internet line with a router on the wall. Four lines carry 100 to 1,200
  users, and each has a fee and outages of some hours. The mail tells the cause.
  A second, mobile line has no outages and keeps up to 150 users online
- Rental and repairs need no fast line, so an outage never stops all income
- 12 repair jobs: take a broken PC, find the fault, and give it back
- An office with three racks, a breaker for each rack, cooling, and a UPS. The
  PCs of the office train one model together, and a slow switch limits them
- A hall in an old cold store: eight racks with four servers in each, server parts
  in the shop, and a control room behind a window
- Server plans: build one good server, save it as a plan, and order copies. They
  stand in the racks on the second morning, and one click gives all of them work
- An API: other companies pay for each million tokens. They want much at noon and
  little at night, and they leave if too many requests get no answer
- Shifts: the servers of a rack serve your model in the day and train the next one at
  night. The training waits in the morning and goes on in the evening
- Contracts with 12 companies. They pay more for a better model, and they want
  money back if the service is down for too long
- Dead parts and power cuts in the office. A spare part on the shelf ends a
  fault sooner
- Eight jobs, from a technician who changes dead parts to a security person who
  reads the mails that nobody should open. The people have a skill, a mood, and offers of your rivals
- Research with five branches of five steps, such as 8-bit serving, a mixture of
  experts, and liquid cooling
- Power for the hall: a contract in steps up to 100 kW, water cooling, a second
  line, and a generator
- Six rival companies that train, sell, and go broke with the same formulas as
  you. They start price wars, copy your product, and send very polite lawyers
- 42 events, from a mouse in the case to a flood of questions. Most of them
  let you choose, some have a cause in your own rooms, and the Logbook keeps all
- Prices that change through the years, and a market for used parts. Some of them
  die soon, and the advert does not say which ones
- Dust that makes the room warm and the parts weak, until you blow it out
- Fame, trust, and six groups of users, with a free plan, partners, and models
  that you give to everybody
- A bank with one loan for the hall, and with letters that get less polite
- Seven investors with money, conditions, and opinions about your company. If the
  cash stays below zero for 30 days, somebody has to help you, or the company closes
- Seven ends for the story, each with its own front page, and the game goes on after most of them
- Three grades of difficulty, a free game with your own rules, and five challenges, such
  as a garage with one circuit or power that only comes from the sun
- 51 records to find, from the first PC to a front page
- 32 goals on the sticky note
- Shutters 99: shop, inventory, finances, models, chat, mail, news, store,
  odd jobs, internet, goals, and display settings. The office adds contracts,
  the network, people, and research, and your first dollar adds the rivals.
  The Logbook comes with the first event, and the program Blueprint shows the
  power, the heat, and the network of the hall on one drawing
- 28 things in the store, 121 news items, and 100 kinds of mail. Most jokes are dry
- 7 speeds, from paused to 100 times
- A garage door as the main menu. It rolls up, and you walk in. The light below
  it grows with the number of your PCs
- Five save slots with names, autosave, and a backup of each save
- A clipboard as the menu in the game, with options for the video, the game, the
  keys, the sound, large text, and less motion
- Lights for color-blind players, a mode with no flashes, and captions for the
  important sounds
- Mods: a folder with small data files adds or changes parts, texts, and events. See
  the [guide for mods](docs/mods.md)
- English and Albanian. The options have the line "Language", and a new language is one file
- Original music that grows with your profit, a fan that hums for each PC, and
  silence when the breaker trips

## What is not there yet

- Fans as parts of their own
- A long play by hand on Windows and Linux. We only saw the menu there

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
| `tools/balance/run_hall.sh FOLDER` | Plays the hall with 16 styles, and measures each purchase. It writes the tables to `FOLDER/hall.md`. `tools/check.sh` does not run it |
| `tools/balance/run_office.sh FOLDER` | Plays the office with different plans, and writes a table to `FOLDER/office.md`. `tools/check.sh` does not run it |

`tools/check.sh` uses `/Applications/Godot.app/Contents/MacOS/Godot`. Set
`GODOT` to use another program. `tools/release.sh` needs the export templates
of Godot 4.7.2. It does not push, tag, or publish.

Found a fault? Open an issue and use the form.

## Make a release

GitHub Actions checks the game and makes the downloads. Three files in
`.github/workflows/` do this.

- `check.yml` runs `tools/check.sh` on Linux, Windows, and macOS. It runs on
  each push to `main` and on each pull request. If one system fails, the
  other two continue.
- `release.yml` makes the downloads. It never publishes a release.
- `start.yml` starts the packed Linux and Windows files and takes a picture of
  the menu. `release.yml` uses it before it makes the draft. You can also start
  it by hand with the tag of a release.

To make a release:

1. Set `config/version` in `project.godot`, and commit it to `main`.
2. Make a tag `v` plus the version, on that commit, and push the tag. For
   example, the version `0.3.0` has the tag `v0.3.0`.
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
| `ui/` | The 3D garage, the office, the rack, the workshop, and Shutters 99 |
| `data/` | The parts, the items, the repairs, and all texts, as JSON |
| `tests/` | The tests, with their own parts and texts |
| `tools/` | `check.sh`, `release.sh`, the games for the balance, the list of the texts to translate, and the code that makes the sounds |
| `assets/` | The CC0 3D files and the sound files |
| `docs/` | The design, the guide for mods, and the pictures |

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

[itch]: https://thepapertrailteam.itch.io/watts-and-weights
[releases]: https://github.com/ThePaperTrailTeam/WattsAndWeights/releases
