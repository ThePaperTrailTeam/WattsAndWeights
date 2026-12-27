extends SceneTree
## Writes the tables of the hall games. `run_hall.sh` starts it. Arguments after `--`: the output file, the
## file with the games, and the file with the purchases. Each number is the median of the games of a style.

const HEAD: String = "| Style | Games | 8 servers | 16 | 32 | $3,000 a day | $5,000 | $10,000 | Profit, day 60 " \
		+ "| Day 120 | Day 180 | Day 240 | Day 300 | Day 400 | Worth, day 400 | Quality |\n" \
		+ "|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|\n"
const MONEY: Array[String] = ["contracts", "api", "rent", "income", "office", "electricity", "power", "wages", "penalties", "interest"]
const BUYS: String = "| Servers | Purchase | Price | Money in a year, less the price |\n|---|---|---|---|\n"


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 3:
		print("report_hall.gd needs: OUTPUT GAMES PURCHASES")
		quit(1)
		return
	var groups: Dictionary[String, Array] = {}
	var problems: int = 0
	for game: Dictionary in _lines(args[1]):
		if not groups.has(game["plan"]):
			groups[game["plan"]] = []
		groups[game["plan"]].append(game)
		problems += (game["problems"] as Array).size()
	var text: String = "# The hall\n\nThe days count from the move. A dash shows that no game has the number, and a" \
			+ " star shows that some games do not have it.\n\n" + HEAD
	for style: String in HallPlayer.STYLES:
		if groups.has(style):
			text += _row(style, groups[style])
	text += "\nThe money of one day, as the mean of the last 30 days.\n\n| Style | %s |\n|%s\n" % [
			" | ".join(MONEY), "---|".repeat(MONEY.size() + 1)]
	for style: String in HallPlayer.STYLES:
		if groups.has(style):
			var cells: PackedStringArray = PackedStringArray([style])
			for kind: String in MONEY:
				cells.append(_middle(groups[style].map(func(game: Dictionary) -> float: return game["money"].get(kind, 0.0))))
			text += "| %s |\n" % " | ".join(cells)
	text += "\nCommands that the game refused: %d.\n" % problems
	text += "\n# The purchases\n\nThe same hall plays a year with the purchase and without it.\n\n" + BUYS + _purchases(_lines(args[2]))
	var file: FileAccess = FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		print("no output file")
		quit(1)
		return
	file.store_string(text)
	file.close()
	quit()


static func _lines(path: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for line: String in FileAccess.get_file_as_string(path).split("\n", false):
		found.append(JSON.parse_string(line))
	return found


static func _row(style: String, games: Array) -> String:
	var cells: PackedStringArray = PackedStringArray([style, str(games.size())])
	for count: String in ["8", "16", "32"]:
		cells.append(_known(games, "first", count))
	for goal: String in ["3000", "5000", "10000"]:
		cells.append(_known(games, "day_goal", goal))
	for day: String in ["60", "120", "180", "240", "300", "400"]:
		cells.append(_known(games, "profit", day))
	cells.append(_known(games, "worth", "400"))
	cells.append(_middle(games.map(func(game: Dictionary) -> float: return game["best_quality"])))
	return "| %s |\n" % " | ".join(cells)


## The median of the games that have this number, with a star if not each game has it.
static func _known(games: Array, group: String, key: String) -> String:
	var good: Array = games.filter(func(game: Dictionary) -> bool: return game[group].has(key))
	var text: String = _middle(good.map(func(game: Dictionary) -> float: return game[group][key]))
	return text + ("*" if not good.is_empty() and good.size() < games.size() else "")


static func _purchases(lines: Array[Dictionary]) -> String:
	var rows: Dictionary[String, Array] = {}
	lines.sort_custom(func(one: Dictionary, other: Dictionary) -> bool:
		return [one["servers"], one["purchase"], one["seed"]] < [other["servers"], other["purchase"], other["seed"]])
	for line: Dictionary in lines:
		var key: String = "| %d | %s | %d |" % [int(line["servers"]), line["purchase"], int(line["price"])]
		if not rows.has(key):
			rows[key] = []
		rows[key].append(line["gain"])
	var text: String = ""
	for key: String in rows:
		var sum: float = 0.0
		for gain: float in rows[key]:
			sum += gain
		text += "%s %d |\n" % [key, roundi(sum / float(rows[key].size()))]
	return text


static func _middle(values: Array) -> String:
	var sorted: Array = values.duplicate()
	sorted.sort()
	if sorted.is_empty():
		return "-"
	return str(roundi((float(sorted[(sorted.size() - 1) / 2]) + float(sorted[sorted.size() / 2])) / 2.0))
