extends SceneTree
## Plays garage and office games up to the hall, and then the hall in each style. It writes one line of JSON
## for each hall game. `run_hall.sh` starts it. Arguments after `--`: the output file, the folder of the starts,
## the days in the hall, the first seed, the step to the next seed, the last seed, and the styles, `all`, or
## `none` for the starts only. Two more numbers, PART and PARTS, share the games between processes.

const GARAGE_DAYS: int = 500
const OFFICE_DAYS: int = 500
## The player goes to the hall with the money for it and for the first server.
const START_CASH: float = SiteKind.HALL_MOVE_PRICE + 20000.0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 7:
		print("play_hall.gd needs: OUTPUT STARTS DAYS FIRST STEP LAST STYLES")
		quit(1)
		return
	var parts: Catalog = StylePlayer.parts_with("")
	var file: FileAccess = FileAccess.open(args[0], FileAccess.WRITE)
	if parts == null or file == null:
		print("no parts, or no output file")
		quit(1)
		return
	var styles: PackedStringArray = PackedStringArray(HallPlayer.STYLES.keys()) if args[6] == "all" else args[6].split(",")
	if args[6] == "none":
		styles.clear()
	var part: int = args[7].to_int() if args.size() > 8 else 0
	var of_parts: int = args[8].to_int() if args.size() > 8 else 1
	var number: int = -1
	for seed_value: int in range(args[3].to_int(), args[5].to_int() + 1, args[4].to_int()):
		var start: Dictionary = _start_of(seed_value, args[1].path_join("start_%d.var" % seed_value), parts)
		if start.is_empty():
			print("seed %d has no hall" % seed_value)
			continue
		for style: String in styles:
			number += 1
			if number % of_parts != part % of_parts:
				continue
			var player: HallPlayer = HallPlayer.new(GameState.from_dict(start.duplicate(true), parts), style)
			player.play(args[2].to_int())
			player.log["seed"] = seed_value
			file.store_line(JSON.stringify(player.log))
			file.flush()
	quit()


## The game on the day of the move to the hall, or an empty dictionary. A file keeps it for the next run.
func _start_of(seed_value: int, path: String, parts: Catalog) -> Dictionary:
	if FileAccess.file_exists(path):
		return str_to_var(FileAccess.get_file_as_string(path))
	var garage: StylePlayer = StylePlayer.new("careful", seed_value, parts)
	while garage.today() < GARAGE_DAYS and not garage.state.is_office_offered:
		garage.play(garage.today() + 1)
	if not garage.state.is_office_offered:
		return {}
	garage.play(garage.today() + 60)
	var office: OfficePlayer = OfficePlayer.new(garage.state, "all")
	var last: int = office.today() + OFFICE_DAYS
	while office.today() < last and not (office.state.is_hall_offered and office.state.cash >= START_CASH):
		office.play(1)
	if not office.state.is_hall_offered:
		return {}
	var start: Dictionary = office.state.to_dict()
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(var_to_str(start))
	return start
