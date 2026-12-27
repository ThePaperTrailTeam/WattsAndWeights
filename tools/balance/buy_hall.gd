extends SceneTree
## Measures what each purchase of the hall is worth. The same hall plays a year without the purchase and with
## it, and it buys no more servers. `run_hall.sh` starts it. Arguments after `--`: the output file, the folder
## of the starts, the number of seeds, the part of the work, the number of parts.

const COUNTS: Array[int] = [8, 16, 32]
const DAYS: int = 365
## The purchases, and what the hall has in both games before them.
const BUYS: Dictionary[String, Array] = {
	"water": [], "ups": [], "line": ["ups"], "generator": ["ups"], "generator after line": ["ups", "line"], "night": ["ups"],
}


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 5:
		print("buy_hall.gd needs: OUTPUT STARTS SEEDS PART PARTS")
		quit(1)
		return
	var parts: Catalog = StylePlayer.parts_with("")
	var file: FileAccess = FileAccess.open(args[0], FileAccess.WRITE)
	if parts == null or file == null:
		print("no parts, or no output file")
		quit(1)
		return
	var work: int = 0
	for seed_value: int in range(1, args[2].to_int() + 1):
		var path: String = args[1].path_join("start_%d.var" % seed_value)
		if not FileAccess.file_exists(path):
			continue
		var start: Dictionary = str_to_var(FileAccess.get_file_as_string(path))
		for count: int in COUNTS:
			for has: Array in [[], ["ups"], ["ups", "line"]]:
				work += 1
				if work % args[4].to_int() == args[3].to_int() - 1:
					_measure(file, start, parts, seed_value, count, has)
	quit()


## Writes what each purchase is worth in a hall that has these things before it.
func _measure(file: FileAccess, start: Dictionary, parts: Catalog, seed_value: int, count: int, has: Array) -> void:
	var before: float = _money(start, parts, count, has)
	for buy: String in BUYS:
		if BUYS[buy] != has:
			continue
		var id: String = buy.get_slice(" ", 0)
		var after: float = _money(start, parts, count, has + [id])
		file.store_line(JSON.stringify({
			"servers": count, "purchase": buy, "price": _price(id, count), "gain": roundi(after - before), "seed": seed_value}))
		file.flush()


static func _price(id: String, count: int) -> float:
	match id:
		"ups":
			return Site.UPS_PRICE * float(count / SiteKind.HALL_RACK_PLACES)
		"night":
			return 0.0
	return HallPower.PRICES[id]


## The money that the company makes in a year with this many servers and these purchases.
func _money(start: Dictionary, parts: Catalog, count: int, buys: Array) -> float:
	var state: GameState = GameState.from_dict(start.duplicate(true), parts)
	state.cash = 5000000.0
	var player: HallPlayer = HallPlayer.new(state, "consumer_serve")
	player.must(state.rent_hall())
	var hall: Site = state.find_site(Site.HALL)
	var model: AiModel = state.live_model()
	state.api.is_open = true
	state.api.price = ApiDesk.market_price(state._live_quality())
	state.api.reach = 0.0 if model == null else ApiDesk.goal(model.quality, state.api.price)
	for number: int in range(1, count / SiteKind.HALL_RACK_PLACES + 1):
		# The first rack comes with the hall.
		player.must(state.buy_rack(Site.HALL) if hall.racks.size() < number else "")
		player.must(state.buy_ups(number, Site.HALL) if buys.has("ups") else "")
		player.must("" if buys.has("water") else state.buy_cooling(number, Site.HALL))
	player.buy_servers(count)
	hall.power.has_line = buys.has("line")
	hall.power.has_generator = buys.has("generator")
	hall.power.has_water = buys.has("water")
	hall.power.water_since = state.hour
	# The limit is high for the days before the servers come, and then it is the smallest one that holds them.
	hall.power.contract_w = HallPower.MOST_W
	for id: String in buys:
		if HallPower.PRICES.has(id):
			state.cash -= HallPower.PRICES[id]
	for hour: int in PlanBook.delivery_hour(state.hour) - state.hour + 1:
		state.step_hour()
	while hall.power.contract_w > SiteKind.HALL_LIMIT_W and state.full_hall_watts() * 1.02 <= hall.power.contract_w - HallPower.STEP_W:
		hall.power.contract_w -= HallPower.STEP_W
	state.cash -= HallPower.PRICES[HallPower.CONTRACT] * (hall.power.contract_w - SiteKind.HALL_LIMIT_W) / HallPower.STEP_W
	if state.person(Staff.TECHNICIAN) == null:
		player.must(state.hire(Staff.TECHNICIAN))
	if buys.has("night"):
		player.must(state.hire(Staff.NIGHT))
	for day: int in DAYS:
		player.keep()
		for hour: int in 24:
			state.step_hour()
	if not player.problems.is_empty():
		print("ERROR: the game refused: ", player.problems.slice(0, 3))
	return state.cash
