extends TestCase
## Tests of the store: the purchase, the reasons, the words, and the preview of a look.

const SCENE: String = "res://ui/main.tscn"
const ITEMS: String = '[{"id":"scheme_teal","kind":"scheme","name":"Teal Deal","price":10},' \
	+ '{"id":"scheme_contrast","kind":"scheme","name":"High Contrast","price":0},' \
	+ '{"id":"wall_brick","kind":"wallpaper","name":"Brick","price":5},' \
	+ '{"id":"cursor_big","kind":"cursor","name":"Big Arrow","price":5},' \
	+ '{"id":"saver_slats","kind":"saver","name":"Falling Slats","price":10},' \
	+ '{"id":"desk_plant","kind":"desk","name":"Desk plant","price":60,"value":"room_heat",' \
	+ '"amount":-0.02},{"id":"joke_memory","kind":"joke","name":"More Memory","price":4}]'

static var SAVES: String = "user://test_store_%d" % OS.get_process_id()


func _state(cash: float) -> GameState:
	var state: GameState = GameState.create(Catalog.new(), 1, ItemCatalog.from_text(ITEMS))
	state.cash = cash
	return state


func _store(state: GameState) -> StoreApp:
	var app: StoreApp = StoreApp.new()
	app.lines = {"desk_plant": {"line": "It is plastic."}}
	app.bind(state)
	return app


## The game at the store, with 100 dollars.
func _open() -> Main:
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = Catalog.new()
	main.deck = TextDeck.from_text("{}")
	main.save_folder = SAVES
	main.start()
	main.play(_state(100.0))
	main.go("computer/store")
	return main


func _close(main: Main) -> void:
	main.free()
	if DirAccess.dir_exists_absolute(SAVES):
		for file: String in DirAccess.get_files_at(SAVES):
			DirAccess.remove_absolute(SAVES.path_join(file))
		DirAccess.remove_absolute(SAVES)


func _computer(main: Main) -> ComputerScene:
	return main.scenes["computer"] as ComputerScene


func test_an_item_has_its_effect_its_price_and_the_cash_after_it() -> void:
	var state: GameState = _state(100.0)
	var app: StoreApp = _store(state)
	app.select("desk_plant")
	equal(app.effect_label.text, "Your PCs heat the garage 2 percent less.", "the effect")
	equal(app.line_label.text, "It is plastic.", "the dry line")
	equal(app.buy_button.text, "Buy for $60", "the price")
	equal(app.after_label.text, "Cash after: $40.00", "the cash after the purchase")
	check(not app.try_button.visible, "a plant has no preview")
	app.buy_button.pressed.emit()
	equal(state.items, ["desk_plant"] as Array[String], "the purchase")
	equal(state.cash, 40.0, "the cash")
	app.free()


func test_each_item_of_the_game_has_an_effect_in_words() -> void:
	for item: StoreItem in ItemCatalog.standard().all():
		var text: String = ItemWords.effect(item)
		check(text.ends_with(".") and not text.contains("%"), "%s: %s" % [item.id, text])
		var number: String = UiKit.number(absf(item.amount) * 100.0, 1)
		if item.amount != 0.0:
			check(text.contains(" %s percent " % number), "%s: %s" % [item.id, text])
		equal(text.ends_with("It has no effect on the game."),
				item.amount == 0.0 and item.id != "desk_monitor" and item.kind != "garage",
				"%s: %s" % [item.id, text])
	for kind: String in ItemCatalog.KINDS:
		check(ItemWords.KINDS.has(kind), "a word for %s" % kind)


func test_a_garage_item_says_what_it_does() -> void:
	var data: Dictionary = {"id": "ac", "kind": "garage", "name": "Cooler", "price": 5,
		"room_cut": 0.5, "machine_cut": 0.35, "watts": 1900, "limit_w": 3680}
	equal(ItemWords.effect(StoreItem.from_dict(data)),
			"Your PCs heat the garage 50 percent less. Each PC heats itself 35 percent less. "
			+ "The breaker holds 3,680 W more. It draws 1,900 W.", "all values")


## A store with an air conditioner and a second circuit, and one PC that works.
func _garage_store(card_watts: float) -> StoreApp:
	var state: GameState = GameState.create(Catalog.new(), 1, ItemCatalog.from_text(
			'[{"id":"ac","kind":"garage","name":"Cooler","price":50,"room_cut":0.5,"watts":900},'
			+ '{"id":"circuit","kind":"garage","name":"Circuit","price":80,"limit_w":3680},'
			+ '{"id":"desk_plant","kind":"desk","name":"Plant","price":6}]'))
	state.cash = 1000.0
	var build: PcBuild = PcBuild.new()
	for type: String in PcBuild.SLOTS:
		build.place(TestParts.make(type, {"watts": card_watts} if type == "gpu" else (
				{"capacity_w": 9000} if type == "psu" else {})))
	var machine: Machine = Machine.new()
	machine.id = state._take_id()
	machine.name = "Rig 1"
	machine.build = build
	machine.job = Machine.Job.RENT
	state.machines.append(machine)
	return _store(state)


func test_the_garage_tab_shows_what_an_item_changes() -> void:
	var app: StoreApp = _garage_store(1000.0)
	app.tabs.current_tab = StoreApp.TABS.keys().find("Garage")
	equal(app.list.ids(), ["ac", "circuit"] as Array[String], "the garage items")
	app.select("ac")
	var state: GameState = app._state
	var now: Dictionary = state.equipment_preview("")
	var then: Dictionary = state.equipment_preview("ac")
	check(then["hottest_c"] < now["hottest_c"], "the PC gets cooler")
	equal(app.facts_label.text, "Hottest PC: %d °C now, %d °C with it\nPower: %s W now, %s W with it\nBreaker limit: 3,680 W" % [
		roundi(now["hottest_c"]), roundi(then["hottest_c"]), UiKit.count(roundi(now["watts"])),
		UiKit.count(roundi(then["watts"]))], "the facts")
	app.select("circuit")
	check(app.facts_label.text.ends_with("Breaker limit: 3,680 W now, 7,360 W with it"),
			app.facts_label.text)
	app.buy()
	check(app.facts_label.text.ends_with("Breaker limit: 7,360 W"), app.facts_label.text)
	state.machines.clear()
	app.refresh()
	check(app.facts_label.text.begins_with("Power: "), "no PC: " + app.facts_label.text)
	app.tabs.current_tab = 0
	app.select("desk_plant")
	check(not app.facts_label.visible, "a plant has no such facts")
	app.free()


func test_the_store_warns_before_a_purchase_that_trips_the_breaker() -> void:
	var app: StoreApp = _garage_store(2900.0)
	var state: GameState = app._state
	var questions: Array[String] = []
	var answers: Array[Callable] = []
	app.asked.connect(func(_head: String, text: String, _buttons: PackedStringArray,
			answer: Callable) -> void:
		questions.append(text)
		answers.append(answer))
	app.select("ac")
	check(state.power_watts() < 3680.0, "the breaker holds now")
	check(app.trip_label.visible and app.trip_label.text.contains("the limit is 3,680 W"),
			app.trip_label.text)
	app.buy_button.pressed.emit()
	equal(state.items.size(), 0, "nothing is bought before the answer")
	check(questions[0].contains("trips the breaker"), questions[0])
	answers[0].call(1)
	equal(state.items.size(), 0, "Cancel")
	app.select("circuit")
	check(not app.trip_label.visible, "a circuit has no warning")
	app.buy_button.pressed.emit()
	equal(state.items, ["circuit"] as Array[String], "it needs no answer")
	app.select("ac")
	check(not app.trip_label.visible, "the second circuit holds it")
	app.buy_button.pressed.emit()
	equal(state.items.size(), 2, "both are there")
	equal(questions.size(), 1, "one question")
	app.free()


func test_a_second_purchase_has_a_reason() -> void:
	var state: GameState = _state(100.0)
	var app: StoreApp = _store(state)
	app.select("desk_plant")
	app.buy()
	check(app.buy_button.disabled, "the button is off")
	check(app.reason_label.visible, "the reason shows")
	equal(app.reason_label.text, "You already own Desk plant.", "the reason")
	equal(app.list.rows[app.list.index_of("desk_plant")].cells[2], "Yours", "the list")
	app.buy()
	equal(state.cash, 40.0, "nothing is paid two times")
	app.free()


func test_a_price_that_is_too_high_has_a_reason() -> void:
	var state: GameState = _state(3.0)
	var app: StoreApp = _store(state)
	app.select("desk_plant")
	check(app.buy_button.disabled, "the button is off")
	equal(app.reason_label.text, "Desk plant costs $60.00. You need $57.00 more.", "the reason")
	state.cash = -20.0
	app.refresh()
	equal(app.reason_label.text, "Desk plant costs $60.00. You need $80.00 more.", "with a debt")
	app.select("scheme_contrast")
	check(not app.buy_button.disabled, "a free item needs no cash")
	equal(app.buy_button.text, "Get it for free", "the button")
	app.free()


func test_a_look_is_active_after_the_purchase() -> void:
	var state: GameState = _state(100.0)
	var app: StoreApp = _store(state)
	app.select("wall_brick")
	app.buy()
	equal(state.active["wallpaper"], "wall_brick", "the desktop has it")
	app.free()


func test_two_clicks_on_a_row_ask_first() -> void:
	var state: GameState = _state(100.0)
	var app: StoreApp = _store(state)
	var answers: Array[Callable] = []
	app.asked.connect(func(_head: String, _text: String, _buttons: PackedStringArray,
			on_answer: Callable) -> void: answers.append(on_answer))
	app.list.activated.emit("joke_memory")
	equal(answers.size(), 1, "one question")
	equal(state.items.size(), 0, "nothing is bought yet")
	answers[0].call(-1)
	equal(state.items.size(), 0, "a closed question buys nothing")
	answers[0].call(0)
	equal(state.items, ["joke_memory"] as Array[String], "the answer buys it")
	app.free()


func test_a_preview_shows_on_the_desktop_and_not_in_the_state() -> void:
	var main: Main = _open()
	var computer: ComputerScene = _computer(main)
	var before: String = JSON.stringify(main.state.to_dict())
	for id: String in ["wall_brick", "scheme_teal", "cursor_big", "saver_slats"]:
		computer.store.select(id)
		computer.store.try_button.pressed.emit()
		main.state.changed.emit()
		main.advance(0.0)
		var shown: Array[String] = [computer.desktop.wallpaper.id, computer.desktop.scheme.id,
			computer.cursor_id, computer.desktop.saver.id]
		check(shown.has(id), "%s shows: %s" % [id, shown])
		equal(JSON.stringify(main.state.to_dict()), before, "the state has no %s" % id)
	check(computer.desktop.saver.is_on, "the saver runs at once")
	equal(computer.desktop.wallpaper.id, "wall_shutter", "a different item ends the preview")
	computer.store.select("wall_brick")
	computer.store.try_look()
	equal(main.save_now(), "", "a save")
	check(not FileAccess.get_file_as_string(SAVES.path_join(SaveStore.FILE)).contains("wall_brick"),
			"the save has no preview")
	_close(main)


func test_a_preview_ends() -> void:
	var main: Main = _open()
	var computer: ComputerScene = _computer(main)
	var desktop: OsDesktop = computer.desktop
	var ends: Dictionary[String, Callable] = {
		"the button": func() -> void: computer.store.try_look(),
		"a different item": func() -> void: computer.store.select("desk_plant"),
		"the store closes": func() -> void: desktop.close_app("store"),
		"the store is on the task bar": func() -> void: desktop.minimize_app("store"),
		"a different scene": func() -> void: main.show_scene("rack"),
		"a trip": func() -> void:
			main.state.breaker_on = false
			main.state.changed.emit()
			main.advance(0.0),
		"a new game": func() -> void: main.play(_state(100.0)),
	}
	for what: String in ends:
		main.state.breaker_on = true
		main.state.changed.emit()
		main.advance(0.0)
		main.go("computer/store")
		computer.store.select("scheme_teal")
		computer.store.try_look()
		equal(desktop.scheme.id, "scheme_teal", "the preview before: %s" % what)
		ends[what].call()
		equal(computer.store.tried, "", what)
		equal(desktop.scheme.id, "scheme_slat", "the old colors after: %s" % what)
	_close(main)


func test_the_preview_of_a_saver_ends_with_the_saver() -> void:
	var main: Main = _open()
	var computer: ComputerScene = _computer(main)
	computer.store.select("saver_slats")
	computer.store.try_look()
	check(computer.desktop.saver.is_on, "it runs")
	computer.desktop.saver.stop()
	equal(computer.store.tried, "", "the preview is over")
	equal(computer.desktop.saver.id, "saver_none", "the player has no saver")
	_close(main)
