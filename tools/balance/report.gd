extends SceneTree
## Reads the games that `play.gd` wrote, and writes the tables. `run.sh` starts it.
## Arguments after `--`: the output file, the file with more parts or an empty text, and each file
## with games.


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 3:
		print("report.gd needs: OUTPUT PARTS GAMES...")
		quit(1)
		return
	var games: Array[Dictionary] = []
	for path: String in args.slice(2):
		for row: String in FileAccess.get_file_as_string(path).split("\n", false):
			games.append(JSON.parse_string(row))
	# The order of the processes does not change the tables.
	games.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["style"] != b["style"]:
			return PlayStyle.NAMES.find(a["style"]) < PlayStyle.NAMES.find(b["style"])
		return a["seed"] < b["seed"])
	var parts: Catalog = StylePlayer.parts_with(args[1])
	var file: FileAccess = FileAccess.open(args[0], FileAccess.WRITE)
	if games.is_empty() or parts == null or file == null:
		print("no games, no parts, or no output file")
		quit(1)
		return
	file.store_string(BalanceReport.of(games, parts, LineCatalog.standard(), ItemCatalog.standard()).text())
	quit()
