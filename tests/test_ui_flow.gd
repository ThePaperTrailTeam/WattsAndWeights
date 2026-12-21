extends TestCase
## Tests of the screens with no window. The runner has no tree, so a test calls `start` and
## `advance` of the main scene itself. Each test uses its own parts and its own save folder.

const SCENE: String = "res://ui/main.tscn"
const SAVES: String = "user://test_ui_flow"
const TEXTS: String = '{"breaker_tripped":{"fact":"It tripped.","dry":["Dark."],"absurd":["Mice."]},"cash_negative":{"fact":"No money.","dry":["Oh."],"absurd":["Moths."]}}'

## The order in which a person builds a PC.
const ORDER: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "gpu",
]


## The main scene with one test part of each type and no file from the player.
func _open(extra: Array[Part] = []) -> Main:
	var catalog: Catalog = Catalog.new()
	for type: String in ORDER:
		catalog.add(TestParts.make(type, {"launch": "2019-01-31"}))
	for part: Part in extra:
		catalog.add(part)
	equal(catalog.errors.size(), 0, "the test parts are valid: %s" % ", ".join(catalog.errors))
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = catalog
	main.deck = TextDeck.from_text(TEXTS)
	main.save_folder = SAVES
	main.start()
	return main


## Puts a machine in the garage with no screen. The card can use many watts.
func _add_machine(main: Main, card_watts: float) -> Machine:
	var build: PcBuild = PcBuild.new()
	for type: String in ORDER:
		var changes: Dictionary = {}
		if type == "gpu":
			changes = {"watts": card_watts}
		elif type == "psu":
			changes = {"capacity_w": 9000}
		build.place(TestParts.make(type, changes))
	var machine: Machine = Machine.new()
	machine.id = main.state.machines.size() + 90
	machine.name = "Test rig"
	machine.build = build
	main.state.machines.append(machine)
	return machine


func _key(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event


# ---------------------------------------------------------------- time and the top bar

func test_time_moves_the_simulation() -> void:
	var main: Main = _open()
	for frame: int in 40:
		main.advance(0.25)
	check(absi(main.state.hour - 24) <= 1, "ten seconds at 1x are one day")
	var hour: int = main.state.hour
	main.clock.select(0)
	main.advance(0.25)
	equal(main.state.hour, hour, "a pause stops the time")
	main.free()


func test_keys_select_a_speed() -> void:
	var main: Main = _open()
	check(main.handle_key(_key(KEY_4), false), "the game uses the key 4")
	equal(main.clock.speed(), 10.0, "key 4")
	main.handle_key(_key(KEY_EQUAL), false)
	equal(main.clock.speed(), 30.0, "plus")
	main.handle_key(_key(KEY_MINUS), false)
	equal(main.clock.speed(), 10.0, "minus")
	main.handle_key(_key(KEY_SPACE), false)
	equal(main.clock.speed(), 0.0, "Space pauses")
	main.handle_key(_key(KEY_SPACE), false)
	equal(main.clock.speed(), 10.0, "Space continues")
	for step: int in 9:
		main.handle_key(_key(KEY_MINUS), false)
	equal(main.clock.speed(), 0.5, "minus does not pause")
	main.free()


func test_keys_do_nothing_while_the_player_writes() -> void:
	var main: Main = _open()
	check(not main.handle_key(_key(KEY_SPACE), true), "Space goes to the text field")
	equal(main.clock.speed(), 1.0, "the speed does not change")
	main.free()


func test_speed_buttons_select_a_speed() -> void:
	var main: Main = _open()
	equal(main.top_bar.speed_buttons.size(), SimClock.SPEEDS.size(), "one button for each speed")
	main.top_bar.speed_buttons[5].pressed.emit()
	equal(main.clock.speed(), 30.0, "the button for 30x")
	check(main.top_bar.speed_buttons[5].button_pressed, "the button shows the speed")
	main.free()


func test_top_bar_shows_the_state() -> void:
	var main: Main = _open()
	_add_machine(main, 100.0)
	main.state.cash = -12.5
	main.state.changed.emit()
	main.advance(0.0)
	# The cash moves to its new value. After ten seconds it is there.
	main.top_bar._process(10.0)
	equal(main.top_bar.cash_label.text, "-$12.50", "cash")
	equal(main.top_bar.cash_label.get_theme_color("font_color"), Palette.BAD, "red below zero")
	check(main.top_bar.power_label.text.contains("3,680"), "the limit of the breaker")
	equal(main.top_bar.date_label.text, "1 Jan 2020", "date")
	for label: Label in [
			main.top_bar.cash_label, main.top_bar.rate_label, main.top_bar.power_label,
			main.top_bar.heat_label, main.top_bar.date_label]:
		check(not label.tooltip_text.is_empty(), "%s has a tooltip" % label.text)
	main.free()


# ---------------------------------------------------------------- events

func test_breaker_trip_pauses_and_the_next_start_is_slow() -> void:
	var main: Main = _open()
	var machine: Machine = _add_machine(main, 4000.0)
	machine.job = Machine.Job.SERVE
	main.clock.select(6)
	main.advance(0.25)
	check(not main.state.breaker_on, "the breaker tripped")
	equal(main.clock.speed(), 0.0, "the game is paused")
	equal(main.state.hour, 1, "no hour comes after the trip")
	main.clock.toggle_pause()
	equal(main.clock.speed(), 1.0, "the game continues at 1x")
	check(not main.state.text_memory.is_empty(), "the state keeps the memory of the texts")
	main.free()


func test_important_event_returns_to_normal_speed() -> void:
	var main: Main = _open()
	_add_machine(main, 100.0)
	main.state.cash = 0.0001
	main.clock.select(5)
	main.advance(0.25)
	check(main.state.cash < 0.0, "the electricity makes the cash negative")
	equal(main.clock.speed(), 1.0, "the speed is 1x")
	main.free()


func test_texts_do_not_change_the_simulation() -> void:
	var main: Main = _open()
	var before: int = main.state.rng.state
	main.state.happened.emit({"type": "breaker_tripped", "hour": 0})
	equal(main.state.rng.state, before, "the texts have their own random numbers")
	main.free()


func test_main_does_not_write_a_save_at_the_start() -> void:
	var main: Main = _open()
	main.free()
	check(not DirAccess.dir_exists_absolute(SAVES), "the test folder does not exist")


func test_shipped_parts_open() -> void:
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.save_folder = SAVES
	main.start()
	equal(main.catalog.errors.size(), 0, "the part files are good")
	equal(main.deck.errors.size(), 0, "the text file is good")
	main.free()


# ---------------------------------------------------------------- the shop

func test_each_type_has_three_main_values_and_all_details() -> void:
	for type: String in PcBuild.SLOTS:
		var part: Part = TestParts.make(type)
		equal(PartFacts.main(part).size(), 3, "main values of %s" % type)
		var all: Array[PartFacts.Fact] = PartFacts.all(part)
		for fact: PartFacts.Fact in PartFacts.main(part) + all:
			check(not fact.name.is_empty() and not fact.value.is_empty(), "%s: %s" % [type, fact.name])
			check(not fact.help.is_empty(), "%s: %s has a help text" % [type, fact.name])
		for key: String in part.specs:
			check(all.any(func(fact: PartFacts.Fact) -> bool: return fact.key == key),
					"all details of %s show %s" % [type, key])


func test_shop_shows_the_chosen_type() -> void:
	var second: Part = TestParts.make("gpu", {"id": "gpu_2", "price": 50})
	var main: Main = _open([second])
	equal(main.shop.shown_ids().size(), ORDER.size() + 1, "all parts")
	main.shop.show_type("gpu")
	equal(main.shop.shown_ids(), ["gpu_2", "gpu"] as Array[String], "cards, the cheap one first")
	main.free()


func test_shop_buys_and_sells() -> void:
	var main: Main = _open()
	main.open_shop()
	main.shop.card("gpu").buy_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.cash, 900.0, "the price")
	equal(main.state.inventory, ["gpu"] as Array[String], "the part")
	check(main.shop.card("gpu").owned_label.text.contains("1"), "the card shows the number")
	check(main.shop.card("gpu").sell_button.visible, "an owned part can be sold")
	check(main.shop.card("gpu").sell_button.text.contains("$60.00"), "60 percent of the price")
	main.shop.card("gpu").sell_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.cash, 960.0, "60 percent comes back")
	check(not main.shop.card("gpu").sell_button.visible, "there is nothing to sell")
	main.free()


func test_shop_shows_why_a_purchase_is_not_possible() -> void:
	var late: Part = TestParts.make("gpu", {"id": "late", "launch": "2022-01-01"})
	var main: Main = _open([late, TestParts.make("gpu", {"id": "dear", "price": 5000})])
	for id: String in ["late", "dear"]:
		check(main.shop.card(id).buy_button.disabled, "%s is off" % id)
		equal(main.shop.card(id).reason_label.text, main.state.buy_problem(id), id)
		check(main.shop.card(id).reason_label.visible, "the reason of %s shows" % id)
	check(not main.shop.card("gpu").reason_label.visible, "no reason for a part that is possible")
	main.free()


func test_shop_shows_all_details() -> void:
	var main: Main = _open()
	main.shop.card("gpu").details_button.pressed.emit()
	equal(main.shop.details_id, "gpu", "the open part")
	main.shop.details.buy_button.pressed.emit()
	equal(main.state.inventory, ["gpu"] as Array[String], "the page can buy the part")
	main.shop.close_details()
	equal(main.shop.details_id, "", "the list is back")
	main.free()


func test_shop_opens_over_a_screen() -> void:
	var main: Main = _open()
	var view: String = main.view
	check(not main.shop.visible, "closed at the start")
	main.top_bar.shop_button.pressed.emit()
	check(main.shop.visible, "open")
	check(main.top_bar.shop_button.button_pressed, "the bar shows it")
	equal(main.view, view, "the screen below stays")
	main.shop.close_button.pressed.emit()
	check(not main.shop.visible, "closed")
	main.free()


func test_numbers_as_text() -> void:
	equal(UiKit.money(1234567.891), "$1,234,567.89", "large")
	equal(UiKit.money(-0.004), "$0.00", "no negative zero")
	equal(UiKit.money(-12.5), "-$12.50", "negative")
	equal(UiKit.rate(0.0142), "+$0.014", "small rate")
	equal(UiKit.rate(-0.5), "-$0.500", "loss")
	equal(UiKit.count(3680), "3,680", "count")
	equal(UiKit.number(6.0), "6", "no zeros")
	equal(UiKit.number(0.96), "0.96", "decimals")
