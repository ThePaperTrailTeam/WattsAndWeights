extends TestCase
## Tests of the workshop: the rules for a place, the way of a PC from the rack and back, and
## the screen. The runner has no tree, so a test calls the scene itself.

const SCENE: String = "res://ui/main.tscn"
const PAST: String = "2019-01-31"
const TEXTS: String = '{"breaker_tripped":{"fact":"It tripped.","dry":["Dark."],"absurd":["Mice."]}}'
const ORDER: Array[String] = [
	"case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "gpu",
]


# ---------------------------------------------------------------- the rules of the desk

## A desk with one free part of each type, and more parts.
func _desk(more: Array[Part] = [], changes: Dictionary[String, Dictionary] = {}) -> BuildDesk:
	var catalog: Catalog = Catalog.new()
	var state: GameState = GameState.create(catalog, 1)
	for type: String in ORDER:
		var values: Dictionary = {"launch": PAST}
		values.merge(changes.get(type, {}))
		catalog.add(TestParts.make(type, values))
		state.inventory.append(type)
	for part: Part in more:
		catalog.add(part)
		state.inventory.append(part.id)
	equal(catalog.errors.size(), 0, ", ".join(catalog.errors))
	var desk: BuildDesk = BuildDesk.new()
	desk.bind(state)
	return desk


func _part(type: String, id: String, changes: Dictionary = {}) -> Part:
	var values: Dictionary = {"id": id, "launch": PAST}
	values.merge(changes)
	return TestParts.make(type, values)


func _put(desk: BuildDesk, ids: Array[String]) -> void:
	for id: String in ids:
		check(desk.take(id), "%s goes into the hand" % id)
		equal(desk.drop(desk.hand.type), "", "%s fits" % id)


func test_a_small_case_has_room_for_a_thick_card() -> void:
	var desk: BuildDesk = _desk([], {"case": {"forms": ["ITX"]},
			"motherboard": {"form": "ITX", "memory_slots": 2, "pcie_slots": 1}, "gpu": {"slots": 3}})
	_put(desk, ["case", "motherboard", "gpu"])


func test_a_thick_card_covers_the_next_slot_of_a_small_board() -> void:
	var small: Dictionary[String, Dictionary] = {
		"case": {"forms": ["mATX"]}, "motherboard": {"form": "mATX", "pcie_slots": 2}}
	var more: Array[Part] = [
		_part("gpu", "thick", {"name": "Thick card", "slots": 2.7}), _part("gpu", "thin", {"slots": 2})]
	var desk: BuildDesk = _desk(more, small)
	_put(desk, ["case", "motherboard", "thick"])
	desk.take("thin")
	check(not desk.fits("gpu", 1), "no light on the covered slot")
	equal(desk.drop("gpu", 1), "Thick card is 2.7 slots thick. It covers the next card slot.", "the reason")
	desk = _desk(more, small)
	_put(desk, ["case", "motherboard", "thin"])
	desk.take("thick")
	equal(desk.drop("gpu", 1), "Thick card is 2.7 slots thick, but the case has room for 2 slots here.", "the last card")
	desk = _desk(more, {"motherboard": {"form": "ATX", "pcie_slots": 2}})
	_put(desk, ["case", "motherboard", "thick"])
	desk.take("thin")
	equal(desk.drop("gpu", 1), "", "a large board has the room")


func test_each_memory_slot_is_a_place() -> void:
	for count: int in [2, 4, 8]:
		var desk: BuildDesk = _desk([_part("memory", "kit_2")], {"motherboard": {"memory_slots": count}})
		equal(desk.places("memory"), 0, "no place before the board")
		_put(desk, ["case", "motherboard"])
		equal(desk.places("memory"), count, "%d places" % count)
		desk.take("memory")
		var fit: Array[int] = []
		for index: int in count:
			if desk.fits("memory", index):
				fit.append(index)
		var want: Array[int] = [1, 3]
		if count == 2:
			want = [0, 1]
		equal(fit, want, "the slots of the first kit on %d" % count)
		equal(desk.drop("memory", 0), "", "one action places the kit")
		equal(desk.take("kit_2"), true, "the second kit")
		equal(desk.drop("memory", 0).is_empty(), count > 2, "it needs two more slots")


func test_four_sticks_fill_four_slots() -> void:
	var desk: BuildDesk = _desk([_part("memory", "kit_2")])
	_put(desk, ["case", "motherboard", "memory", "kit_2"])
	equal(desk.kit_places(1), PackedInt32Array([1, 3]), "the first kit")
	equal(desk.kit_places(0), PackedInt32Array([0, 2]), "the second kit")
	for index: int in 4:
		check(desk.part_at("memory", index) != null, "slot %d has a stick" % index)
	equal(desk.take_out("memory", 3), "", "one action takes the kit out")
	equal(desk.hand.id, "memory", "the correct kit")
	equal(desk.part_at("memory", 1).id, "kit_2", "the other kit gets the first slots")
	equal(desk.part_at("memory", 0), null, "and two slots are free")


func test_board_comes_before_its_parts() -> void:
	var desk: BuildDesk = _desk()
	desk.take("cpu")
	check(desk.drop("cpu").contains("case"), "the case is first")
	equal(desk.hand, null, "the part went back")
	_put(desk, ["case"])
	for type: String in BuildDesk.ON_BOARD:
		equal(desk.places(type), 0, "%s has no place yet" % type)
		desk.take(type)
		check(desk.drop(type).contains("motherboard"), "%s needs the board" % type)


func test_a_part_below_a_different_part_stays() -> void:
	var desk: BuildDesk = _desk()
	_put(desk, ["case", "motherboard", "cpu", "cooler"])
	check(desk.take_out("cpu").contains("cooler"), "the cooler is on the processor")
	check(desk.take_out("motherboard").contains("motherboard"), "parts are on the board")
	check(desk.take_out("case").contains("not empty"), "the case is full")
	equal(desk.take_out("cooler"), "", "the cooler comes out")
	desk.put_back()
	equal(desk.take_out("cpu"), "", "then the processor")


func test_no_card_place_is_below_the_floor_of_the_case() -> void:
	var desk: BuildDesk = _desk([], {"motherboard": {"pcie_slots": 7}})
	_put(desk, ["case", "motherboard"])
	var box: Part = desk.part_at("case")
	var floor_y: float = PartSizes.size_mm(box, PartSizes.View.FREE).y - PartSizes.BASEMENT
	check(desk.places("gpu") >= 2, "room for two cards")
	for index: int in desk.places("gpu"):
		var top: float = PartSizes.BOARD_AT.y \
				+ PartSizes.card_slot(desk.part_at("motherboard"), index).y
		check(top + 38.0 <= floor_y + 2.0, "a card of 38 mm in place %d" % index)


func test_free_parts_are_in_the_order_of_the_drawing() -> void:
	var desk: BuildDesk = _desk([_part("gpu", "cheap", {"price": 10})])
	equal(desk.free_ids(), ["case", "motherboard", "cpu", "cooler", "psu", "memory", "storage",
			"cheap", "gpu"] as Array[String], "by type, and the cheap part first")
	desk.take("cheap")
	check(not desk.free_ids().has("cheap"), "a part in the hand is not free")


func test_plan_has_the_watts_of_the_full_pc() -> void:
	var desk: BuildDesk = _desk()
	_put(desk, ["case", "motherboard"])
	equal(desk.plan().all_parts().size(), 8, "a free part for each type")
	near(desk.plan().load_watts(), 275.0, 0.01, "the watts of all of them")


# ---------------------------------------------------------------- a PC from the rack

func _desk_with_machine(more: Array[Part] = []) -> BuildDesk:
	var desk: BuildDesk = _desk(more)
	_put(desk, ORDER)
	equal(desk.finish("Rig 1"), "", "the PC goes to the rack")
	equal(desk._state.machines.size(), 1, "one machine")
	return desk


## All parts of the player: free, and in the machines.
func _all_ids(state: GameState) -> Array[String]:
	var ids: Array[String] = state.inventory.duplicate()
	for machine: Machine in state.machines:
		for part: Part in machine.build.all_parts():
			ids.append(part.id)
	ids.sort()
	return ids


func test_a_pc_comes_back_whole_and_returns_with_a_new_card() -> void:
	var desk: BuildDesk = _desk_with_machine([_part("gpu", "gpu_2"), _part("memory", "kit_2")])
	var state: GameState = desk._state
	var id: int = state.machines[0].id
	var before: Array[String] = _all_ids(state)
	desk.open_machine(id)
	equal(desk.build.all_parts().size(), 8, "all parts are in place")
	equal(desk.kit_places(1), PackedInt32Array([1, 3]), "the memory too")
	check(not desk.is_changed(), "nothing is new")
	equal(desk.finish_problem(), "", "it can go back at once")
	equal(desk.take_out("gpu"), "", "the old card comes out")
	desk.put_back()
	equal(desk.free_count("gpu"), 1, "it is a free part on the desk")
	_put(desk, ["gpu_2", "kit_2"])
	check(desk.is_changed(), "the PC is different")
	equal(state.machines[0].build.parts_in("gpu")[0].id, "gpu", "the rack has the old PC until the end")
	equal(_all_ids(state), before, "no part is lost or doubled in the middle")
	equal(desk.finish("Rig 1b"), "", "back to the rack")
	equal(state.machines.size(), 1, "the same machine")
	equal([state.machines[0].id, state.machines[0].name], [id, "Rig 1b"], "its id and its new name")
	equal(state.machines[0].build.parts_in("gpu")[0].id, "gpu_2", "the new card")
	equal(state.inventory, ["gpu"] as Array[String], "the old card is free")
	equal(_all_ids(state), before, "no part is lost or doubled")


func test_a_pc_that_is_not_complete_stays_whole_in_the_rack() -> void:
	var desk: BuildDesk = _desk_with_machine()
	var state: GameState = desk._state
	desk.open_machine(state.machines[0].id)
	desk.empty()
	check(desk.finish_problem().contains("case"), "the reason")
	check(not desk.finish("Rig").is_empty(), "it cannot go back with no parts")
	var saved: GameState = GameState.from_dict(state.to_dict(), state.catalog)
	equal(saved.machines[0].build.all_parts().size(), 8, "a save in the middle has the whole PC")
	equal(saved.inventory.size(), 0, "and no part two times")
	desk.clear()
	equal(state.machines[0].build.all_parts().size(), 8, "an undo has the whole PC")


func test_a_part_of_an_open_pc_is_not_for_sale_in_the_shop() -> void:
	var desk: BuildDesk = _desk_with_machine([_part("gpu", "gpu_2")])
	desk.open_machine(desk._state.machines[0].id)
	equal(desk.from_inventory("gpu"), 0, "the card of the PC is not in the inventory")
	desk.take_out("gpu")
	desk.put_back()
	_put(desk, ["gpu_2"])
	equal(desk.from_inventory("gpu_2"), 1, "the new card is")


func test_a_pc_that_is_sold_leaves_the_desk() -> void:
	var desk: BuildDesk = _desk_with_machine()
	desk.open_machine(desk._state.machines[0].id)
	check(not desk.has_lost_part(), "all is there")
	desk._state.sell_machine(desk.machine_id)
	check(desk.has_lost_part(), "the PC is gone")


func test_a_pc_that_works_cannot_change() -> void:
	var desk: BuildDesk = _desk_with_machine()
	desk.open_machine(desk._state.machines[0].id)
	desk._state.machines[0].job = Machine.Job.SERVE
	check(desk.finish_problem().contains("busy"), desk.finish_problem())


# ---------------------------------------------------------------- the screen

static var SAVES: String = "user://test_workshop_%d" % OS.get_process_id()


func _open(more: Array[Part] = []) -> Main:
	var catalog: Catalog = Catalog.new()
	for type: String in ORDER:
		catalog.add(TestParts.make(type, {"launch": PAST}))
	for part: Part in more:
		catalog.add(part)
	var main: Main = (load(SCENE) as PackedScene).instantiate() as Main
	main.catalog = catalog
	main.deck = TextDeck.from_text(TEXTS)
	main.save_folder = SAVES
	main.starts_at_door = false
	main.start()
	for id: String in ORDER:
		main.state.inventory.append(id)
	for part: Part in more:
		main.state.inventory.append(part.id)
	main.show_scene("workshop")
	return main


func _close(main: Main) -> void:
	main.free()
	remove_folder(SAVES)


func _shop_floor(main: Main) -> WorkshopScene:
	return main.scenes["workshop"] as WorkshopScene


func _build_all(main: Main, ids: Array[String] = ORDER) -> void:
	for id: String in ids:
		check(_shop_floor(main).take(id), "%s goes into the hand" % id)
		equal(_shop_floor(main).drop_on(main.catalog.find(id).type), "", "%s fits" % id)


func test_the_list_tells_the_state_of_each_type() -> void:
	var main: Main = _open()
	var scene: WorkshopScene = _shop_floor(main)
	_build_all(main, ["case", "motherboard"])
	equal(scene.list.state_of("case"), "in place", "the case")
	equal(scene.list.state_of("cpu"), "free", "the processor")
	scene.take("cpu")
	equal(scene.list.state_of("cpu"), "in hand", "in the hand")
	scene.put_back()
	main.state.inventory.erase("gpu")
	main.state.changed.emit()
	main.advance(0.0)
	equal(scene.list.state_of("gpu"), "buy", "no card")
	scene.list.rows["gpu"].pressed.emit()
	equal(main.scene_name, "computer", "a click opens the shop")
	_close(main)


func test_values_change_with_the_parts() -> void:
	var main: Main = _open()
	var block: BuildSheet = _shop_floor(main).sheet
	equal(block.text_of("speed"), "no card", "no card")
	equal(block.text_of("now"), "0", "no part draws power")
	equal(block.text_of("full"), "275 of 450", "the free parts make a full PC")
	_build_all(main, ["case", "motherboard"])
	equal(block.text_of("now"), "60", "50 W and the board")
	_close(main)


## The sheet and the bench tell the same number.
func test_a_part_of_a_watt_counts_as_a_full_watt() -> void:
	var main: Main = _open([_part("gpu", "thirsty", {"watts": 500.2})])
	_build_all(main, ["case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "thirsty"])
	var scene: WorkshopScene = _shop_floor(main)
	var need: String = "%d W" % ceili(scene.desk.build.load_watts())
	equal(scene.sheet.text_of("now"), need.trim_suffix(" W"), "the parts in place")
	check(scene.sheet.text_of("full").begins_with(need.trim_suffix("W")), scene.sheet.text_of("full"))
	scene.start_test()
	scene.bench.advance(2.1)
	check(scene.bench.note.contains(need), scene.bench.note)
	_close(main)


## One trip to the shop for each part is enough, also while the first part is on the way.
func test_the_line_offers_the_next_part_while_one_is_on_the_way() -> void:
	var main: Main = _open()
	var scene: WorkshopScene = _shop_floor(main)
	main.state.inventory.clear()
	main.state.cash = 100000.0
	main.state.buy("case")
	main.advance(0.0)
	check(scene.hint_label.text.contains("arrives"), scene.hint_label.text)
	check(scene.buy_button.visible, "the player can buy the next part")
	scene.buy_button.pressed.emit()
	check(main.scenes["computer"].is_at("shop/motherboard"), "the shop shows the motherboards")
	for id: String in ORDER.slice(1):
		main.state.buy(id)
	main.show_scene("workshop")
	main.advance(0.0)
	check(not scene.buy_button.visible, "all parts are on the way")
	_close(main)


func test_the_bench_needs_all_parts() -> void:
	var main: Main = _open()
	var scene: WorkshopScene = _shop_floor(main)
	check(scene.bench.problem.contains("7 more parts"), "a card is not necessary: " + scene.bench.problem)
	_build_all(main, ["case", "motherboard", "cpu", "cooler", "memory", "storage"])
	check(scene.bench.problem.contains("1 more part."), scene.bench.problem)
	scene.switch.pressed.emit()
	equal(scene.bench.step, PowerTest.Step.WAIT, "the switch does nothing")
	check(scene.message_box.visible, "and the reason shows")
	_build_all(main, ["psu"])
	equal(scene.bench.problem, "", "ready")
	main.state.breaker_on = false
	main.state.changed.emit()
	main.advance(0.0)
	check(scene.bench.problem.contains("breaker"), scene.bench.problem)
	_close(main)


func test_a_good_pc_gets_a_green_lamp() -> void:
	var main: Main = _open()
	_build_all(main)
	var scene: WorkshopScene = _shop_floor(main)
	scene.switch.pressed.emit()
	equal(scene.bench.lamp(), "run", "the test runs")
	scene.bench.advance(1.0)
	equal(scene.bench.lamp(), "run", "it takes two seconds")
	scene.bench.advance(1.1)
	equal([scene.bench.lamp(), scene.bench.stamp, scene.list.test_stamp], ["good", "PASSED", "PASSED"], "the result")
	scene.take_out("gpu")
	equal([scene.bench.lamp(), scene.list.test_stamp], ["", ""], "a change ends the test")
	_close(main)


func test_a_pc_that_fails_says_why_and_can_go_to_the_rack() -> void:
	var main: Main = _open([_part("psu", "weak", {"capacity_w": 200}),
			_part("gpu", "hot", {"watts": 500}), _part("psu", "strong", {"capacity_w": 1000})])
	_build_all(main, ["case", "motherboard", "cpu", "cooler", "memory", "storage", "weak", "gpu"])
	var scene: WorkshopScene = _shop_floor(main)
	scene.start_test()
	scene.bench.advance(0.8)
	equal([scene.bench.lamp(), scene.bench.stamp], ["bad", "TOO WEAK"], "the test ends at once")
	check(scene.hint_label.text.contains("200 W"), scene.hint_label.text)
	check(not scene.finish_button.disabled, "it can still go to the rack")
	_build_all(main, ["strong"])
	scene.take_out("gpu")
	scene.put_back()
	_build_all(main, ["hot"])
	scene.start_test()
	scene.bench.advance(2.1)
	equal([scene.bench.lamp(), scene.bench.stamp], ["bad", "HOT"], "too hot")
	check(scene.hint_label.text.contains("°C"), scene.hint_label.text)
	equal(scene.finish(), "", "to the rack")
	_close(main)


## A PC that is too hot in a bare garage passes with the equipment, on the bench as in the rack.
func test_the_test_uses_the_equipment_of_the_garage() -> void:
	var main: Main = _open([_part("gpu", "warm", {"watts": 380}), _part("psu", "strong", {"capacity_w": 1000})])
	_build_all(main, ["case", "motherboard", "cpu", "cooler", "memory", "storage", "strong", "warm"])
	var scene: WorkshopScene = _shop_floor(main)
	scene.start_test()
	scene.bench.advance(2.1)
	equal(scene.bench.stamp, "HOT", "with no equipment")
	main.state.cash = 100000.0
	for id: String in ["garage_fan", "garage_vent", "garage_rackfans", "garage_ac"]:
		equal(main.state.buy_item(id), "", "buy %s" % id)
	main.advance(0.0)
	scene.start_test()
	scene.bench.advance(2.1)
	equal(scene.bench.stamp, "PASSED", "with all equipment: " + scene.bench.note)
	_close(main)


func test_a_pc_from_the_rack_gets_a_new_card() -> void:
	var main: Main = _open([_part("gpu", "gpu_2")])
	_build_all(main)
	var scene: WorkshopScene = _shop_floor(main)
	equal(scene.finish(), "", "the first PC")
	var machine: Machine = main.state.machines[0]
	equal(main.scene_name, "rack", "it stands in the rack")
	main.go("workshop/%d" % machine.id)
	equal(scene.sheet.name_field.text, machine.name, "the name of the PC")
	check(scene.is_at(str(machine.id)), "the path")
	equal(scene.take_out("gpu"), "", "the old card")
	scene.put_back()
	_build_all(main, ["gpu_2"])
	main.save_now()
	scene.sheet.name_field.text = "Better"
	scene.sheet.name_field.text_changed.emit("Better")
	scene.finish_button.pressed.emit()
	equal([main.state.machines.size(), machine.name], [1, "Better"], "the same machine")
	equal(machine.build.parts_in("gpu")[0].id, "gpu_2", "the new card")
	equal(main.state.inventory, ["gpu"] as Array[String], "the old card is free")
	equal(main.scene_name, "rack", "back at the rack")
	main.go("workshop/%d" % machine.id)
	scene.take_out("gpu")
	scene.clear_button.pressed.emit()
	equal(scene.desk.machine_id, 0, "the bench is empty")
	equal(machine.build.all_parts().size(), 8, "the PC is as it was")
	_close(main)


func test_a_pc_comes_apart_after_a_question() -> void:
	var main: Main = _open()
	_build_all(main)
	var scene: WorkshopScene = _shop_floor(main)
	scene.finish()
	main.go("workshop/%d" % main.state.machines[0].id)
	scene.apart_button.pressed.emit()
	check(scene.is_busy(), "a question")
	main.show_scene("rack")
	equal(main.scene_name, "workshop", "the answer comes first")
	scene.ask.yes_button.pressed.emit()
	equal(main.state.machines.size(), 0, "no machine")
	equal(main.state.inventory.size(), 8, "all parts are free")
	check(not scene.is_busy(), "the question is gone")
	_close(main)


func test_a_server_on_the_bench_can_be_a_plan() -> void:
	var main: Main = _open()
	main.catalog.add(TestParts.rack_case())
	_build_all(main)
	var scene: WorkshopScene = _shop_floor(main)
	main.state.open_office()
	main.state.open_hall()
	scene.refresh()
	check(not scene.plan_button.visible, "not a PC of the garage")
	scene.clear_build()
	main.state.inventory.append("case_rack")
	main.state.changed.emit()
	check(not scene.plan_button.visible, "not an empty bench")
	for id: String in TestParts.ids(Site.HALL):
		scene.take(id)
		scene.drop_on(main.catalog.find(id).type)
	check(scene.plan_button.visible and not scene.plan_button.disabled, "a complete server: " + scene.plan_button.tooltip_text)
	scene.plan_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.plan_book.plans.size(), 1, "the plan")
	equal(scene.plan_button.text, "Show the plan", "the next push leads to it")
	scene.plan_button.pressed.emit()
	equal(main.scene_name, "computer", "the program")
	check((main.scenes["computer"] as ComputerScene).is_at("plans/%d" % main.state.plan_book.plans[0].id), "with this plan")
	_close(main)


func test_a_trip_puts_the_part_back_and_stops_the_bench() -> void:
	var main: Main = _open()
	_build_all(main)
	var scene: WorkshopScene = _shop_floor(main)
	scene.start_test()
	main.state.breaker_on = false
	main.state.changed.emit()
	main.advance(0.0)
	equal(scene.bench.step, PowerTest.Step.WAIT, "no power on the bench")
	equal(scene.desk.build.all_parts().size(), 8, "the parts stay on the bench")
	_close(main)


# ---------------------------------------------------------------- the PC of a customer

## A game with one PC in the rack, a repair with dead memory, and half of a new PC on the bench.
func _repair(more: Array[Part] = []) -> Main:
	var main: Main = _open(more)
	var s: GameState = main.state
	s.repair_book = RepairBook.from_text(JSON.stringify([{"id": "a", "parts": ORDER,
		"dead": ["memory"], "open": ["memory", "storage"], "min_tflops": 1, "min_vram_gb": 1, "pay": 90}]))
	equal(s.repair_book.errors.size(), 0, ", ".join(s.repair_book.errors))
	var other: Machine = Machine.new()
	other.id = s._take_id()
	other.name = "Rig 1"
	other.build = PcBuild.new()
	for type: String in ORDER:
		other.build.place(main.catalog.find(type))
	s.machines.append(other)
	s.hour = RepairBook.DAYS * 24
	equal(s.take_repair(), "", "the job")
	_build_all(main, ["case", "motherboard"])
	return main


func test_a_repair_from_the_fault_to_the_pay() -> void:
	var main: Main = _repair()
	var scene: WorkshopScene = _shop_floor(main)
	main.go("workshop/repair")
	check(main.is_at("workshop/repair"), "the path")
	equal(scene.desk.build.all_parts().size(), 8, "the PC of the customer")
	equal([scene.list.owner_stamp, scene.sheet.name_field.editable], ["CUSTOMER", false], "it is not the PC of the player")
	check(scene.finish_button.disabled, "it does not work yet")
	check(not scene.hint_label.text.to_lower().contains("memory"), "nobody names the fault: " + scene.hint_label.text)
	scene.start_test()
	scene.bench.advance(0.8)
	equal(scene.bench.stamp, "DEAD PART", "the bench finds it")
	check(scene.hint_label.text.contains("Test memory is dead"), scene.hint_label.text)
	equal(scene.take_out("memory", 1), "", "the dead part comes out")
	scene.put_back()
	check(scene.free_order().has("memory#dead"), "it lies on the bench")
	equal(scene.list.state_of("memory"), "free", "the player has a good one too")
	main.state.inventory.erase("memory")
	main.advance(0.0)
	equal(scene.list.state_of("memory"), "buy", "the dead one does not count")
	check(scene.buy_button.visible and not scene.buy_button.disabled, "one click leads to the shop")
	main.state.inventory.append("memory")
	main.advance(0.0)
	_build_all(main, ["memory"])
	equal(scene.finish_button.disabled, false, scene.hint_label.text)
	var cash: float = main.state.cash
	scene.finish_button.pressed.emit()
	near(main.state.cash - cash, 90.0, 0.001, "the pay")
	equal([main.state.repair, main.state.repairs_done], [null, 1], "the job is complete")
	check(not main.state.inventory.has("memory"), "the new part is with the customer")
	equal(scene.desk.build.all_parts().size(), 2, "the own PC comes back as it was")
	equal(scene.sheet.name_field.text, "Rig 2", "with its name")
	_close(main)


func test_the_free_parts_stay_where_they_are_while_one_is_in_the_hand() -> void:
	var main: Main = _open()
	var scene: WorkshopScene = _shop_floor(main)
	main.show_scene("workshop")
	equal(scene._shown_free, ["case"] as Array[String], "a case lies alone")
	_build_all(main, ["case"])
	var before: Array[String] = scene._shown_free.duplicate()
	check(before.size() > 2, "the other parts")
	scene.take(before[1])
	equal(scene._shown_free, before, "no part moves")
	scene.put_back()
	equal(scene._shown_free, before, "and it goes back to its place")
	_close(main)


func test_a_pc_that_works_can_still_be_too_weak_for_the_customer() -> void:
	var main: Main = _repair()
	var scene: WorkshopScene = _shop_floor(main)
	main.state.repair.dead.clear()
	main.state.repair.min_vram_gb = 500.0
	main.go("workshop/repair")
	scene.start_test()
	scene.bench.advance(2.1)
	equal(scene.bench.stamp, "PASSED", "the PC works")
	check(scene.hint_label.text.contains("needs 500 GB"), scene.hint_label.text)
	check(not scene.buy_button.visible, "the slot of the card is closed")
	main.state.repair.open.append("gpu")
	main.state.inventory.erase("gpu")
	main.advance(0.0)
	check(scene.buy_button.visible, "the player can buy a card")
	scene.buy_button.pressed.emit()
	check(main.is_at("computer/shop/gpu"), "the cards of the shop")
	_close(main)


## The state tells about the goal while it still ends the repair.
func test_a_repair_that_completes_a_goal_ends_as_each_other_one() -> void:
	var main: Main = _repair()
	main.set_speed(4)
	var scene: WorkshopScene = _shop_floor(main)
	main.go("workshop/repair")
	main.state.repairs_done = 2
	scene.take_out("memory", 1)
	scene.put_back()
	_build_all(main, ["memory"])
	equal(scene.finish(), "", "the job is complete")
	check(main.state.goals_done.has("repairs_3"), "and the goal")
	check(not scene.desk.is_repair, "the own PC is on the bench")
	_close(main)


func test_the_first_hint_says_how_to_move_a_part() -> void:
	var main: Main = _open()
	main.show_scene("workshop")
	var scene: WorkshopScene = _shop_floor(main)
	check(scene.hint_label.text.contains("Drag it"), scene.hint_label.text)
	_build_all(main, ["case"])
	equal(scene.hint_label.text, BuildDesk.STEPS["motherboard"], "the next step")
	_close(main)


func test_the_customer_keeps_the_closed_parts() -> void:
	var main: Main = _repair([_part("gpu", "gpu_2")])
	var scene: WorkshopScene = _shop_floor(main)
	main.go("workshop/repair")
	check(scene.take_out("gpu").contains("keep"), "a closed slot")
	equal(scene.list.state_of("gpu"), "keep", "the list shows it")
	equal(scene.list.state_of("memory"), "in place", "an open slot")
	scene.take("gpu_2")
	check(scene.drop_on("gpu", 1).contains("did not ask"), scene.message_label.text)
	_close(main)


func test_the_parts_of_the_waiting_pc_are_not_free() -> void:
	var main: Main = _repair()
	var scene: WorkshopScene = _shop_floor(main)
	main.go("workshop/repair")
	check(not scene.free_order().has("case"), "the own case waits with the own PC")
	equal(scene.on_bench("case"), 1, "the shop does not sell it")
	check(scene.free_order().has("cpu"), "a free part is free")
	scene.other_button.pressed.emit()
	equal(scene.desk.build.all_parts().size(), 2, "back to the own PC")
	scene.other_button.pressed.emit()
	check(scene.desk.is_repair, "and to the customer again")
	_close(main)


func test_a_repair_goes_back_after_a_question() -> void:
	var main: Main = _repair()
	var scene: WorkshopScene = _shop_floor(main)
	main.go("workshop/repair")
	scene.give_button.pressed.emit()
	check(main.state.repair != null and scene.is_busy(), "a question comes first")
	scene.ask.yes_button.pressed.emit()
	main.advance(0.0)
	equal(main.state.repair, null, "the job is gone")
	check(not scene.desk.is_repair and not scene.other_button.visible, "the own PC is on the bench")
	_close(main)


## Odd Jobs can end the repair while its PC is on the bench.
func test_a_repair_that_ends_elsewhere_leaves_the_bench() -> void:
	var main: Main = _repair()
	main.go("workshop/repair")
	main.show_scene("computer")
	main.state.give_back_repair()
	main.show_scene("workshop")
	main.advance(0.0)
	check(not _shop_floor(main).desk.is_repair, "the own PC is back")
	equal(_shop_floor(main).desk.build.all_parts().size(), 2, "with its parts")
	_close(main)


# ---------------------------------------------------------------- the list on its paper

func test_the_words_of_the_list_lie_in_the_plane_of_the_paper() -> void:
	for view: Vector2 in [Vector2(1280.0, 720.0), Vector2(1280.0, 800.0), Vector2(1706.67, 720.0), Vector2(1470.0, 923.0)]:
		for at: Vector2 in [Vector2(11.0, 40.0), Vector2(100.0, 145.0), Vector2(180.0, 280.0)]:
			var page: Transform2D = BenchLayout.list_page(at, view)
			for step: Vector2 in [Vector2.ZERO, Vector2(12.0, 0.0), Vector2(0.0, 12.0)]:
				near((page * (at + step)).distance_to(BenchLayout.project(BenchLayout.list_point(at + step), view)), 0.0, 0.3,
						"a word goes along the paper at %s" % view)
			var side: Vector2 = BenchLayout.project(BenchLayout.list_point(Vector2(0.0, 290.0)), view) - BenchLayout.project(BenchLayout.list_point(Vector2.ZERO), view)
			check(absf(page.y.angle_to(side)) < 0.12, "and it leans as the paper does: %.3f" % page.y.angle_to(side))
		# The letters are readable, and smaller than the paper of the old list had them.
		var size: float = PartsList.LETTER * BenchLayout.list_page(Vector2(100.0, 145.0), view).x.length() / minf(view.x / 1280.0, view.y / 720.0)
		check(size >= 13.0 and size <= 16.0, "a letter has 13 pixels or more: %.1f" % size)


func test_each_word_of_the_list_has_room_on_the_paper_and_is_below_the_clip() -> void:
	var paper: Vector2 = BenchLayout.LIST * 1000.0
	check(BenchLayout.list_clear() > 10.0, "the clip hides the top of the paper")
	check(PartsList.title_line() - ArtFonts.HAND_INK.x * PartsList.TITLE > BenchLayout.list_clear(), "the name of the PC is below the clip")
	for is_large: bool in [false, true]:
		TextSize.is_large = is_large
		var high: float = PartsList.letter()
		check(ArtFonts.HAND_INK.x * high + ArtFonts.HAND_INK.y * high <= PartsList.ROW, "a row has room for its letters")
		var words: Array = ["in hand", "free", "on the way", "buy"].map(PartsList.word_of)
		for index: int in BuildDesk.ORDER.size():
			var name: String = PartFacts.NAMES[BuildDesk.ORDER[index]]
			for word: String in words:
				var room: float = paper.x - 2.0 * PartsList.MARGIN - PartsList.wide(ArtFonts.hand(), name, high) - PartsList.wide(ArtFonts.hand(), word, high)
				check(room >= 5.0, "'%s' and '%s' do not touch, large %s: %.1f" % [name, word, is_large, room])
			check(Rect2(Vector2.ZERO, paper).encloses(PartsList.row_area(index)), "the row %d is on the paper" % index)
	TextSize.is_large = false
	for stamp: String in ["PASSED", "HOT", "TOO WEAK", "DEAD PART", "FAILED"]:
		var left: Rect2 = PartsList.stamp_area("CUSTOMER", true)
		var right: Rect2 = PartsList.stamp_area(stamp, false)
		var turned: Array[PackedVector2Array] = []
		for pair: Array in [[left, PartsList.STAMP_TURNS.x], [right, PartsList.STAMP_TURNS.y]]:
			var area: Rect2 = pair[0]
			turned.append(Transform2D(deg_to_rad(pair[1]), area.get_center()) * Ink.corners(Rect2(-area.size / 2.0, area.size).grow(3.0)))
		check(Geometry2D.intersect_polygons(turned[0], turned[1]).is_empty(), "the turned stamps CUSTOMER and %s do not touch" % stamp)
		check(not left.intersects(right) and Rect2(Vector2.ZERO, paper).encloses(left) and Rect2(Vector2.ZERO, paper).encloses(right), "the stamp %s has its place" % stamp)
		check(left.position.y > PartsList.row_area(BuildDesk.ORDER.size() - 1).end.y, "below the last row")
	check(PartsList.wide(ArtFonts.hand(), PartsList.cut("WWWWWWWWWWWWWWWWWWWW", PartsList.TITLE, 178.0), PartsList.TITLE) <= 178.0, "a long name gets an end")


func test_a_click_on_the_list_finds_the_row_below_the_pointer() -> void:
	for view: Vector2 in [Vector2(1280.0, 720.0), Vector2(1470.0, 923.0)]:
		var list: PartsList = PartsList.new()
		list.lay(view)
		for index: int in BuildDesk.ORDER.size():
			var area: Rect2 = PartsList.row_area(index)
			for part: Vector2 in [Vector2(0.03, 0.2), Vector2(0.5, 0.5), Vector2(0.97, 0.8)]:
				var at: Vector2 = BenchLayout.project(BenchLayout.list_point(area.position + area.size * part), view)
				var hit: Array[String] = []
				for type: String in list.rows:
					var row: Control = list.rows[type]
					if row._has_point(at - list.position - row.position):
						hit.append(type)
				equal(hit, [BuildDesk.ORDER[index]] as Array[String], "one row is at the point %s of the row %d at %s" % [part, index, view])
		list.free()
