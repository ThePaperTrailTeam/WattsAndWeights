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
				# A card has its values as a print on its metal, so it needs no paper.
				equal(model.get_child_count() > 1, not ["case", "motherboard", "cooler", "gpu"].has(part.type), "the free %s has a label if it has a flat top and no print" % part.id)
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


func test_a_batch_reads_the_points_of_a_shape_from_its_copy() -> void:
	var path: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3(0.02, 0.01, 0.0), Vector3(0.04, 0.0, 0.01)])
	var shapes: Dictionary[String, ArrayMesh] = {
		"box": WorldKit.bevel_box(Vector3(0.03, 0.01, 0.02), 0.002),
		"rod": WorldKit.rod(0.01, 0.02, 8),
		"tube": WorldKit.tube(path, 0.002, 5),
		"body": WorldKit.loft([Vector3(0.02, 0.01, 0.0), Vector3(0.03, 0.02, 0.01)] as Array[Vector3], PackedFloat32Array([0.002, 0.003])),
		"body of turn": WorldKit.lathe(PackedVector2Array([Vector2(0.01, 0.0), Vector2(0.006, 0.004)]), 12),
		"fan frame": WorldKit.fan_frame(0.12, 0.025, 0.056),
		"fan blades": WorldKit.fan_blades(7, 0.018, 0.058, 0.004),
		"round sheet": WorldKit.round_sheet(Vector2(0.3, 0.2), 0.01),
	}
	var at: Transform3D = WorldBatch.place(Vector3(0.1, 0.2, 0.3), Vector3(20.0, 40.0, 60.0))
	for name: String in shapes:
		var mesh: ArrayMesh = shapes[name]
		check(WorldKit.source(mesh) != mesh, "the %s keeps a copy of its points" % name)
		var batch: WorldBatch = WorldBatch.new()
		batch.add(mesh, PartModel.alu(), at)
		var joined: Array = batch.commit().surface_get_arrays(0)
		# The same shape, as the graphics card gives it.
		var direct: SurfaceTool = SurfaceTool.new()
		direct.begin(Mesh.PRIMITIVE_TRIANGLES)
		direct.append_from(mesh, 0, at)
		var asked: Array = direct.commit().surface_get_arrays(0)
		check((joined[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 0, "the %s has points" % name)
		check(joined[Mesh.ARRAY_VERTEX] == asked[Mesh.ARRAY_VERTEX], "the copy of the %s has the points of the mesh" % name)
		check(joined[Mesh.ARRAY_TEX_UV] == asked[Mesh.ARRAY_TEX_UV], "and its places in a material")
		# The graphics card keeps a direction with less precision than the program.
		var normals: PackedVector3Array = joined[Mesh.ARRAY_NORMAL]
		var asked_normals: PackedVector3Array = asked[Mesh.ARRAY_NORMAL]
		var tangents: PackedFloat32Array = joined[Mesh.ARRAY_TANGENT]
		var asked_tangents: PackedFloat32Array = asked[Mesh.ARRAY_TANGENT]
		var most: float = 0.0
		for index: int in normals.size():
			most = maxf(most, normals[index].distance_to(asked_normals[index]))
		for index: int in tangents.size():
			most = maxf(most, absf(tangents[index] - asked_tangents[index]))
		equal(tangents.size(), normals.size() * 4, "the copy of the %s has a tangent for each point" % name)
		check(most < 0.002, "the copy of the %s has the directions of the mesh: %f" % [name, most])
	var plain: BoxMesh = BoxMesh.new()
	check(WorldKit.source(plain) == plain, "a mesh with no copy gives its own points")


## The triangles of one surface of a mesh as points, and the box around them.
func _points(mesh: Mesh, material: Material) -> PackedVector3Array:
	for surface: int in mesh.get_surface_count():
		if mesh.surface_get_material(surface) == material:
			return mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
	return PackedVector3Array()


func _box(points: PackedVector3Array) -> AABB:
	var box: AABB = AABB(points[0], Vector3.ZERO) if not points.is_empty() else AABB()
	for point: Vector3 in points:
		box = box.expand(point)
	return box


func test_a_cover_has_a_flat_top_with_round_openings() -> void:
	var wide: float = 0.108
	for values: Array in [[0.2286, 2, 0.0442, 0.0], [0.25, 1, 0.0442, 0.0], [0.2667, 1, 0.04, 0.0747], [0.3, 3, 0.043, 0.0], [0.2, 0, 0.0, 0.0]]:
		var long: float = values[0]
		var holes: int = values[1]
		var hole: float = values[2]
		var name: String = "a cover of %d mm with %d openings" % [int(long * 1000.0), holes]
		var mesh: ArrayMesh = WorldKit.cover(Vector2(long, wide), 0.018, 0.038, holes, hole, values[3])
		var box: AABB = mesh.get_aabb()
		check(box.position.is_equal_approx(Vector3(-long / 2.0, 0.018, -wide / 2.0)) and box.end.is_equal_approx(Vector3(long / 2.0, 0.038, wide / 2.0)),
				"%s has the asked size: %s" % [name, box])
		check(WorldKit.cover(Vector2(long, wide), 0.018, 0.038, holes, hole, values[3]) == mesh, "%s is made one time" % name)
		check(WorldKit.source(mesh) != mesh, "%s keeps a copy of its points" % name)
		# The flat top is the full top with no round edge and no opening.
		var arrays: Array = mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var area: float = 0.0
		var nearest: float = INF
		for index: int in range(0, points.size(), 3):
			var is_top: bool = true
			for corner: int in 3:
				is_top = is_top and is_equal_approx(points[index + corner].y, 0.038) and normals[index + corner].y > 0.999
			if not is_top:
				continue
			area += (points[index + 1] - points[index]).cross(points[index + 2] - points[index]).length() / 2.0
			var middle: Vector3 = (points[index] + points[index + 1] + points[index + 2]) / 3.0
			for opening: int in holes:
				var x: float = -long / 2.0 + WorldKit.COVER_EDGE + (long - WorldKit.COVER_EDGE * 2.0) / float(holes) * (float(opening) + 0.5) + (values[3] as float)
				nearest = minf(nearest, Vector2(middle.x - x, middle.z).length())
		var flat: Vector2 = Vector2(long, wide) - Vector2(WorldKit.COVER_EDGE, WorldKit.COVER_EDGE) * 2.0
		var ring: float = hole + WorldKit.COVER_LIP[0].x
		var want: float = flat.x * flat.y - (4.0 - PI) * WorldKit.COVER_CORNER * WorldKit.COVER_CORNER - float(holes) * PI * ring * ring
		near(area, want, want * 0.01, "the flat top of %s has no gap and covers no opening" % name)
		check(holes == 0 or nearest > ring * 0.99, "no triangle of the top of %s is in an opening: %f" % [name, nearest])
	# A cover with a sharp edge: the body of a power supply.
	var sharp: ArrayMesh = WorldKit.cover(Vector2(0.16, 0.15), -0.043, 0.043, 1, 0.057, 0.0, 64, 0.0025, 0.002)
	var sharp_top: float = 0.0
	var sharp_points: PackedVector3Array = sharp.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var sharp_normals: PackedVector3Array = sharp.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	for index: int in range(0, sharp_points.size(), 3):
		if sharp_normals[index].y > 0.999 and sharp_normals[index + 1].y > 0.999 and sharp_normals[index + 2].y > 0.999 and is_equal_approx(sharp_points[index].y, 0.043):
			sharp_top += (sharp_points[index + 1] - sharp_points[index]).cross(sharp_points[index + 2] - sharp_points[index]).length() / 2.0
	var sharp_want: float = 0.155 * 0.145 - (4.0 - PI) * 0.002 * 0.002 - PI * pow(0.057 + WorldKit.COVER_LIP[0].x, 2.0)
	near(sharp_top, sharp_want, sharp_want * 0.01, "a cover with an edge of 2.5 mm has a larger flat top")
	check(sharp.get_aabb().size.is_equal_approx(Vector3(0.16, 0.086, 0.15)), "and the asked size: %s" % sharp.get_aabb().size)
	var fine: ArrayMesh = WorldKit.cover(Vector2(0.25, wide), 0.018, 0.038, 1, 0.044)
	var plain: ArrayMesh = WorldKit.cover(Vector2(0.25, wide), 0.018, 0.038, 1, 0.044, 0.0, 24)
	check(plain.surface_get_array_len(0) * 2 < fine.surface_get_array_len(0), "a cover with fewer steps has fewer triangles")


func test_a_rotor_has_thick_blades_around_its_axis() -> void:
	var rotor: ArrayMesh = WorldKit.rotor(11, 0.0155, 0.0428, 0.0085)
	var points: PackedVector3Array = rotor.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = rotor.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	equal(points.size() % 11, 0, "each of the 11 blades has the same number of points")
	var up: int = 0
	var down: int = 0
	var far: float = 0.0
	var close: float = INF
	var high: float = 0.0
	for index: int in points.size():
		var radius: float = Vector2(points[index].x, points[index].z).length()
		far = maxf(far, radius)
		close = minf(close, radius)
		high = maxf(high, absf(points[index].y))
		up += 1 if normals[index].y > 0.5 else 0
		down += 1 if normals[index].y < -0.5 else 0
	near(far, 0.0428, 0.001, "the tips of the blades are at the outer radius")
	near(close, 0.0155, 0.001, "and the blades start at the hub")
	check(high < 0.0085 / 2.0 + 0.002, "a blade is not higher than its rise: %f" % high)
	check(up > 0 and down > 0, "a blade has a top and a bottom: %d and %d" % [up, down])
	# A blade has 8 x 8 parts on its top and on its bottom, and 8 parts on each of three thin sides.
	equal(points.size(), 11 * (8 * 8 * 2 + 8 * 3) * 6, "and thin sides at its two long edges and at its tip")
	check(WorldKit.rotor(11, 0.0155, 0.0428, 0.0085, 3).surface_get_array_len(0) * 3 < points.size(), "a rotor with fewer steps has fewer triangles")
	equal(WorldKit.rotor(22, 0.0155, 0.0428, 0.0085).surface_get_array_len(0), points.size() * 2, "a rotor with 22 blades has two times the points")
	check(WorldKit.source(rotor) != rotor, "the rotor keeps a copy of its points")


func test_a_plate_between_two_openings_is_narrow_in_its_middle() -> void:
	var plate: ArrayMesh = WorldKit.waist(0.1143, 0.05, 0.0012, -0.047, 0.047)
	var box: AABB = plate.get_aabb()
	near(box.size.x, 0.054, 0.0001, "the plate is wide at its two ends")
	near(box.size.y, 0.0012, 0.00001, "it has its depth below Y = 0")
	near(box.end.y, 0.0, 0.00001, "its top is at Y = 0")
	near(box.size.z, 0.094, 0.0001, "and its length")
	var narrow: float = 0.0
	for point: Vector3 in plate.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if absf(point.z) < 0.003:
			narrow = maxf(narrow, absf(point.x))
	near(narrow, 0.1143 / 2.0 - 0.05, 0.0005, "in the middle, the plate is as wide as the gap between the openings")


func test_a_paint_can_have_a_direction_and_ink_has_no_gloss() -> void:
	var brushed: StandardMaterial3D = WorldMats.coat(Color(0.3, 0.3, 0.3), 0.4, 0.5, 20.0, 0.1, Vector3(6.0, 260.0, 6.0), 0.4)
	check(WorldMats.coat(Color(0.3, 0.3, 0.3), 0.4, 0.5, 20.0, 0.1, Vector3(6.0, 260.0, 6.0), 0.4) == brushed, "a paint with a direction is made one time")
	check(WorldMats.coat(Color(0.3, 0.3, 0.3), 0.4, 0.5, 20.0, 0.1, Vector3(6.0, 6.0, 6.0), 0.4) != brushed, "a different direction is a different paint")
	equal(brushed.uv1_scale, Vector3(6.0, 260.0, 6.0), "its grain has a direction")
	near(brushed.metallic_specular, 0.4, 0.0001, "and its gloss")
	near(brushed.roughness, 0.4, 0.0001, "and the values of a paint")
	check(brushed.normal_texture != null, "and its grain")
	var ink: StandardMaterial3D = WorldMats.ink(Color(0.1, 0.2, 0.3))
	check(WorldMats.ink(Color(0.1, 0.2, 0.3)) == ink, "an ink is made one time")
	equal(ink.albedo_color, Color(0.1, 0.2, 0.3), "ink has its color")
	equal(ink.metallic_specular, 0.0, "ink has no gloss, so it stays dark from a low angle")


func test_a_screw_has_a_head_with_a_cross() -> void:
	PartModel.tally = {}
	var near_batch: WorldBatch = WorldBatch.new()
	var at: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.1, 0.2, 0.3))
	PartModel.add_screw(near_batch, at, 30.0)
	var screw: ArrayMesh = near_batch.commit()
	equal(screw.get_surface_count(), 2, "a screw has a bright head and a dark cross")
	near(screw.get_aabb().end.y, 0.2 + 0.0017, 0.0002, "the head of the screw is above its place")
	check(screw.get_aabb().size.x < 0.008, "a screw is small: %s" % screw.get_aabb().size)
	var far_batch: WorldBatch = WorldBatch.new()
	PartModel.add_screw(far_batch, at, 30.0, false)
	var plain: ArrayMesh = far_batch.commit()
	equal(plain.get_surface_count(), 1, "a screw that is far has no cross")
	check(plain.surface_get_array_len(0) * 4 < screw.surface_get_array_len(0) + screw.surface_get_array_len(1), "and fewer triangles")
	equal(PartModel.tally.get("screw", 0), 2, "the shape counts its screws")


func test_a_print_is_flat_ink_in_the_shape() -> void:
	PartModel.tally = {}
	var at: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.1, 0.2, 0.3))
	var text_batch: WorldBatch = WorldBatch.new()
	PartModel.add_print(text_batch, "H", at, 0.01)
	var letter: ArrayMesh = text_batch.commit()
	near(letter.get_aabb().size.z, 0.01, 0.0003, "a capital letter of a print has the asked height")
	near(letter.get_aabb().size.y, 0.0, 0.00001, "a print is flat")
	check(letter.get_aabb().get_center().distance_to(at.origin) < 0.0005, "the middle of a print is at its place: %s" % letter.get_aabb().get_center())
	for normal: Vector3 in letter.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]:
		if normal.y < 0.99:
			check(false, "a print looks away from its surface: %s" % normal)
			break
	check(letter.surface_get_material(0) == PartModel.print_ink(), "a print is ink")
	var words: WorldBatch = WorldBatch.new()
	PartModel.add_print(words, "160 W", at, 0.01)
	var long: AABB = words.commit().get_aabb()
	check(long.size.x > letter.get_aabb().size.x * 3.0, "a longer text is wider")
	near(long.get_center().x, at.origin.x, 0.0005, "and its middle is at its place")
	# Each letter of a print is the letter that the font draws alone.
	for sign: String in ["G", "B", "W", "V", "5", "0", "m", "!", "~", "é"]:
		var alone: PackedVector3Array = PartModel._text_arrays(sign)[Mesh.ARRAY_VERTEX]
		var kept: Array = PartModel._letter(sign.unicode_at(0))
		var points: PackedVector3Array = (kept[0] as WorldKit.Points).arrays[Mesh.ARRAY_VERTEX]
		equal(points.size(), alone.size(), "the letter %s of a print has the points of the letter of the font" % sign)
		near(_box(points).size.x, _box(alone).size.x, 0.01, "and its width")
		near(_box(points).position.y, _box(alone).position.y, 0.01, "and its place on the line")
		check((kept[2] as float) >= -0.01 and (kept[3] as float) <= (kept[1] as float) + 0.01, "the ink of %s is in its own width: %s" % [sign, kept.slice(1)])
	# A print on a wall: the text looks along -Z, and a person reads it along +X.
	var wall: WorldBatch = WorldBatch.new()
	var paint: StandardMaterial3D = WorldMats.ink(Color.WHITE)
	PartModel.add_print(wall, "160 W", Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO), 0.01, paint)
	var stands: ArrayMesh = wall.commit()
	near(stands.get_aabb().size.y, 0.01, 0.0005, "a print on a wall stands")
	near(stands.get_aabb().size.z, 0.0, 0.00001, "and it is flat on the wall")
	check(stands.surface_get_material(0) == paint, "a caller can give the ink")
	equal(PartModel.tally.get("print", 0), 3, "the shape counts its prints")


func test_each_card_has_its_fans_below_the_top_of_its_cover() -> void:
	for values: Array in [[120.0, 1, 249.5, 2], [160.0, 2, 228.6, 2], [250.0, 1, 266.7, 2], [300.0, 3, 305.0, 3], [30.0, 0, 170.0, 1], [60.0, 1, 170.0, 1]]:
		var watts: float = values[0]
		var fans: int = values[1]
		var name: String = "a card of %d W with %d fans" % [int(watts), fans]
		var card: Part = TestParts.make("gpu", {"watts": watts, "fans": fans, "length_mm": values[2], "slots": values[3]})
		for is_installed: bool in [true, false]:
			PartModel.tally = {}
			var model: Node3D = PartModel.make(card, is_installed)
			equal(PartModel.tally.get("card_fan", 0), fans, "%s shows its fans" % name)
			equal(PartModel.tally.get("card_screw", 0), 4, "%s has four screws in its cover" % name)
			equal(PartModel.tally.get("print", 0), 2, "%s has its memory and its watts as print" % name)
			equal(model.get_child_count(), 1, "%s has no paper on it" % name)
			var mesh: MeshInstance3D = model.get_child(0).get_child(0)
			var place: Transform3D = (model.get_child(0) as Node3D).transform * mesh.transform
			var cover: AABB = place * _box(_points(mesh.mesh, PartModel.card_metal() if watts >= 200.0 else PartModel.card_shell()))
			check(cover.size.y > 0.005, "%s has a cover" % name)
			var size: Vector3 = model.get_meta("size")
			if not is_installed:
				# The free card of the last version was 122 mm wide and 2 mm longer than its data.
				check(size.x <= 0.1225 and size.z <= (values[2] as float) / 1000.0 + 0.005, "%s is not larger than its place on the bench: %s" % [name, size])
				check(size.y <= PartSizes.card_thick(card) / 1000.0 + 0.003, "and not higher than its slots: %s" % size)
			if fans > 0:
				var blades: AABB = place * _box(_points(mesh.mesh, PartModel.card_blade()))
				# The fans of a free card look up, and the fans of a card in a PC look down.
				if is_installed:
					check(blades.position.y > cover.position.y + 0.001, "no blade of %s is lower than its cover in a PC: %f and %f" % [name, blades.position.y, cover.position.y])
				else:
					check(blades.end.y < cover.end.y - 0.001, "no blade of %s is higher than its cover: %f and %f" % [name, blades.end.y, cover.end.y])
			model.free()


func test_the_first_three_cards_of_the_shop_are_different_to_the_eye() -> void:
	var covers: Array[AABB] = []
	var blades: Array[AABB] = []
	var lengths: Array[float] = [0.2495, 0.2286, 0.2667]
	for values: Array in [[120.0, 1], [160.0, 2], [250.0, 1]]:
		var watts: float = values[0]
		var card: Part = TestParts.make("gpu", {"watts": watts, "fans": values[1], "length_mm": lengths[covers.size()] * 1000.0})
		var model: Node3D = PartModel.make(card, true)
		var mesh: Mesh = (model.get_child(0).get_child(0) as MeshInstance3D).mesh
		covers.append(_box(_points(mesh, PartModel.card_metal() if watts >= 200.0 else PartModel.card_shell())))
		blades.append(_box(_points(mesh, PartModel.card_blade())))
		model.free()
	check(covers[0].size.x < lengths[0] - 0.08, "a weak card with one fan shows the plates of its cooler at the two sides of a short cover: %f" % covers[0].size.x)
	near(covers[0].get_center().x, blades[0].get_center().x, 0.002, "and its fan is in the middle")
	near(covers[1].size.x, lengths[1], 0.001, "a card with two fans has a cover along its full length")
	check(blades[1].size.x > 0.15, "and its two fans are side by side: %f" % blades[1].size.x)
	near(covers[2].size.x, lengths[2], 0.001, "a strong card with one fan has a cover of metal along its full length")
	check(blades[2].get_center().x - covers[2].get_center().x > 0.05, "and its fan is at the end that is far from the bracket")
	check(PartModel.card_metal() != PartModel.card_shell(), "the cover of a strong card is a different material")


func test_a_card_in_a_pc_has_its_contacts_in_the_slot_and_its_fans_down() -> void:
	var board: Part = TestParts.make("motherboard")
	for values: Array in [[120.0, 1], [160.0, 2], [250.0, 1]]:
		var card: Part = TestParts.make("gpu", {"id": "card_%d" % int(values[0]), "watts": values[0], "fans": values[1]})
		var pc: PcModel = _pc(board, [] as Array[Part], [card] as Array[Part])
		PartModel.tally = {}
		var mesh: ArrayMesh = PartModel.slot_mesh(pc, "gpu")
		var counts: Dictionary[String, int] = PartModel.tally.duplicate()
		var gold: AABB = _box(_points(mesh, PartModel.gold()))
		var bar: Rect2 = PartSizes.card_slot_bar(board, 0)
		var from: Vector3 = pc.from_board(bar.position.x, bar.position.y)
		var to: Vector3 = pc.from_board(bar.end.x, bar.end.y)
		check(gold.position.x >= from.x and gold.end.x <= to.x, "the contacts are in the length of the slot: %s" % gold)
		check(gold.end.y <= from.y and gold.position.y >= to.y, "in its width")
		check(gold.position.z >= pc.board_z() and gold.end.z <= pc.board_z() + 0.011, "and in its depth")
		var cover: AABB = _box(_points(mesh, PartModel.card_metal() if card.watts >= 200.0 else PartModel.card_shell()))
		check(cover.position.z > pc.board_z() + 0.011, "the cover of the card is above the slot")
		check(_box(_points(mesh, PartModel.card_blade())).get_center().y < _box(_points(mesh, PartModel.card_board())).get_center().y,
				"the fans of the card look down")
		var all: AABB = mesh.get_aabb()
		var case: AABB = pc.slot_box("case")
		check(case.grow(0.001).encloses(all), "the card is in the case: %s in %s" % [all, case])
		check(all.end.y <= from.y + 0.002 and all.position.y >= from.y - PartSizes.CARD_PITCH / 1000.0, "the card has the room of two slots: %s" % all)
		# The same card in the shape of a full PC, which a scene shows from far.
		PartModel.tally = {}
		var far: WorldBatch = WorldBatch.new()
		PartModel.add_card(far, pc, board, card, 0, false)
		var plain: ArrayMesh = far.commit()
		var triangles: Array[int] = [0, 0]
		for surface: int in mesh.get_surface_count():
			triangles[0] += mesh.surface_get_array_len(surface)
		for surface: int in plain.get_surface_count():
			triangles[1] += plain.surface_get_array_len(surface)
		check(triangles[1] * 4 < triangles[0], "a card that is far has less than a quarter of the triangles: %d and %d" % [triangles[1], triangles[0]])
		check(plain.get_aabb().position.distance_to(all.position) < 0.001 and plain.get_aabb().size.distance_to(all.size) < 0.001, "and the same size")
		for count: String in ["card", "card_fan", "card_plug", "card_screw"]:
			equal(PartModel.tally.get(count, 0), counts.get(count, 0), "and the same number of %s" % count)
		equal(PartModel.tally.get("print", 0), 0, "but no print, which nobody can read from far")
		pc.free()


func test_a_part_picture_draws_at_a_larger_size() -> void:
	equal(PartPictures.fine_steps(PartPictures.USUAL_SIZE), 2, "a small picture draws at four times its size")
	equal(PartPictures.fine_steps(Vector2i(448, 320)), 1, "a picture of the page of a part draws at two times its size")
	equal(PartPictures.fine_steps(Vector2i(1600, 1100)), 0, "a large picture draws at its size")


func test_a_body_of_turn_is_made_one_time() -> void:
	var turn: ArrayMesh = WorldKit.lathe(PackedVector2Array([Vector2(0.01, 0.0), Vector2(0.006, 0.004)]), 12)
	check(WorldKit.lathe(PackedVector2Array([Vector2(0.01, 0.0), Vector2(0.006, 0.004)]), 12) == turn, "a body of turn is made one time")
	check(WorldKit.lathe(PackedVector2Array([Vector2(0.01, 0.0), Vector2(0.006, 0.005)]), 12) != turn, "a different line is a different shape")
	check(WorldKit.lathe(PackedVector2Array([Vector2(0.01, 0.0), Vector2(0.006, 0.004)]), 16) != turn, "and a different number of sides too")


func test_a_row_of_boxes_is_one_shape() -> void:
	var row: ArrayMesh = WorldKit.box_row(Vector3(0.0004, 0.02, 0.1), 5, Vector3(0.002, 0.0, 0.0))
	var one: ArrayMesh = WorldKit.bevel_box(Vector3(0.0004, 0.02, 0.1), 0.0)
	equal(row.surface_get_array_len(0), one.surface_get_array_len(0) * 5, "a row of five boxes has the points of five boxes")
	var box: AABB = row.get_aabb()
	check(box.position.is_equal_approx(Vector3(-0.0002, -0.01, -0.05)) and box.end.is_equal_approx(Vector3(0.0082, 0.01, 0.05)),
			"the first box is at the origin, and each next box is one step further: %s" % box)
	check(WorldKit.box_row(Vector3(0.0004, 0.02, 0.1), 5, Vector3(0.002, 0.0, 0.0)) == row, "a row is made one time")
	check(WorldKit.box_row(Vector3(0.0004, 0.02, 0.1), 6, Vector3(0.002, 0.0, 0.0)) != row, "a row with one box more is a different shape")
	check(WorldKit.source(row) != row, "a row keeps a copy of its points")


func test_a_rod_is_a_round_bar_with_two_flat_ends() -> void:
	var rod: ArrayMesh = WorldKit.rod(0.004, 0.03, 10)
	check(rod.get_aabb().size.distance_to(Vector3(0.008, 0.03, 0.008)) < 0.0005, "a rod has its radius and its height: %s" % rod.get_aabb().size)
	# Two triangles for each side, and one for each of its two ends.
	equal(rod.surface_get_array_len(0), 10 * 4 * 3, "a rod of 10 sides has 40 triangles")
	check(WorldKit.rod(0.004, 0.03, 10) == rod, "a rod is made one time")
	check(WorldKit.source(rod) != rod, "a rod keeps a copy of its points")
	var arrays: Array = (WorldKit.source(rod) as WorldKit.Points).arrays
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var places: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var is_out: bool = true
	var is_front: bool = true
	var is_in_square: bool = true
	for index: int in points.size():
		is_out = is_out and normals[index].dot(points[index]) > 0.0
		is_in_square = is_in_square and places[index].x >= -0.001 and places[index].x <= 1.001 and places[index].y >= -0.001 and places[index].y <= 1.001
		if index % 3 == 0:
			var face: Vector3 = (points[index + 1] - points[index]).cross(points[index + 2] - points[index])
			is_front = is_front and face.dot(normals[index] + normals[index + 1] + normals[index + 2]) < 0.0
	check(is_out, "each normal of a rod points away from its middle")
	check(is_front, "each triangle of a rod faces the side of its normals")
	check(is_in_square, "the places of a rod in a material are in one square")


func test_a_triangle_faces_the_side_of_its_normals() -> void:
	var a: Vector3 = Vector3(0.01, 0.1, 0.02)
	# One triangle for each axis that a face can look along, and the two axes of its places in a material.
	var faces: Array[Array] = [
		[Vector3.RIGHT, Vector3(0.0, 0.03, 0.0), Vector3(0.0, 0.0, 0.05), Vector2(a.z, -a.y)],
		[Vector3.UP, Vector3(0.03, 0.0, 0.0), Vector3(0.0, 0.0, 0.05), Vector2(a.x, a.z)],
		[Vector3.BACK, Vector3(0.03, 0.0, 0.0), Vector3(0.0, 0.05, 0.0), Vector2(a.x, -a.y)],
	]
	for face: Array in faces:
		var normal: Vector3 = face[0]
		var b: Vector3 = a + (face[1] as Vector3)
		var c: Vector3 = a + (face[2] as Vector3)
		for corners: Array in [[a, b, c], [a, c, b]]:
			var st: SurfaceTool = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			WorldKit.tri(st, corners[0], corners[1], corners[2], normal * 2.0, normal, normal)
			var arrays: Array = st.commit_to_arrays()
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var places: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			equal(points.size(), 3, "a triangle has three points")
			check((points[1] - points[0]).cross(points[2] - points[0]).dot(normal) < 0.0, "a triangle that looks along %s faces the side of its normals" % normal)
			check(normals[0].is_equal_approx(normal), "and each normal has the length 1: %s" % normals[0])
			check(places[0].is_equal_approx(face[3] as Vector2), "and its place in a material comes from the two other axes: %s" % places[0])


## The number of points of all surfaces of a mesh.
func _size_of(mesh: Mesh) -> int:
	var points: int = 0
	for surface: int in mesh.get_surface_count():
		points += mesh.surface_get_array_len(surface)
	return points


func test_a_plug_has_a_place_for_each_pin() -> void:
	PartModel.tally = {}
	var at: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.1, 0.2, 0.3))
	var near_batch: WorldBatch = WorldBatch.new()
	PartModel.add_plug(near_batch, at, 12, 2, PartModel.bone())
	var plug: ArrayMesh = near_batch.commit()
	var box: AABB = plug.get_aabb()
	near(box.size.x, 12.0 * 0.0042 + 0.0016, 0.0002, "a plug with 12 columns is 52 mm long")
	near(box.position.y, 0.2, 0.0001, "the base of a plug is at its place")
	near(box.size.y, 0.013, 0.0001, "and its open side is 13 mm above the base")
	equal(_points(plug, PartModel.gold()).size(), 24 * WorldKit.bevel_box(Vector3(0.001, 0.003, 0.001), 0.0).surface_get_array_len(0),
			"a plug of 12 by 2 has 24 pins")
	check(_box(_points(plug, PartModel.gold())).end.y < box.end.y, "each pin is below the open side")
	var far_batch: WorldBatch = WorldBatch.new()
	PartModel.add_plug(far_batch, at, 12, 2, PartModel.bone(), false)
	var plain: ArrayMesh = far_batch.commit()
	equal(plain.get_surface_count(), 1, "a plug that is far has no pins")
	check(plain.get_aabb().size.distance_to(Vector3(12.0 * 0.0042 + 0.0016, 0.013, 2.0 * 0.0042 + 0.0016)) < 0.0002, "and the same body: %s" % plain.get_aabb().size)
	equal(PartModel.tally.get("plug", 0), 2, "the shape counts its plugs")


func test_a_heat_sink_has_plates_with_cuts() -> void:
	PartModel.tally = {}
	var size: Vector3 = Vector3(0.018, 0.075, 0.026)
	var one: int = WorldKit.bevel_box(Vector3(0.01, 0.01, 0.01), 0.0005).surface_get_array_len(0)
	for axis: int in 2:
		var near_batch: WorldBatch = WorldBatch.new()
		PartModel.add_sink(near_batch, Vector3(0.1, 0.2, 0.3), Vector3(size.y, size.x, size.z) if axis == 0 else size, 14, axis)
		var sink: ArrayMesh = near_batch.commit()
		var box: AABB = sink.get_aabb()
		check(box.get_center().distance_to(Vector3(0.1, 0.2, 0.3)) < 0.0005, "the middle of the heat sink is at its place: %s" % box.get_center())
		near(box.size[axis], 0.075, 0.0003, "the plates follow each other along the axis %d, on a base of the full size" % axis)
		near(box.size.z, size.z, 0.0002, "the heat sink has its height")
		# The base, and 14 plates in two halves.
		equal(_size_of(sink), one * (1 + 14 * 2), "a heat sink that is near has a cut across its plates")
		var far_batch: WorldBatch = WorldBatch.new()
		PartModel.add_sink(far_batch, Vector3(0.1, 0.2, 0.3), Vector3(size.y, size.x, size.z) if axis == 0 else size, 14, axis, false)
		equal(_size_of(far_batch.commit()), one * (1 + 14), "and one that is far has whole plates")
	equal(PartModel.tally.get("sink", 0), 4, "the shape counts its heat sinks")


func test_a_fan_that_is_near_has_thick_blades_and_print_on_its_hub() -> void:
	PartModel.tally = {}
	var near_batch: WorldBatch = WorldBatch.new()
	PartModel.add_fan(near_batch, Transform3D.IDENTITY, 0.12, true, "158 mm")
	var fan: ArrayMesh = near_batch.commit()
	var blades: AABB = _box(_points(fan, PartModel.card_blade()))
	check(blades.size.x > 0.1 and blades.size.x < 0.12 * 0.94, "the blades are in the opening of the frame: %s" % blades.size)
	check(blades.size.z <= 0.025 and absf(blades.get_center().z) < 0.003, "and they are not thicker than the frame")
	check(not _points(fan, PartModel.print_ink()).is_empty(), "the hub has print")
	var far_batch: WorldBatch = WorldBatch.new()
	PartModel.add_fan(far_batch, Transform3D.IDENTITY, 0.12)
	var plain: ArrayMesh = far_batch.commit()
	check(_points(plain, PartModel.card_blade()).is_empty() and _points(plain, PartModel.print_ink()).is_empty(), "a fan that is far has no blades and no print")
	check(plain.get_aabb().size.is_equal_approx(Vector3(0.12, 0.12, 0.025)), "and the same frame: %s" % plain.get_aabb().size)
	equal(PartModel.tally, {"fan": 2, "print": 1} as Dictionary[String, int], "the shape counts its fans and its print")


## One free part and the same part in a PC: the number of its prints, and its mesh.
func _prints(part: Part, want: int, name: String) -> void:
	for is_installed: bool in [false, true]:
		PartModel.tally = {}
		var model: Node3D = PartModel.make(part, is_installed)
		equal(PartModel.tally.get("print", 0), want, "the %s has %d prints" % [name, want])
		var mesh: Mesh = (model.get_child(0).get_child(0) as MeshInstance3D).mesh
		check(_points(mesh, PartModel.print_ink()).size() + _points(mesh, PartModel.silk()).size() > 0, "the print of the %s is a part of its mesh" % name)
		model.free()


func test_a_board_has_grooves_plugs_with_pins_and_its_form_as_print() -> void:
	var board: Part = TestParts.make("motherboard", {"form": "ATX", "memory_slots": 4, "pcie_slots": 2})
	_prints(board, 1, "board")
	var pc: PcModel = _pc(board, [] as Array[Part], [] as Array[Part])
	PartModel.tally = {}
	var near_batch: WorldBatch = WorldBatch.new()
	PartModel.add_board(near_batch, pc, board)
	var mesh: ArrayMesh = near_batch.commit()
	var near_count: Dictionary[String, int] = PartModel.tally.duplicate()
	equal([near_count.get("plug", 0), near_count.get("sink", 0)], [2, 2], "a board has a plug for its power, one for the processor, and two heat sinks")
	# The plug of the board has 24 pins, and the one of the processor has 8. The pins of the wires are gold too.
	var pin: int = WorldKit.bevel_box(Vector3(0.001, 0.003, 0.001), 0.0).surface_get_array_len(0)
	check(_points(mesh, PartModel.gold()).size() >= (24 + 8) * pin, "the plugs of a board have their pins")
	check(not _points(mesh, PartModel.slot_gray()).is_empty(), "the memory slots have two colors in turn")
	PartModel.tally = {}
	var far_batch: WorldBatch = WorldBatch.new()
	PartModel.add_board(far_batch, pc, board, false)
	var plain: ArrayMesh = far_batch.commit()
	check(_size_of(plain) * 2 < _size_of(mesh), "a board that is far has less than half of the triangles: %d and %d" % [_size_of(plain) / 3, _size_of(mesh) / 3])
	check(plain.get_aabb().size.distance_to(mesh.get_aabb().size) < 0.002, "and the same size: %s and %s" % [plain.get_aabb().size, mesh.get_aabb().size])
	for count: String in ["memory_slot", "card_slot", "plug", "sink"]:
		equal(PartModel.tally.get(count, 0), near_count.get(count, 0), "and the same number of %s" % count)
	equal(PartModel.tally.get("print", 0), 0, "but no print")
	check(PartModel.bone().albedo_color.v <= 0.35 and PartModel.silk().albedo_color.v <= 0.6, "the pale things of a board are not white below a lamp")
	pc.free()


func test_a_processor_has_a_lid_with_print_and_gold_contacts() -> void:
	_prints(TestParts.make("cpu", {"cores": 8, "launch": "2019-07-07"}), 2, "processor")
	var chip: Node3D = PartModel.make(TestParts.make("cpu"), true)
	var mesh: Mesh = (chip.get_child(0).get_child(0) as MeshInstance3D).mesh
	check((chip.get_meta("size") as Vector3).z > 0.005, "a processor is thicker than 5 mm: %s" % chip.get_meta("size"))
	check(not _points(mesh, PartModel.gold()).is_empty(), "a processor has gold contacts")
	var lid: AABB = _box(_points(mesh, PartModel.brushed()))
	var flange: AABB = _box(_points(mesh, PartModel.alu()))
	check(lid.size.x < flange.size.x and lid.end.z > flange.end.z, "the lid of a processor has a step: %s on %s" % [lid.size, flange.size])
	chip.free()
	# A processor below a cooler is far from the eye: it has its marks, and no print.
	var pc: PcModel = PcModel.new()
	pc.set_build(PcBuild.new())
	PartModel.tally = {}
	var far: WorldBatch = WorldBatch.new()
	PartModel.add_cpu(far, pc, null, TestParts.make("cpu", {"cores": 6, "launch": "2018-01-01"}), false)
	equal([PartModel.tally.get("cpu_dot", 0), PartModel.tally.get("cpu_line", 0), PartModel.tally.get("print", 0)], [3, 3, 0], "a processor that is far has its dots and its lines")
	pc.free()


func test_a_cooler_has_a_fan_with_blades_a_clip_and_its_height_as_print() -> void:
	_prints(TestParts.make("cooler", {"height_mm": 158}), 2, "tower cooler")
	_prints(TestParts.make("cooler", {"id": "low", "height_mm": 60}), 1, "low cooler")
	for high: int in [158, 60, 40]:
		PartModel.tally = {}
		var model: Node3D = PartModel.make(TestParts.make("cooler", {"id": "cooler_%d" % high, "height_mm": high}), true)
		var mesh: Mesh = (model.get_child(0).get_child(0) as MeshInstance3D).mesh
		equal(PartModel.tally.get("fan", 0), 1, "a cooler of %d mm has one fan" % high)
		check(not _points(mesh, PartModel.card_blade()).is_empty(), "with blades")
		check(not _points(mesh, PartModel.bright()).is_empty(), "and a clip of steel")
		var size: Vector3 = model.get_meta("size")
		check(size.z > float(high) / 1000.0 - 0.012 and size.z < float(high) / 1000.0 + 0.012, "a cooler of %d mm has its height: %s" % [high, size])
		model.free()
	var pc: PcModel = PcModel.new()
	pc.set_build(PcBuild.new())
	var tower: Part = TestParts.make("cooler", {"height_mm": 158})
	var near_batch: WorldBatch = WorldBatch.new()
	PartModel.add_cooler(near_batch, pc, null, tower)
	PartModel.tally = {}
	var far_batch: WorldBatch = WorldBatch.new()
	PartModel.add_cooler(far_batch, pc, null, tower, false)
	var plain: ArrayMesh = far_batch.commit()
	check(_size_of(plain) * 2 < _size_of(near_batch.commit()), "a cooler that is far has less than half of the triangles")
	check(_points(plain, PartModel.card_blade()).is_empty(), "and no blades: a scene that turns the blades adds its own")
	equal([PartModel.tally.get("fan", 0), PartModel.tally.get("print", 0)], [1, 0], "and one fan with no print")
	pc.free()


func test_a_stick_of_memory_has_chips_a_plate_with_print_and_gold_contacts() -> void:
	var kit: Part = TestParts.make("memory", {"size_gb": 32, "sticks": 4})
	_prints(kit, 4, "kit of four sticks")
	var free_kit: Node3D = PartModel.make(kit, false)
	var free_mesh: Mesh = (free_kit.get_child(0).get_child(0) as MeshInstance3D).mesh
	check(not _points(free_mesh, PartModel.gold()).is_empty(), "a free stick shows its gold contacts")
	check(not _points(free_mesh, PartModel.brushed()).is_empty(), "and a plate of metal for its print")
	free_kit.free()
	var board: Part = TestParts.make("motherboard")
	var pc: PcModel = _pc(board, [kit] as Array[Part], [] as Array[Part])
	var sticks: ArrayMesh = PartModel.slot_mesh(pc, "memory")
	check(_points(sticks, PartModel.gold()).is_empty(), "the contacts of a stick in a slot do not show")
	check(sticks.get_aabb().position.z >= pc.board_z() + 0.004 and sticks.get_aabb().position.z < pc.board_z() + 0.009,
			"a stick stands in the groove of its slot: %f" % (sticks.get_aabb().position.z - pc.board_z()))
	PartModel.tally = {}
	var far: WorldBatch = WorldBatch.new()
	PartModel.add_memory(far, pc, board, [kit] as Array[Part], false)
	check(_size_of(far.commit()) * 3 < _size_of(sticks), "sticks that are far have less than a third of the triangles")
	equal([PartModel.tally.get("stick", 0), PartModel.tally.get("print", 0)], [4, 0], "and no print")
	pc.free()


func test_a_drive_has_a_label_with_print_and_screws_in_holes() -> void:
	_prints(TestParts.make("storage", {"size_gb": 500}), 1, "drive")
	for size: int in [500, 2000]:
		PartModel.tally = {}
		var drive: Node3D = PartModel.make(TestParts.make("storage", {"id": "drive_%d" % size, "size_gb": size}), false)
		equal(PartModel.tally.get("screw", 0), 4, "a drive has four screws")
		var red: bool = false
		var mesh: Mesh = (drive.get_child(0).get_child(0) as MeshInstance3D).mesh
		for surface: int in mesh.get_surface_count():
			var color: Color = (mesh.surface_get_material(surface) as StandardMaterial3D).albedo_color
			red = red or (color.r > color.g * 3.0 and color.r > 0.3)
		equal(red, size >= 1000, "a drive of %d GB has a red band only if it is large" % size)
		check(not _points(mesh, PartModel.label()).is_empty(), "a drive has a label")
		drive.free()
	# The head of a screw is in a hole: it is not higher than 1 mm above the case.
	var pc: PcModel = PcModel.new()
	pc.set_build(PcBuild.new())
	var batch: WorldBatch = WorldBatch.new()
	PartModel.add_drive(batch, pc, 0, TestParts.make("storage"))
	var shape: ArrayMesh = batch.commit()
	check(_box(_points(shape, PartModel.bright())).end.z < _box(_points(shape, PartModel.steel())).end.z + 0.001, "the screws of a drive are in holes")
	check(PartModel.label().albedo_color.v <= 0.2, "a label is gray, and not white below a lamp")
	pc.free()


func test_a_power_supply_has_a_guard_a_label_with_a_table_and_plugs_with_places() -> void:
	_prints(TestParts.make("psu", {"capacity_w": 750}), 11, "power supply")
	for capacity: int in [450, 750]:
		PartModel.tally = {}
		var batch: WorldBatch = WorldBatch.new()
		PartModel.add_supply(batch, TestParts.make("psu", {"id": "supply_%d" % capacity, "capacity_w": capacity}))
		var mesh: ArrayMesh = batch.commit()
		var body: AABB = _box(_points(mesh, PartModel.steel()))
		check(_box(_points(mesh, PartModel.card_blade())).end.y < body.end.y - 0.001, "the fan of a supply of %d W is below its top" % capacity)
		check(_box(_points(mesh, PartModel.wire())).end.y > body.end.y, "and the guard of wire is above it")
		near(_box(_points(mesh, PartModel.label())).size.z, 0.15 + 0.0008, 0.0003, "a supply has a label on each of its two long sides")
		equal(PartModel.tally.get("screw", 0), 4, "and four screws in its top")
		equal(PartModel.tally.get("plug", 0), 8 if capacity >= 650 else 0, "a supply of %d W has plugs with places only if it is strong" % capacity)
	PartModel.tally = {}
	var far: WorldBatch = WorldBatch.new()
	PartModel.add_supply(far, TestParts.make("psu", {"capacity_w": 750}), Transform3D.IDENTITY, false)
	var near_batch: WorldBatch = WorldBatch.new()
	PartModel.add_supply(near_batch, TestParts.make("psu", {"capacity_w": 750}))
	var plain: ArrayMesh = far.commit()
	check(_size_of(plain) * 3 < _size_of(near_batch.commit()), "a supply that is far has less than a third of the triangles")
	check(_points(plain, PartModel.print_ink()).is_empty() and not _points(plain, PartModel.label()).is_empty(), "and a label with no print")


func test_each_card_and_each_drive_has_its_cable() -> void:
	var board: Part = TestParts.make("motherboard")
	var pc: PcModel = _pc(board, [] as Array[Part], [TestParts.make("gpu", {"id": "cable_card_a"}), TestParts.make("gpu", {"id": "cable_card_b"})] as Array[Part])
	PartModel.tally = {}
	var near_mesh: ArrayMesh = PartModel.slot_mesh(pc, "cables")
	equal([PartModel.tally.get("card_cable", 0), PartModel.tally.get("drive_cable", 0)], [2, 1], "each card and each drive has its cable")
	PartModel.tally = {}
	var far: WorldBatch = WorldBatch.new()
	PartModel.add_cables(far, pc, board, false)
	check(_size_of(far.commit()) < _size_of(near_mesh), "cables that are far have one thick wire for each bundle")
	equal([PartModel.tally.get("card_cable", 0), PartModel.tally.get("drive_cable", 0)], [2, 1], "and the same cables")
	pc.free()


func test_a_case_has_thumb_screws_slats_and_folded_edges() -> void:
	var pc: PcModel = _pc(TestParts.make("motherboard"), [] as Array[Part], [] as Array[Part])
	PartModel.tally = {}
	var near_mesh: ArrayMesh = PartModel.slot_mesh(pc, "case")
	equal(PartModel.tally.get("thumb_screw", 0), 2, "a case has two thumb screws for its side panel")
	equal(PartModel.tally.get("print", 0), 0, "and no print")
	check(not _points(near_mesh, PartModel.card_blade()).is_empty(), "the fan at the rear of a case that is near has thick blades")
	check(_box(_points(near_mesh, PartModel.bright())).position.x < -pc.depth / 2.0 - 0.005, "the thumb screws stand out at the rear")
	PartModel.tally = {}
	var far: WorldBatch = WorldBatch.new()
	PartModel.add_case(far, pc, false)
	var plain: ArrayMesh = far.commit()
	check(_size_of(plain) * 2 < _size_of(near_mesh), "a case that is far has less than half of the triangles: %d and %d" % [_size_of(plain) / 3, _size_of(near_mesh) / 3])
	check(plain.get_aabb().size.distance_to(near_mesh.get_aabb().size) < 0.012, "and the same size: %s and %s" % [plain.get_aabb().size, near_mesh.get_aabb().size])
	equal(PartModel.tally.get("thumb_screw", 0), 2, "and its two thumb screws")
	check(PartModel.zinc().albedo_color.v <= 0.2, "the plate of a case is gray, and not white below a lamp")
	pc.free()


func test_a_full_pc_that_is_far_has_fewer_triangles_and_no_print() -> void:
	var board: Part = TestParts.make("motherboard", {"id": "far_board"})
	var pc: PcModel = _pc(board, [TestParts.make("memory", {"id": "far_kit"})] as Array[Part], [TestParts.make("gpu", {"id": "far_card", "fans": 2})] as Array[Part])
	var near_points: int = 0
	var around: AABB = AABB()
	PartModel.tally = {}
	for slot: String in ["case", "motherboard", "cpu", "cooler", "memory", "psu", "cables", "gpu", "storage"]:
		var mesh: ArrayMesh = PartModel.slot_mesh(pc, slot)
		check(mesh != null, "the PC has a shape for %s" % slot)
		near_points += _size_of(mesh)
		around = mesh.get_aabb() if slot == "case" else around.merge(mesh.get_aabb())
	var near_count: Dictionary[String, int] = PartModel.tally.duplicate()
	check(near_count.get("print", 0) > 0, "the parts of a PC that is near have print")
	var count: Dictionary[String, int] = _tally(pc)
	var far: WorldBatch = WorldBatch.new()
	PartModel.add_build(far, pc)
	var whole: ArrayMesh = far.commit()
	check(_size_of(whole) * 3 < near_points, "a full PC that is far has less than a third of the triangles: %d and %d" % [_size_of(whole) / 3, near_points / 3])
	check(whole.get_aabb().size.distance_to(around.size) < 0.012, "and the same size: %s and %s" % [whole.get_aabb().size, around.size])
	for name: String in ["memory_slot", "card_slot", "stick", "card", "card_fan", "drive", "supply", "plug", "sink", "thumb_screw"]:
		equal(count.get(name, 0), near_count.get(name, 0), "and the same number of %s" % name)
	equal(count.get("print", 0), 0, "and no print, which nobody can read from there")
	pc.free()
