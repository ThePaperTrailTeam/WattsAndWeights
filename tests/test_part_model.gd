extends TestCase
## The 3D shapes of the parts: the numbers of their things come from the data, each part
## differs from the next one, and a free part lies on the table. Each test builds its parts.


func _pc(board: Part, kits: Array[Part], cards: Array[Part]) -> PcModel:
	var build: PcBuild = PcBuild.new()
	build.place(TestParts.make("case"))
	build.place(board)
	build.place(TestParts.make("cpu"))
	build.place(TestParts.make("cooler"))
	for kit: Part in kits:
		build.place(kit)
	for card: Part in cards:
		build.place(card)
	build.place(TestParts.make("storage"))
	build.place(TestParts.make("psu"))
	var pc: PcModel = PcModel.new()
	pc.set_build(build)
	return pc


func _tally(pc: PcModel) -> Dictionary[String, int]:
	PartModel.tally = {}
	var batch: WorldBatch = WorldBatch.new()
	PartModel.add_build(batch, pc)
	check(not batch.is_empty(), "the PC has a shape")
	return PartModel.tally.duplicate()


func test_the_numbers_in_the_shape_are_the_numbers_in_the_data() -> void:
	for slots: int in [2, 4, 8]:
		var card_slots: int = [1, 2, 4][[2, 4, 8].find(slots)]
		var board: Part = TestParts.make("motherboard", {"memory_slots": slots, "pcie_slots": card_slots})
		var kits: Array[Part] = [TestParts.make("memory", {"id": "kit_a", "sticks": 2})]
		if slots >= 4:
			kits.append(TestParts.make("memory", {"id": "kit_b", "sticks": 2}))
		var cards: Array[Part] = [TestParts.make("gpu", {"id": "card_a", "fans": 2})]
		if card_slots >= 2:
			cards.append(TestParts.make("gpu", {"id": "card_b", "fans": 3}))
		var pc: PcModel = _pc(board, kits, cards)
		var sticks: int = 0
		for kit: Part in pc.build.parts_in("memory"):
			sticks += int(kit.num("sticks"))
		var fans: int = 0
		for card: Part in pc.build.parts_in("gpu"):
			fans += int(card.num("fans"))
		var count: Dictionary[String, int] = _tally(pc)
		equal(count.get("memory_slot", 0), slots, "a board with %d memory slots shows %d slots" % [slots, slots])
		equal(count.get("card_slot", 0), card_slots, "a board with %d card slots shows them" % card_slots)
		equal(count.get("stick", 0), sticks, "the PC shows each stick of each kit: %d" % sticks)
		equal(count.get("card", 0), pc.build.parts_in("gpu").size(), "the PC shows each card")
		equal(count.get("card_fan", 0), fans, "each card shows its fans: %d" % fans)
		equal(count.get("drive", 0), 1, "the PC shows its drive")
		equal(count.get("supply", 0), 1, "the PC shows its power supply")
		equal(pc.slot_count("memory"), slots, "the model has a place for each memory slot")
		equal(pc.slot_count("gpu"), card_slots, "and for each card slot")
		pc.free()
	var empty: PcModel = PcModel.new()
	empty.set_build(PcBuild.new())
	PartModel.tally = {}
	PartModel.add_build(WorldBatch.new(), empty)
	check(PartModel.tally.is_empty(), "a build with no part has no shape")
	empty.free()


func test_the_marks_of_a_part_come_from_its_values() -> void:
	# Two processors of the same kind differ by their year.
	var counts: Array[int] = []
	for year: String in ["2017-04-11", "2019-07-07"]:
		PartModel.tally = {}
		PartModel.make(TestParts.make("cpu", {"launch": year, "cores": 6}), false).free()
		equal(PartModel.tally.get("cpu_line", 0), 3, "a processor with 6 cores has 3 lines")
		counts.append(PartModel.tally.get("cpu_dot", 0))
	equal(counts, [2, 4] as Array[int], "a processor has one dot for each year after 2015")
	# A card: the fans and the plugs.
	for values: Array in [[120.0, 1, 1], [160.0, 2, 1], [250.0, 1, 2], [60.0, 1, 0]]:
		PartModel.tally = {}
		PartModel.make(TestParts.make("gpu", {"watts": values[0], "fans": values[1]}), false).free()
		equal(PartModel.tally.get("card_fan", 0), values[1], "a card of %d W shows its %d fans" % [values[0], values[1]])
		equal(PartModel.tally.get("card_plug", 0), values[2], "a card of %d W has %d plugs for the power" % [values[0], values[2]])
	# A power supply: the bars, and plugs or fixed cables.
	for capacity: int in [450, 750]:
		PartModel.tally = {}
		PartModel.make(TestParts.make("psu", {"capacity_w": capacity}), false).free()
		@warning_ignore("integer_division")
		equal(PartModel.tally.get("supply_bar", 0), capacity / 150, "a supply of %d W has one bar for each 150 W" % capacity)
		equal(PartModel.tally.get("supply_plug", 0) > 0, capacity >= 650, "a supply of %d W has plugs only if it is strong" % capacity)
		equal(PartModel.tally.get("supply_cable", 0) > 0, capacity < 650, "a weak supply has fixed cables")


func test_twelve_parts_of_a_first_garage_are_different_to_the_eye() -> void:
	var parts: Array[Part] = [
		TestParts.make("cpu", {"id": "cpu_old", "launch": "2017-04-11"}), TestParts.make("cpu", {"id": "cpu_new", "launch": "2019-07-07"}),
		TestParts.make("motherboard"), TestParts.make("cooler"), TestParts.make("memory"), TestParts.make("storage"),
		TestParts.make("psu", {"id": "supply_small", "capacity_w": 450}), TestParts.make("psu", {"id": "supply_large", "capacity_w": 750}),
		TestParts.make("case"),
		TestParts.make("gpu", {"id": "card_a", "watts": 120.0, "fans": 1, "length_mm": 249.5, "vram_gb": 6}),
		TestParts.make("gpu", {"id": "card_b", "watts": 160.0, "fans": 2, "length_mm": 228.6, "vram_gb": 6}),
		TestParts.make("gpu", {"id": "card_c", "watts": 250.0, "fans": 1, "length_mm": 266.7, "vram_gb": 11}),
	]
	var seen: Dictionary[String, String] = {}
	for part: Part in parts:
		for is_installed: bool in [false, true]:
			PartModel.tally = {}
			var model: Node3D = PartModel.make(part, is_installed)
			var mesh: MeshInstance3D = model.get_child(0).get_child(0)
			var size: Vector3 = model.get_meta("size")
			var vertices: int = 0
			for surface: int in mesh.mesh.get_surface_count():
				vertices += mesh.mesh.surface_get_array_len(surface)
			var key: String = "%s %s %d %d %s" % [is_installed, size.snappedf(0.001), mesh.mesh.get_surface_count(), vertices, PartModel.tally]
			check(not seen.has(key), "%s and %s do not have the same shape" % [seen.get(key, ""), part.id])
			seen[key] = part.id
			check(size.x > 0.005 and size.y > 0.001 and size.z > 0.005, "%s has a size: %s" % [part.id, size])
			if not is_installed:
				var box: AABB = (model.get_child(0) as Node3D).transform * mesh.transform * mesh.get_aabb()
				near(box.position.y, 0.0, 0.0005, "the free %s lies on the table" % part.id)
				if ["gpu", "psu", "memory"].has(part.type):
					check(size.z > size.x, "the long side of the free %s is along the table: %s" % [part.id, size])
				check(size.x <= 0.47 and size.z <= 0.47, "the free %s has room on the bench: %s" % [part.id, size])
				equal(model.get_child_count() > 1, not ["case", "motherboard", "cooler"].has(part.type), "the free %s has a label if it has a flat top" % part.id)
				var plain: Node3D = PartModel.make(part, false, false)
				equal(plain.get_child_count(), 1, "a caller can ask for the free %s with no label" % part.id)
				plain.free()
				check(PartModel.free_size(part).distance_to(size) < 0.09, "the size of the free %s is known with no shape: %s and %s" % [part.id, PartModel.free_size(part), size])
			model.free()
	equal(seen.size(), 24, "12 parts, free and installed, are 24 different shapes")


func test_the_label_of_a_free_part_tells_its_values_and_no_name() -> void:
	equal(PartModel.label_text(TestParts.make("gpu", {"vram_gb": 11, "watts": 250.0})), "11 GB  250 W", "a card tells its memory and its watts")
	equal(PartModel.label_text(TestParts.make("psu", {"capacity_w": 750})), "750 W", "a power supply tells its watts")
	equal(PartModel.label_text(TestParts.make("storage", {"size_gb": 500})), "500 GB", "a drive tells its size")
	equal(PartModel.label_text(TestParts.make("memory", {"size_gb": 16, "sticks": 2})), "2 x 8 GB", "a kit tells its sticks")
	equal(PartModel.label_text(TestParts.make("cpu", {"cores": 6, "launch": "2019-07-07"})), "6 cores\n2019", "a processor tells its cores and its year")
	check(PartModel.label_text(TestParts.make("motherboard", {"form": "ATX", "memory_slots": 4})).contains("4 slots"), "a board tells its memory slots")
	check(PartModel.label_text(TestParts.make("cooler", {"height_mm": 158})).contains("158 mm"), "a cooler tells its height")
	check(PartModel.label_text(TestParts.make("case", {"gpu_max_mm": 315})).contains("315 mm"), "a case tells the longest card that it takes")
	for type: String in PcBuild.SLOTS:
		var part: Part = TestParts.make(type, {"name": "Brand Name 9000", "maker": "Brandco"})
		check(not PartModel.label_text(part).contains("Brand"), "the label of a %s has no name of a maker" % type)


func test_the_picture_of_a_part_is_one_texture_for_each_part_and_size() -> void:
	PartPictures.clear()
	var card: Part = TestParts.make("gpu", {"id": "picture_card"})
	var first: Texture2D = PartPictures.picture(card)
	check(first != null, "a part has a picture at once")
	equal(Vector2i(first.get_size()), PartPictures.USUAL_SIZE, "the picture has the usual size")
	check(PartPictures.picture(card) == first, "the same part gives the same texture")
	var small: Texture2D = PartPictures.picture(card, Vector2i(96, 64))
	check(small != first, "a different size is a different texture")
	equal(Vector2i(small.get_size()), Vector2i(96, 64), "with its size")
	check(PartPictures.picture(TestParts.make("psu", {"id": "picture_supply"})) != first, "a different part has a different texture")
	equal(PartPictures.waiting(), 3, "three pictures wait for their turn")
	PartPictures.clear()
	equal(PartPictures.waiting(), 0, "a test can forget all pictures")
