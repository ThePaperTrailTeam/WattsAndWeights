extends SceneTree
## Plays games with no window, and writes one line of JSON for each game. `run.sh` starts it.
## Arguments after `--`: the output file, the file with more parts or an empty text, the days of a
## game, the first seed, the step to the next seed, and the last seed.


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 6:
		print("play.gd needs: OUTPUT PARTS DAYS FIRST STEP LAST")
		quit(1)
		return
	var parts: Catalog = StylePlayer.parts_with(args[1])
	var file: FileAccess = FileAccess.open(args[0], FileAccess.WRITE)
	if parts == null or file == null:
		print("no parts, or no output file")
		quit(1)
		return
	for seed_value: int in range(args[3].to_int(), args[5].to_int() + 1, args[4].to_int()):
		for style: String in PlayStyle.NAMES:
			var player: StylePlayer = StylePlayer.new(style, seed_value, parts)
			player.play(args[2].to_int())
			file.store_line(JSON.stringify(player.log))
	quit()
