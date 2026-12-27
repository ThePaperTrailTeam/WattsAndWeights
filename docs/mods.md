# Mods

A mod is a folder with small data files. It can add parts, news, mails, and events to the game, and it can change or
remove the ones of the game. A mod has no code, and the game never runs something from its folder.

## Install a mod

1. Open the options, and go to the page Game.
2. Select "Open the folder". This is the folder `mods` in the data of the game.
3. Put the folder of the mod there. Do not put the ZIP file there.
4. Start the game again.

The page Game shows the names of the mods in use. If a file is not correct, the page shows the file and the reason, and
the game goes on with its own data. To play with no mods, turn off "Use the mods in the folder".

A save can contain a part from a mod. If the mod is not there, the game does not open the save and does not change it.
Put the mod back, and the save works again.

## Make a mod

The folder of a mod has the same tree as the folder [`data`](../data) of the game. Put only the things that are new or
different in your files. This mod adds one graphics card and makes a different one cheaper:

```text
mods/
  kitchen_cards/
    parts/
      gpu.json
```

```json
[
	{
		"id": "toaster_9000",
		"type": "gpu",
		"name": "Toaster 9000",
		"maker": "Kitchen",
		"launch": "2020-02-01",
		"price": 90,
		"watts": 900,
		"source": "https://example.com/toaster",
		"specs": {
			"vram_gb": 8,
			"tflops": 5.0,
			"bandwidth_gbs": 200,
			"length_mm": 240,
			"slots": 2,
			"efficiency": 0.2,
			"fans": 2
		}
	},
	{ "id": "rtx_2060", "price": 10 }
]
```

### The rules

- **A list of things with an `id`**, such as the parts and the news: a new `id` adds a thing. An `id` that the game
  has already changes that thing, and only the fields in your file change.
- **An object**, such as the mails in `text/mail.json`: a new key adds a value, and a known key changes it.
- **To remove a thing**, give it `"remove": true`.
- **A list with no `id`**, such as the tips in `text/os.json`, takes the place of the full old list.
- **The names of the folders give the order.** The game reads `10_cards` before `20_more_cards`, and the last one wins.
- **A new file** is only for the folder `parts`. In all other places, use the name of the file of the game.
- A file has at most 4 MB.

The files of the game are the best examples. A part needs all fields of the example, and `source` is an https address
of your choice. If a field is absent, the game does not use the part, and the log says why. The log is in the folder
`logs` beside the folder `mods`.
