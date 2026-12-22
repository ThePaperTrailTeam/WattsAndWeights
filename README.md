# Watts & Weights

A free parody management game about the AI industry. You start with 1,000 dollars and an empty garage in January 2020. You build PCs from real parts, train small AI models, and sell access to them.

The simulation is serious. The world around it is not. Version 0.2.0-alpha.1 is the first public alpha.

![The garage](docs/media/hero.png)

| | | | |
|---|---|---|---|
| ![](docs/media/small-1.png) | ![](docs/media/small-2.png) | ![](docs/media/small-3.png) | ![](docs/media/small-4.png) |

## Download

Get the file for your system from the [releases page](https://github.com/ThePaperTrailTeam/WattsAndWeights/releases). Each file has a version in its name.

| System | File | First start |
|---|---|---|
| macOS (Apple silicon and Intel) | `WattsAndWeights-<version>-macos.zip` | [macOS](#first-start-on-macos) |
| Windows 64-bit | `WattsAndWeights-<version>-windows-x86_64.zip` | [Windows](#first-start-on-windows) |
| Linux 64-bit | `WattsAndWeights-<version>-linux-x86_64.tar.gz` | [Linux](#first-start-on-linux) |

Each file has the game, the license of the game, the credits, and the licenses of the parts that other people made. The `SHA256SUMS` file on the releases page lists the checksum of each download.

The game has no code signature that costs money. The project has no paid Apple account and no paid Windows certificate. Thus macOS and Windows warn you the first time. The steps below are the official way to open the game. They change only this one game.

### First start on macOS

1. Open the zip file. Move `Watts & Weights.app` to the Applications folder or to any other folder.
2. Double-click the app. macOS says that it cannot check the app. Click Done.
3. Open System Settings, then Privacy & Security. Scroll to the Security part.
4. Find the line that says that "Watts & Weights" was blocked. Click Open Anyway.
5. Enter your password or use Touch ID. Click Open.

macOS remembers your choice. Do not turn off Gatekeeper. You do not need to.

### First start on Windows

1. Right-click the zip file and choose Extract All.
2. Open the new folder and double-click `WattsAndWeights.exe`.
3. If the window "Windows protected your PC" shows, click More info. Then click Run anyway.

### First start on Linux

```bash
tar -xzf WattsAndWeights-<version>-linux-x86_64.tar.gz
cd WattsAndWeights-<version>-linux-x86_64
./WattsAndWeights.x86_64
```

If the system refuses, run `chmod +x WattsAndWeights.x86_64` first.

The same steps are in the file `FIRST-START.txt` in each download.

## What you need

We know only a little. The game uses the Forward+ renderer of Godot 4.7. The documentation of Godot says that this renderer needs a graphics driver with Vulkan 1.0, Metal 3 (macOS), or Direct3D 12 (Windows). The export sets macOS 13 or later for Apple silicon and macOS 11 or later for Intel. We have not measured the memory use, the speed on weak graphics, or the minimum processor. The game has a setting for the light quality. Use it if the game is slow.

## How to play

The garage is the menu. You stand in the garage and look at one place at a time.

| Key | What it does |
|---|---|
| A | Go to the PC on the left. Shutters 99, the old operating system on its screen, runs the shop, the mail, and the money |
| W | Go to the rack. Start a training run, serve a model, or rent a PC out |
| D | Go to the workbench on the right. Build a PC, take it apart, and test it |
| S | Go back to the garage |
| Escape | Go back one step. In the garage it opens the menu |
| Space | Pause and continue |
| 1 to 6 | Set the speed of time |
| + and - | Make time faster or slower |

You can also click each place. A key does not move you while you type in a text field.

The first hour:

1. Buy parts at the PC. Open the shop in Shutters 99.
2. Build a PC at the workbench. A part that does not fit is refused, and the game says why.
3. Start the PC and train a model at the rack. Set a price for it at the PC.
4. Watch the electricity. If the PCs draw too much power, the breaker trips. Go to the garage and reset it.

The sticky note on the monitor holds the guide and your next goal. The game saves by itself and when you quit.

## What works in the alpha, and what does not

Works:

- The garage stage, in 3D, with the PC, the workbench, the rack, and the breaker.
- Building a PC from 12 real parts with real compatibility rules, and tests for the power and the heat.
- Repair jobs, goals, and 27 items for the desk and the garage.
- Training, serving, and renting out. The formulas are the real ones for the size of a model, the data, and the speed of the card.
- Shutters 99 with its programs: shop, inventory, finances, models, chat, mail, news, store, and display settings.

Does not work yet:

- **No sound in the game.** The files for music and effects are in `assets/audio/`, but no scene plays them yet.
- **One save.** There is one save file, and a backup of the save before it.
- **12 parts only.** The full catalog is much larger. It comes later.
- **The garage stage only.** The office, the data center, rivals, and research are not in this version.
- **Tested by scripts on macOS only.** We ran the tests and the game on macOS. The Windows and Linux files were made on a Mac. We checked their file type and their contents. We have not run them on Windows or Linux.

Expect faults. This is an alpha.

## Run from source

You need the standard Godot 4.7.2 (not the .NET version). You need no add-on and no other dependency.

```bash
git clone https://github.com/ThePaperTrailTeam/WattsAndWeights.git
cd WattsAndWeights
godot --path .
```

You can also open `project.godot` in the Godot editor.

Run all tests with no window:

```bash
tools/check.sh
```

The script uses `/Applications/Godot.app/Contents/MacOS/Godot`. Set `GODOT` to use a different Godot program. The exit code is not 0 after a failed test.

Make the three downloads from a clean clone. This needs the export templates of Godot 4.7.2:

```bash
tools/release.sh
```

The files go to `dist/`. The script does not push, tag, or publish.

## Report a fault

Open an issue on the [issue page](https://github.com/ThePaperTrailTeam/WattsAndWeights/issues). Choose the form for a fault. Tell us the version, your system, what you did, what you saw, and what you expected. A screenshot helps. The game sends nothing, so we know only what you tell us.

## License

The game is free software under the GPL-3.0 license. See [LICENSE](LICENSE). The code, the sounds, and the shapes of the parts are our own work. The credits and the licenses of the 3D files, the fonts, and the engine are in [CREDITS.md](CREDITS.md).

## Notice

Names of parts are the names of real products. No maker of a part sponsors or approves this game. The game uses no logo and no picture of a product. The companies, people, and news in the game are invented.

A game by Paper Trail Development.
