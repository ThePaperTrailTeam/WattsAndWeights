extends TestCase
## The parts of a server: which parts are for the data center only, and the rules of a server
## case. Each test builds its parts.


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


## A part with the mark of a server part in its data.
func _marked(type: String, id: String) -> Part:
	var part: Part = TestParts.make(type, {"id": id})
	part.is_marked_server = true
	return part


func test_a_server_case_goes_in_a_rack_and_a_rack_case_is_no_server_case() -> void:
	var box: Part = TestParts.server_case()
	equal(_catalog([box]).errors, PackedStringArray(), "the case is correct")
	check(box.is_rack() and box.is_server(), "a server case has the shape of a rack case")
	check(not TestParts.rack_case().is_server(), "a rack case is for the office")
	check(not TestParts.make("case").is_server(), "a tower is for the garage")


func test_a_server_case_gives_its_places_for_supplies() -> void:
	for value: Variant in [0, -1, "two", null]:
		equal(_catalog([TestParts.server_case({"supply_places": value})]).errors.size(), 1, "%s places" % value)
	equal(_catalog([TestParts.server_case({"rack_units": 0})]).errors.size(), 1, "it has the specs of a rack case too")


func test_a_part_with_the_mark_or_a_card_with_no_fan_is_a_server_part() -> void:
	check(_marked("cpu", "a").is_server(), "a processor with the mark")
	check(_marked("cpu", "a").copy("b").is_server(), "and its copy")
	check(not TestParts.make("cpu").is_server(), "a processor with no mark")
	check(TestParts.make("gpu", {"fans": 0}).is_server(), "a card with no fan")
	check(not TestParts.make("gpu", {"fans": 1}).is_server(), "a card with a fan")


func test_the_catalog_reads_the_mark_of_a_server_part() -> void:
	var d: Dictionary = {
		"id": "a", "type": "storage", "name": "A", "maker": "B", "launch": "2020-01-01",
		"source": "https://example.com", "price": 1, "watts": 1, "specs": {"size_gb": 1},
		"server": true,
	}
	check(Catalog.from_text(JSON.stringify([d])).find("a").is_server(), "with the field")
	d["server"] = "yes"
	equal(Catalog.from_text(JSON.stringify([d])).errors.size(), 1, "only true or false")


func test_only_the_data_center_gets_the_server_parts() -> void:
	var catalog: Catalog = _catalog([
		TestParts.make("case"), TestParts.rack_case(), TestParts.server_case(),
		TestParts.make("gpu"), TestParts.make("gpu", {"id": "bare", "fans": 0}),
		TestParts.make("cpu"), _marked("cpu", "epyc")])
	equal(_ids(catalog.of_type("case")), ["case"] as Array[String], "the garage")
	equal(_ids(catalog.of_type("case", true)), ["case", "case_rack"] as Array[String], "the office")
	equal(_ids(catalog.of_type("gpu", true)), ["gpu"] as Array[String], "the cards of the office")
	equal(_ids(catalog.of_type("cpu")), ["cpu"] as Array[String], "the processors of the garage")
	equal(_ids(catalog.for_hall("case")), ["case", "case_rack", "case_server"] as Array[String], "the data center")
	equal(_ids(catalog.for_hall("gpu")), ["gpu", "bare"] as Array[String], "its cards")
	equal(_ids(catalog.for_hall("cpu")), ["cpu", "epyc"] as Array[String], "its processors")
	check(catalog.find("epyc") != null, "a saved server finds its parts")


func test_a_card_with_no_fan_needs_the_air_of_a_server_case() -> void:
	var bare: Part = TestParts.make("gpu", {"name": "Bare card", "fans": 0})
	for box: Part in [TestParts.make("case"), TestParts.rack_case()]:
		var card_last: PcBuild = PcBuild.new()
		card_last.place(box)
		var issue: BuildIssue = card_last.place(bare)
		equal(issue.code if issue else "", "card_needs_air", "the card after %s" % box.id)
		equal(issue.message if issue else "", "Bare card has no fan. It needs a server case, which blows air through the card. Test case is not a server case.", "the text")
		equal(card_last.parts_in("gpu").size(), 0, "the card is not in")
		var card_first: PcBuild = PcBuild.new()
		card_first.place(bare)
		issue = card_first.place(box)
		equal(issue.code if issue else "", "card_needs_air", "%s after the card" % box.id)
	var server: PcBuild = PcBuild.new()
	equal(server.place(TestParts.server_case()), null, "the server case")
	equal(server.place(bare), null, "takes the card")
	equal(server.place(TestParts.make("gpu")), null, "and a card with a fan")


## The parts of a PC in this case, with no supply.
func _build(box: Part) -> PcBuild:
	var build: PcBuild = PcBuild.new()
	build.place(box)
	for type: String in ["motherboard", "cpu", "cooler", "memory", "storage"]:
		build.place(TestParts.make(type))
	return build


func _supply(id: String, watts: int) -> Part:
	return TestParts.make("psu", {"id": id, "name": id, "capacity_w": watts})


func _code(issue: BuildIssue) -> String:
	return "" if issue == null else issue.code


func test_two_supplies_of_a_server_feed_it_together() -> void:
	var build: PcBuild = _build(TestParts.server_case())
	build.place(TestParts.make("gpu", {"watts": 800}))
	equal(_code(build.place(_supply("first", 600))), "", "the first supply")
	equal(build.issues().size(), 1, "it is too small alone")
	equal(build.issues()[0].message, "first gives 600 W, but the parts need %d W under load." % build.load_watts(), "the text of one supply")
	equal(_code(build.place(_supply("second", 500))), "", "the second supply")
	equal(_ids(build.parts_in("psu")), ["first", "second"] as Array[String], "the two are in")
	near(build.supply_watts(), 1100.0, 0.001, "their watts add up")
	equal(build.issues().size(), 0, "together they are strong enough")
	var machine: Machine = Machine.new()
	machine.build = build
	near(machine.supply_watts, 1100.0, 0.001, "the machine has the same watts")
	build.place(TestParts.make("gpu", {"id": "more", "watts": 400}))
	equal(build.issues()[0].message, "The 2 power supplies give 1100 W together, but the parts need %d W under load." % build.load_watts(), "the text of two supplies")


func test_a_case_holds_no_more_supplies_than_its_places() -> void:
	var build: PcBuild = _build(TestParts.server_case())
	build.place(_supply("first", 600))
	build.place(_supply("second", 600))
	equal(_code(build.place(_supply("third", 600))), "no_supply_room", "a third supply")
	for box: Part in [TestParts.make("case"), TestParts.rack_case(), TestParts.server_case({"supply_places": 1})]:
		equal(_code(build.place(box)), "no_supply_room", "a case with one place")
	build.remove("case", 0)
	equal(_code(build.place(_supply("third", 600))), "no_supply_room", "no supply goes away with no case")
	build.remove("psu", 0)
	equal(_code(build.place(TestParts.make("case"))), "", "one supply goes in a tower")
	for box: Part in [TestParts.make("case"), TestParts.rack_case(), TestParts.server_case({"supply_places": 1})]:
		var small: PcBuild = _build(box)
		small.place(_supply("first", 600))
		equal(_code(small.place(_supply("second", 600))), "", "a new supply")
		equal(_ids(small.parts_in("psu")), ["second"] as Array[String], "takes the place of the old one")


func test_the_workshop_has_a_place_for_each_supply_of_a_server() -> void:
	var parts: Array[Part] = [TestParts.server_case(), _supply("first", 300), _supply("second", 300), _supply("third", 300)]
	for type: String in ["motherboard", "cpu", "cooler", "memory", "storage", "gpu"]:
		parts.append(TestParts.make(type))
	var state: GameState = GameState.create(_catalog(parts), 1)
	var desk: BuildDesk = BuildDesk.new()
	desk.bind(state)
	for part: Part in parts:
		state.inventory.append(part.id)
	desk.take("case_server")
	equal(desk.drop("case"), "", "the case")
	equal(desk.places("psu"), 2, "two places")
	desk.take("first")
	equal(desk.drop("psu"), "", "the first supply")
	desk.take("second")
	check(not desk.fits("psu", 0) and desk.fits("psu", 1), "only the second place is free")
	equal(desk.drop("psu", 0), "first is in this place. Use a free place.", "the first supply stays")
	desk.take("second")
	equal(desk.drop("psu", 1), "", "the second supply")
	desk.take("third")
	check(not desk.fits("psu", 0) and not desk.fits("psu", 1), "no place for a third one")
	desk.put_back()
	var sheet: BuildSheet = BuildSheet.new()
	sheet._show_power(desk.build, desk.plan())
	check(sheet.text_of("full").ends_with(" of 600"), "the sheet adds the watts: %s" % sheet.text_of("full"))
	check(sheet.tip_of("full").contains("The power supplies together give 600 W."), sheet.tip_of("full"))
	sheet.free()


func test_the_shop_adds_the_watts_of_two_supplies() -> void:
	var build: PcBuild = _build(TestParts.server_case())
	build.place(TestParts.make("gpu", {"watts": 400}))
	build.place(_supply("first", 400))
	equal(PartPicks.misfits(build, [_supply("second", 400), _supply("third", 400)]).size(), 0, "each supply fits the free place")
	var state: GameState = GameState.create(_catalog([]), 1)
	var basket: PartBasket = PartBasket.new(state, build, func(_id: String) -> int: return 0)
	check(basket.warning().begins_with("first gives 400 W, but the PC needs"), basket.warning())
	build.place(_supply("second", 400))
	equal(PartBasket.new(state, build, func(_id: String) -> int: return 0).warning(), "", "two supplies are strong enough")
	equal(PartPicks.misfits(build, [_supply("third", 400)]).size(), 1, "no place for a third supply")


## A full server with four cards of two slots and these supplies.
func _server(depth: int, supplies: Array[int]) -> PcModel:
	var build: PcBuild = PcBuild.new()
	build.place(TestParts.server_case({"id": "server_%d" % depth, "depth_mm": depth}))
	build.place(TestParts.make("motherboard", {"id": "server_board", "pcie_slots": 7, "memory_slots": 8}))
	build.place(TestParts.make("cooler", {"height_mm": 125}))
	for type: String in ["cpu", "memory", "storage"]:
		build.place(TestParts.make(type))
	build.place(TestParts.make("storage", {"id": "second_drive"}))
	for card: int in 4:
		equal(build.place(TestParts.make("gpu", {"id": "bare_%d" % card, "length_mm": 267, "fans": 0})), null, "card %d fits" % card)
	for watts: int in supplies:
		build.place(_supply("supply_%d" % watts, watts))
	var pc: PcModel = PcModel.new()
	pc.set_build(build)
	return pc


func test_the_shapes_of_a_server_do_not_touch() -> void:
	for depth: int in [600, 705]:
		for watts: int in [450, 1000, 1600]:
			var pc: PcModel = _server(depth, [watts, watts + 10])
			var body: AABB = AABB(Vector3(-pc.depth / 2.0, pc.base_y, -pc.width / 2.0), Vector3(pc.depth, pc.height, pc.width))
			equal(pc.slot_count("psu"), 2, "two places")
			var others: Dictionary[String, AABB] = {}
			for slot: String in ["motherboard", "cooler", "memory", "gpu", "storage"]:
				for index: int in {"gpu": 4, "storage": 2}.get(slot, 1):
					others["%s %d" % [slot, index]] = PartModel.slot_mesh(pc, slot, index).get_aabb()
			for index: int in 2:
				var mesh: ArrayMesh = PartModel.slot_mesh(pc, "psu", index)
				check(mesh != null and body.encloses(mesh.get_aabb()), "supply %d is in the case" % index)
				check(pc.slot_box("psu", index).grow(0.02).intersects(mesh.get_aabb()), "and at its place")
				# The bracket of the last card is less than 1 mm behind the edge of the supply.
				for name: String in others:
					check(not mesh.get_aabb().grow(-0.001).intersects(others[name]), "supply %d does not go through the %s: %s and %s" % [index, name, mesh.get_aabb(), others[name]])
			check(not PartModel.slot_mesh(pc, "psu", 0).get_aabb().intersects(PartModel.slot_mesh(pc, "psu", 1).get_aabb()), "the two supplies do not touch")
			check(not pc.slot_box("psu", 0).intersects(pc.slot_box("psu", 1)), "and their places do not touch")
			PartModel.tally = {}
			var cables: WorldBatch = WorldBatch.new()
			PartModel.add_cables(cables, pc, pc.part("motherboard"))
			var wires: AABB = cables.commit().get_aabb()
			check(body.encloses(wires), "the cables are in the case: %s in %s" % [wires, body])
			equal(PartModel.tally.get("card_cable", 0), 4, "each card has its cable")
			PartModel.tally = {}
			PartModel.add_build(WorldBatch.new(), pc)
			equal(PartModel.tally.get("supply", 0), 2, "the full server shows its two supplies")
			pc.free()


func test_a_server_with_one_supply_has_a_free_place() -> void:
	var pc: PcModel = _server(705, [1600])
	equal(pc.slot_count("psu"), 2, "two places")
	check(PartModel.slot_mesh(pc, "psu", 0) != null, "the supply")
	equal(PartModel.slot_mesh(pc, "psu", 1), null, "nothing in the free place")
	pc.free()
	var tower: PcModel = PcModel.new()
	equal(tower.slot_count("psu"), 1, "a PC with no build has one place")
	tower.free()


func test_the_picture_places_of_two_supplies_agree() -> void:
	var box: Part = TestParts.server_case()
	var shell: Rect2 = Rect2(Vector2.ZERO, PartSizes.size_mm(box, PartSizes.View.FREE))
	var first: Rect2 = PartSizes.place_in_case(box, "psu", 0)
	var second: Rect2 = PartSizes.place_in_case(box, "psu", 1)
	check(shell.encloses(first) and shell.encloses(second) and not first.intersects(second), "%s and %s" % [first, second])


func test_the_facts_of_a_server_case_have_words() -> void:
	var found: Dictionary[String, PartFacts.Fact] = {}
	for fact: PartFacts.Fact in PartFacts.all(TestParts.server_case()):
		found[fact.key] = fact
	equal([found["supply_places"].name, found["supply_places"].value], ["Places for power supplies", "2"], "the supplies")
	equal([found["kind"].value, found["kind"].help], ["Server", "A server case goes in a rack of 19 inches. It blows air through cards with no fan."], "the kind")
	for fact: PartFacts.Fact in PartFacts.all(TestParts.make("gpu", {"fans": 0})):
		if fact.key == "fans":
			equal(fact.help, "This card has no fan. It needs the air of a server case.", "the fans of a card with none")


func test_the_case_of_a_server_covers_no_free_part_on_the_bench() -> void:
	for depth: int in [690, 705]:
		var bench: WorldBench = WorldBench.new()
		bench.size = Vector2(1280.0, 720.0)
		var build: PcBuild = PcBuild.new()
		var parts: Array[Part] = []
		for number: int in WorldBench.FREE_PLACES:
			parts.append(TestParts.make("cpu", {"id": "chip_%d" % number}))
		bench.show_free(parts)
		check(bench.free_rect(WorldBench.FREE_PLACES - 1).has_area(), "each free part has a place before the case")
		build.place(TestParts.server_case({"depth_mm": depth}))
		bench.show_build(build)
		var body: Vector3 = bench._model.size_m()
		var rear: float = (BenchLayout.case_place(body) * Vector3(-body.x / 2.0, 0.0, 0.0)).z
		var shown: int = 0
		for number: int in parts.size():
			var span: Vector3i = bench._span(number)
			if span.y > 0:
				shown += 1
				check(BenchLayout.span_place(span.x, span.y, span.z).z + BenchLayout.FREE_CELL.x / 2.0 <= rear, "the free part %d is not below a case of %d mm" % [number, depth])
		equal(shown, 4, "four free parts have a place beside the case")
		bench.show_build(null)
		check(bench.free_rect(WorldBench.FREE_PLACES - 1).has_area(), "all places are back with no case")
		bench.free()


func test_a_server_case_with_no_place_for_a_drive_holds_two() -> void:
	var box: Part = TestParts.server_case({"drive_places": 0})
	equal(_catalog([box]).errors, PackedStringArray(), "a server case can have no place")
	equal(_catalog([TestParts.make("case", TestParts.rack_case().specs.merged({"drive_places": 0}, true))]).errors.size(), 1, "a rack case has one or more")
	var build: PcBuild = _build(box)
	equal(_code(build.place(TestParts.make("storage", {"id": "second"}))), "", "the second drive lies on the bottom sheet")
	var issue: BuildIssue = build.place(TestParts.make("storage", {"id": "third"}))
	equal(_code(issue), "no_drive_room", "a third drive has no room")
	equal(issue.message if issue else "", "Test case has room for 2 drives, but the build has 3.", "the text")
	for fact: PartFacts.Fact in PartFacts.all(box):
		if fact.key == "drive_places":
			equal(fact.help, "This case has no holder for a drive. Two 2.5-inch drives lie on its bottom sheet.", "the shop tells it")
