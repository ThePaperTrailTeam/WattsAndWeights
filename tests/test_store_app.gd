extends TestCase
## Tests of the store: the purchase, the reasons, the words.

const ITEMS: String = '[{"id":"scheme_teal","kind":"scheme","name":"Teal Deal","price":10},' \
	+ '{"id":"scheme_contrast","kind":"scheme","name":"High Contrast","price":0},' \
	+ '{"id":"wall_brick","kind":"wallpaper","name":"Brick","price":5},' \
	+ '{"id":"cursor_big","kind":"cursor","name":"Big Arrow","price":5},' \
	+ '{"id":"saver_slats","kind":"saver","name":"Falling Slats","price":10},' \
	+ '{"id":"desk_plant","kind":"desk","name":"Desk plant","price":60,"value":"room_heat",' \
	+ '"amount":-0.02},{"id":"joke_memory","kind":"joke","name":"More Memory","price":4}]'


func _state(cash: float) -> GameState:
	var state: GameState = GameState.create(Catalog.new(), 1, ItemCatalog.from_text(ITEMS))
	state.cash = cash
	return state


func _store(state: GameState) -> StoreApp:
	var app: StoreApp = StoreApp.new()
	app.lines = {"desk_plant": {"line": "It is plastic."}}
	app.bind(state)
	return app





func test_an_item_has_its_effect_its_price_and_the_cash_after_it() -> void:
	var state: GameState = _state(100.0)
	var app: StoreApp = _store(state)
	app.select("desk_plant")
	equal(app.effect_label.text, "Your PCs heat the garage 2 percent less.", "the effect")
	equal(app.line_label.text, "It is plastic.", "the dry line")
	equal(app.buy_button.text, "Buy for $60", "the price")
	equal(app.after_label.text, "Cash after: $40.00", "the cash after the purchase")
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
	for kind: String in ItemCatalog.KINDS:
		check(ItemWords.KINDS.has(kind), "a word for %s" % kind)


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
	check(app.buy_button.disabled and app.reason_label.text.contains("3.00 dollars"), app.reason_label.text)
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
