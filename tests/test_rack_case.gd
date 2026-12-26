extends TestCase
## A rack case: its data, the filter that hides it from the garage, and the rules for its
## parts. Each test builds its parts.


## The values of a rack case. `changes` replaces a field or a spec.
func _rack(changes: Dictionary = {}) -> Part:
	var values: Dictionary = {
		"id": "rack", "name": "Rack case", "kind": "rack", "rack_units": 4, "depth_mm": 470,
		"card_slots": 7, "drive_places": 3, "front_fans": 2, "front_bays": 2,
		"forms": ["ATX", "mATX"], "gpu_max_mm": 400, "cooler_max_mm": 148,
	}
	return TestParts.make("case", values.merged(changes, true))


func _catalog(parts: Array[Part]) -> Catalog:
	var catalog: Catalog = Catalog.new()
	for part: Part in parts:
		catalog.add(part)
	return catalog


func _ids(parts: Array[Part]) -> Array[String]:
	var ids: Array[String] = []
	for part: Part in parts:
		ids.append(part.id)
	return ids


func test_a_case_is_a_tower_or_goes_in_a_rack() -> void:
	check(_rack().is_rack(), "a case of the kind rack")
	check(not TestParts.make("case").is_rack(), "a case with no kind is a tower")
	check(not TestParts.make("case", {"kind": "tower"}).is_rack(), "a case of the kind tower")
	equal(_catalog([_rack(), TestParts.make("case", {"kind": "tower"})]).errors, PackedStringArray(), "the two kinds are correct")


func test_the_catalog_refuses_a_bad_rack_case() -> void:
	equal(_catalog([_rack({"kind": "shelf"})]).errors.size(), 1, "an unknown kind")
	equal(_catalog([_rack({"kind": 4})]).errors.size(), 1, "a kind that is not a text")
	for key: String in ["rack_units", "depth_mm", "card_slots", "drive_places", "front_fans", "front_bays"]:
		equal(_catalog([_rack({key: -1})]).errors.size(), 1, "%s is less than zero" % key)
		var part: Part = _rack()
		part.specs.erase(key)
		equal(_catalog([part]).errors.size(), 1, "%s is absent" % key)
	equal(_catalog([_rack({"front_bays": 0})]).errors.size(), 0, "a front can have no bay")


func test_the_catalog_hides_a_rack_case_from_a_caller_that_does_not_ask() -> void:
	var catalog: Catalog = _catalog([_rack(), TestParts.make("case"), TestParts.make("gpu")])
	equal(_ids(catalog.of_type("case")), ["case"] as Array[String], "the garage")
	equal(_ids(catalog.of_type("case", true)), ["rack", "case"] as Array[String], "a caller that asks")
	equal(_ids(catalog.of_type("gpu", true)), ["gpu"] as Array[String], "the other types do not change")
	check(catalog.find("rack") != null, "a saved PC finds its case")


func test_the_shop_and_the_basket_have_a_rack_case_only_after_the_move() -> void:
	var parts: Array[Part] = [_rack()]
	for type: String in PcBuild.SLOTS:
		parts.append(TestParts.make(type))
	var state: GameState = GameState.create(_catalog(parts), 1)
	state.hour = 24 * 40
	var basket: PartBasket = PartBasket.new(state, PcBuild.new(), func(_id: String) -> int: return 0)
	equal(_ids(basket.candidates("case")), ["case"] as Array[String], "the basket")
	var shop: ShopApp = ShopApp.new()
	shop.on_bench = func(_id: String) -> int: return 0
	shop.draft = func() -> PcBuild: return PcBuild.new()
	shop.draft_name = func() -> String: return "Rig 2"
	shop.bind(state)
	check(not _ids(shop._parts).has("rack"), "the shop")
	equal(shop._parts.size(), PcBuild.SLOTS.size(), "and it has all other parts")
	equal(state.open_office(), "", "the office opens")
	equal(_ids(basket.candidates("case")), ["rack", "case"] as Array[String], "the basket of the office")
	shop.refresh()
	check(_ids(shop._parts).has("rack"), "the shop of the office")
	shop.free()


func _build(box: Part, values: Dictionary = {}) -> PcBuild:
	var build: PcBuild = PcBuild.new()
	build.place(box)
	for type: String in ["motherboard", "cpu", "cooler", "memory", "storage"]:
		var part: Part = TestParts.make(type, {"height_mm": 130} if type == "cooler" else values.get(type, {}))
		equal(build.place(part), null, "%s fits" % type)
	return build


func _code(issue: BuildIssue) -> String:
	return "" if issue == null else issue.code


func test_a_rack_case_has_the_rules_of_a_tower_for_sizes() -> void:
	var build: PcBuild = _build(_rack())
	equal(_code(build.place(TestParts.make("gpu", {"length_mm": 400}))), "", "a card of the longest length")
	equal(_code(build.place(TestParts.make("gpu", {"length_mm": 401}))), "card_too_long", "a card that is 1 mm too long")
	equal(_code(build.place(TestParts.make("cooler", {"height_mm": 148}))), "", "a cooler of the largest height")
	equal(_code(build.place(TestParts.make("cooler", {"height_mm": 149}))), "cooler_too_tall", "a cooler that is 1 mm too high")
	equal(_code(build.place(TestParts.make("motherboard", {"form": "EATX"}))), "board_does_not_fit", "a board that is too large")


func test_the_cards_do_not_use_more_slots_than_a_rack_case_has() -> void:
	var build: PcBuild = _build(_rack(), {"motherboard": {"pcie_slots": 4}})
	equal(_code(build.place(TestParts.make("gpu", {"slots": 3}))), "", "three of seven slots")
	equal(_code(build.place(TestParts.make("gpu", {"slots": 2.7}))), "", "a card of 2.7 slots uses three: six of seven")
	equal(_code(build.place(TestParts.make("gpu", {"slots": 2}))), "no_card_room", "eight of seven")
	equal(_code(build.place(TestParts.make("gpu", {"slots": 1}))), "", "seven of seven")
	equal(_code(build.place(_rack({"card_slots": 6}))), "no_card_room", "a smaller case does not take these cards")
	equal(_code(build.place(TestParts.make("case"))), "", "a tower does not count its slots")


func test_the_drives_do_not_use_more_places_than_a_rack_case_has() -> void:
	var build: PcBuild = _build(_rack())
	for drive: int in 2:
		equal(_code(build.place(TestParts.make("storage"))), "", "a drive with a place")
	equal(_code(build.place(TestParts.make("storage"))), "no_drive_room", "a drive with no place")
	equal(_code(build.place(_rack({"drive_places": 2}))), "no_drive_room", "a case with too few places")


func test_a_strong_pc_with_two_large_cards_fits_and_a_weak_supply_does_not_hold_it() -> void:
	var build: PcBuild = _build(_rack())
	for card: int in 2:
		equal(_code(build.place(TestParts.make("gpu", {"length_mm": 317, "slots": 3, "watts": 350}))), "", "a large card")
	build.place(TestParts.make("psu", {"capacity_w": 800}))
	equal(build.issues().size(), 1, "the supply is too small")
	build.place(TestParts.make("psu", {"capacity_w": 1000}))
	equal(build.issues().size(), 0, "the PC is complete")
	equal(_code(build.place(_rack({"gpu_max_mm": 275}))), "card_too_long", "a short case refuses these cards")


func test_the_parts_have_their_own_places_in_a_rack_case() -> void:
	for form: String in ["ATX", "EATX"]:
		var box: Part = _rack({"forms": ["ITX", "mATX", "ATX", "EATX"]})
		var board: Part = TestParts.make("motherboard", {"form": form, "memory_slots": 4, "pcie_slots": 2})
		var shell: Rect2 = Rect2(Vector2.ZERO, PartSizes.size_mm(box, PartSizes.View.FREE))
		equal(shell.size, Vector2(box.num("depth_mm"), PartSizes.RACK_BODY), "the side view has the depth and the width of the body")
		var at: Vector2 = PartSizes.board_at(box)
		equal(PartSizes.place_in_case(box, "motherboard", 0).position, at, "the two ways to the place of the board agree")
		var places: Dictionary[String, Rect2] = {
			"board": Rect2(at, PartSizes.size_mm(board, PartSizes.View.FREE)),
			"first drive": PartSizes.place_in_case(box, "storage", 0),
			"second drive": PartSizes.place_in_case(box, "storage", 1),
		}
		var supply: Rect2 = PartSizes.place_in_case(box, "psu", 0)
		check(shell.encloses(supply), "the supply is in the case")
		for name: String in places:
			check(shell.encloses(places[name]), "the %s is in the case with a board %s: %s in %s" % [name, form, places[name], shell])
			check(not supply.intersects(places[name]), "the supply does not cover the %s" % name)
		for index: int in 2:
			var card: Rect2 = Rect2(at + PartSizes.card_slot(board, index), Vector2(400.0, PartSizes.SLOT_MM * 3.0 - 2.0))
			check(shell.encloses(card), "card %d of three slots is in the case" % index)
			check(card.end.y <= PartSizes.floor_mm(box), "card %d is not in the place of the supply" % index)
	equal(PartSizes.board_at(TestParts.make("case")), PartSizes.BOARD_AT, "a tower keeps the place of its board")


## A PC in a rack case with two drives.
func _pc(box: Part, cards: int, capacity: int = 1000, form: String = "ATX") -> PcModel:
	var build: PcBuild = PcBuild.new()
	build.place(box)
	build.place(TestParts.make("motherboard", {"form": form, "pcie_slots": 2}))
	build.place(TestParts.make("cooler", {"height_mm": 148}))
	for type: String in ["cpu", "memory", "storage"]:
		build.place(TestParts.make(type))
	build.place(TestParts.make("storage", {"id": "second_drive"}))
	for card: int in cards:
		build.place(TestParts.make("gpu", {"id": "rack_card_%d" % card, "length_mm": 317, "slots": 3}))
	build.place(TestParts.make("psu", {"capacity_w": capacity}))
	var pc: PcModel = PcModel.new()
	pc.set_build(build)
	return pc


func test_each_shape_of_a_pc_is_between_the_steel_of_its_rack_case() -> void:
	for capacity: int in [450, 1000]:
		var pc: PcModel = _pc(_rack(), 2, capacity)
		var body: AABB = AABB(Vector3(-pc.depth / 2.0, pc.base_y, -pc.width / 2.0), Vector3(pc.depth, pc.height, pc.width))
		check(pc.size_m().distance_to(Vector3(_rack().num("depth_mm") / 1000.0, 0.4826, 0.1768)) < 0.0002, "the PC has the size of its case: %s" % pc.size_m())
		for slot: String in ["motherboard", "cpu", "cooler", "memory", "gpu", "storage", "psu"]:
			for index: int in (2 if slot in ["gpu", "storage"] else 1):
				var mesh: ArrayMesh = PartModel.slot_mesh(pc, slot, index)
				check(mesh != null and body.encloses(mesh.get_aabb()), "%s %d is in the case: %s in %s" % [slot, index, mesh.get_aabb() if mesh != null else AABB(), body])
		var supply: AABB = PartModel.slot_mesh(pc, "psu").get_aabb()
		for slot: String in ["motherboard", "gpu", "storage"]:
			check(not supply.intersects(PartModel.slot_mesh(pc, slot, 1 if slot == "gpu" else 0).get_aabb()), "the supply does not go through the %s" % slot)
		check(not PartModel.slot_mesh(pc, "storage", 0).get_aabb().intersects(PartModel.slot_mesh(pc, "storage", 1).get_aabb()), "two drives do not touch")
		pc.free()


func test_the_shape_of_a_rack_case_has_its_fans_and_its_handles() -> void:
	for fans: int in [1, 2, 3]:
		var pc: PcModel = _pc(_rack({"id": "fans_%d" % fans, "front_fans": fans, "front_bays": 3 - fans}), 1)
		PartModel.tally = {}
		var open: ArrayMesh = PartModel.slot_mesh(pc, "case")
		equal(PartModel.tally.get("fan", 0), fans, "the case shows its %d fans" % fans)
		var box: AABB = open.get_aabb()
		near(box.size.y, 0.4826, 0.0002, "the front has the width of a rack")
		near(box.size.z, 0.1768, 0.0002, "the case is a little lower than four units")
		near(box.end.x, pc.depth / 2.0 + RackModel.HANDLE, 0.001, "the handles come out of the front")
		var closed: AABB = RackModel.closed_mesh(pc.part("case")).get_aabb()
		check(closed.end.z < pc.width / 2.0 + 0.001, "the lid leaves a gap to the next PC in the rack: %s" % closed)
		pc.free()


func test_the_cables_of_a_rack_pc_stay_in_the_case() -> void:
	for form: String in ["ITX", "ATX", "EATX"]:
		for capacity: int in [450, 1000]:
			var pc: PcModel = _pc(_rack({"forms": ["ITX", "ATX", "EATX"]}), 2, capacity, form)
			var body: AABB = AABB(Vector3(-pc.depth / 2.0, pc.base_y, -pc.width / 2.0), Vector3(pc.depth, pc.height, pc.width))
			PartModel.tally = {}
			var cables: WorldBatch = WorldBatch.new()
			PartModel.add_cables(cables, pc, pc.part("motherboard"))
			var box: AABB = cables.commit().get_aabb()
			check(body.encloses(box), "the cables of a board %s with %d W are in the case: %s in %s" % [form, capacity, box, body])
			equal([PartModel.tally.get("card_cable", 0), PartModel.tally.get("drive_cable", 0)], [2, 2], "each card and each drive has its cable")
			pc.free()


func test_a_free_rack_case_has_the_size_that_the_bench_expects() -> void:
	var box: Part = _rack()
	var model: Node3D = PartModel.make(box, false)
	var size: Vector3 = model.get_meta("size")
	check(PartModel.free_size(box).distance_to(size) < 0.005, "the size is known with no shape: %s and %s" % [PartModel.free_size(box), size])
	check(PartModel.label_text(box).contains("4U"), "the label tells the height in the rack")
	model.free()


func test_the_front_of_a_rack_pc_is_cheap_and_shows_its_state() -> void:
	for fans: int in [1, 2, 3]:
		var box: Part = _rack({"id": "front_%d" % fans, "front_fans": fans, "front_bays": 3 - fans})
		var front: ArrayMesh = RackModel.front_mesh(box, RackModel.Light.GOOD, "PC 12")
		var size: AABB = front.get_aabb()
		near(size.size.x, 0.4826, 0.0002, "the front has the width of a rack")
		near(size.size.y, 0.1768, 0.0002, "and a height of almost four units")
		near(size.get_center().x, 0.0, 0.0002, "its middle is the origin")
		near(size.get_center().y, 0.0, 0.0002, "in the two directions")
		near(size.end.z, RackModel.HANDLE, 0.001, "the handles come to the person")
		var triangles: int = 0
		for surface: int in front.get_surface_count():
			var index: int = front.surface_get_array_index_len(surface)
			@warning_ignore("integer_division")
			triangles += (index if index > 0 else front.surface_get_array_len(surface)) / 3
		check(triangles < 3000, "18 fronts are cheap: %d triangles" % triangles)
		check(front.get_surface_count() <= 9, "and few materials: %d" % front.get_surface_count())
		check(RackModel.front_mesh(box, RackModel.Light.GOOD, "PC 12") == front, "the same front is made one time")
		equal(_glow(front), 2, "a good PC has the light of the power and the light of the drives")
		equal(_glow(RackModel.front_mesh(box, RackModel.Light.BAD)), 1, "a PC with a fault has one light")
		equal(_glow(RackModel.front_mesh(box)), 0, "a PC with no power has none")


## The number of materials of a mesh that give light.
func _glow(mesh: ArrayMesh) -> int:
	var count: int = 0
	for surface: int in mesh.get_surface_count():
		var material: StandardMaterial3D = mesh.surface_get_material(surface) as StandardMaterial3D
		if material.has_meta("energy") and material.emission_energy_multiplier > 0.0:
			count += 1
	return count


## The fact with one key in the list that the shop shows.
func _fact(part: Part, key: String) -> PartFacts.Fact:
	for fact: PartFacts.Fact in PartFacts.all(part):
		if fact.key == key:
			return fact
	return PartFacts.Fact.make(key, key, "0.0", "")


func test_the_facts_of_a_rack_case_have_words() -> void:
	var box: Part = _rack()
	for key: String in ["kind", "rack_units", "depth_mm", "card_slots", "drive_places", "front_fans", "front_bays"]:
		var fact: PartFacts.Fact = _fact(box, key)
		check(fact.name != key and not fact.value.contains(".0"), "the value %s has a name and a clean number: %s, %s" % [key, fact.name, fact.value])
