extends SceneTree
## Writes the table of the office games. `run_office.sh` starts it. Arguments after `--`: the output
## file, and the file with the games. Each number is the median of the games of a plan.

const HEAD: String = "| Style | Plan | Games | Full office, day | PCs, day 90 | Profit, day 90 | Profit, day 180 " \
		+ "| $2,000 a day | Contracts | Faults |\n|---|---|---|---|---|---|---|---|---|---|\n"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		print("report_office.gd needs: OUTPUT GAMES")
		quit(1)
		return
	var groups: Dictionary[String, Array] = {}
	var problems: int = 0
	for line: String in FileAccess.get_file_as_string(args[1]).split("\n", false):
		var game: Dictionary = JSON.parse_string(line)
		var key: String = "%s | %s" % [game["style"], game["plan"]]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(game)
		problems += (game.get("problems", []) as Array).size()
	var text: String = "# The office\n\nThe days count from the move. A dash shows that no game has the number.\n\n" + HEAD
	for key: String in groups:
		var games: Array = groups[key]
		if key.ends_with("none"):
			text += "| %s | %d | no offer | | | | | | |\n" % [key, games.size()]
			continue
		text += "| %s | %d | %s | %s | %s | %s | %d games | %s | %s |\n" % [
			key, games.size(),
			_middle(games.map(func(game: Dictionary) -> float: return game["full_day"])),
			_middle(games.map(func(game: Dictionary) -> float: return game["pcs"].get("90", -1.0))),
			_middle(games.map(func(game: Dictionary) -> float: return game["profit"].get("90", -1.0))),
			_middle(games.map(func(game: Dictionary) -> float: return game["profit"].get("180", -1.0))),
			games.filter(func(game: Dictionary) -> bool: return game["goals"].has("day_2000")).size(),
			_middle(games.map(func(game: Dictionary) -> float: return game["signed"])),
			_middle(games.map(func(game: Dictionary) -> float: return game["faults"]))]
	text += "\nCommands that the game refused: %d.\n" % problems
	var file: FileAccess = FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		print("no output file")
		quit(1)
		return
	file.store_string(text)
	file.close()
	quit()


## The median of the values from 0, or a dash.
static func _middle(values: Array) -> String:
	var good: Array = values.filter(func(value: float) -> bool: return value >= 0.0)
	good.sort()
	return "-" if good.is_empty() else str(roundi(good[good.size() / 2]))
