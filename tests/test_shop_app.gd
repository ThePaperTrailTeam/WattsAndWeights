extends TestCase
## Tests of Parts Barn and the inventory.

const PAST: String = "2019-01-31"
const COUNT: int = 230
## One frame at 60 pictures in each second.
const FRAME_MS: float = 16.0

var _answers: Array[Callable] = []
var _questions: Array[String] = []
var _draft: PcBuild
var _on_bench: Dictionary[String, int] = {}


func _state(more: Array[Part] = []) -> GameState:
	var catalog: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		catalog.add(TestParts.make(type, {"launch": PAST}))
	for part: Part in more:
		catalog.add(part)
	equal(catalog.errors.size(), 0, ", ".join(catalog.errors))
	return GameState.create(catalog, 1)


func _part(type: String, id: String, changes: Dictionary = {}) -> Part:
	var values: Dictionary = {"id": id, "name": id, "launch": PAST}
	values.merge(changes, true)
	return TestParts.make(type, values)


func _join(app: OsApp) -> void:
	_draft = PcBuild.new()
	_on_bench.clear()
	_answers.clear()
	_questions.clear()
	app.set("on_bench", func(id: String) -> int: return _on_bench.get(id, 0))
	app.set("draft", func() -> PcBuild: return PartPicks.copy_of(_draft))
	app.set("draft_name", func() -> String: return "Rig 2")
	app.asked.connect(func(_head: String, text: String, _buttons: PackedStringArray,
			answer: Callable) -> void:
		_questions.append(text)
		_answers.append(answer))


func _shop(state: GameState) -> ShopApp:
	var shop: ShopApp = ShopApp.new()
	_join(shop)
	shop.size = Vector2(850.0, 430.0)
	shop.list.size = Vector2(560.0, 300.0)
	shop.bind(state)
	return shop


func _key(code: Key, is_ctrl: bool = false) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.ctrl_pressed = is_ctrl
	return event


# ---------------------------------------------------------------- the list

func test_tabs_show_one_type() -> void:
	var shop: ShopApp = _shop(_state([_part("gpu", "cheap", {"price": 50})]))
	equal(shop.shown_ids().size(), 9, "all parts")
	shop.open("gpu")
	equal(shop.shown_ids(), ["cheap", "gpu"] as Array[String], "cards, the cheap one first")
	check(shop.is_at("gpu") and not shop.is_at(""), "the topic")
	equal(shop.list.selected, "cheap", "the first one is selected")
	equal(shop.count_label.text, "2 parts", "the number")
	shop.tabs.tab_changed.emit(0)
	equal(shop.type, "", "the tab with all parts")
	shop.open("nothing")
	equal(shop.type, "", "an unknown type shows all")
	shop.free()


func test_search_looks_at_names_makers_and_values() -> void:
	var shop: ShopApp = _shop(_state([
		_part("gpu", "a", {"name": "GeForce GTX 1080 Ti", "maker": "NVIDIA", "vram_gb": 11}),
		_part("gpu", "b", {"name": "GeForce GTX 1060", "maker": "NVIDIA"}),
	]))
	for pair: Array in [["1080", ["a"]], ["nvidia 1060", ["b"]], ["11 gb", ["a"]], ["zzz", []],
			["NVIDIA", ["b", "a"]]]:
		shop.search.text = pair[0]
		shop.search.text_changed.emit(pair[0])
		var ids: Array[String] = shop.shown_ids()
		ids.sort()
		var want: Array[String] = []
		want.assign(pair[1])
		want.sort()
		equal(ids, want, "the search for '%s'" % pair[0])
	check(shop.go_back(), "Esc clears the search first")
	equal(shop.shown_ids().size(), 10, "all parts again")
	check(shop.use_key(_key(KEY_F, true)), "Ctrl+F goes to the search")
	check(not shop.use_key(_key(KEY_F)), "F alone does nothing")
	shop.free()


func test_each_head_sorts_the_list() -> void:
	var shop: ShopApp = _shop(_state([
		_part("gpu", "b", {"name": "RTX 900", "price": 70, "vram_gb": 24}),
		_part("gpu", "c", {"name": "RTX 1000", "price": 60, "vram_gb": 8}),
	]))
	shop.show_type("gpu")
	equal(shop.shown_ids(), ["c", "b", "gpu"] as Array[String], "the price at the start")
	shop.sort_by(0)
	equal(shop.shown_ids(), ["b", "c", "gpu"] as Array[String], "900 comes before 1000")
	shop.sort_by(0)
	equal(shop.shown_ids(), ["gpu", "c", "b"] as Array[String], "the other way")
	shop.sort_by(1)
	equal(shop.shown_ids(), ["gpu", "c", "b"] as Array[String], "the memory of the card")
	shop.sort_by(2)
	equal(shop.shown_ids(), ["c", "b", "gpu"] as Array[String], "the price")
	equal(shop.list.sort_column, 2, "the head has the arrow")
	shop.free()


func test_the_filter_shows_parts_that_fit_the_blueprint() -> void:
	var state: GameState = _state([
		_part("cpu", "blue", {"socket": "LGA1200"}), _part("memory", "old", {"ddr": 3}),
		_part("gpu", "long", {"length_mm": 900}), _part("case", "small", {"forms": ["ITX"]}),
	])
	var shop: ShopApp = _shop(state)
	check(shop.fits_box.disabled, "an empty blueprint has no filter")
	check(shop.fits_box.tooltip_text.contains("empty"), "it says why")
	_draft.place(state.catalog.find("case"))
	_draft.place(state.catalog.find("motherboard"))
	shop.refresh()
	check(not shop.fits_box.disabled and shop.fits_box.text.contains("Rig 2"), shop.fits_box.text)
	shop.fits_box.button_pressed = true
	for id: String in ["blue", "old", "long", "small"]:
		check(not shop.shown_ids().has(id), "%s does not fit" % id)
	equal(shop.shown_ids().size(), 8, "each other part fits")
	shop.fits_box.button_pressed = false
	for id: String in ["blue", "old", "long", "small"]:
		shop.select(id)
		equal(shop.fit_label.text, _draft_issue(state.catalog.find(id)), "the reason of the build")
		check(shop.fit_label.visible and not shop.buy_button.disabled, "the player can still buy it")
	shop.select("cpu")
	check(not shop.fit_label.visible, "a part that fits has no reason")
	shop.fits_box.button_pressed = true
	_draft = PcBuild.new()
	shop.refresh()
	check(not shop.fits_box.button_pressed, "the filter goes off with an empty blueprint")
	equal(shop.shown_ids().size(), 12, "all parts show")
	shop.free()


func _draft_issue(part: Part) -> String:
	return PartPicks.copy_of(_draft).place(part).message


func test_the_filter_for_the_cash() -> void:
	var state: GameState = _state([
		_part("gpu", "dear", {"price": 5000}), _part("gpu", "late", {"launch": "2022-05-01"})])
	var shop: ShopApp = _shop(state)
	shop.show_type("gpu")
	shop.pay_box.button_pressed = true
	equal(shop.shown_ids(), ["gpu"] as Array[String], "no dear part and no part of the future")
	state.cash = 9000.0
	shop.refresh()
	equal(shop.shown_ids(), ["gpu", "dear"] as Array[String], "the list follows the cash")
	state.hour = 24 * 900
	shop.refresh()
	check(shop.shown_ids().has("late"), "and the date")
	shop.free()


func test_the_selected_part_has_its_values() -> void:
	var state: GameState = _state()
	var shop: ShopApp = _shop(state)
	shop.select("gpu")
	equal(shop.name_label.text, "Test gpu", "the name")
	equal(shop.buy_button.text, "Buy for $100", "the price")
	equal(shop.after_label.text, "Cash after: $900.00", "the cash")
	var texts: String = ""
	for label: Node in shop._facts.find_children("*", "Label", true, false):
		texts += (label as Label).text + "\n"
	for fact: PartFacts.Fact in PartFacts.all(state.catalog.find("gpu")):
		check(texts.contains(fact.value), "%s: %s" % [fact.name, fact.value])
	shop.buy()
	equal(state.ordered_count("gpu"), 1, "one card")
	check(shop.message_label.text.contains("today, 08:00"), shop.message_label.text)
	equal(shop.owned_label.text, "1 on the way", "the number")
	while not state.orders.is_empty():
		state.step_hour()
	shop.refresh()
	check(not shop.message_label.text.contains("ordered"), "the message ends with the delivery")
	shop.free()


# ---------------------------------------------------------------- the keyboard

func test_the_keys_move_in_the_list() -> void:
	var state: GameState = _state()
	var shop: ShopApp = _shop(state)
	shop.list.move(1)
	equal(shop.list.selected, shop.shown_ids()[1], "down")
	equal(shop.name_label.text, state.catalog.find(shop.shown_ids()[1]).name, "the side follows")
	shop.list.move(-5)
	equal(shop.list.selected, shop.shown_ids()[0], "not above the first row")
	shop.list.move(100)
	equal(shop.list.selected, shop.shown_ids()[-1], "not below the last row")
	shop.free()


func test_return_asks_only_for_a_large_purchase() -> void:
	var state: GameState = _state([_part("gpu", "dear", {"price": 600})])
	var shop: ShopApp = _shop(state)
	shop.list.activated.emit("gpu")
	equal(state.ordered_count("gpu"), 1, "100 of 1,000 dollars needs no question")
	shop.list.activated.emit("dear")
	equal(state.ordered_count("dear"), 0, "600 of 900 dollars needs one")
	check(_questions[0].contains("$600") and _questions[0].contains("$300.00"), _questions[0])
	_answers[0].call(-1)
	equal(state.ordered_count("dear"), 0, "Esc buys nothing")
	shop.list.activated.emit("dear")
	_answers[1].call(0)
	equal(state.ordered_count("dear"), 1, "yes buys it")
	shop.list.activated.emit("dear")
	equal(_questions.size(), 2, "a purchase that is not possible has no question")
	check(shop.message_label.text.contains("costs"), shop.message_label.text)
	shop.free()


# ---------------------------------------------------------------- many parts

func _many() -> GameState:
	var more: Array[Part] = []
	for number: int in COUNT - PcBuild.SLOTS.size():
		var type: String = PcBuild.SLOTS[number % 8]
		var changes: Dictionary = {"name": "%s model %d" % [type, number * 37 % 1000],
			"price": 20 + number * 53 % 700}
		if type in ["cpu", "motherboard"] and number % 3 == 0:
			changes["socket"] = "LGA%d" % (number % 4)
		elif type == "cooler" and number % 3 != 0:
			changes["sockets"] = ["AM4", "LGA0", "LGA1", "LGA2", "LGA3"]
		elif type in ["memory"] and number % 2 == 0:
			changes["ddr"] = 5
		elif type == "psu":
			changes["capacity_w"] = 200 + number * 5
		more.append(_part(type, "p%d" % number, changes))
	return _state(more)


## The middle time of nine tries in milliseconds, so that a busy computer does not matter.
func _time(what: String, action: Callable) -> void:
	var times: Array[float] = []
	for number: int in 9:
		var start: int = Time.get_ticks_usec()
		action.call()
		times.append(float(Time.get_ticks_usec() - start) / 1000.0)
	times.sort()
	print("shop with %d parts, %s: %.2f ms" % [COUNT, what, times[4]])
	check(times[4] < FRAME_MS, "%s takes %.1f ms" % [what, times[4]])


func test_230_parts_are_fast() -> void:
	var state: GameState = _many()
	state.cash = 100000.0
	var shop: ShopApp = _shop(state)
	_draft.place(state.catalog.find("case"))
	_draft.place(state.catalog.find("motherboard"))
	equal(shop.shown_ids().size(), COUNT, "all parts")
	_time("open", func() -> void: shop.open(""))
	_time("tab", func() -> void: shop.show_type("gpu" if shop.type != "gpu" else ""))
	shop.show_type("")
	_time("search", func() -> void:
		shop.search.text = "model 1" if shop.search.text.is_empty() else ""
		shop.search.text_changed.emit(shop.search.text))
	shop.search.text = ""
	_time("filter that fits", func() -> void:
		shop._draft_key = "?"
		shop.refresh()
		shop.fits_box.button_pressed = not shop.fits_box.button_pressed)
	_time("filter for the cash", func() -> void:
		shop.pay_box.button_pressed = not shop.pay_box.button_pressed)
	for column: int in 3:
		_time("sort by column %d" % column, func() -> void: shop.sort_by(column))
	_time("a frame with new cash", func() -> void:
		state.cash += 0.37
		shop.refresh())
	shop.free()


# ---------------------------------------------------------------- the inventory

func _inventory(state: GameState) -> InventoryApp:
	var app: InventoryApp = InventoryApp.new()
	_join(app)
	app.list.size = Vector2(560.0, 300.0)
	app.bind(state)
	return app


func test_the_inventory_has_each_part_and_its_state() -> void:
	var state: GameState = _state()
	for type: String in PcBuild.SLOTS:
		state.inventory.append(type)
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		build.place(state.catalog.find(type))
	equal(state.assemble(build, "Kevin's PC"), "", "a PC")
	state.inventory.append_array(["gpu", "gpu", "cpu"])
	state.buy("psu")
	var app: InventoryApp = _inventory(state)
	_on_bench["cpu"] = 1
	app.refresh()
	var places: Dictionary[String, int] = {}
	for line: InventoryApp.Line in app.shown():
		places[line.place] = places.get(line.place, 0) + line.count
	equal(places, {"Free": 2, "On the blueprint": 1, "On the way": 1, "In Kevin's PC": 8}
			as Dictionary[String, int], "the states")
	check(app.sum_label.text.contains("12 parts") and app.sum_label.text.contains("$1,200"),
			app.sum_label.text)
	app.free()


func test_a_sale_needs_an_answer() -> void:
	var state: GameState = _state()
	state.inventory.append_array(["gpu", "gpu"])
	var app: InventoryApp = _inventory(state)
	app.select("free/gpu")
	app.act()
	check(_questions[0].contains("$60.00"), _questions[0])
	_answers[0].call(1)
	equal(state.inventory.size(), 2, "no sale")
	app.act()
	_on_bench["gpu"] = 2
	_answers[1].call(0)
	equal(state.inventory.size(), 2, "a part that went to the blueprint stays")
	_on_bench.clear()
	app.act()
	_answers[2].call(0)
	equal(state.inventory.size(), 1, "one is sold")
	equal(state.cash, 1060.0, "the money")
	app.free()


func test_a_part_in_a_pc_leads_to_the_workshop() -> void:
	var state: GameState = _state()
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		state.inventory.append(type)
		build.place(state.catalog.find(type))
	state.assemble(build, "Rig 1")
	var id: int = state.machines[0].id
	var app: InventoryApp = _inventory(state)
	var paths: Array[String] = []
	app.go_wanted.connect(func(path: String) -> void: paths.append(path))
	app.select("%d/gpu" % id)
	app.action_button.pressed.emit()
	equal(paths, ["workshop/%d" % id] as Array[String], "the way")
	state.start_training(id, "Kevin", 0.1, 1.0)
	app.refresh()
	check(app.action_button.disabled, "a PC at work stays closed")
	check(app.note_label.text.contains("Stop"), app.note_label.text)
	app.free()
