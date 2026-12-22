extends TestCase
## Tests of the screens with no window. The runner has no tree, so a test calls `start` and
## `advance` of the main scene itself. Each test uses its own parts and its own save folder.

const SCENE: String = "res://ui/main.tscn"
const TEXTS: String = '{"breaker_tripped":{"fact":"It tripped.","dry":["Dark."],"absurd":["Mice."]},"cash_negative":{"fact":"No money.","dry":["Oh."],"absurd":["Moths."]}}'

## The order in which a person builds a PC.
const ORDER: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "gpu",
]

## Each process has its own folder, so two checks can run at the same time.
static var SAVES: String = "user://test_ui_flow_%d" % OS.get_process_id()


## The main scene with one test part of each type and no file from the player.
func _open(extra: Array[Part] = []) -> Main:
	_wipe()
	return _start(extra)


## The main scene with the saves that are in the test folder.
func _start(extra: Array[Part] = [], folder: String = "") -> Main:
	var catalog: Catalog = Catalog.new()
	for type: String in ORDER:
		catalog.add(TestParts.make(type, {"launch": "2019-01-31"}))
	for part: Part in extra:
		catalog.add(part)
	equal(catalog.errors.size(), 0, "the test parts are valid: %s" % ", ".join(catalog.errors))
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = catalog
	main.deck = TextDeck.from_text(TEXTS)
	main.save_folder = SAVES if folder.is_empty() else folder
	main.start()
	return main


## Ends a test. The main scene can write a save, so the folder goes away.
func _close(main: Main) -> void:
	main.free()
	_wipe()


func _wipe() -> void:
	if not DirAccess.dir_exists_absolute(SAVES):
		return
	for file: String in DirAccess.get_files_at(SAVES):
		DirAccess.remove_absolute(SAVES.path_join(file))
	DirAccess.remove_absolute(SAVES)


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


## Moves the time until the orders of the player are in the inventory.
func _deliver(main: Main) -> void:
	while main.state.next_delivery_hour() >= 0:
		main.state.step_hour()
	main.advance(0.0)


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
	_close(main)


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
	_close(main)


func test_keys_do_nothing_while_the_player_writes() -> void:
	var main: Main = _open()
	check(not main.handle_key(_key(KEY_SPACE), true), "Space goes to the text field")
	equal(main.clock.speed(), 1.0, "the speed does not change")
	_close(main)


func test_speed_buttons_select_a_speed() -> void:
	var main: Main = _open()
	equal(main.top_bar.speed_buttons.size(), SimClock.SPEEDS.size(), "one button for each speed")
	main.top_bar.speed_buttons[5].pressed.emit()
	equal(main.clock.speed(), 30.0, "the button for 30x")
	check(main.top_bar.speed_buttons[5].button_pressed, "the button shows the speed")
	_close(main)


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
	_close(main)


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
	_close(main)


func test_important_event_returns_to_normal_speed() -> void:
	var main: Main = _open()
	_add_machine(main, 100.0)
	main.state.cash = 0.0001
	main.clock.select(5)
	main.advance(0.25)
	check(main.state.cash < 0.0, "the electricity makes the cash negative")
	equal(main.clock.speed(), 1.0, "the speed is 1x")
	_close(main)


func test_texts_do_not_change_the_simulation() -> void:
	var main: Main = _open()
	var before: int = main.state.rng.state
	main.state.happened.emit({"type": "breaker_tripped", "hour": 0})
	equal(main.state.rng.state, before, "the texts have their own random numbers")
	_close(main)


func test_main_does_not_write_a_save_at_the_start() -> void:
	var main: Main = _open()
	_close(main)
	check(not DirAccess.dir_exists_absolute(SAVES), "the test folder does not exist")


func test_shipped_parts_open() -> void:
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.save_folder = SAVES
	main.start()
	equal(main.catalog.errors.size(), 0, "the part files are good")
	equal(main.deck.errors.size(), 0, "the text file is good")
	_close(main)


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
	_close(main)


func test_shop_buys_and_sells() -> void:
	var main: Main = _open()
	main.open_shop()
	main.shop.card("gpu").buy_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.cash, 900.0, "the price")
	equal(main.state.ordered_count("gpu"), 1, "the part is on the way")
	check(main.shop.card("gpu").order_label.visible, "the card shows it")
	check(main.shop.card("gpu").order_label.text.contains("1"), main.shop.card("gpu").order_label.text)
	check(not main.shop.card("gpu").sell_button.visible, "it cannot be sold yet")
	_deliver(main)
	equal(main.state.inventory, ["gpu"] as Array[String], "the part")
	check(main.shop.card("gpu").owned_label.text.contains("1"), "the card shows the number")
	check(not main.shop.card("gpu").order_label.visible, "nothing is on the way")
	check(main.shop.card("gpu").sell_button.visible, "an owned part can be sold")
	check(main.shop.card("gpu").sell_button.text.contains("$60.00"), "60 percent of the price")
	main.shop.card("gpu").sell_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.cash, 960.0, "60 percent comes back")
	check(not main.shop.card("gpu").sell_button.visible, "there is nothing to sell")
	_close(main)


func test_shop_shows_why_a_purchase_is_not_possible() -> void:
	var late: Part = TestParts.make("gpu", {"id": "late", "launch": "2022-01-01"})
	var main: Main = _open([late, TestParts.make("gpu", {"id": "dear", "price": 5000})])
	for id: String in ["late", "dear"]:
		check(main.shop.card(id).buy_button.disabled, "%s is off" % id)
		equal(main.shop.card(id).reason_label.text, main.state.buy_problem(id), id)
		check(main.shop.card(id).reason_label.visible, "the reason of %s shows" % id)
	check(not main.shop.card("gpu").reason_label.visible, "no reason for a part that is possible")
	_close(main)


func test_shop_shows_all_details() -> void:
	var main: Main = _open()
	main.shop.card("gpu").details_button.pressed.emit()
	equal(main.shop.details_id, "gpu", "the open part")
	main.shop.details.buy_button.pressed.emit()
	equal(main.state.ordered_count("gpu"), 1, "the page can buy the part")
	main.shop.close_details()
	equal(main.shop.details_id, "", "the list is back")
	_close(main)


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
	_close(main)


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
	_deliver(main)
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
	_deliver(main)
	main.show_view("workbench")
	_put_all(main, ORDER)
	main.workbench.name_field.text = "Kevin"
	main.workbench.finish_button.pressed.emit()
	equal(main.state.machines.size(), 1, "one machine")
	equal(main.state.machines[0].name, "Kevin", "its name")
	equal(main.state.machines[0].build.all_parts().size(), 8, "its parts")
	equal(main.state.inventory.size(), 0, "the parts left the inventory")
	equal(main.workbench.build.all_parts().size(), 0, "the workbench is free")
	_close(main)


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
	_close(main)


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
	_close(main)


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
	_close(main)


func test_missing_parts_show_as_outlines() -> void:
	var main: Main = _open_bench()
	_put_all(main, ["case", "motherboard"])
	for type: String in ["cpu", "cooler", "memory", "storage", "psu", "gpu"]:
		var slot: SlotView = main.workbench.find_slot(type)
		check(slot != null and slot.part == null, "%s has an outline" % type)
		if slot != null:
			equal(slot.title, PartFacts.NAMES[type], "the name of the outline")
	_close(main)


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
	_close(main)


func test_covered_processor_stays() -> void:
	var main: Main = _open_bench()
	_put_all(main, ["case", "motherboard", "cpu", "cooler"])
	check(main.workbench.take_out("cpu", 0).contains("cooler"), "the cooler is on top of it")
	_close(main)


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
	_close(main)


func test_new_part_replaces_the_old_part() -> void:
	var main: Main = _open_bench([TestParts.make("cpu", {"id": "fast", "cores": 12})])
	_put_all(main, ["case", "motherboard", "cpu"])
	equal(_put(main, "fast", "cpu"), "", "the new processor")
	equal(main.workbench.build.parts_in("cpu")[0].id, "fast", "it is in the socket")
	equal(main.workbench.free_count("cpu"), 1, "the old one is in the inventory")
	_close(main)


func test_part_on_the_workbench_is_not_for_sale() -> void:
	var main: Main = _open_bench()
	main.open_shop()
	_put_all(main, ["case"])
	main.advance(0.0)
	check(main.shop.card("case").sell_button.disabled, "the shop does not buy it")
	main.state.sell_part("case")
	main.advance(0.0)
	equal(main.workbench.build.all_parts().size(), 0, "a part that is gone leaves the build")
	_close(main)


func test_finish_needs_all_parts() -> void:
	var main: Main = _open_bench()
	_put_all(main, ["case", "motherboard"])
	check(main.workbench.finish_button.disabled, "the button is off")
	check(not main.workbench.finish_button.tooltip_text.is_empty(), "the button says why")
	_put_all(main, ["cpu", "cooler", "memory", "storage", "psu"])
	check(not main.workbench.finish_button.disabled, "a PC with no card can start")
	_close(main)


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
	_close(main)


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
	_close(main)


func test_memory_uses_free_slots() -> void:
	var main: Main = _open_bench([TestParts.make("memory", {"id": "kit_2"})])
	_put_all(main, ["case", "motherboard", "memory"])
	equal(_put(main, "kit_2", "memory", 1), "", "a second kit")
	equal(main.workbench.build.parts_in("memory").size(), 2, "both kits")
	equal(main.workbench.take_out("memory", 0), "", "the first kit comes out")
	equal(main.workbench.hand.id, "memory", "it is the correct kit")
	_close(main)


# ---------------------------------------------------------------- the machine panel

## A garage with one PC, and the panel of this PC.
func _open_machine(card: Dictionary = {}) -> Main:
	var main: Main = _open()
	var build: PcBuild = PcBuild.new()
	for type: String in ORDER:
		main.state.buy(type)
		build.place(TestParts.make(type, card if type == "gpu" else {}))
	_deliver(main)
	equal(main.state.assemble(build, "Rig 1"), "", "assemble")
	main.show_view("room")
	main.room.emit_signal("machine_selected", main.state.machines[0].id)
	main.advance(0.0)
	return main


func test_click_on_a_machine_opens_its_panel() -> void:
	var main: Main = _open_machine()
	check(main.machine_panel.visible, "the panel is open")
	equal(main.machine_panel.title_label.text, "Rig 1", "the name of the machine")
	main.open_shop()
	check(main.shop.visible and not main.machine_panel.visible, "the shop takes its place")
	main.open_machine(main.state.machines[0].id)
	check(main.machine_panel.visible and not main.shop.visible, "the panel takes its place")
	check(main.go_back(), "Esc closes something")
	check(not main.machine_panel.visible, "the panel is closed")
	equal(main.room.get("selected_machine_id"), 0, "no machine is selected")
	_close(main)


func test_player_trains_a_model() -> void:
	var main: Main = _open_machine()
	var form: TrainForm = main.machine_panel.form
	equal(main.state.training_problem(main.state.machines[0].id, form.name_field.text,
			form.size_slider.value, form.tokens_slider.value), "", "the first values are possible")
	var hours: float = ModelMath.train_hours(
			form.size_slider.value, form.tokens_slider.value, main.state.machines[0].speed_tflops)
	near(hours / SimClock.HOURS_PER_SECOND, 120.0, 30.0, "about two minutes at 1x")
	check(not form.name_field.text.is_empty(), "a name is there")
	form.name_field.text = "Kevin"
	form.start_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.runs.size(), 1, "one run")
	equal(main.state.runs[0].model.name, "Kevin", "the name of the model")
	check(main.machine_panel.chart.is_visible_in_tree() or main.machine_panel.run_card.visible,
			"the panel shows the run")
	main.state.runs[0].done_hours = main.state.runs[0].total_hours * 0.5
	main.state.changed.emit()
	main.advance(0.0)
	check(main.machine_panel.progress_label.text.contains("50"), "the progress")
	near(main.machine_panel.chart.progress, 0.5, 0.001, "the chart follows the run")
	_close(main)


func test_training_form_shows_the_reason() -> void:
	var main: Main = _open_machine()
	var form: TrainForm = main.machine_panel.form
	form.size_slider.value = 1.0
	form.refresh()
	check(form.start_button.disabled, "a model of 1 billion does not fit in 6 GB")
	check(form.reason_label.text.contains("19.2"), "the reason: %s" % form.reason_label.text)
	form.size_slider.value = 0.1
	form.name_field.text = " "
	form.refresh()
	check(form.start_button.disabled, "a model needs a name")
	_close(main)


func test_training_form_shows_memory_time_cost_and_quality() -> void:
	var main: Main = _open_machine()
	var form: TrainForm = main.machine_panel.form
	form.size_slider.value = 0.1
	form.tokens_slider.value = 2.0
	form.refresh()
	equal(form.memory_label.text, "2 of 6 GB", "1.92 GB, rounded up as in the messages")
	check(form.time_label.text.contains("10.5 days"), "252.5 hours: %s" % form.time_label.text)
	check(form.real_label.text.contains("1 min 45 s"), "at 1x: %s" % form.real_label.text)
	# 275 W for 252.5 hours at 0.15 dollars.
	equal(form.cost_label.text, "$10.42", "electricity")
	check(form.quality_label.text.contains(" to "), "a range: %s" % form.quality_label.text)
	for label: Label in [form.memory_label, form.time_label, form.real_label, form.cost_label,
			form.quality_label]:
		check(not label.tooltip_text.is_empty(), "%s has a tooltip" % label.text)
	_close(main)


func test_expected_quality_holds_the_real_quality() -> void:
	for pair: Vector2 in [Vector2(0.1, 1.0), Vector2(0.1, 2.0), Vector2(0.31, 20.0), Vector2(1.0, 50.0)]:
		var real: float = ModelMath.quality(ModelMath.loss(pair.x, pair.y, 1.0))
		var guess: Vector2i = TrainForm.quality_range(pair.x, pair.y)
		check(float(guess.x) <= real and real <= float(guess.y), "%s holds %.1f" % [guess, real])
		check(guess.y > guess.x, "%s is a range" % guess)


func test_stop_a_run_asks_first() -> void:
	var main: Main = _open_machine()
	main.machine_panel.form.start_button.pressed.emit()
	main.advance(0.0)
	main.machine_panel.stop_button.pressed.emit()
	equal(main.state.runs.size(), 1, "the run continues until the answer")
	main.machine_panel.ask.yes_button.pressed.emit()
	equal(main.state.runs.size(), 0, "the run ended")
	_close(main)


func test_sell_and_take_apart_ask_first() -> void:
	var main: Main = _open_machine()
	var cash: float = main.state.cash
	main.machine_panel.sell_button.pressed.emit()
	equal(main.state.machines.size(), 1, "the machine stays until the answer")
	check(main.machine_panel.ask.is_asking(), "a question")
	main.machine_panel.ask.no_button.pressed.emit()
	check(not main.machine_panel.ask.is_asking(), "the question is gone")
	main.machine_panel.sell_button.pressed.emit()
	main.machine_panel.ask.yes_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.machines.size(), 0, "the machine is sold")
	near(main.state.cash - cash, 480.0, 0.01, "60 percent of 800 dollars")
	check(not main.machine_panel.visible, "the panel of a machine that is gone closes")
	_close(main)
	main = _open_machine()
	main.machine_panel.apart_button.pressed.emit()
	main.machine_panel.ask.yes_button.pressed.emit()
	equal(main.state.inventory.size(), 8, "all parts are back")
	_close(main)


func test_busy_machine_cannot_be_sold() -> void:
	var main: Main = _open_machine()
	main.machine_panel.form.start_button.pressed.emit()
	main.advance(0.0)
	check(main.machine_panel.sell_button.disabled, "sell")
	check(main.machine_panel.apart_button.disabled, "take apart")
	check(not main.machine_panel.sell_button.tooltip_text.is_empty(), "the reason")
	_close(main)


func test_times_as_text() -> void:
	equal(UiKit.game_time(252.5), "10.5 days", "days")
	equal(UiKit.game_time(30.0), "30 hours", "hours")
	equal(UiKit.real_time(252.0), "1 min 45 s", "minutes")
	equal(UiKit.real_time(24.0), "10 s", "seconds")
	equal(UiKit.real_time(24.0 * 365.0), "1 h 0 min", "hours")


# ---------------------------------------------------------------- the models and the chat

const CHAT: String = '{"questions":[{"id":"who","text":"Who are you?","answers":{"0":["one two three four five six"],"80":["the best of the best"]}}]}'


func _add_model(main: Main, name: String, quality: float, params_b: float = 0.1) -> AiModel:
	var model: AiModel = AiModel.new()
	# The state gives each id one time.
	model.id = main.state._take_id()
	model.name = name
	model.params_b = params_b
	model.tokens_b = 2.0
	model.quality = quality
	main.state.models.append(model)
	main.state.changed.emit()
	main.advance(0.0)
	return model


func test_models_screen_starts_empty() -> void:
	var main: Main = _open()
	main.top_bar.models_button.pressed.emit()
	equal(main.view, "models", "the screen is open")
	check(main.models.visible and not main.room.visible, "it takes the place of the room")
	check(main.models.empty_label.is_visible_in_tree() or main.models.empty_card.visible,
			"the empty screen says what to do")
	_close(main)


func test_player_releases_and_serves_a_model() -> void:
	var main: Main = _open_machine()
	var model: AiModel = _add_model(main, "Kevin", 10.0)
	main.show_view("models")
	equal(main.models.selected_id, model.id, "the only model is selected")
	main.models.release_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.live_model_id, model.id, "the model is on sale")
	check(main.models.step_card.visible, "the next step shows")
	check(main.models.step_label.text.contains("serve"), "it says serve: %s" % main.models.step_label.text)
	main.models.serve_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.machines[0].job, Machine.Job.SERVE, "the machine serves")
	check(not main.models.step_card.visible, "the step is complete")
	for hour: int in 48:
		main.state.step_hour()
	main.advance(0.0)
	check(main.models.users_label.text != "0", "users: %s" % main.models.users_label.text)
	for label: Label in [main.models.users_label, main.models.target_label,
			main.models.capacity_label, main.models.income_label]:
		check(not label.tooltip_text.is_empty(), "%s has a tooltip" % label.text)
	_close(main)


func test_next_step_with_no_free_machine() -> void:
	var main: Main = _open_machine()
	var model: AiModel = _add_model(main, "Kevin", 10.0)
	main.state.release(model.id)
	main.machine_panel.form.start_button.pressed.emit()
	main.show_view("models")
	main.advance(0.0)
	check(main.models.step_card.visible, "nobody serves the model")
	check(not main.models.serve_button.visible, "no machine is free")
	check(main.models.step_label.text.contains("busy"), "why: %s" % main.models.step_label.text)
	_close(main)


func test_price_field() -> void:
	var main: Main = _open()
	main.state.release(_add_model(main, "Kevin", 10.0).id)
	main.show_view("models")
	main.models.enter_price("12.5")
	equal(main.state.price, 12.5, "a good price")
	check(not main.models.price_error.visible, "no error")
	for bad: String in ["", "free", "0", "-5", "1001", "nan", "8,50"]:
		main.models.enter_price(bad)
		equal(main.state.price, 12.5, "%s does not change the price" % bad)
		check(main.models.price_error.visible, "%s shows the reason" % bad)
		equal(main.models.price_field.text, "12.50", "the field shows the old price")
	main.models.enter_price("$9")
	equal(main.state.price, 9.0, "a dollar sign is no problem")
	check(not main.models.price_error.visible, "the reason goes away")
	_close(main)


func test_price_hint_has_words_and_no_fair_price() -> void:
	var fair: float = 8.0
	var words: Dictionary[String, bool] = {}
	for price: float in [2.0, 6.0, 8.0, 12.0, 40.0]:
		var text: String = ModelPanel.price_words(price, fair)
		words[text] = true
		for digit: int in 10:
			check(not text.contains(str(digit)), "no number in: %s" % text)
	equal(words.size(), 5, "five different hints")
	check(ModelPanel.price_words(12.0, fair).contains("high"), "high")
	check(ModelPanel.price_words(6.0, fair).contains("low"), "low")


func test_chat_answers_word_by_word() -> void:
	var main: Main = _open()
	main.models.chat.book = ChatBook.from_text(CHAT)
	_add_model(main, "Kevin", 0.0)
	main.show_view("models")
	var chat: ChatBox = main.models.chat
	chat.ask("who")
	equal(chat.answer_text(), "", "no word at the start")
	chat.advance(1.05 / ChatBox.words_per_second(0.0))
	equal(chat.answer_text(), "one", "one word")
	chat.advance(100.0)
	equal(chat.answer_text(), "one two three four five six", "the full answer")
	check(ChatBox.words_per_second(90.0) > ChatBox.words_per_second(10.0) * 2.0, "better is faster")
	_close(main)


func test_chat_memory_is_in_the_state() -> void:
	var main: Main = _open()
	main.models.chat.book = ChatBook.from_text(CHAT)
	_add_model(main, "Kevin", 0.0)
	main.show_view("models")
	main.models.chat.ask("who")
	check(main.state.text_memory.has("chat"), "the state keeps the answers")
	main.state.happened.emit({"type": "breaker_tripped", "hour": 0})
	check(main.state.text_memory.has("chat"), "an event does not remove them")
	_close(main)


# ---------------------------------------------------------------- saves, menu, and guide

func test_game_continues_from_a_save() -> void:
	var main: Main = _open_machine()
	main.models.chat.book = ChatBook.from_text(CHAT)
	_add_model(main, "Kevin", 0.0)
	main.show_view("models")
	main.models.chat.ask("who")
	equal(main.save_now(), "", "the save is good")
	var before: Dictionary = main.state.to_dict()
	main.free()
	main = _start()
	equal(JSON.stringify(main.state.to_dict(), "", true, true),
			JSON.stringify(before, "", true, true), "the same game")
	equal((main.toast as EventToast).card_count(), 0, "a good save has no message")
	_close(main)


func test_saves_each_30_seconds() -> void:
	var main: Main = _open()
	for frame: int in 116:
		main.advance(0.25)
	check(not FileAccess.file_exists(SAVES + "/save.json"), "no save after 29 seconds")
	for frame: int in 8:
		main.advance(0.25)
	check(FileAccess.file_exists(SAVES + "/save.json"), "a save after 31 seconds")
	_close(main)


func test_saves_at_an_important_event_and_at_the_exit() -> void:
	var main: Main = _open()
	main.state.happened.emit({"type": "cash_negative", "cash": -1, "hour": 0})
	main.advance(0.0)
	check(FileAccess.file_exists(SAVES + "/save.json"), "the event")
	_close(main)
	main = _open()
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(FileAccess.file_exists(SAVES + "/save.json"), "the exit")
	_close(main)


func test_damaged_save_tells_the_player() -> void:
	var main: Main = _open()
	main.save_now()
	main.free()
	var file: FileAccess = FileAccess.open(SAVES + "/save.json", FileAccess.WRITE)
	file.store_string("{ this is not a save")
	file.close()
	main = _start()
	equal((main.toast as EventToast).card_count(), 1, "one message")
	check((main.toast as EventToast).card(0).fact.contains("damaged"), "it says why")
	_close(main)


func test_failed_save_tells_one_time() -> void:
	_wipe()
	DirAccess.make_dir_recursive_absolute(SAVES)
	var blocker: FileAccess = FileAccess.open(SAVES + "/file", FileAccess.WRITE)
	blocker.close()
	# A folder cannot be inside a file, so each save fails.
	var main: Main = _start([], SAVES + "/file/saves")
	# The engine prints an error for the folder. This test expects it.
	Engine.print_error_messages = false
	for time: int in 3:
		check(not main.save_now().is_empty(), "the save fails")
	Engine.print_error_messages = true
	equal((main.toast as EventToast).card_count(), 1, "one message")
	main.advance(0.25)
	check(main.state != null, "the game continues")
	_close(main)


func test_escape_opens_the_menu_last() -> void:
	var main: Main = _open()
	main.open_shop()
	check(main.go_back(), "the shop closes")
	check(not main.menu.visible, "no menu")
	main.press_escape()
	check(main.menu.visible, "the menu opens")
	main.advance(0.25)
	main.advance(0.25)
	equal(main.state.hour, 0, "the time stops")
	main.press_escape()
	check(not main.menu.visible, "the menu closes")
	main.advance(0.25)
	main.advance(0.25)
	equal(main.state.hour, 1, "the time continues")
	_close(main)


func test_new_game_asks_first() -> void:
	var main: Main = _open_machine()
	main.press_escape()
	if not main.menu.visible:
		main.press_escape()
	main.menu.new_button.pressed.emit()
	equal(main.state.machines.size(), 1, "the game stays until the answer")
	main.menu.ask.yes_button.pressed.emit()
	equal(main.state.machines.size(), 0, "a new garage")
	equal(main.state.cash, GameState.START_CASH, "the start money")
	check(not main.menu.visible, "the menu closes")
	main.free()
	main = _start()
	equal(main.state.machines.size(), 0, "the new game is in the save")
	_close(main)


func test_guide_shows_one_step_at_a_time() -> void:
	var main: Main = _open()
	main.advance(0.0)
	equal(main.guide.step, "build", "build a PC")
	main.guide.button.pressed.emit()
	equal(main.view, "workbench", "the button opens the workbench")
	_close(main)
	main = _open_machine()
	main.close_side()
	main.advance(0.0)
	equal(main.guide.step, "train", "train")
	check(main.guide.visible, "the line shows")
	main.guide.button.pressed.emit()
	equal(main.side, "machine", "the button opens the PC")
	main.machine_panel.form.start_button.pressed.emit()
	main.advance(0.0)
	equal(main.guide.step, "wait", "wait")
	main.guide.button.pressed.emit()
	equal(main.clock.speed(), 10.0, "the button makes the time faster")
	main.advance(0.0)
	equal(main.guide.step, "", "nothing to do")
	main.state.stop(main.state.machines[0].id)
	var model: AiModel = _add_model(main, "Kevin", 10.0)
	equal(main.guide.step, "release", "release")
	main.state.release(model.id)
	main.advance(0.0)
	equal(main.guide.step, "serve", "serve")
	main.state.serve(main.state.machines[0].id)
	main.advance(0.0)
	equal(main.guide.step, "price", "price")
	main.models.enter_price("8")
	main.advance(0.0)
	equal(main.guide.step, "second", "a second PC")
	_add_machine(main, 100.0)
	main.state.changed.emit()
	main.advance(0.0)
	equal(main.guide.step, "", "the guide is complete")
	main.state.machines.pop_back()
	main.state.changed.emit()
	main.advance(0.0)
	equal(main.guide.step, "", "it does not come back")
	check(main.state.text_memory.has("guide"), "a save has this")
	_close(main)


func test_guide_says_when_the_parts_arrive() -> void:
	var main: Main = _open()
	main.open_shop()
	main.shop.card("gpu").buy_button.pressed.emit()
	main.advance(0.0)
	equal(main.guide.step, "delivery", "the line comes at once")
	check(main.guide.visible, "it shows next to the shop")
	check(main.guide.text().contains("08:00") and main.guide.text().contains("4 seconds"),
			"8 hours at 1x: " + main.guide.text())
	check(not main.guide.button.visible, "nothing to do")
	main.set_speed(0)
	check(main.guide.text().contains("paused"), "a pause: " + main.guide.text())
	main.guide.button.pressed.emit()
	equal(main.clock.speed(), 1.0, "the button continues the game")
	main.close_side()
	main.show_view("models")
	check(not main.guide.visible, "the models need their space")
	main.open_shop()
	check(main.guide.visible, "the shop needs the line on each screen")
	main.show_view("room")
	_deliver(main)
	equal(main.guide.step, "build", "the next step")
	_close(main)


func test_workbench_shows_the_parts_on_the_way() -> void:
	var main: Main = _open()
	main.show_view("workbench")
	check(not main.workbench.orders_box.visible, "no order")
	main.set_speed(0)
	for id: String in ["case", "gpu", "gpu"]:
		main.state.buy(id)
	main.advance(0.0)
	check(main.workbench.orders_box.visible, "the orders show")
	equal(main.workbench.orders_label.text, "Test case\n2 x Test gpu", "each part")
	check(main.workbench.hint_label.text.contains("paused"), main.workbench.hint_label.text)
	check(not main.workbench.take("case"), "a part on the way does not go into the hand")
	main.workbench.find_slot("case").pressed.emit(main.workbench.find_slot("case"))
	equal(main.side, "", "the shop stays closed")
	check(main.workbench.message_label.text.contains("way"), main.workbench.message_label.text)
	main.set_speed(2)
	check(main.workbench.hint_label.text.contains("4 seconds"), main.workbench.hint_label.text)
	_deliver(main)
	check(not main.workbench.orders_box.visible, "nothing is on the way")
	check(main.workbench.take("case"), "the part is here")
	main.workbench.put_back()
	_close(main)


func test_serve_card_says_when_more_machines_do_not_help() -> void:
	var main: Main = _open_machine()
	main.state.release(_add_model(main, "Kevin", 10.0).id)
	var other: Machine = _add_machine(main, 100.0)
	main.state.serve(other.id)
	main.open_machine(main.state.machines[0].id)
	check(main.machine_panel.serve_text().contains("already"), main.machine_panel.serve_text())
	_close(main)


func test_workbench_and_shop_return_a_fast_clock_to_normal() -> void:
	var main: Main = _open()
	main.set_speed(6)
	main.show_view("workbench")
	equal(main.clock.speed(), 1.0, "a person builds at 1x")
	main.set_speed(5)
	main.open_shop()
	equal(main.clock.speed(), 1.0, "a person buys at 1x")
	main.set_speed(0)
	main.show_view("room")
	main.show_view("workbench")
	equal(main.clock.speed(), 0.0, "a pause stays")
	_close(main)


func test_old_event_cards_go_away_with_the_screen() -> void:
	var main: Main = _open()
	main.tell("Old.")
	(main.toast as EventToast).card(0).age = 5.0
	main.tell("New.")
	main.show_view("models")
	equal((main.toast as EventToast).card_count(), 1, "one card stays")
	equal((main.toast as EventToast).card(0).fact, "New.", "the new card")
	_close(main)


func test_workbench_is_free_when_the_player_comes_back() -> void:
	var main: Main = _open_bench()
	_put_all(main, ORDER)
	main.workbench.finish_button.pressed.emit()
	check(main.workbench.hint_label.text.contains("ready"), "the finished PC shows")
	main.show_view("room")
	main.show_view("workbench")
	check(main.workbench.hint_label.text.contains("case"), "a new build can start")
	_close(main)


func test_guide_helps_after_a_breaker_trip() -> void:
	var main: Main = _open()
	for time: int in 2:
		_add_machine(main, 2500.0).job = Machine.Job.SERVE
	main.clock.select(4)
	main.advance(0.25)
	check(not main.state.breaker_on, "the breaker tripped")
	main.room.emit_signal("breaker_selected")
	main.advance(0.0)
	check(main.state.breaker_on, "the power is back")
	equal(main.guide.step, "power", "too many watts")
	check(main.guide.visible, "the line shows")
	main.state.stop(main.state.machines[0].id)
	main.advance(0.0)
	equal(main.guide.step, "paused", "the time does not run")
	main.guide.button.pressed.emit()
	equal(main.clock.speed(), 1.0, "the button continues the game")
	check(main.guide.step != "paused", "the line goes away")
	_close(main)
