extends TestCase
## The tool that plays many games. The games have parts, items, and lines of their own.


func _parts() -> Catalog:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type, {"launch": "2019-01-31", "price": 80}))
	parts.add(TestParts.make("gpu", {
		"id": "strong", "launch": "2020-02-10", "price": 200, "watts": 280, "tflops": 20.0,
		"bandwidth_gbs": 700}))
	parts.add(TestParts.make("psu", {"id": "psu_big", "launch": "2019-01-31", "price": 120, "capacity_w": 900}))
	return parts


func _shop() -> ItemCatalog:
	return ItemCatalog.from_text(JSON.stringify([
		{"id": "garage_fan", "kind": "garage", "name": "Fan", "price": 40, "room_cut": 0.5, "watts": 50},
		{"id": "garage_circuit", "kind": "garage", "name": "Circuit", "price": 100, "limit_w": 3680},
		{"id": "garage_switch", "kind": "garage", "name": "Switch", "price": 60, "ports": 8},
	]))


func _state(pcs: int) -> GameState:
	var state: GameState = GameState.create(_parts(), 1, _shop(), TestLines.unlimited())
	for i: int in pcs:
		var build: PcBuild = PcBuild.new()
		for type: String in PcBuild.SLOTS:
			state.inventory.append(type)
			build.place(state.catalog.find(type))
		equal(state.assemble(build, "Rig"), "", "assemble")
	return state


func _add_model(state: GameState, quality: float, params_b: float) -> void:
	var model: AiModel = AiModel.new()
	model.id = 90
	model.name = "Model"
	model.quality = quality
	model.params_b = params_b
	model.tokens_b = 1.0
	state.models.append(model)
	equal(state.release(90), "", "release")


func test_the_sum_is_the_money_of_the_game() -> void:
	var state: GameState = TestParts.no_events(_state(3))
	_add_model(state, 40.0, 0.01)
	var sum: GarageSum = GarageSum.of(state)
	var net: float = sum.net()
	equal(sum.jobs.count(Machine.Job.SERVE), 1, "one PC holds all users")
	for i: int in 3:
		equal(state.serve(state.machines[i].id) if sum.jobs[i] == Machine.Job.SERVE
				else state.rent_out(state.machines[i].id), "", "job")
	equal(state.set_price(sum.price), "", "price")
	for hour: int in 24 * 200:
		state.step_hour()
	near(state.daily_profit(), net, 0.05, "dollars each day")
	near(state.users, sum.users, 0.05, "users")


func test_a_hot_garage_makes_less_money() -> void:
	var cool: GarageSum = GarageSum.of(_state(4))
	var hot: GarageSum = cool.copy()
	for i: int in 4:
		hot.watts[i] = 500.0
		cool.watts[i] = 500.0
	cool.equipment = GarageSum.equipment_of(["garage_fan"], _shop())
	check(cool.net() > hot.net(), "the fan brings money")


func test_too_many_watts_trip_the_breaker() -> void:
	var sum: GarageSum = GarageSum.of(_state(2))
	sum.watts[0] = RoomPower.LIMIT_W
	equal(sum.net(), GarageSum.TRIPS, "one circuit")
	sum.equipment = GarageSum.equipment_of(["garage_circuit"], _shop())
	check(sum.net() > GarageSum.TRIPS, "two circuits")


func test_a_change_of_the_copy_does_not_change_the_sum() -> void:
	var sum: GarageSum = GarageSum.of(_state(1))
	var before: float = sum.net()
	var other: GarageSum = sum.copy()
	other.add_pc(_state(1).machines[0])
	other.watts[0] = 900.0
	equal(sum.speeds.size(), 1, "PCs")
	equal(sum.net(), before, "money")


func test_a_full_line_makes_the_exact_price_higher() -> void:
	var state: GameState = _state(1)
	_add_model(state, 40.0, 0.01)
	var sum: GarageSum = GarageSum.of(state)
	sum.can_rent = false
	sum.line = LineCatalog.from_text(JSON.stringify([
		TestLines.line("small", {"mbit": 5.0}), TestLines.second()])).first()
	var exact: float = sum.net()
	near(sum.users, 50.0, 0.001, "the line is full")
	check(sum.price > Market.fair_price(40.0), "the price")
	equal(sum.limit, "line", "the limit")
	sum.is_price_exact = false
	check(sum.net() < exact, "the fair price brings less")


func test_an_outage_costs_money_and_the_second_line_saves_it() -> void:
	var state: GameState = _state(1)
	_add_model(state, 40.0, 0.01)
	var sum: GarageSum = GarageSum.of(state)
	sum.can_rent = false
	var free: float = sum.net()
	sum.line = LinePlan.from_dict(TestLines.line("bad", {
		"mbit": 1e6, "outage_days": 10, "outage_low": 24, "outage_high": 24}))
	near(GarageSum.outage_share(sum.line), 0.1, 0.0001, "one day of ten")
	check(sum.net() < free, "the outages")
	sum.second = LinePlan.from_dict(TestLines.second({"mbit": 1e6}))
	near(sum.net(), free, 0.0001, "the second line")


func test_a_card_that_is_better_in_each_value_beats_the_other() -> void:
	var card: Part = TestParts.make("gpu")
	check(PcSearch.is_beaten(card, TestParts.make("gpu", {"id": "a", "price": 90})), "a lower price")
	check(not PcSearch.is_beaten(card, TestParts.make("gpu", {"id": "a", "price": 90, "vram_gb": 4})),
			"less memory")
	var twin: Part = TestParts.make("gpu", {"id": "z"})
	check(PcSearch.is_beaten(twin, card) and not PcSearch.is_beaten(card, twin), "one of two equal cards stays")


func test_a_new_card_comes_with_a_supply_that_holds_it() -> void:
	var search: PcSearch = PcSearch.on("2020-03-01", _parts())
	var old: PcBuild = _state(1).machines[0].build
	var ids: Array[String] = search.with_cards(old, search.shop.find("strong"), 1)
	equal(PcSearch.without(ids, PcSearch.ids_of(old)), ["strong"] as Array[String], "one card fits the old supply")
	ids = search.with_cards(old, search.shop.find("strong"), 2)
	equal(PcSearch.without(ids, PcSearch.ids_of(old)), ["strong", "strong", "psu_big"] as Array[String], "two cards")
	equal(search.with_cards(old, search.shop.find("strong"), 3), [] as Array[String], "the board has two slots")
	equal(search.with_cards(old, search.shop.find("gpu"), 1), [] as Array[String], "no change")


func test_a_pc_gets_more_cores_only_while_they_feed_the_cards() -> void:
	var parts: Catalog = _parts()
	for cores: int in [8, 10, 16]:
		parts.add(TestParts.make("cpu", {
			"id": "cpu_%d" % cores, "launch": "2019-01-31", "price": 80 + 10 * cores, "cores": cores}))
	var search: PcSearch = PcSearch.on("2020-03-01", parts)
	var strong: Part = search.shop.find("strong")
	var found: Array[String] = []
	for ids: Array[String] in search.pcs_with(strong, 2):
		found.append_array(ids.filter(func(id: String) -> bool: return id.begins_with("cpu")))
	equal(found, ["cpu", "cpu_8", "cpu_10"] as Array[String], "two cards need 10 cores")
	equal(search.pcs_with(strong, 1).size(), 1, "one card needs 5 cores")
	var old: PcBuild = GaragePlayer.build_of(search.pcs_with(strong, 2)[0], search.shop)
	equal(search.faster(old).size(), 2, "the PC of now has two faster processors")
	equal(search.changes(old, strong, 2).size(), 2, "the cards of now, and a processor")
	equal(PcSearch.without(search.with_cores(old, 9), PcSearch.ids_of(old)), ["cpu_10"] as Array[String], "one part")


func test_more_memory_and_drives_take_the_way_with_the_lowest_cost() -> void:
	var parts: Catalog = _parts()
	parts.add(TestParts.make("memory", {
		"id": "kit_64", "launch": "2019-01-31", "price": 300, "size_gb": 64, "sticks": 2}))
	parts.add(TestParts.make("storage", {"id": "drive_2000", "launch": "2019-01-31", "price": 150, "size_gb": 2000}))
	var search: PcSearch = PcSearch.on("2020-03-01", parts)
	var old: PcBuild = _state(1).machines[0].build
	var now: Array[String] = PcSearch.ids_of(old)
	var ids: Array[String] = search.with_size(old, "memory", 32.0, 0.6)
	equal(PcSearch.without(ids, now), ["memory"] as Array[String], "one more kit")
	ids = search.with_size(old, "memory", 48.0, 0.6)
	equal([ids.count("memory"), ids.count("kit_64")], [0, 1], "three kits need 6 slots, so the large kit replaces the old one")
	equal(search.with_size(old, "memory", 200.0, 0.6), [] as Array[String], "the board has 4 slots")
	ids = search.with_size(old, "storage", 1500.0, 0.6)
	check(ids.has("drive_2000") and not ids.has("storage"), "the old drive goes, because it brings cash")


func test_a_player_buys_the_drive_that_a_run_needs() -> void:
	var player: StylePlayer = StylePlayer.new("careful", 1, _parts(), _shop(), TestLines.three())
	player.state = _state(1)
	player._search = PcSearch.on("2020-01-01", player.state.catalog)
	var trainer: Dictionary = player._trainers()[0]
	equal(player._run_of(trainer, 0.1, 22.0, 100.0), {"machine": 1, "size": 0.1, "tokens": 22.0}, "500 GB hold 22 billion tokens")
	var run: Dictionary = player._run_of(trainer, 0.1, 23.0, 100.0)
	equal((run["parts"] as Array).count("storage"), 2, "one more drive")
	equal(player._run_of(trainer, 0.1, 23.0, 79.0), {}, "no cash for the drive")


func test_the_parts_for_a_better_run_are_useful() -> void:
	var parts: Catalog = _parts()
	parts.find("storage").specs["size_gb"] = 80.0
	parts.find("memory").specs["size_gb"] = 64.0
	parts.add(TestParts.make("storage", {"id": "drive_2000", "launch": "2019-01-31", "price": 1, "size_gb": 2000}))
	var player: StylePlayer = StylePlayer.new("careful", 1, parts, _shop(), TestLines.unlimited())
	player.state = GameState.create(parts, 1, _shop(), TestLines.unlimited())
	player._search = PcSearch.on("2020-01-01", parts)
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		player.state.inventory.append(type)
		build.place(parts.find(type))
	equal(player.state.assemble(build, "Rig"), "", "assemble")
	near(player._price_of_better_run(player._sum()), 1.0, 0.001, "the small drive holds 1 billion tokens")
	player.style.does_train = false
	equal(player._price_of_better_run(player._sum()), INF, "a player who trains nothing")


func test_the_shop_changes_on_the_day_of_a_new_card() -> void:
	var parts: Catalog = _parts()
	equal(PcSearch.on("2020-02-09", parts).cards.size(), 1, "the day before")
	equal(PcSearch.on("2020-02-10", parts).cards.size(), 2, "the day")


func _play(style: String, seed_value: int, days: int) -> StylePlayer:
	var player: StylePlayer = StylePlayer.new(style, seed_value, _parts(), _shop(), TestLines.three())
	player.state.repair_book = RepairBook.from_text("[]")
	player.play(days)
	return player


func test_each_style_plays_with_no_refused_command() -> void:
	for style: String in PlayStyle.NAMES:
		var player: StylePlayer = _play(style, 3, 120)
		equal(player.problems, PackedStringArray(), style)
		equal(player.log["days"], 120, style + ": days")
		check(player.state.machines.size() > 0, style + ": a PC")
		var sum: float = GameState.START_CASH
		for kind: String in player.log["money"]:
			sum += player.log["money"][kind]
		near(sum, player.state.cash, 0.01, style + ": the money of the log is all money")


func test_the_same_seed_gives_the_same_game() -> void:
	for style: String in ["new", "greedy"]:
		var first: String = JSON.stringify(_play(style, 7, 80).log)
		equal(JSON.stringify(_play(style, 7, 80).log), first, style)
		check(JSON.stringify(_play(style, 8, 80).log) != first, style + ": a different seed")


func test_a_player_trains_for_the_last_quality_goal() -> void:
	var player: StylePlayer = StylePlayer.new("careful", 1, _parts(), _shop(), TestLines.three())
	player.state = _state(1)
	player._search = PcSearch.on("2020-01-01", player.state.catalog)
	player.state.catalog.find("memory").specs["size_gb"] = 64.0
	player.style.horizon = 100000.0
	var run: Dictionary = player._goal_run()
	check(not run.is_empty(), "a run")
	var quality: float = ModelMath.quality(ModelMath.loss(run["size"], run["tokens"], 1.0))
	check(quality >= StylePlayer.GOAL_QUALITY, "quality %.1f" % quality)
	player.style.horizon = 0.1
	equal(player._goal_run(), {}, "no run is that short")
	player.style.horizon = 100000.0
	player.state.goals_done.append("quality_50")
	equal(player._goal_run(), {}, "the goal is done")


func test_a_new_player_finds_the_rental_with_the_mail() -> void:
	var mail_day: int = GameState.STORY_DAYS[2] - 1
	var first: int = 1000
	var last: int = 0
	for seed_value: int in 50:
		var day: int = PlayStyle.make("new", seed_value).rent_day
		first = mini(first, day)
		last = maxi(last, day)
	check(first < last, "each player waits for the mail")
	equal(last, mail_day + PlayStyle.MAIL_DAYS, "the last player")


func test_a_player_with_rentals_only_uses_no_other_income() -> void:
	var player: StylePlayer = _play("rental", 1, 100)
	check(player.log["money"]["rent"] > 0.0, "rent")
	equal(player.log["money"].get("income", 0.0), 0.0, "users")
	equal(player.log["models"], [], "models")
	var last: float = 0.0
	for day: int in range(70, 100):
		last += player.state.ledger.day_total(day, "rent")
	check(last > 0.0, "rent at the end")
	near(player.log["last_money"]["rent"], last, 0.01, "the rent of the last 30 days")


func test_a_new_part_does_not_change_a_repair_that_is_paid() -> void:
	var parts: Catalog = _parts()
	parts.add(TestParts.make("memory", {"id": "cheap", "price": 10, "launch": "2020-01-07"}))
	var job: Dictionary = {
		"id": "one", "parts": ["case", "motherboard", "cpu", "cooler", "storage", "psu"], "dead": [],
		"open": ["memory"], "min_tflops": 0, "min_vram_gb": 0, "pay": 200}
	var player: StylePlayer = StylePlayer.new("repairs", 1, parts, _shop(), TestLines.three())
	player.state.repair_book = RepairBook.from_text(JSON.stringify([job]))
	player.play(8)
	equal(player.problems, PackedStringArray(), "commands")
	equal(player.log["repairs"]["one"]["done"], 1, "repairs")
	near(player.log["repairs"]["one"]["profit"], 120.0, 0.001, "profit")


## A player who bought these parts, and has this cash.
func _with_first_parts(ids: Array[String], cash: float, more: Array[Part] = []) -> StylePlayer:
	var parts: Catalog = _parts()
	for part: Part in more:
		parts.add(part)
	var player: StylePlayer = StylePlayer.new("new", 1, parts, _shop(), TestLines.three())
	player.state.repair_book = RepairBook.from_text("[]")
	player.state.inventory = ids
	player.state.cash = cash
	return player


func test_a_new_player_sells_the_part_that_blocks_the_first_pc() -> void:
	var board: Part = TestParts.make("motherboard", {
		"id": "other_board", "socket": "LGA1200", "price": 200, "launch": "2019-01-01"})
	var ids: Array[String] = ["case", "other_board", "cpu", "cooler", "memory", "storage", "gpu", "psu"]
	var player: StylePlayer = _with_first_parts(ids, 0.0, [board])
	player.play(3)
	equal(player.problems, PackedStringArray(), "commands")
	equal(player.log["dead_end"], -1, "the old board pays for the new one")
	equal(player.log["first_pc"], 1, "the first PC")
	player = _with_first_parts(["case", "cpu", "cooler", "memory", "storage", "gpu", "psu"], 0.0)
	player.state.catalog.find("motherboard").price = 5000.0
	player.play(3)
	equal(player.log["dead_end"], 0, "no cash for a board")
	equal(player.log["first_pc"], -1, "no PC")
	# Three good parts must go, because each one and its cheap replacement bring $38.
	var cheap: Array[Part] = []
	for type: String in ["cooler", "memory", "storage"]:
		cheap.append(TestParts.make(type, {"id": "cheap_" + type, "launch": "2019-01-01", "price": 10}))
	player = _with_first_parts(["case", "cpu", "cooler", "memory", "storage", "gpu", "psu"], 0.0, cheap)
	player.state.catalog.find("motherboard").price = 100.0
	player.play(3)
	equal([player.log["dead_end"], player.log["first_pc"]], [-1, 1], "three parts pay for the board")


func test_the_shop_table_finds_the_best_card_of_each_day() -> void:
	var use: PartUse = PartUse.of(_parts(), 60)
	equal(use.days_on_sale["strong"], 20, "days on sale")
	equal(use.days_best_rent, {"gpu": 40, "strong": 20} as Dictionary[String, int], "best for the rent")
	equal(use.days_used.get("psu_big", 0), 20, "the big supply is for two strong cards")


func test_the_report_counts_games() -> void:
	equal(BalanceReport.median([3.0, 1.0, 2.0]), 2.0, "median of three")
	equal(BalanceReport.median([]), -1.0, "median of nothing")
	equal(BalanceReport.spread([5.0, 9.0], 4), "2/4, 5 (5 to 9)", "spread")
	equal(BalanceReport.spread([], 4), "0/4", "no game")
	# The file gives numbers with a fraction, as a report from JSON does.
	var logs: Array[Dictionary] = []
	for style: String in ["careful", "repairs"]:
		logs.append(JSON.parse_string(JSON.stringify(_play(style, 1, 60).log)))
	var text: String = BalanceReport.of(logs, _parts(), TestLines.three(), _shop()).text()
	check(text.begins_with("# Balance: 2 games of 60 days"), "head")
	check(text.contains("| Last 30 days: rent | 1/1, "), "the rent at the end")
	check(text.contains("| Large | 0/1 | 0/1 |"), "a line that nobody orders")
	check(text.contains("| %s (second) | 0/1 | 0/1 |" % TestLines.three().second().name), "the second line")
	check(text.contains("0 refused commands in 2 games"), "problems")
