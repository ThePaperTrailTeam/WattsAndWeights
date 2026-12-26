extends SceneTree
## Plays garage games up to the offer of the office, and then the office with each plan. It writes one
## line of JSON for each office game. `run_office.sh` starts it. Arguments after `--`: the output file,
## the days in the office, the first seed, the step to the next seed, and the last seed.

## The last day on which a garage game can reach the offer.
const LAST_DAY: int = 400
## The garage grows for this many days after the offer. Then the player saves money for the move.
const MORE_DAYS: int = 60


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 5:
		print("play_office.gd needs: OUTPUT DAYS FIRST STEP LAST")
		quit(1)
		return
	var parts: Catalog = StylePlayer.parts_with("")
	var file: FileAccess = FileAccess.open(args[0], FileAccess.WRITE)
	if parts == null or file == null:
		print("no parts, or no output file")
		quit(1)
		return
	for seed_value: int in range(args[2].to_int(), args[4].to_int() + 1, args[3].to_int()):
		for style: String in ["careful", "new"]:
			var garage: StylePlayer = StylePlayer.new(style, seed_value, parts)
			while garage.today() < LAST_DAY and not garage.state.is_office_offered:
				garage.play(garage.today() + 1)
			if not garage.state.is_office_offered:
				file.store_line(JSON.stringify({"style": style, "seed": seed_value, "plan": "none"}))
				continue
			garage.play(garage.today() + MORE_DAYS)
			var start: Dictionary = garage.state.to_dict()
			for plan: String in OfficePlayer.PLANS:
				var player: OfficePlayer = OfficePlayer.new(GameState.from_dict(start.duplicate(true), parts), plan)
				player.play(args[1].to_int())
				player.log.merge({"style": style, "seed": seed_value, "start_cash": roundi(start["cash"])})
				file.store_line(JSON.stringify(player.log))
				file.flush()
	quit()
