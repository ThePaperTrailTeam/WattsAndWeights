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


# ---------------------------------------------------------------- the workbench

## Buys one part of each type and opens the workbench.
func _open_bench(extra: Array[Part] = []) -> Main:
	for part: Part in extra:
		part.launch = "2019-01-31"
	var main: Main = _open(extra)
	main.state.cash = 100000.0
	for part: Part in extra:
		equal(main.state.buy(part.id), "", "buy %s" % part.id)
	for type: String in ORDER:
		equal(main.state.buy(type), "", "buy %s" % type)
	main.show_view("workbench")
	main.advance(0.0)
	return main


## Puts one part into its slot, as a click on the part and a click on the slot do.
func _put(main: Main, part_id: String, slot: String, index: int = 0) -> String:
	check(main.workbench.take(part_id), "%s goes into the hand" % part_id)
	return main.workbench.drop_on(slot, index)


func _put_all(main: Main, types: Array[String]) -> void:
	for type: String in types:
		equal(_put(main, type, type), "", "%s fits" % type)


func test_player_builds_a_pc() -> void:
	var main: Main = _open()
	for type: String in ORDER:
		main.shop.card(type).buy_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.cash, 200.0, "eight parts of 100 dollars")
	main.show_view("workbench")
	_put_all(main, ORDER)
	main.workbench.name_field.text = "Kevin"
	main.workbench.finish_button.pressed.emit()
	equal(main.state.machines.size(), 1, "one machine")
	equal(main.state.machines[0].name, "Kevin", "its name")
	equal(main.state.machines[0].build.all_parts().size(), 8, "its parts")
	equal(main.state.inventory.size(), 0, "the parts left the inventory")
	equal(main.workbench.build.all_parts().size(), 0, "the workbench is free")
	main.free()


func test_case_comes_first() -> void:
	var main: Main = _open_bench()
	check(main.workbench.hint_label.text.contains("case"), "the screen says so")
	var reason: String = _put(main, "cpu", "cpu")
	check(reason.contains("case"), "the message says it: %s" % reason)
	equal(main.workbench.build.all_parts().size(), 0, "nothing is in the build")
	equal(main.workbench.hand, null, "the part went back")
	_put_all(main, ["case"])
	reason = _put(main, "cpu", "cpu")
	check(reason.contains("motherboard"), "the board comes before the processor: %s" % reason)
	main.free()


func test_refused_part_returns_with_the_message_of_the_issue() -> void:
	var wrong: Part = TestParts.make("cpu", {"id": "wrong", "socket": "LGA1200"})
	var main: Main = _open_bench([wrong])
	_put_all(main, ["case", "motherboard"])
	var want: String = main.workbench.build.place(wrong).message
	equal(_put(main, "wrong", "cpu"), want, "the reason")
	equal(main.workbench.message_label.text, want, "the message on the screen")
	check(main.workbench.message_box.visible, "the message shows")
	equal(main.workbench.build.parts_in("cpu").size(), 0, "the build did not change")
	equal(main.workbench.free_count("wrong"), 1, "the part is in the inventory")
	_put_all(main, ["cpu"])
	check(not main.workbench.message_box.visible, "a good part removes the message")
	main.free()


func test_only_slots_that_fit_glow() -> void:
	var wrong: Part = TestParts.make("cpu", {"id": "wrong", "socket": "LGA1200"})
	var main: Main = _open_bench([wrong])
	_put_all(main, ["case", "motherboard"])
	check(main.workbench.glowing().is_empty(), "no glow with an empty hand")
	main.workbench.take("cpu")
	equal(main.workbench.glowing(), ["cpu"] as Array[String], "the socket glows")
	main.workbench.put_back()
	main.workbench.take("gpu")
	equal(main.workbench.glowing(), ["gpu", "gpu"] as Array[String], "both slots glow")
	main.workbench.put_back()
	main.workbench.take("wrong")
	check(main.workbench.glowing().is_empty(), "a wrong part has no slot")
	main.workbench.put_back()
	main.free()


func test_missing_parts_show_as_outlines() -> void:
	var main: Main = _open_bench()
	_put_all(main, ["case", "motherboard"])
	for type: String in ["cpu", "cooler", "memory", "storage", "psu", "gpu"]:
		var slot: SlotView = main.workbench.find_slot(type)
		check(slot != null and slot.part == null, "%s has an outline" % type)
		if slot != null:
			equal(slot.title, PartFacts.NAMES[type], "the name of the outline")
	main.free()


func test_part_comes_out_again() -> void:
	var main: Main = _open_bench()
	_put_all(main, ["case", "motherboard", "cpu"])
	equal(main.workbench.free_count("cpu"), 0, "the part is on the bench")
	equal(main.workbench.take_out("cpu", 0), "", "it comes out")
	equal(main.workbench.hand.id, "cpu", "it is in the hand")
	main.workbench.put_back()
	equal(main.workbench.free_count("cpu"), 1, "it is in the inventory")
	check(not main.workbench.take_out("case", 0).is_empty(), "a full case stays")
	equal(main.workbench.build.parts_in("case").size(), 1, "the case is on the bench")
	main.workbench.clear_build()
	equal(main.workbench.free_count("case"), 1, "all parts come out together")
	main.free()


func test_covered_processor_stays() -> void:
	var main: Main = _open_bench()
	_put_all(main, ["case", "motherboard", "cpu", "cooler"])
	check(main.workbench.take_out("cpu", 0).contains("cooler"), "the cooler is on top of it")
	main.free()


func test_card_stays_in_the_slot_that_the_player_chose() -> void:
	var main: Main = _open_bench([TestParts.make("gpu", {"id": "gpu_2"})])
	_put_all(main, ["case", "motherboard"])
	equal(_put(main, "gpu", "gpu", 1), "", "the lower slot")
	equal(main.workbench.find_slot("gpu", 0).part, null, "the upper slot is free")
	equal(main.workbench.find_slot("gpu", 1).part.id, "gpu", "the card is in the lower slot")
	equal(_put(main, "gpu_2", "gpu", 0), "", "the upper slot")
	equal(main.workbench.find_slot("gpu", 0).part.id, "gpu_2", "the second card")
	equal(main.workbench.take_out("gpu", 1), "", "the lower card comes out")
	equal(main.workbench.hand.id, "gpu", "it is the correct card")
	main.workbench.put_back()
	equal(main.workbench.find_slot("gpu", 0).part.id, "gpu_2", "the upper card stays")
	main.free()


func test_new_part_replaces_the_old_part() -> void:
	var main: Main = _open_bench([TestParts.make("cpu", {"id": "fast", "cores": 12})])
	_put_all(main, ["case", "motherboard", "cpu"])
	equal(_put(main, "fast", "cpu"), "", "the new processor")
	equal(main.workbench.build.parts_in("cpu")[0].id, "fast", "it is in the socket")
	equal(main.workbench.free_count("cpu"), 1, "the old one is in the inventory")
	main.free()


func test_part_on_the_workbench_is_not_for_sale() -> void:
	var main: Main = _open_bench()
	main.open_shop()
	_put_all(main, ["case"])
	main.advance(0.0)
	check(main.shop.card("case").sell_button.disabled, "the shop does not buy it")
	main.state.sell_part("case")
	main.advance(0.0)
	equal(main.workbench.build.all_parts().size(), 0, "a part that is gone leaves the build")
	main.free()


func test_finish_needs_all_parts() -> void:
	var main: Main = _open_bench()
	_put_all(main, ["case", "motherboard"])
	check(main.workbench.finish_button.disabled, "the button is off")
	check(not main.workbench.finish_button.tooltip_text.is_empty(), "the button says why")
	_put_all(main, ["cpu", "cooler", "memory", "storage", "psu"])
	check(not main.workbench.finish_button.disabled, "a PC with no card can start")
	main.free()


func test_name_suggestion_is_free() -> void:
	var main: Main = _open_bench()
	equal(main.workbench.name_field.text, "Rig 1", "the first name")
	_add_machine(main, 100.0).name = "Rig 1"
	main.state.changed.emit()
	main.advance(0.0)
	equal(main.workbench.name_field.text, "Rig 2", "the next free name")
	main.workbench.name_field.text = "Kevin"
	main.workbench.name_field.text_changed.emit("Kevin")
	main.state.changed.emit()
	main.advance(0.0)
	equal(main.workbench.name_field.text, "Kevin", "the name of the player stays")
	main.free()


func test_summary_shows_what_the_pc_can_do() -> void:
	var main: Main = _open_bench()
	_put_all(main, ORDER)
	var values: BuildSummary = main.workbench.summary
	equal(values.price_label.text, "$800.00", "eight parts of 100 dollars")
	equal(values.power_label.text, "275 W of 450 W", "65 + 120 + 4 x 10 + 50")
	equal(values.speed_label.text, "1.32 TFLOPS", "4.4 x 30 percent")
	equal(values.memory_label.text, "6 GB", "the memory of the card")
	equal(values.model_label.text, "0.31 billion", "6 / 19.2, rounded down")
	for label: Label in [
			values.price_label, values.power_label, values.speed_label, values.memory_label,
			values.model_label]:
		check(not label.tooltip_text.is_empty(), "%s has a tooltip" % label.text)
	main.free()


func test_memory_uses_free_slots() -> void:
	var main: Main = _open_bench([TestParts.make("memory", {"id": "kit_2"})])
	_put_all(main, ["case", "motherboard", "memory"])
	equal(_put(main, "kit_2", "memory", 1), "", "a second kit")
	equal(main.workbench.build.parts_in("memory").size(), 2, "both kits")
	equal(main.workbench.take_out("memory", 0), "", "the first kit comes out")
	equal(main.workbench.hand.id, "memory", "it is the correct kit")
	main.free()
