extends TestCase
## Plays the real parts, items, and repairs with simple strategies and no screen. This is the one
## test that asks the data a question, because the pace of the game is a property of the data. If
## it fails after a change of a price, the pace changed, and a person must look at the numbers.

const DAYS: int = 500


func test_the_second_pc_comes_soon_with_repairs() -> void:
	var days: PackedInt32Array = PackedInt32Array()
	for seed_value: int in range(1, 11):
		var player: GaragePlayer = GaragePlayer.new(seed_value, true, true)
		player.play(60)
		equal(player.problems, PackedStringArray(), "seed %d: the strategy" % seed_value)
		days.append(player.second_pc_day)
		check(player.second_pc_day >= 30 and player.second_pc_day <= 45,
				"seed %d: the second PC on day %d" % [seed_value, player.second_pc_day])
	print("pacing: the second PC with repairs on day %s" % [days])


func test_the_second_pc_comes_later_with_no_repair() -> void:
	var player: GaragePlayer = GaragePlayer.new(1, false, false)
	player.play(100)
	check(player.second_pc_day >= 0 and player.second_pc_day < 80,
			"the second PC on day %d" % player.second_pc_day)
	print("pacing: the second PC with no repair and no rental on day %d" % player.second_pc_day)


func test_the_last_goal_comes_before_day_500() -> void:
	var player: GaragePlayer = GaragePlayer.new(1, true, true)
	player.play(DAYS, "day_200")
	equal(player.problems, PackedStringArray(), "the strategy")
	check(player.goal_days.has("day_200"), "%.0f dollars each day on day %d" % [
		player.state.daily_profit(), player.state.hour / 24])
	print("pacing: goals ", player.goal_days)
	check(not player.line_days.is_empty() and player.line_days.values().min() > player.goal_days["second_pc"],
			"the first line is no limit before the second PC: %s" % [player.line_days])
	print("pacing: internet ", player.line_days)


## PCs 3 to 8 rent out, and so do the first two. The price has the equipment that comes with a PC.
func test_a_pc_that_rents_out_pays_back() -> void:
	var s: GameState = GameState.create(Catalog.load_dir("res://data/parts"), 1)
	s.cash = 1e6
	var shop: Catalog = GaragePlayer.on_sale(s.catalog, s.iso_date())
	var pc: Array[String] = GaragePlayer.best_pc(shop)
	for i: int in 2:
		_add_renting(s, GaragePlayer.cheapest_pc(shop))
	var text: PackedStringArray = PackedStringArray()
	for number: int in range(3, 9):
		var before: float = GaragePlayer.net_per_day(s)
		var cost: float = 0.0
		var bought: PackedStringArray = PackedStringArray()
		if GaragePlayer.needs_circuit(s, pc):
			bought.append("garage_circuit")
			equal(s.buy_item("garage_circuit"), "", "buy")
		_add_renting(s, pc)
		for id: String in GaragePlayer.useful_equipment(s):
			equal(s.buy_item(id), "", "buy")
			bought.append(id)
		for id: String in bought:
			cost += s.item_catalog.find(id).price
		var gain: float = GaragePlayer.net_per_day(s) - before
		var days: float = (GaragePlayer.price_of(pc, s.catalog) + cost) / gain
		check(gain > 0.0 and days <= 90.0, "PC %d pays back in %.0f days" % [number, days])
		text.append("PC %d: %.0f days with %s" % [number, days, bought])
		check(s.power_watts() <= s.power_limit(), "PC %d does not trip the breaker" % number)
	print("pacing: payback ", ", ".join(text), ", %.0f dollars each day" % GaragePlayer.net_per_day(s))


func _add_renting(s: GameState, pc: Array[String]) -> void:
	s.inventory.append_array(pc)
	equal(s.assemble(GaragePlayer.build_of(pc, s.catalog), "Rig"), "", "assemble")
	equal(s.rent_out(s.machines[-1].id), "", "rent out")
