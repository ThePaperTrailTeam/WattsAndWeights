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
