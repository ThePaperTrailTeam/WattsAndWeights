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


func test_each_memory_slot_is_a_place() -> void:
	for count: int in [2, 4, 8]:
		var desk: BuildDesk = _desk([_part("memory", "kit_2")], {"motherboard": {"memory_slots": count}})
		equal(desk.places("memory"), 0, "no place before the board")
		_put(desk, ["case", "motherboard"])
		equal(desk.places("memory"), count, "%d places" % count)
		var rects: Array[Rect2] = []
		for index: int in count:
			var rect: Rect2 = PlaceView.place_mm(desk, "memory", index)
			for other: Rect2 in rects:
				check(not rect.intersects(other), "place %d of %d is separate" % [index, count])
			rects.append(rect)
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
	equal(desk.part_at("memory", 1), null, "both of its slots are free")
	equal(desk.part_at("memory", 0).id, "kit_2", "the other kit stays")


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


func test_card_goes_to_the_place_that_the_player_chose() -> void:
	var desk: BuildDesk = _desk([_part("gpu", "gpu_2"), _part("gpu", "gpu_3")])
	_put(desk, ["case", "motherboard"])
	equal(desk.places("gpu"), 2, "two places")
	desk.take("gpu")
	equal(desk.drop("gpu", 1), "", "the lower place")
	equal(desk.part_at("gpu", 0), null, "the upper place is free")
	desk.take("gpu_2")
	check(desk.drop("gpu", 1).contains("Test gpu"), "a full place says what is there")
	desk.take("gpu_2")
	equal(desk.drop("gpu", 0), "", "the upper place")
	desk.take("gpu_3")
	check(desk.drop("gpu", 0).contains("PCIe"), "no third card")


func test_no_card_place_is_below_the_floor_of_the_case() -> void:
	var desk: BuildDesk = _desk([], {"motherboard": {"pcie_slots": 7}})
	_put(desk, ["case", "motherboard"])
	var box: Part = desk.part_at("case")
	var floor_y: float = PartSizes.size_mm(box, PartArt.View.FREE).y - PartSizes.BASEMENT
	check(desk.places("gpu") >= 2, "room for two cards")
	for index: int in desk.places("gpu"):
		check(PlaceView.place_mm(desk, "gpu", index).end.y <= floor_y + 2.0, "place %d" % index)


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
	main.start()
	for id: String in ORDER:
		main.state.inventory.append(id)
	for part: Part in more:
		main.state.inventory.append(part.id)
	main.show_scene("workshop")
	return main


func _close(main: Main) -> void:
	main.free()
	if DirAccess.dir_exists_absolute(SAVES):
		for file: String in DirAccess.get_files_at(SAVES):
			DirAccess.remove_absolute(SAVES.path_join(file))
		DirAccess.remove_absolute(SAVES)


func _shop_floor(main: Main) -> WorkshopScene:
	return main.scenes["workshop"] as WorkshopScene


func _build_all(main: Main, ids: Array[String] = ORDER) -> void:
	for id: String in ids:
		check(_shop_floor(main).take(id), "%s goes into the hand" % id)
		equal(_shop_floor(main).drop_on(main.catalog.find(id).type), "", "%s fits" % id)


func test_numbers_of_the_list_are_the_numbers_of_the_drawing() -> void:
	var main: Main = _open()
	var scene: WorkshopScene = _shop_floor(main)
	_build_all(main, ["case", "motherboard"])
	for place: PlaceView in scene.blueprint.places:
		check(place.tooltip_text.begins_with("%d. " % BuildDesk.number_of(place.slot)), place.tooltip_text)
	equal(scene.table.state_of("case"), "in place", "the case")
	equal(scene.table.state_of("cpu"), "free", "the processor")
	scene.take("cpu")
	equal(scene.table.state_of("cpu"), "in hand", "in the hand")
	scene.put_back()
	main.state.inventory.erase("gpu")
	main.state.changed.emit()
	main.advance(0.0)
	equal(scene.table.state_of("gpu"), "buy", "no card")
	scene.table.rows["gpu"].pressed.emit()
	equal(main.scene_name, "computer", "a click opens the shop")
	_close(main)


func test_each_long_list_of_parts_has_a_row_and_a_head_for_each_type() -> void:
	var more: Array[Part] = []
	for number: int in 40:
		more.append(_part(ORDER[number % 8], "part_%d" % number))
	var main: Main = _open(more)
	equal(_shop_floor(main).tray._rows.size(), 48, "a row for each part")
	_close(main)


func test_values_change_with_the_parts() -> void:
	var main: Main = _open()
	var block: TitleBlock = _shop_floor(main).block
	equal(block.text_of("speed"), "no card", "no card")
	equal(block.text_of("now"), "0 W", "no part draws power")
	equal(block.text_of("full"), "275 W of 450 W", "the free parts make a full PC")
	_build_all(main, ["case", "motherboard"])
	equal(block.text_of("now"), "60 W", "50 W and the board")
	equal(block.text_of("drawing"), "WW-0001", "the first drawing")
	_close(main)


## The title block and the bench tell the same number.
func test_a_part_of_a_watt_counts_as_a_full_watt() -> void:
	var main: Main = _open([_part("gpu", "thirsty", {"watts": 500.2})])
	_build_all(main, ["case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "thirsty"])
	var scene: WorkshopScene = _shop_floor(main)
	var need: String = "%d W" % ceili(scene.desk.build.load_watts())
	equal(scene.block.text_of("now"), need, "the parts in place")
	check(scene.block.text_of("full").begins_with(need), scene.block.text_of("full"))
	scene.bench.start()
	scene.bench.advance(2.1)
	check(scene.bench.note.contains(need), scene.bench.note)
	_close(main)


func test_the_keys_of_the_case_stand_above_the_case() -> void:
	var main: Main = _open()
	var scene: WorkshopScene = _shop_floor(main)
	_build_all(main, ["case"])
	scene.set_anchors_preset(Control.PRESET_TOP_LEFT)
	scene.blueprint.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for shape: Vector2 in [Vector2(1280.0, 720.0), Vector2(1720.0, 720.0)]:
		scene.size = shape
		scene.blueprint.size = shape
		scene._layout()
		near(scene._corner.position.x + scene._corner.size.x, scene.blueprint.find_place("case").get_rect().end.x, 1.0,
				"the right side at %s" % shape)
	_close(main)


func test_the_event_cards_do_not_cover_the_parts() -> void:
	var main: Main = _open()
	var scene: WorkshopScene = _shop_floor(main)
	scene.set_anchors_preset(Control.PRESET_TOP_LEFT)
	scene.blueprint.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for shape: Vector2 in [Vector2(1280.0, 720.0), Vector2(1280.0, 800.0), Vector2(1720.0, 720.0)]:
		scene.size = shape
		scene._layout()
		var area: Rect2 = scene.card_place()
		check(Rect2(Vector2.ZERO, shape).encloses(area), "%s is in the window" % area)
		check(area.size.x >= EventToast.WIDTH, "a card fits")
		check(not area.intersects(scene.blueprint.case_area()), "the case is clear")
		check(area.position.y >= scene.table.position.y + PartsTable.TOP + 8.0 * PartsTable.ROW, "the list is clear")
	_build_all(main, ["case", "motherboard", "cpu", "cooler", "memory", "storage", "psu"])
	check(scene.card_place().position.y >= scene.bench.position.y + BenchBox.SIZE.y,
			"the bench is clear when the player can use it")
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
	var bench: BenchBox = _shop_floor(main).bench
	check(bench.switch.disabled, "an empty blueprint")
	equal(bench.status, "7 PARTS TO GO", "a card is not necessary")
	_build_all(main, ["case", "motherboard", "cpu", "cooler", "memory", "storage"])
	equal(bench.status, "1 PART TO GO", "one part")
	_build_all(main, ["psu"])
	check(not bench.switch.disabled, "ready")
	main.state.breaker_on = false
	main.state.changed.emit()
	main.advance(0.0)
	check(bench.switch.disabled, "the breaker is off")
	_close(main)


func test_a_good_pc_lights_three_lamps_in_order() -> void:
	var main: Main = _open()
	_build_all(main)
	var bench: BenchBox = _shop_floor(main).bench
	bench.switch.pressed.emit()
	var good: BenchBox.Lamp = BenchBox.Lamp.GOOD
	var off: BenchBox.Lamp = BenchBox.Lamp.OFF
	for want: Array in [[good, off, off], [good, good, off], [good, good, good]]:
		bench.advance(0.7)
		equal(bench.lamps, want, "the lamps")
	equal(bench.status, "PASSED", "the result")
	_shop_floor(main).take_out("gpu")
	equal(bench.step, BenchBox.Step.WAIT, "a change ends the test")
	equal(bench.lamps, [off, off, off], "the lamps are off")
	_close(main)


func test_a_pc_that_fails_says_why_and_can_go_to_the_rack() -> void:
	var main: Main = _open([_part("psu", "weak", {"capacity_w": 200}),
			_part("gpu", "hot", {"watts": 500}), _part("psu", "strong", {"capacity_w": 1000})])
	_build_all(main, ["case", "motherboard", "cpu", "cooler", "memory", "storage", "weak", "gpu"])
	var scene: WorkshopScene = _shop_floor(main)
	scene.bench.start()
	scene.bench.advance(0.8)
	equal(scene.bench.lamps[0], BenchBox.Lamp.BAD, "the supply")
	equal(scene.bench.status, "FAILED", "the test ends at once")
	check(scene.bench.note.contains("200 W"), scene.bench.note)
	check(not scene.finish_button.disabled, "it can still go to the rack")
	_build_all(main, ["strong"])
	scene.take_out("gpu")
	scene.put_back()
	_build_all(main, ["hot"])
	scene.bench.start()
	scene.bench.advance(2.1)
	equal(scene.bench.lamps, [BenchBox.Lamp.GOOD, BenchBox.Lamp.BAD, BenchBox.Lamp.GOOD], "too hot")
	check(scene.bench.note.contains("°C"), scene.bench.note)
	equal(scene.finish(), "", "to the rack")
	_close(main)


func test_a_pc_from_the_rack_gets_a_new_card() -> void:
	var main: Main = _open([_part("gpu", "gpu_2")])
	_build_all(main)
	var scene: WorkshopScene = _shop_floor(main)
	equal(scene.finish(), "", "the first PC")
	var machine: Machine = main.state.machines[0]
	equal(main.scene_name, "rack", "it stands in the rack")
	main.go("workshop/%d" % machine.id)
	equal(scene.block.name_field.text, machine.name, "the name of the PC")
	check(scene.is_at(str(machine.id)), "the path")
	equal(scene.take_out("gpu"), "", "the old card")
	scene.put_back()
	_build_all(main, ["gpu_2"])
	main.save_now()
	scene.block.name_field.text = "Better"
	scene.block.name_field.text_changed.emit("Better")
	scene.finish_button.pressed.emit()
	equal([main.state.machines.size(), machine.name], [1, "Better"], "the same machine")
	equal(machine.build.parts_in("gpu")[0].id, "gpu_2", "the new card")
	equal(main.state.inventory, ["gpu"] as Array[String], "the old card is free")
	equal(main.scene_name, "rack", "back at the rack")
	main.go("workshop/%d" % machine.id)
	scene.take_out("gpu")
	scene.clear_button.pressed.emit()
	equal(scene.desk.machine_id, 0, "the blueprint is empty")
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


func test_a_trip_puts_the_part_back_and_stops_the_bench() -> void:
	var main: Main = _open()
	_build_all(main)
	var scene: WorkshopScene = _shop_floor(main)
	scene.bench.start()
	main.state.breaker_on = false
	main.state.changed.emit()
	main.advance(0.0)
	equal(scene.bench.step, BenchBox.Step.WAIT, "no power on the bench")
	equal(scene.desk.build.all_parts().size(), 8, "the parts stay on the blueprint")
	_close(main)
