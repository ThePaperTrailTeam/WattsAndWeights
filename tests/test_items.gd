extends TestCase

const PAST: String = "2019-01-01"
## The ids that the texts, the art, and the screens use.
const IDS: Array[String] = [
	"scheme_condiment", "scheme_teal", "scheme_contrast",
	"wall_open", "wall_brick", "wall_hill", "wall_gpu",
	"cursor_big", "cursor_screwdriver", "saver_slats", "saver_loss",
	"desk_plant", "desk_keyboard", "desk_coffee", "desk_chair", "desk_monitor",
	"prog_sell", "prog_power", "prog_news",
	"joke_memory", "joke_registry", "joke_toolbar",
	"garage_fan", "garage_vent", "garage_rackfans", "garage_ac", "garage_circuit", "garage_switch",
]
const STANDARD: Dictionary = {
	"scheme": "scheme_slat", "wallpaper": "wall_shutter", "cursor": "cursor_arrow",
	"saver": "saver_none",
}


func test_the_file_of_the_game_is_good() -> void:
	var shop: ItemCatalog = ItemCatalog.standard()
	equal(shop.errors, PackedStringArray(), "no error")
	var ids: Array[String] = []
	for item: StoreItem in shop.all():
		ids.append(item.id)
	equal(ids, IDS, "the ids")
	for value: String in Buffs.VALUES:
		var sum: float = 0.0
		for item: StoreItem in shop.all():
			sum += item.amount if item.value == value else 0.0
		check(absf(sum) <= Buffs.LIMIT, "all items together: %s %s" % [value, sum])


func test_reads_an_item() -> void:
	var shop: ItemCatalog = ItemCatalog.from_text(
			'[{"id":"a","kind":"desk","name":"A","price":12.5,"value":"room_heat","amount":-0.02},'
			+ '{"id":"b","kind":"joke","name":"B","price":0}]')
	equal(shop.errors, PackedStringArray(), "no error")
	var item: StoreItem = shop.find("a")
	equal([item.id, item.kind, item.name, item.price, item.value, item.amount],
			["a", "desk", "A", 12.5, "room_heat", -0.02], "all fields")
	equal([shop.find("b").value, shop.find("b").amount], ["", 0.0], "no buff")
	equal(shop.find("x"), null, "unknown id")


func test_a_bad_item_does_not_enter() -> void:
	var good: Dictionary = {
		"id": "a", "kind": "desk", "name": "A", "price": 5, "value": "room_heat", "amount": 0.02,
	}
	equal(ItemCatalog.from_text(JSON.stringify([good])).errors.size(), 0, "the good item")
	for change: Array in [
			["id", ""], ["id", 7], ["id", "wall_shutter"], ["kind", "hat"], ["kind", null],
			["name", ""], ["price", -1], ["price", "5"], ["value", "luck"], ["value", ""],
			["value", 5], ["amount", 0], ["amount", 0.04], ["amount", 0.001], ["amount", "x"],
			["kind", "scheme"]]:
		var bad: Dictionary = good.duplicate()
		bad[change[0]] = change[1]
		var shop: ItemCatalog = ItemCatalog.from_text(JSON.stringify([bad]))
		equal([shop.errors.size(), shop.all().size()], [1, 0], "%s = %s" % change)
	equal(ItemCatalog.from_text(JSON.stringify([good, good])).errors.size(), 1, "the same id")
	for text: String in ["", "{}", "[7]"]:
		equal(ItemCatalog.from_text(text).errors.size(), 1, "text " + text)


func test_buffs_add_up_to_a_limit() -> void:
	var items: Array[StoreItem] = []
	equal(Buffs.total(items, "user_growth"), 0.0, "no item")
	for amount: float in [0.02, 0.03, -0.01]:
		items.append(_item("user_growth", amount))
	items.append(_item("room_heat", -0.02))
	near(Buffs.total(items, "user_growth"), 0.04, 1e-9, "the sum of one value")
	near(Buffs.total(items, "room_heat"), -0.02, 1e-9, "the other value")
	equal(Buffs.total(items, "idle_watts"), 0.0, "a value with no item")
	for i: int in 9:
		items.append(_item("user_growth", 0.03))
		items.append(_item("room_heat", -0.03))
	equal(Buffs.total(items, "user_growth"), 0.10, "the upper limit")
	equal(Buffs.total(items, "room_heat"), -0.10, "the lower limit")


func test_a_new_game_has_the_standard_look() -> void:
	var s: GameState = _state()
	equal(s.items, [] as Array[String], "no item")
	equal(s.active, STANDARD, "the look")
	for value: String in Buffs.VALUES:
		equal(s.buff(value), 0.0, value)


func test_buy_an_item() -> void:
	var s: GameState = _state()
	s.cash = 100.0
	var count: Array[int] = [0]
	s.changed.connect(func() -> void: count[0] += 1)
	equal(s.item_problem("coffee"), "", "no problem")
	equal(s.buy_item("coffee"), "", "buy")
	equal(s.items, ["coffee"] as Array[String], "owned")
	equal(s.cash, 60.0, "paid")
	equal(s.ledger.day_total(0, "items"), -40.0, "the ledger")
	equal(count[0], 1, "one signal")
	near(s.buff("training_speed"), 0.02, 1e-9, "the buff")
	equal(s.orders.size(), 0, "it does not come with the parts")


func test_a_refused_purchase_changes_nothing() -> void:
	var s: GameState = _state()
	s.cash = 50.0
	s.buy_item("coffee")
	var before: Dictionary = s.to_dict()
	check(s.buy_item("coffee").contains("already"), "a second time: " + s.item_problem("coffee"))
	check(s.buy_item("chair").contains("90.00"), "too little cash: " + s.item_problem("chair"))
	check(s.buy_item("toaster") != "", "unknown")
	check(s.buy_item("scheme_slat") != "", "the standard look is not in the shop")
	equal(s.to_dict(), before, "nothing changed")


## An item for zero dollars, such as the high contrast, is there for a player with a debt too.
func test_a_free_item_needs_no_cash() -> void:
	var s: GameState = _state()
	s.cash = -20.0
	equal(s.buy_item("contrast"), "", "buy")
	equal(s.cash, -20.0, "the same cash")


func test_use_a_look() -> void:
	var s: GameState = _state()
	check(s.use_item("contrast") != "", "not owned")
	equal(s.active, STANDARD, "the same look")
	s.buy_item("contrast")
	equal(s.active, STANDARD, "a purchase does not change the look")
	equal(s.use_item("contrast"), "", "use")
	equal(s.active["scheme"], "contrast", "the new scheme")
	equal(s.active["wallpaper"], "wall_shutter", "the other looks stay")
	equal(s.use_item("scheme_slat"), "", "back")
	equal(s.active, STANDARD, "the standard look")
	s.buy_item("coffee")
	check(s.use_item("coffee") != "", "a coffee machine is not a look")
	check(s.use_item("toaster") != "", "unknown")
	equal(s.active, STANDARD, "nothing else in the list")


func test_user_growth() -> void:
	near(Market.next_users(10.0, 110.0, 0.02) - 10.0,
			(Market.next_users(10.0, 110.0) - 10.0) * 1.02, 1e-9, "the rise")
	equal(Market.next_users(110.0, 10.0, 0.02), Market.next_users(110.0, 10.0), "not the fall")
	var plain: GameState = _serving()
	var fast: GameState = _serving()
	fast.buy_item("keyboard")
	plain.step_hour()
	fast.step_hour()
	near(fast.users, plain.users * 1.02, 1e-9, "in the game")


func test_training_speed() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s)
	s.start_training(m.id, "Tiny", 0.1, 20.0)
	s.step_hour()
	near(s.find_run(m.id).done_hours, 1.0, 1e-9, "no item")
	s.buy_item("coffee")
	s.step_hour()
	near(s.find_run(m.id).done_hours, 2.02, 1e-9, "with coffee")
	near(s.training_speed(70.0), 1.02, 1e-9, "a cool machine")
	near(s.training_speed(90.0), 0.75 * 1.02, 1e-9, "a hot machine")


func test_idle_watts() -> void:
	var s: GameState = _state()
	var m: Machine = _add(s)
	var idle: float = m.watts()
	near(m.idle_watts(), idle, 1e-9, "no item")
	s.buy_item("power")
	near(m.watts(), idle * 0.97, 1e-9, "a machine from before")
	near(_add(s).watts(), idle * 0.97, 1e-9, "a new machine")
	near(s.cost_per_hour, Market.electricity(idle * 0.97 * 2.0), 1e-9, "the cost at once")
	s.start_training(m.id, "Tiny", 0.1, 20.0)
	equal(m.watts(), m.load_watts, "not at work")
	near(m.idle_watts(), idle * 0.97, 1e-9, "the idle watts of a busy machine")
	s.stop(m.id)
	equal(s.rebuild(m.id, _build(s), "New"), "", "rebuild")
	near(m.watts(), idle * 0.97, 1e-9, "after a rebuild")
	near(_again(s).power_watts(), idle * 0.97 * 2.0, 1e-9, "after a load")


func test_room_heat() -> void:
	near(RoomPower.temperature(1000.0, -0.02), 27.84, 1e-9, "1,000 W")
	near(RoomPower.temperature(0.0, -0.02), 20.0, 1e-9, "no load")
	var s: GameState = _serving()
	var watts: float = s.power_watts()
	s.buy_item("plant")
	near(s.temperature(), 20.0 + watts * 0.008 * 0.98, 1e-9, "in the game")
	near(s.temperature_at(1000.0), 27.84, 1e-9, "a question about other watts")


## The bench adds the heat of the PC itself, so it must know the plant.
func test_the_bench_knows_the_heat_of_the_room() -> void:
	var s: GameState = _state()
	s.buy_item("plant")
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		var changes: Dictionary = {"gpu": {"watts": 1000.0}, "psu": {"capacity_w": 3000.0}}
		build.place(TestParts.make(type, changes.get(type, {})))
	var warm: float = RoomPower.warming(build.load_watts(), 0.0)
	var cool: float = RoomPower.warming(build.load_watts(), s.buff("room_heat"))
	near(cool, warm * 0.98, 1e-9, "less heat")
	var small: PcBuild = _build(s)
	# In this room, the PC is a little too hot without the plant.
	var own: float = small.load_watts() * Machine.BUSY_C_PER_WATT + Machine.BUSY_C
	var room_c: float = RoomPower.HOT_C - own - RoomPower.warming(small.load_watts(), -0.01)
	equal(BenchTest.run(small, room_c).size(), 1, "too hot without the plant")
	equal(BenchTest.run(small, room_c, s.buff("room_heat")).size(), 0, "good with the plant")


func test_sell_share() -> void:
	var s: GameState = _state()
	near(s.sell_share(), 0.6, 1e-9, "no item")
	s.buy_item("sell")
	near(s.sell_share(), 0.612, 1e-9, "61.2 percent")
	s.inventory.append("gpu")
	var cash: float = s.cash
	s.sell_part("gpu")
	near(s.cash - cash, 61.2, 1e-9, "a part")
	var m: Machine = _add(s)
	cash = s.cash
	s.sell_machine(m.id)
	near(s.cash - cash, 8 * 61.2, 1e-9, "a machine")


func test_items_are_in_the_save_data() -> void:
	var s: GameState = _state()
	s.buy_item("contrast")
	s.buy_item("coffee")
	s.use_item("contrast")
	var again: GameState = _again(s)
	if again == null:
		return
	equal(again.to_dict(), s.to_dict(), "equal")
	equal(again.items, s.items, "items")
	equal(again.active, s.active, "look")
	near(again.buff("training_speed"), 0.02, 1e-9, "buff")
	equal(again.load_notice, "", "no notice")


func test_an_item_that_does_not_exist_any_more() -> void:
	var s: GameState = _state()
	s.buy_item("contrast")
	s.buy_item("coffee")
	s.buy_item("wall")
	s.use_item("wall")
	var cash: float = s.cash
	var text: String = JSON.stringify([_data("contrast", "scheme", 0.0)])
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, ItemCatalog.from_text(text))
	if again == null:
		check(false, "the save must load")
		return
	equal(again.items, ["contrast"] as Array[String], "the other item stays")
	equal(again.active, STANDARD, "the standard look")
	equal(again.cash, cash + 45.0, "the price comes back")
	equal(again.ledger.day_total(0, "items"), 0.0, "the ledger")
	equal(again.buff("training_speed"), 0.0, "no buff")
	for word: String in ["Coffee", "Wall", "45.00"]:
		check(again.load_notice.contains(word), "%s: %s" % [word, again.load_notice])
	var twice: GameState = GameState.from_dict(again.to_dict(), s.catalog, ItemCatalog.from_text(text))
	equal(twice.cash if twice else 0.0, cash + 45.0, "the money comes one time only")
	equal(twice.load_notice if twice else "", "", "no second notice")


## The player gets back the price that they paid, and not the price of today.
func test_a_new_price_does_not_change_an_owned_item() -> void:
	var s: GameState = _state()
	s.buy_item("coffee")
	var other: ItemCatalog = ItemCatalog.from_text(
			JSON.stringify([_data("coffee", "desk", 99.0, "training_speed", 0.03)]))
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, other)
	near(again.buff("training_speed"), 0.03, 1e-9, "the new amount")
	var last: GameState = GameState.from_dict(again.to_dict(), s.catalog, ItemCatalog.new())
	near(last.cash, s.cash + 40.0, 1e-9, "the old price")


func _state() -> GameState:
	var c: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		c.add(TestParts.make(type, {"launch": PAST}))
	var s: GameState = GameState.create(c, 7, ItemCatalog.from_text(JSON.stringify([
		_data("contrast", "scheme", 0.0), _data("wall", "wallpaper", 5.0),
		_data("coffee", "desk", 40.0, "training_speed", 0.02),
		_data("plant", "desk", 60.0, "room_heat", -0.02),
		_data("chair", "desk", 90.0, "training_speed", 0.01),
		_data("keyboard", "desk", 80.0, "user_growth", 0.02),
		_data("sell", "program", 70.0, "sell_share", 0.02),
		_data("power", "program", 90.0, "idle_watts", -0.03),
	])))
	equal(s.item_catalog.errors, PackedStringArray(), "the items of the test")
	return s


func _data(id: String, kind: String, price: float, value: String = "",
		amount: float = 0.0) -> Dictionary:
	return {
		"id": id, "kind": kind, "name": id.capitalize(), "price": price, "value": value,
		"amount": amount,
	}


func _item(value: String, amount: float) -> StoreItem:
	return StoreItem.from_dict(_data("x", "desk", 1.0, value, amount))


func _build(s: GameState) -> PcBuild:
	var b: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		b.place(s.catalog.find(type))
	return b


func _add(s: GameState) -> Machine:
	for type: String in PcBuild.SLOTS:
		s.inventory.append(type)
	equal(s.assemble(_build(s), "Rig"), "", "assemble")
	return s.machines.back()


## One machine serves a model, and there are no users yet.
func _serving() -> GameState:
	var s: GameState = _state()
	var model: AiModel = AiModel.new()
	model.id = 1000
	model.name = "Model"
	model.params_b = 0.1
	model.tokens_b = 2.0
	model.quality = 10.0
	s.models.append(model)
	equal(s.release(1000), "", "release")
	equal(s.serve(_add(s).id), "", "serve")
	return s


## The same game after a trip through the save data.
func _again(s: GameState) -> GameState:
	var again: GameState = GameState.from_dict(s.to_dict(), s.catalog, s.item_catalog)
	check(again != null, "the data loads")
	return again
