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
	var main: Main = _start(extra)
	main.state.cash = 1000.0
	return main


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
	main.starts_at_door = false
	main.start()
	return main


## Ends a test. The main scene can write a save, so the folder goes away.
func _close(main: Main) -> void:
	main.free()
	_wipe()


func _wipe() -> void:
	remove_folder(SAVES)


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


func _computer(main: Main) -> ComputerScene:
	return main.scenes["computer"] as ComputerScene


func _bench(main: Main) -> WorkshopScene:
	return main.scenes["workshop"] as WorkshopScene


## The type of each place that takes the part in the hand.
func _good_places(main: Main) -> Array[String]:
	var found: Array[String] = []
	for slot: String in PcBuild.SLOTS:
		for index: int in _bench(main).desk.places(slot):
			if _bench(main).desk.fits(slot, index):
				found.append(slot)
	return found


func _rack(main: Main) -> RackScene:
	return main.scenes["rack"] as RackScene


func _key(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	return event


# ---------------------------------------------------------------- time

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


func test_a_small_sign_shows_the_speed() -> void:
	var main: Main = _open()
	check(not main.speed_sign.is_shown(), "the usual speed at the start is no news")
	for name: String in main.scenes:
		main.show_scene(name)
		main.handle_key(_key(KEY_4), false)
		check(main.speed_sign.is_shown(), "a new speed at the %s" % name)
		equal(main.speed_sign.text(), "Speed 10x", "its text")
		main.speed_sign._process(SpeedSign.SECONDS)
		check(not main.speed_sign.is_shown(), "it goes away")
		main.handle_key(_key(KEY_SPACE), false)
		main.speed_sign._process(60.0)
		check(main.speed_sign.is_shown() and main.speed_sign.text() == "Paused", "a pause stays")
		main.handle_key(_key(KEY_SPACE), false)
		main.handle_key(_key(KEY_2), false)
	_close(main)


func test_the_game_waits_behind_the_loading_screen() -> void:
	var main: Main = _open()
	check(not main.loading.visible, "a run with no window has no room to wait for")
	main.loading.open()
	for frame: int in 8:
		main.advance(0.25)
		main.loading.advance(0.25, false)
	equal(main.state.hour, 0, "the time waits")
	main.loading.advance(0.1, true)
	check(not main.loading.is_waiting(), "the room is ready")
	main.loading.advance(1.0, true)
	check(not main.loading.visible, "the screen is gone")
	main.loading.open()
	main.loading.advance(LoadingScreen.MOST_SECONDS + 1.0, false)
	check(not main.loading.is_waiting(), "a room that is never ready does not stop the game")
	# The pictures of the room are ready, and the bench did not draw.
	main.stage.room.still()._has_pictures = true
	main.stage.room.still()._queue.clear()
	main.loading.open()
	main.stage.warm_up()
	main._process(0.1)
	check(main.loading.is_waiting(), "the start waits for the first picture of the bench")
	main.stage.bench.pictures += 1
	main.stage.advance(0.016)
	main.stage.bench.pictures += 1
	main.stage.advance(0.016)
	main._process(0.1)
	check(not main.loading.is_waiting(), "and then the door shows")
	_close(main)


func test_keys_do_nothing_while_the_player_writes() -> void:
	var main: Main = _open()
	check(not main.handle_key(_key(KEY_SPACE), true), "Space goes to the text field")
	equal(main.clock.speed(), 1.0, "the speed does not change")
	_close(main)


func test_speed_buttons_select_a_speed() -> void:
	var main: Main = _open()
	equal(main.status_bar.speed_buttons.size(), SimClock.SPEEDS.size(), "one button for each speed")
	main.status_bar.speed_buttons[5].pressed.emit()
	equal(main.clock.speed(), 30.0, "the button for 30x")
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
	main.starts_at_door = false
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
	var second: Part = TestParts.make("gpu", {"id": "gpu_2", "launch": "2019-01-31", "price": 50})
	var main: Main = _open([second])
	equal(_computer(main).shop.shown_ids().size(), ORDER.size() + 1, "all parts")
	_computer(main).shop.show_type("gpu")
	equal(_computer(main).shop.shown_ids(), ["gpu_2", "gpu"] as Array[String], "cards, the cheap one first")
	_close(main)


func test_shop_buys_and_the_inventory_sells() -> void:
	var main: Main = _open()
	main.go("computer/shop")
	_buy(main, "gpu")
	equal(main.state.cash, 900.0, "the price")
	equal(main.state.ordered_count("gpu"), 1, "the part is on the way")
	check(_computer(main).shop.owned_label.text.contains("1 on the way"), "the shop shows it")
	_deliver(main)
	equal(main.state.inventory, ["gpu"] as Array[String], "the part")
	check(_computer(main).shop.owned_label.text.contains("You own 1"), "the shop shows the number")
	main.go("computer/inventory")
	var inventory: InventoryApp = _computer(main).inventory
	inventory.select("free/gpu")
	check(inventory.action_button.text.contains("$60.00"), "60 percent of the price")
	inventory.action_button.pressed.emit()
	equal(main.state.inventory.size(), 1, "a question comes first")
	_computer(main).desktop.box.buttons[0].pressed.emit()
	main.advance(0.0)
	near(main.state.cash, 960.0 + main.state.ledger.day_total(0, "internet"), 1e-6, "60 percent comes back")
	equal(inventory.shown().size(), 0, "there is nothing to sell")
	_close(main)


func test_shop_shows_why_a_purchase_is_not_possible() -> void:
	var main: Main = _open([TestParts.make("gpu", {"id": "dear", "launch": "2019-01-31",
			"price": 5000})])
	var shop: ShopApp = _computer(main).shop
	shop.select("dear")
	check(shop.buy_button.disabled, "the button is off")
	equal(shop.reason_label.text, main.state.buy_problem("dear"), "the reason")
	check(shop.reason_label.visible, "the reason shows")
	shop.select("gpu")
	check(not shop.reason_label.visible, "no reason for a part that is possible")
	_close(main)


## Buys one part as a player does: a click on the row, and a click on the button.
func _buy(main: Main, id: String) -> void:
	_computer(main).shop.show_type("")
	_computer(main).shop.select(id)
	_computer(main).shop.buy_button.pressed.emit()
	main.advance(0.0)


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
	main.show_scene("workshop")
	main.advance(0.0)
	return main


## Puts one part into its slot, as a click on the part and a click on the slot do.
func _put(main: Main, part_id: String, slot: String, index: int = 0) -> String:
	check(_bench(main).take(part_id), "%s goes into the hand" % part_id)
	return _bench(main).drop_on(slot, index)


func _put_all(main: Main, types: Array[String]) -> void:
	for type: String in types:
		equal(_put(main, type, type), "", "%s fits" % type)


func test_player_builds_a_pc() -> void:
	var main: Main = _open()
	for type: String in ORDER:
		_buy(main, type)
	main.advance(0.0)
	equal(main.state.cash, 200.0, "eight parts of 100 dollars")
	_deliver(main)
	main.show_scene("workshop")
	_put_all(main, ORDER)
	_bench(main).sheet.name_field.text = "Kevin"
	_bench(main).finish_button.pressed.emit()
	equal(main.state.machines.size(), 1, "one machine")
	equal(main.state.machines[0].name, "Kevin", "its name")
	equal(main.state.machines[0].build.all_parts().size(), 8, "its parts")
	equal(main.state.inventory.size(), 0, "the parts left the inventory")
	equal(_bench(main).desk.build.all_parts().size(), 0, "the workbench is free")
	_close(main)


func test_case_comes_first() -> void:
	var main: Main = _open_bench()
	check(_bench(main).hint_label.text.contains("case"), "the screen says so")
	var reason: String = _put(main, "cpu", "cpu")
	check(reason.contains("case"), "the message says it: %s" % reason)
	equal(_bench(main).desk.build.all_parts().size(), 0, "nothing is in the build")
	equal(_bench(main).desk.hand, null, "the part went back")
	_put_all(main, ["case"])
	reason = _put(main, "cpu", "cpu")
	check(reason.contains("motherboard"), "the board comes before the processor: %s" % reason)
	_close(main)


func test_refused_part_returns_with_the_message_of_the_issue() -> void:
	var wrong: Part = TestParts.make("cpu", {"id": "wrong", "socket": "LGA1200"})
	var main: Main = _open_bench([wrong])
	_put_all(main, ["case", "motherboard"])
	var want: String = _bench(main).desk.build.place(wrong).message
	equal(_put(main, "wrong", "cpu"), want, "the reason")
	equal(_bench(main).message_label.text, want, "the message on the screen")
	check(_bench(main).message_box.visible, "the message shows")
	equal(_bench(main).desk.build.parts_in("cpu").size(), 0, "the build did not change")
	equal(_bench(main).desk.free_count("wrong"), 1, "the part is in the inventory")
	_put_all(main, ["cpu"])
	check(not _bench(main).message_box.visible, "a good part removes the message")
	_close(main)


func test_only_slots_that_fit_glow() -> void:
	var wrong: Part = TestParts.make("cpu", {"id": "wrong", "socket": "LGA1200"})
	var main: Main = _open_bench([wrong])
	_put_all(main, ["case", "motherboard"])
	check(_good_places(main).is_empty(), "no glow with an empty hand")
	_bench(main).take("cpu")
	equal(_good_places(main), ["cpu"] as Array[String], "the socket glows")
	_bench(main).put_back()
	_bench(main).take("gpu")
	equal(_good_places(main), ["gpu", "gpu"] as Array[String], "both slots glow")
	_bench(main).put_back()
	_bench(main).take("wrong")
	check(_good_places(main).is_empty(), "a wrong part has no slot")
	_bench(main).put_back()
	_close(main)


func test_missing_parts_have_a_free_place() -> void:
	var main: Main = _open_bench()
	_put_all(main, ["case", "motherboard"])
	for type: String in ["cpu", "cooler", "memory", "storage", "psu", "gpu"]:
		check(_bench(main).desk.places(type) > 0, "%s has a place" % type)
		equal(_bench(main).desk.part_at(type), null, "the place is free")
	_close(main)


func test_part_comes_out_again() -> void:
	var main: Main = _open_bench()
	_put_all(main, ["case", "motherboard", "cpu"])
	equal(_bench(main).desk.free_count("cpu"), 0, "the part is on the bench")
	equal(_bench(main).take_out("cpu", 0), "", "it comes out")
	equal(_bench(main).desk.hand.id, "cpu", "it is in the hand")
	_bench(main).put_back()
	equal(_bench(main).desk.free_count("cpu"), 1, "it is in the inventory")
	check(not _bench(main).take_out("case", 0).is_empty(), "a full case stays")
	equal(_bench(main).desk.build.parts_in("case").size(), 1, "the case is on the bench")
	_bench(main).clear_build()
	equal(_bench(main).desk.free_count("case"), 1, "all parts come out together")
	_close(main)


func test_covered_processor_stays() -> void:
	var main: Main = _open_bench()
	_put_all(main, ["case", "motherboard", "cpu", "cooler"])
	check(_bench(main).take_out("cpu", 0).contains("cooler"), "the cooler is on top of it")
	_close(main)


## The cards fill the slots from the top, and the 3D PC shows them in the same order.
func test_cards_fill_the_slots_in_order() -> void:
	var main: Main = _open_bench([TestParts.make("gpu", {"id": "gpu_2"})])
	_put_all(main, ["case", "motherboard"])
	equal(_put(main, "gpu", "gpu", 1), "", "a drop on the lower slot")
	equal(_bench(main).desk.part_at("gpu", 0).id, "gpu", "the first card is in the first slot")
	equal(_put(main, "gpu_2", "gpu", 1), "", "the second card")
	equal(_bench(main).desk.part_at("gpu", 1).id, "gpu_2", "it is below")
	equal(_bench(main).take_out("gpu", 0), "", "the first card comes out")
	equal(_bench(main).desk.hand.id, "gpu", "it is the correct card")
	_bench(main).put_back()
	equal(_bench(main).desk.part_at("gpu", 0).id, "gpu_2", "the other card moves up")
	_close(main)


func test_new_part_replaces_the_old_part() -> void:
	var main: Main = _open_bench([TestParts.make("cpu", {"id": "fast", "cores": 12})])
	_put_all(main, ["case", "motherboard", "cpu"])
	equal(_put(main, "fast", "cpu"), "", "the new processor")
	equal(_bench(main).desk.build.parts_in("cpu")[0].id, "fast", "it is in the socket")
	equal(_bench(main).desk.free_count("cpu"), 1, "the old one is in the inventory")
	_close(main)


func test_part_on_the_workbench_is_not_for_sale() -> void:
	var main: Main = _open_bench()
	_put_all(main, ["case"])
	main.go("computer/inventory")
	_computer(main).inventory.select("bench/case")
	check(not _computer(main).inventory.action_button.text.contains("Sell"), "it has no sale")
	main.state.sell_part("case")
	main.show_scene("workshop")
	equal(_bench(main).desk.build.all_parts().size(), 0, "a part that is gone leaves the build")
	_close(main)


## The player sees the bench from the garage.
func test_a_part_that_is_gone_leaves_the_bench_at_once() -> void:
	var main: Main = _open_bench()
	_put_all(main, ["case"])
	main.show_scene("garage")
	check(main.stage.bench.shown_build() != null, "the case stays on the bench")
	main.state.sell_part("case")
	main.advance(0.0)
	equal(main.stage.bench.shown_build(), null, "the bench has no case")
	_close(main)


func test_finish_needs_all_parts() -> void:
	var main: Main = _open_bench()
	_put_all(main, ["case", "motherboard"])
	check(_bench(main).finish_button.disabled, "the button is off")
	check(not _bench(main).finish_button.tooltip_text.is_empty(), "the button says why")
	_put_all(main, ["cpu", "cooler", "memory", "storage", "psu"])
	check(not _bench(main).finish_button.disabled, "a PC with no card can start")
	_close(main)


func test_name_suggestion_is_free() -> void:
	var main: Main = _open_bench()
	equal(_bench(main).sheet.name_field.text, "Rig 1", "the first name")
	_add_machine(main, 100.0).name = "Rig 1"
	main.state.changed.emit()
	main.advance(0.0)
	equal(_bench(main).sheet.name_field.text, "Rig 2", "the next free name")
	_bench(main).sheet.name_field.text = "Kevin"
	_bench(main).sheet.name_field.text_changed.emit("Kevin")
	main.state.changed.emit()
	main.advance(0.0)
	equal(_bench(main).sheet.name_field.text, "Kevin", "the name of the player stays")
	_close(main)


func test_summary_shows_what_the_pc_can_do() -> void:
	var main: Main = _open_bench()
	_put_all(main, ORDER)
	var block: BuildSheet = _bench(main).sheet
	equal(block.text_of("price"), "$800.00", "eight parts of 100 dollars")
	equal(block.text_of("now"), "275", "65 + 120 + 4 x 10 + 50")
	equal(block.text_of("full"), "275 of 450", "the same for a full PC")
	equal(block.text_of("speed"), "1.32", "4.4 x 30 percent")
	equal(block.text_of("memory"), "6", "the memory of the card")
	equal(block.text_of("model"), "0.31", "6 / 19.2, rounded down")
	for name: String in BuildSheet.CELLS:
		check(not block.tip_of(name).is_empty(), "%s has a tooltip" % name)
	_close(main)


func test_memory_uses_free_slots() -> void:
	var main: Main = _open_bench([TestParts.make("memory", {"id": "kit_2"})])
	_put_all(main, ["case", "motherboard", "memory"])
	equal(_put(main, "kit_2", "memory", 1), "", "a second kit")
	equal(_bench(main).desk.build.parts_in("memory").size(), 2, "both kits")
	equal(_bench(main).take_out("memory", 1), "", "the first kit comes out")
	equal(_bench(main).desk.hand.id, "memory", "it is the correct kit")
	_close(main)


# ---------------------------------------------------------------- the machine at the rack

## A garage with one PC, and the keys of this PC.
func _open_machine(card: Dictionary = {}) -> Main:
	var main: Main = _open()
	var build: PcBuild = PcBuild.new()
	for type: String in ORDER:
		main.state.buy(type)
		build.place(TestParts.make(type, card if type == "gpu" else {}))
	_deliver(main)
	equal(main.state.assemble(build, "Rig 1"), "", "assemble")
	main.show_scene("rack")
	main.go("rack/%d" % main.state.machines[0].id)
	main.advance(0.0)
	return main


func test_player_trains_a_model() -> void:
	var main: Main = _open_machine()
	_rack(main).keys.train_key.pressed.emit()
	var form: TrainForm = _rack(main).form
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
	check(_rack(main).run_paper.visible,
			"the panel shows the run")
	main.state.runs[0].done_hours = main.state.runs[0].total_hours * 0.5
	main.state.changed.emit()
	main.advance(0.0)
	check(_rack(main).run_paper.done_label.text.contains("50"), "the progress")
	near(_rack(main).run_paper.chart.progress, 0.5, 0.001, "the chart follows the run")
	_close(main)


func test_training_form_shows_the_reason() -> void:
	var main: Main = _open_machine()
	_rack(main).keys.train_key.pressed.emit()
	var form: TrainForm = _rack(main).form
	form.size_slider.value = 1.0
	form.refresh()
	check(form.start_button.disabled, "a model of 1 billion does not fit in 6 GB")
	check(form.reason_label.text.contains("19.2"), "the reason: %s" % form.reason_label.text)
	form.size_slider.value = 0.1
	form.name_field.text = " "
	form.refresh()
	check(form.start_button.disabled, "a model needs a name")
	_close(main)


func test_the_training_form_says_when_a_model_is_not_better() -> void:
	var main: Main = _open_machine()
	main.go("rack/%d" % main.state.machines[0].id)
	_rack(main).keys.train_key.pressed.emit()
	var form: TrainForm = _rack(main).form
	form.size_slider.value = 0.1
	form.tokens_slider.value = 2.0
	check(not form.better_label.visible, "the first model has nothing to compare with")
	_add_model(main, "Kevin", 16.0)
	form.refresh()
	check(form.better_label.visible, "the same size and text")
	check(form.better_label.text.begins_with("Kevin has 16 of 100."), form.better_label.text)
	form.tokens_slider.value = 20.0
	form.refresh()
	check(not form.better_label.visible, "more text is better")
	_close(main)


func test_training_form_shows_memory_time_cost_and_quality() -> void:
	var main: Main = _open_machine()
	_rack(main).keys.train_key.pressed.emit()
	var form: TrainForm = _rack(main).form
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
	_rack(main).keys.train_key.pressed.emit()
	_rack(main).form.start_button.pressed.emit()
	main.advance(0.0)
	_rack(main).keys.stop_key.pressed.emit()
	equal(main.state.runs.size(), 1, "the run continues until the answer")
	_rack(main).keys.ask.yes_button.pressed.emit()
	equal(main.state.runs.size(), 0, "the run ended")
	_close(main)


func test_sell_and_take_apart_ask_first() -> void:
	var main: Main = _open_machine()
	var cash: float = main.state.cash
	_rack(main).keys.sell_key.pressed.emit()
	equal(main.state.machines.size(), 1, "the machine stays until the answer")
	check(_rack(main).keys.ask.is_asking(), "a question")
	_rack(main).keys.ask.no_button.pressed.emit()
	check(not _rack(main).keys.ask.is_asking(), "the question is gone")
	_rack(main).keys.sell_key.pressed.emit()
	_rack(main).keys.ask.yes_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.machines.size(), 0, "the machine is sold")
	near(main.state.cash - cash, 480.0, 0.01, "60 percent of 800 dollars")
	check(not _rack(main).keys.visible, "the box of a machine that is gone closes")
	_close(main)
	main = _open_machine()
	_rack(main).keys.workshop_key.pressed.emit()
	_bench(main).apart_button.pressed.emit()
	equal(main.state.machines.size(), 1, "the machine stays until the answer")
	_bench(main).ask.yes_button.pressed.emit()
	equal(main.state.inventory.size(), 8, "all parts are back")
	_close(main)


func test_busy_machine_cannot_be_sold() -> void:
	var main: Main = _open_machine()
	_rack(main).keys.train_key.pressed.emit()
	_rack(main).form.start_button.pressed.emit()
	main.advance(0.0)
	main.press_escape()
	check(_rack(main).keys.sell_key.disabled, "sell")
	check(_rack(main).keys.workshop_key.disabled, "take apart")
	check(not _rack(main).keys.sell_key.tooltip_text.is_empty(), "the reason")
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
	_computer(main).desktop.icons["models"].pressed.emit()
	equal(_computer(main).desktop.front(), "models", "the window is open")
	check(_computer(main).desktop.is_shown("shop"), "the shop stays open behind it")
	check(_computer(main).models.empty_label.is_visible_in_tree() or _computer(main).models.empty_card.visible,
			"the empty screen says what to do")
	_close(main)


func test_player_releases_and_serves_a_model() -> void:
	var main: Main = _open_machine()
	var model: AiModel = _add_model(main, "Kevin", 10.0)
	main.go("computer/models")
	equal(_computer(main).models.selected_id, model.id, "the only model is selected")
	_computer(main).models.release_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.live_model_id, model.id, "the model is on sale")
	check(_computer(main).models.step_card.visible, "the next step shows")
	check(_computer(main).models.step_label.text.contains("serve"), "it says serve: %s" % _computer(main).models.step_label.text)
	_computer(main).models.serve_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.machines[0].job, Machine.Job.SERVE, "the machine serves")
	check(not _computer(main).models.step_card.visible, "the step is complete")
	for hour: int in 48:
		main.state.step_hour()
	main.advance(0.0)
	check(_computer(main).models.users_label.text != "0", "users: %s" % _computer(main).models.users_label.text)
	for label: Label in [_computer(main).models.users_label, _computer(main).models.target_label,
			_computer(main).models.capacity_label, _computer(main).models.income_label]:
		check(not label.tooltip_text.is_empty(), "%s has a tooltip" % label.text)
	_close(main)


func test_next_step_with_no_free_machine() -> void:
	var main: Main = _open_machine()
	var model: AiModel = _add_model(main, "Kevin", 10.0)
	main.state.release(model.id)
	_rack(main).keys.train_key.pressed.emit()
	_rack(main).form.start_button.pressed.emit()
	main.go("computer/models")
	main.advance(0.0)
	check(_computer(main).models.step_card.visible, "nobody serves the model")
	check(not _computer(main).models.serve_button.visible, "no machine is free")
	check(_computer(main).models.step_label.text.contains("busy"), "why: %s" % _computer(main).models.step_label.text)
	_close(main)


func test_price_field() -> void:
	var main: Main = _open()
	main.state.release(_add_model(main, "Kevin", 10.0).id)
	main.go("computer/models")
	_computer(main).models.enter_price("12.5")
	equal(main.state.price, 12.5, "a good price")
	check(not _computer(main).models.price_error.visible, "no error")
	for bad: String in ["", "free", "0", "-5", "1001", "nan", "8,50"]:
		_computer(main).models.enter_price(bad)
		equal(main.state.price, 12.5, "%s does not change the price" % bad)
		check(_computer(main).models.price_error.visible, "%s shows the reason" % bad)
		equal(_computer(main).models.price_field.text, "12.50", "the field shows the old price")
	_computer(main).models.enter_price("$9")
	equal(main.state.price, 9.0, "a dollar sign is no problem")
	check(not _computer(main).models.price_error.visible, "the reason goes away")
	_close(main)


func test_price_hint_has_words_and_no_fair_price() -> void:
	var fair: float = 8.0
	var words: Dictionary[String, bool] = {}
	for price: float in [2.0, 6.0, 8.0, 12.0, 40.0]:
		var text: String = ModelsApp.price_words(price, fair)
		words[text] = true
		for digit: int in 10:
			check(not text.contains(str(digit)), "no number in: %s" % text)
	equal(words.size(), 5, "five different hints")
	check(ModelsApp.price_words(12.0, fair).contains("high"), "high")
	check(ModelsApp.price_words(6.0, fair).contains("low"), "low")


func test_chat_answers_word_by_word() -> void:
	var main: Main = _open()
	_computer(main).chat.book = ChatBook.from_text(CHAT)
	_add_model(main, "Kevin", 0.0)
	main.go("computer/models")
	var chat: ChatApp = _computer(main).chat
	_computer(main).models.chat_button.pressed.emit()
	equal(chat.title, "Talk to Kevin", "the window has the name of the model")
	chat.ask_question("who")
	equal(chat.answer_text(), "", "no word at the start")
	chat.advance(1.05 / ChatApp.words_per_second(0.0))
	equal(chat.answer_text(), "one", "one word")
	chat.advance(100.0)
	equal(chat.answer_text(), "one two three four five six", "the full answer")
	check(ChatApp.words_per_second(90.0) > ChatApp.words_per_second(10.0) * 2.0, "better is faster")
	_close(main)


func test_chat_memory_is_in_the_state() -> void:
	var main: Main = _open()
	_computer(main).chat.book = ChatBook.from_text(CHAT)
	_add_model(main, "Kevin", 0.0)
	main.go("computer/models")
	_computer(main).models.chat_button.pressed.emit()
	_computer(main).chat.ask_question("who")
	check(main.state.text_memory.has("chat"), "the state keeps the answers")
	main.state.happened.emit({"type": "breaker_tripped", "hour": 0})
	check(main.state.text_memory.has("chat"), "an event does not remove them")
	_close(main)


## The simulation knows only the id of a goal. The player reads its name.
func test_a_goal_shows_its_name_and_the_game_goes_on() -> void:
	var main: Main = _open()
	main.deck = TextDeck.from_text(
			'{"goal_done":{"fact":"Goal: {name}.","dry":["Oh."],"absurd":["Hm."]}}')
	main.clock.select(4)
	var event: Dictionary = {"type": "goal_done", "goal": "second_pc", "hour": 0}
	main.state.happened.emit(event)
	var goals: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Main.GOAL_FILE))
	equal(main.notices.card(0).fact, "Goal: %s." % goals["second_pc"]["name"], "the card")
	equal(main.deck.errors, PackedStringArray(), "each value is there")
	equal(main.clock.index, 4, "the speed stays")
	check(not event.has("name"), "the event of the state does not change")
	_close(main)


# ---------------------------------------------------------------- saves, menu, and guide

func test_game_continues_from_a_save() -> void:
	var main: Main = _open_machine()
	_computer(main).chat.book = ChatBook.from_text(CHAT)
	_add_model(main, "Kevin", 0.0)
	main.go("computer/models")
	_computer(main).models.chat_button.pressed.emit()
	_computer(main).chat.ask_question("who")
	equal(main.save_now(), "", "the save is good")
	var before: Dictionary = main.state.to_dict()
	main.free()
	main = _start()
	equal(JSON.stringify(main.state.to_dict(), "", true, true),
			JSON.stringify(before, "", true, true), "the same game")
	equal(main.notices.card_count(), 0, "a good save has no message")
	_close(main)


func test_saves_each_30_seconds() -> void:
	var main: Main = _open()
	for frame: int in 116:
		main.advance(0.25)
	check(not FileAccess.file_exists(SAVES + "/slot_1/save.json"), "no save after 29 seconds")
	for frame: int in 8:
		main.advance(0.25)
	check(FileAccess.file_exists(SAVES + "/slot_1/save.json"), "a save after 31 seconds")
	_close(main)


func test_saves_at_an_important_event_and_at_the_exit() -> void:
	var main: Main = _open()
	main.state.happened.emit({"type": "cash_negative", "cash": -1, "hour": 0})
	main.advance(0.0)
	check(not FileAccess.file_exists(SAVES + "/slot_1/save.json"), "the first of two frames")
	main.advance(0.0)
	check(FileAccess.file_exists(SAVES + "/slot_1/save.json"), "the event")
	_close(main)
	main = _open()
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	check(FileAccess.file_exists(SAVES + "/slot_1/save.json"), "the exit")
	_close(main)


func test_damaged_save_tells_the_player() -> void:
	var main: Main = _open()
	main.save_now()
	main.free()
	var file: FileAccess = FileAccess.open(SAVES + "/slot_1/save.json", FileAccess.WRITE)
	file.store_string("{ this is not a save")
	file.close()
	main = _start()
	equal(main.notices.card_count(), 1, "one message")
	check(main.notices.card(0).fact.contains("damaged"), "it says why")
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
	main.set_speed(0)
	for second: int in 32:
		main.advance(1.0)
	equal(main.notices.card_count(), 1, "the save of each 30 seconds fails")
	for time: int in 3:
		check(not main.save_now().is_empty(), "the save fails")
	Engine.print_error_messages = true
	equal(main.notices.card_count(), 1, "one message")
	main.advance(0.25)
	check(main.state != null, "the game continues")
	_close(main)


func test_escape_opens_the_menu_last() -> void:
	var main: Main = _open()
	main.go("computer/shop")
	main.press_escape()
	equal(main.scene_name, "garage", "the player goes back to the garage")
	check(_computer(main).desktop.is_shown("shop"), "the shop stays open")
	check(not main.menu.is_open(), "no menu")
	main.press_escape()
	check(main.menu.is_open(), "the menu opens")
	main.advance(0.25)
	main.advance(0.25)
	equal(main.state.hour, 0, "the time stops")
	main.press_escape()
	check(not main.menu.is_open(), "the menu closes")
	main.advance(0.25)
	main.advance(0.25)
	equal(main.state.hour, 1, "the time continues")
	_close(main)


func test_workbench_shows_the_parts_on_the_way() -> void:
	var main: Main = _open()
	main.show_scene("workshop")
	main.set_speed(0)
	for id: String in ["case", "gpu", "gpu"]:
		main.state.buy(id)
	main.advance(0.0)
	equal(_bench(main).list.state_of("gpu"), "on the way", "the list says it")
	check(_bench(main).hint_label.text.contains("paused"), _bench(main).hint_label.text)
	check(not _bench(main).take("case"), "a part on the way does not go into the hand")
	_bench(main)._on_place("case", 0)
	equal(main.scene_name, "workshop", "the shop stays closed")
	check(_bench(main).message_label.text.contains("way"), _bench(main).message_label.text)
	main.set_speed(2)
	check(_bench(main).hint_label.text.contains("4 seconds"), _bench(main).hint_label.text)
	_deliver(main)
	equal(_bench(main).list.state_of("gpu"), "free", "nothing is on the way")
	check(_bench(main).take("case"), "the part is here")
	_bench(main).put_back()
	_close(main)


func test_serve_card_says_when_more_machines_do_not_help() -> void:
	var main: Main = _open_machine()
	# One PC holds all users of a weak model.
	main.state.release(_add_model(main, "Kevin", 5.0).id)
	var other: Machine = _add_machine(main, 100.0)
	main.state.serve(other.id)
	main.go("rack/%d" % main.state.machines[0].id)
	main.advance(0.0)
	check(_rack(main).keys.serve_key.tooltip_text.contains("already"), _rack(main).keys.serve_key.tooltip_text)
	_close(main)


func test_old_event_cards_go_away_with_the_screen() -> void:
	var main: Main = _open()
	main.tell("Old.")
	main.notices.card(0).age = 5.0
	main.tell("New.")
	main.go("computer/models")
	equal(main.notices.card_count(), 2, "both stay while the player is at the computer")
	main.go("rack")
	equal(main.notices.card_count(), 1, "one card stays")
	equal(main.notices.card(0).fact, "New.", "the new card")
	_close(main)


func test_workbench_is_free_when_the_player_comes_back() -> void:
	var main: Main = _open_bench()
	_put_all(main, ORDER)
	_bench(main).finish_button.pressed.emit()
	equal(main.scene_name, "rack", "the PC goes to the rack, and the player too")
	main.show_scene("workshop")
	check(_bench(main).hint_label.text.contains("case"), "a new build can start")
	_close(main)


## A player can continue the time in the dark, and then turn the power on.
func test_a_reset_with_too_many_watts_stops_the_time() -> void:
	var main: Main = _open_machine()
	main.set_speed(2)
	main.state.breaker_on = false
	main.state.changed.emit()
	main.advance(0.0)
	main.state.machines[0].load_watts = 99999.0
	main.state.machines[0].job = Machine.Job.RENT
	main.show_scene("garage")
	equal(main.state.reset_breaker(), "", "the power is on")
	equal(main.clock.index, 0, "the time stops")
	check(main.speed_sign.line().contains("Stop one"), "the line says what to do")
	main.advance(5.0)
	check(main.state.breaker_on, "the breaker does not trip again")
	_close(main)


func test_guide_helps_after_a_breaker_trip() -> void:
	var main: Main = _open()
	for time: int in 2:
		_add_machine(main, 2500.0).job = Machine.Job.SERVE
	main.clock.select(4)
	main.advance(0.25)
	check(not main.state.breaker_on, "the breaker tripped")
	main.show_scene("garage")
	(main.scenes["garage"] as GarageScene).room.breaker_selected.emit()
	main.advance(0.0)
	check(main.state.breaker_on, "the power is back")
	equal(main.guide.step, "power", "too many watts")
	check(not main.stage.room.note_text().is_empty(), "the line shows")
	main.state.stop(main.state.machines[0].id)
	main.advance(0.0)
	equal(main.guide.step, "paused", "the time does not run")
	main.stage.note_pressed.emit()
	equal(main.clock.speed(), 1.0, "the button continues the game")
	check(main.guide.step != "paused", "the line goes away")
	_close(main)


func _buy_all(main: Main, types: Array[String]) -> void:
	for type: String in types:
		_buy(main, type)
	main.advance(0.0)


func test_guide_leads_from_the_first_part_to_the_second_pc() -> void:
	var main: Main = _open()
	main.advance(0.0)
	equal(main.guide.step, "buy", "buy the parts")
	check(not main.stage.room.note_text().is_empty(), "the line shows at the computer")
	main.stage.note_pressed.emit()
	equal(_computer(main).shop.type, "case", "the button shows the first type")
	_buy_all(main, ["case", "motherboard", "cpu", "cooler", "memory", "storage"])
	check(main.guide.text().contains("a graphics card and a power supply"), main.guide.text())
	_buy_all(main, ["psu", "gpu"])
	equal(main.guide.step, "delivery", "a purchase says where to go next")
	check(main.guide.text().contains("08:00") and main.guide.text().contains("4 seconds"),
			"8 hours at 1x: " + main.guide.text())
	main.set_speed(0)
	check(main.guide.text().contains("paused"), "a pause: " + main.guide.text())
	main.stage.note_pressed.emit()
	equal(main.clock.speed(), 1.0, "the button continues the game")
	_deliver(main)
	equal(main.guide.step, "build", "build a PC")
	main.stage.note_pressed.emit()
	equal(main.scene_name, "workshop", "one click to go there")
	_put_all(main, ORDER)
	_bench(main).finish_button.pressed.emit()
	main.advance(0.0)
	equal(main.scene_name, "rack", "the finished PC leads to the rack")
	equal(_rack(main).selected_id(), main.state.machines[0].id, "the new PC is open")
	equal(main.guide.step, "train", "train")
	check((main._note[1] as String).is_empty(), "the player is at the place")
	_rack(main).keys.train_key.pressed.emit()
	_rack(main).form.start_button.pressed.emit()
	main.advance(0.0)
	equal(main.guide.step, "wait", "wait")
	main.stage.note_pressed.emit()
	equal(main.clock.speed(), 10.0, "the button makes the time faster")
	equal(main.guide.step, "", "nothing to do")
	main.state.stop(main.state.machines[0].id)
	var model: AiModel = _add_model(main, "Kevin", 10.0)
	equal(main.guide.step, "release", "release")
	main.stage.note_pressed.emit()
	equal(_computer(main).desktop.front(), "models", "one click to the models")
	main.state.release(model.id)
	main.advance(0.0)
	equal(main.guide.step, "serve", "serve")
	main.state.serve(main.state.machines[0].id)
	main.advance(0.0)
	check(main.guide.step != "price", "the first price is fair, so there is nothing to do")
	main.state.price = 2.0
	main.state.changed.emit()
	main.advance(0.0)
	equal(main.guide.step, "price", "a low price")
	_computer(main).models.enter_price("3")
	main.advance(0.0)
	equal(main.guide.step, "save", "a second PC")
	var second: Machine = _add_machine(main, 100.0)
	main.state.changed.emit()
	main.advance(0.0)
	equal(main.guide.step, "better", "a better model")
	equal(main.guide.path, "rack/%d" % second.id, "on the free PC")
	equal(main.state.start_training(second.id, "Parrot", 0.1, 5.0), "", "it trains")
	main.advance(0.0)
	equal(main.guide.step, "", "the player waits")
	main.state.stop(second.id)
	var better: AiModel = _add_model(main, "Parrot", 40.0)
	main.advance(0.0)
	equal(main.guide.step, "release", "the better one goes on sale")
	check(main.guide.text().contains("Parrot is better than Kevin"), main.guide.text())
	main.state.release(better.id)
	main.advance(0.0)
	equal(main.guide.step, "goal", "the guide is complete, and the goals follow")
	main.state.machines.clear()
	main.state.runs.clear()
	main.state.changed.emit()
	main.advance(0.0)
	equal(main.guide.step, "goal", "it does not come back")
	check(main.state.text_memory.has("guide"), "a save has this")
	_close(main)


func test_a_step_of_the_guide_ends_when_it_is_not_useful() -> void:
	var main: Main = _open()
	# A player who built two PCs with no help from the guide.
	var first: Machine = _add_machine(main, 100.0)
	first.build = PcBuild.new()
	var line: GuideLine = main.guide
	var state: GameState = main.state
	var memory: Dictionary = {}
	line.refresh(state, 2, memory, false)
	equal(line.step, "train", "the only PC needs a card")
	check(line.text().contains("needs a graphics card"), line.text())
	var second: Machine = _add_machine(main, 100.0)
	line.refresh(state, 2, memory, false)
	equal(line.path, "rack/%d" % second.id, "a PC with a card can train")
	state.release(_add_model(main, "Kevin", 10.0).id)
	line.refresh(state, 2, memory, false)
	equal(line.step, "serve", "nobody serves the model")
	state.serve(second.id)
	line.refresh(state, 2, memory, false)
	equal(line.step, "better", "the price is fair, and there are two PCs")
	_add_model(main, "Small", 5.0)
	line.refresh(state, 2, memory, false)
	equal(line.step, "goal", "nothing is left")
	equal(memory.get("done"), true, "the guide is complete")
	state.stop(second.id)
	line.refresh(state, 2, memory, false)
	equal(line.step, "goal", "it does not come back")
	_close(main)


func test_the_guide_does_not_ask_two_times_for_a_server() -> void:
	var main: Main = _open_machine()
	var state: GameState = main.state
	var memory: Dictionary = {}
	var id: int = state.machines[0].id
	state.release(_add_model(main, "Kevin", 10.0).id)
	main.guide.refresh(state, 2, memory, false)
	equal(main.guide.step, "serve", "the first time")
	state.serve(id)
	main.guide.refresh(state, 2, memory, false)
	equal(main.guide.step, "save", "it is done")
	state.stop(id)
	main.guide.refresh(state, 2, memory, false)
	equal(main.guide.step, "serve", "a free PC can serve")
	equal(state.start_training(id, "Next", 0.1, 5.0), "", "a second model")
	main.guide.refresh(state, 2, memory, false)
	equal(main.guide.step, "save", "a PC that trains is the choice of the player")
	_close(main)


## The first long wait of the game: one PC serves, and the player saves for the second one.
func test_the_guide_helps_while_the_player_saves() -> void:
	var main: Main = _open_machine()
	var state: GameState = main.state
	state.cash = 1.0
	state.release(_add_model(main, "Kevin", 10.0).id)
	state.serve(state.machines[0].id)
	main._guide_memory = {"served": true, "price": true}
	main.set_speed(2)
	check(main.guide.text().contains("higher speed"), main.guide.text())
	main.stage.note_pressed.emit()
	equal(main.clock.index, GuideLine.FAST, "the button makes the time faster")
	check(not main.guide.text().contains("speed") and (main._note[1] as String).is_empty(),
			"this is fast: " + main.guide.text())
	var memory: Dictionary = {"served": true, "price": true}
	var job: Dictionary = {"id": "a", "parts": PcBuild.SLOTS, "dead": [], "open": ["memory"],
		"min_tflops": 1, "min_vram_gb": 1, "pay": 110}
	state.repair_book = RepairBook.from_text(JSON.stringify([job]))
	state.hour = RepairBook.DAYS * 24
	check(state.repair_offer() != null, "there is an offer")
	main.guide.refresh(state, 2, memory, false)
	equal(main.guide.path, "computer/jobs", "the offer")
	check(main.guide.text().contains("$110.00"), main.guide.text())
	equal(state.take_repair(), "", "the player takes it")
	main.guide.refresh(state, 2, memory, false)
	equal(main.guide.path, JobsApp.WORKSHOP, "the repair on the workbench")
	_close(main)


func test_the_guide_helps_a_player_with_no_money_for_the_first_pc() -> void:
	var main: Main = _open()
	for type: String in ["case", "gpu", "gpu"]:
		main.state.inventory.append(type)
	main.state.cash = 10.0
	main.state.changed.emit()
	main.advance(0.0)
	equal(main.guide.path, "computer/inventory", "a sale brings money")
	check(main.guide.text().contains("Sell"), main.guide.text())
	_close(main)


func test_the_line_with_the_goal_can_go_away() -> void:
	var main: Main = _open()
	main._guide_memory = {"done": true}
	main.state.changed.emit()
	main.advance(0.0)
	check(not main.guide.text().is_empty() and main.guide.can_hide, "the line shows")
	equal(main.guide.text(), "Goal: A second PC. Now 0 of 2.", "the first goal")
	main.stage.note_pressed.emit()
	check(main.is_at("computer/goals"), "one click to the goals")
	check((main._note[1] as String).is_empty(), "the player is at the place")
	main.stage.note_hidden.emit()
	check(main.stage.room.note_text().is_empty(), "the player hides it")
	var goals: GoalsApp = _computer(main).goals
	check(not goals.line_box.button_pressed, "the program knows it")
	equal(main.save_now(), "", "the save")
	main.play(GameState.create(main.catalog, 5))
	check(goals.line_box.button_pressed, "a new game has the line")
	main.play(main.store.load_latest(main.catalog))
	check(not goals.line_box.button_pressed and main.stage.room.note_text().is_empty(), "a load keeps the choice")
	goals.line_box.button_pressed = true
	check(not main.stage.room.note_text().is_empty(), "the line is back")
	main.state.goals_done.assign(Goals.LIST)
	main.state.changed.emit()
	main.advance(0.0)
	check(main.stage.room.note_text().is_empty(), "no goal is left")
	_close(main)


func test_a_delivery_is_no_news_after_the_guide() -> void:
	var main: Main = _open()
	main.state.buy("case")
	var memory: Dictionary = {"done": true}
	main.guide.refresh(main.state, 2, memory, false)
	equal(main.guide.step, "goal", "the player knows how a delivery works")
	main.guide.refresh(main.state, 0, memory, false)
	equal(main.guide.step, "delivery", "but a pause stops it")
	_close(main)


func test_building_and_buying_return_a_fast_clock_to_normal() -> void:
	var main: Main = _open()
	main.set_speed(6)
	main.show_scene("workshop")
	equal(main.clock.speed(), 1.0, "a person builds at 1x")
	main.set_speed(5)
	main.go("computer/shop")
	equal(main.clock.speed(), 1.0, "a person opens the shop at 1x")
	main.set_speed(5)
	_buy_all(main, ["case"])
	equal(main.clock.speed(), 1.0, "a purchase")
	main.set_speed(5)
	main.show_scene("rack")
	main.show_scene("computer")
	equal(main.clock.speed(), 30.0, "a look at the computer does not change the speed")
	main.set_speed(0)
	main.show_scene("workshop")
	equal(main.clock.speed(), 0.0, "a pause stays")
	_close(main)


func test_finished_training_leads_to_the_new_model() -> void:
	var main: Main = _open_machine()
	main.deck = TextDeck.from_text('{"training_done":{"fact":"Ready.","dry":["Oh."],"absurd":["Hm."]}}')
	var model: AiModel = _add_model(main, "Kevin", 10.0)
	_add_model(main, "Parrot", 20.0)
	main.state.happened.emit({"type": "training_done", "name": "Kevin", "quality": 10,
			"model_id": model.id, "hour": 0})
	main.go("computer/models")
	var card: OsNotices.Card = main.notices.card(0)
	check(card.button != null, "the card has a button")
	card.button.pressed.emit()
	equal(main.scene_name, "computer", "one click to the computer")
	equal(_computer(main).desktop.front(), "models", "the models are open")
	equal(_computer(main).models.selected_id, model.id, "the new model shows")
	equal(main.notices.card_count(), 0, "the card is gone")
	main.tell("Fact.", false, "Go to the rack", "rack")
	main.show_scene("rack")
	equal(main.notices.card_count(), 0, "a card that leads to this scene goes away")
	_close(main)


func test_a_message_waits_on_the_computer_and_a_note_says_it_in_the_room() -> void:
	var main: Main = _open()
	main.deck = TextDeck.from_text(
			'{"delivery":{"fact":"A long text with {names}.","dry":["Oh."],"absurd":["Hm."]}}')
	main._guide_memory = {"done": true, "no_goals": true}
	main.show_scene("garage")
	check(main.stage.room.note_text().is_empty(), "no note")
	main.state.happened.emit({"type": "delivery", "names": "a case", "hour": 0})
	check(not main.stage.room.note_text().is_empty(), "a note")
	equal(main.guide.text(), "The parts are here.", "it has a few words")
	equal(main.guide.path, "workshop", "it leads to the parts")
	equal(main.notices.card(0).fact, "A long text with a case.", "the computer has the full text")
	equal(main.stage.room.label_text("computer")[1], "The parts are here.", "the label of the monitor tells it")
	check(main.stage.is_waiting, "the light on the monitor says so")
	main.show_scene("computer")
	check(not main.stage.is_waiting, "the player reads it")
	check(main.stage.room.note_text().is_empty(), "so the note does not repeat it")
	equal(main.notices.card_count(), 1, "the player can read it now")
	main.notices._process(1.0)
	equal(main.notices.card_count(), 1, "one second is too short")
	main.notices._process(60.0)
	equal(main.notices.card_count(), 0, "and then it goes away")
	_close(main)


func test_an_important_message_stays_until_the_player_closes_it() -> void:
	var notices: OsNotices = OsNotices.new()
	notices.size = Vector2(880.0, 590.0)
	for index: int in OsNotices.MAX_CARDS + 1:
		notices.show_event("Event %d.\nA joke." % index, true)
	equal(notices.card_count(), OsNotices.MAX_CARDS, "the boxes that show")
	equal(notices.waiting_count(), 1, "the message that waits")
	notices._process(1000.0)
	equal(notices.card(0).fact, "Event 0.", "nobody closed it")
	notices.card(0).close_button.pressed.emit()
	equal(notices.card(0).fact, "Event 1.", "the player closed it")
	equal(notices.card_count(), OsNotices.MAX_CARDS, "the next message takes the free place")
	for index: int in range(1, notices.card_count()):
		check(notices.card(index - 1).get_rect().end.y <= notices.card(index).position.y, "no box covers a different one")
	check(Rect2(Vector2.ZERO, notices.size).encloses(notices.card(0).get_rect()), "all are on the screen")
	notices.show_event("   ", false)
	equal(notices.waiting_count(), 0, "an empty text is no message")
	notices.free()


## Each text must fit on the paper on the monitor, also with the longest names and numbers.
func test_each_text_of_the_guide_fits_on_the_note() -> void:
	var main: Main = _open()
	var line: GuideLine = main.guide
	var state: GameState = main.state
	var texts: Dictionary[String, String] = {}
	var look: Callable = func(speed: int, memory: Dictionary, is_back: bool = false) -> void:
		line.refresh(state, speed, memory, is_back)
		texts[line.text()] = line.action()
	for count: int in ORDER.size():
		look.call(2, {})
		state.cash = 1.0
		look.call(2, {})
		state.cash = 1000.0
		state.inventory.append(ORDER[count])
	look.call(2, {})
	for type: String in ORDER:
		state.inventory = [] as Array[String]
		for other: String in ORDER:
			if other != type:
				state.inventory.append(other)
		look.call(2, {})
		state.cash = 1.0
		look.call(2, {})
		state.cash = 1000.0
	state.inventory = [] as Array[String]
	for type: String in ORDER:
		equal(state.buy(type), "", "an order")
	look.call(1, {})
	look.call(0, {})
	state.orders.clear()
	var long: String = "The Very Loud Machine 24"
	var first: Machine = _add_machine(main, 100.0)
	first.name = long.left(20)
	look.call(2, {})
	var card: PcBuild = first.build
	first.build = PcBuild.new()
	look.call(2, {})
	first.build = card
	var model: AiModel = _add_model(main, long, 10.0)
	look.call(2, {})
	state.release(model.id)
	look.call(2, {})
	state.serve(first.id)
	state.price = 2.0
	look.call(2, {})
	for part: Part in first.build.all_parts():
		part.price = 1249.99
	look.call(2, {"price": true})
	look.call(5, {"price": true})
	state.cash = 100000.0
	look.call(2, {"price": true})
	state.inventory.assign(ORDER)
	look.call(2, {"price": true})
	_add_machine(main, 100.0).name = long.left(20)
	look.call(2, {"price": true})
	_add_model(main, long, 60.0)
	look.call(2, {"price": true})
	state.breaker_on = false
	look.call(2, {})
	state.breaker_on = true
	look.call(0, {}, true)
	for machine: Machine in state.machines:
		machine.load_watts = 12500.0
		machine.job = Machine.Job.SERVE
	look.call(2, {})
	check(texts.size() >= 28, "each step gave its text: %d" % texts.size())
	for machine: Machine in state.machines:
		machine.load_watts = 100.0
	state.cash = 99999.99
	for id: String in Goals.LIST:
		state.goals_done.assign(Goals.LIST.filter(func(other: String) -> bool: return other != id))
		look.call(2, {"done": true})
		equal(line.step, "goal", "the goal %s" % id)
	for type: String in Main.NOTES:
		var note: Array = Main.NOTES[type]
		var words: Dictionary = {"name": GuideLine.short(long), "machine": GuideLine.short(long)}
		texts[(note[0] as String).format(words)] = note[1]
	for text: String in texts:
		check(text.length() <= GuideLine.MOST_LETTERS, "%d letters: %s" % [text.length(), text])
		check(texts[text].length() <= GuideLine.MOST_ACTION, "%d letters: %s" % [texts[text].length(), texts[text]])
	_close(main)


func test_the_note_is_easy_to_read_in_a_dark_room() -> void:
	for level: float in [0.0, 0.2, 0.5, 1.0]:
		var light: float = GarageRoom.note_light(level, true)
		var ratio: float = Tone.contrast(GarageRoom.NOTE_FACE * light, GarageRoom.NOTE_INK * light)
		check(ratio >= 4.5, "the light %.1f gives a contrast of %.1f" % [level, ratio])
