extends TestCase
## The workshop and the rack of the stage: the areas of their things on the screen, the
## marks of the slots, and the hand. Each test builds its own state.

const WINDOWS: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(1280.0, 800.0), Vector2(1706.67, 720.0), Vector2(2560.0, 1440.0)]
const TYPES: Array[String] = ["case", "motherboard", "cpu", "cooler", "memory", "storage", "psu", "gpu"]


func _build(types: Array[String] = TYPES) -> PcBuild:
	var build: PcBuild = PcBuild.new()
	for type: String in types:
		build.place(TestParts.make(type))
	return build


func _bench(window: Vector2 = Vector2(1280.0, 720.0)) -> WorldBench:
	var bench: WorldBench = WorldBench.new()
	bench.size = window
	return bench


func _state(count: int) -> GameState:
	var state: GameState = GameState.create(Catalog.new(), 1)
	for index: int in count:
		var machine: Machine = Machine.new()
		machine.id = index + 11
		machine.name = "PC %d" % machine.id
		machine.build = _build()
		state.machines.append(machine)
	return state


# ------------------------------------------------------------------- the workshop

func test_each_slot_of_the_case_has_its_area_on_the_screen() -> void:
	for window: Vector2 in WINDOWS:
		var bench: WorldBench = _bench(window)
		var whole: Rect2 = Rect2(Vector2.ZERO, window)
		for build: PcBuild in [null, _build(["case"] as Array[String]), _build()]:
			bench.show_build(build)
			var box: Rect2 = bench.slot_rect("case")
			check(whole.grow(-8.0).encloses(box), "the case is in the view at %s: %s" % [window, box])
			check(box.size.y >= window.y * 0.3, "the case is large in the view at %s: %s" % [window, box])
			for slot: String in PcBuild.SLOTS:
				check(bench.slot_count(slot) >= 1, "the slot %s has a place" % slot)
				for index: int in bench.slot_count(slot):
					var area: Rect2 = bench.slot_rect(slot, index)
					check(area.size.x >= 4.0 and area.size.y >= 4.0, "the place %s/%d has an area at %s" % [slot, index, window])
					check(box.grow(2.0).encloses(area), "the place %s/%d is in the case at %s" % [slot, index, window])
					if ["cpu", "memory", "storage", "gpu"].has(slot):
						equal(bench.slot_at(area.get_center()), "%s/%d" % [slot, index], "a click on the middle of %s/%d finds it at %s" % [slot, index, window])
		bench.free()


func test_the_number_of_places_comes_from_the_board() -> void:
	var bench: WorldBench = _bench()
	bench.show_build(null)
	equal(bench.slot_count("memory"), 4, "a bench with no board shows the places of a usual board")
	for slots: int in [2, 4, 8]:
		var build: PcBuild = PcBuild.new()
		build.place(TestParts.make("case"))
		build.place(TestParts.make("motherboard", {"memory_slots": slots, "pcie_slots": 3 if slots == 8 else 1}))
		bench.show_build(build)
		equal(bench.slot_count("memory"), slots, "a board with %d memory slots has %d places" % [slots, slots])
		equal(bench.slot_count("gpu"), 3 if slots == 8 else 1, "the places for cards come from the board")
		for index: int in slots:
			for other: int in index:
				check(not bench.slot_rect("memory", index).grow(-1.0).intersects(bench.slot_rect("memory", other).grow(-1.0)),
						"the memory places %d and %d do not overlap" % [index, other])
	equal(bench.slot_count("cpu"), 1, "one processor")
	equal(bench.slot_count("storage"), 2, "two drives")
	equal(bench.slot_count("wheel"), 0, "a name that is not a slot has no place")
	bench.free()


func test_the_small_slot_wins_below_the_pointer() -> void:
	var bench: WorldBench = _bench()
	bench.show_build(_build())
	equal(bench.slot_at(bench.slot_rect("cpu").get_center()), "cpu/0", "the processor is below its cooler, and a click finds it")
	var cooler: Rect2 = bench.slot_rect("cooler")
	equal(bench.slot_at(cooler.position + Vector2(3.0, 3.0)), "cooler/0", "the corner of the cooler is the cooler")
	equal(bench.slot_at(Vector2(3.0, 3.0)), "", "a point that is not on the case is no slot")
	bench.free()


func test_the_free_parts_have_places_at_the_left_of_the_case() -> void:
	for window: Vector2 in WINDOWS:
		var bench: WorldBench = _bench(window)
		var box: Rect2 = bench.slot_rect("case")
		var scale: float = minf(window.x / 1280.0, window.y / 720.0)
		for index: int in WorldBench.FREE_PLACES:
			var area: Rect2 = bench.free_rect(index)
			check(Rect2(Vector2.ZERO, window).encloses(area), "the free place %d is in the view at %s: %s" % [index, window, area])
			check(area.size.x >= 150.0 * scale and area.size.y >= 70.0 * scale, "the free place %d has room for a part at %s: %s" % [index, window, area.size])
			check(area.end.x < box.position.x, "the free place %d is at the left of the case at %s" % [index, window])
			equal(bench.free_at(area.get_center()), index, "a click on the free place %d finds it" % index)
			for other: int in index:
				check(not area.grow(-1.0).intersects(bench.free_rect(other).grow(-1.0)), "the free places %d and %d do not overlap at %s" % [index, other, window])
			# The tag with the values: at the place, and large enough for letters of 13 pixels.
			var tag: Rect2 = bench.tag_rect(index)
			check(tag.size.y >= 17.0 * scale and tag.size.x >= 100.0 * scale, "the tag %d has room for letters of 13 pixels at %s: %s" % [index, window, tag.size])
			check(Rect2(Vector2.ZERO, window).encloses(tag) and tag.intersects(area.grow(12.0 * scale)), "the tag %d is at its place at %s" % [index, window])
			equal(tag.position, tag.position.round(), "the tag %d starts on a whole pixel" % index)
			for other: int in index:
				check(not tag.intersects(bench.tag_rect(other)), "the tags %d and %d do not overlap at %s" % [index, other, window])
		equal(bench.free_at(box.get_center()), -1, "the case is no free place")
		bench.free()
	var bench: WorldBench = _bench()
	var parts: Array[Part] = [TestParts.make("gpu"), TestParts.make("cpu")]
	bench.show_free(parts)
	equal(bench.free_parts(), parts, "the bench keeps the free parts in their order")
	bench.free()


func test_two_long_cards_lie_side_by_side_on_the_bench() -> void:
	var pitch: float = BenchLayout.free_place(1).z - BenchLayout.free_place(0).z
	var case_left: float = BenchLayout.case_z() - BenchLayout.USUAL_CASE.x / 2.0
	var lengths: Array[float] = []
	for long: float in [228.6, 249.5, 257.0, 266.7]:
		var model: Node3D = PartModel.make(TestParts.make("gpu", {"id": "card_%d" % int(long), "length_mm": long, "fans": 2}), false, false)
		lengths.append((model.get_meta("size") as Vector3).z)
		model.free()
		# The card lies with its middle at the middle of its place.
		check(BenchLayout.free_place(1).z + lengths[-1] / 2.0 < case_left, "a card of %d mm at the case does not touch the case" % int(long))
		check(BenchLayout.project(BenchLayout.free_place(0) - Vector3(0.0, 0.0, lengths[-1] / 2.0), Vector2(1280.0, 720.0)).x >= 0.0,
				"a card of %d mm in the left place is in a view of 16:9" % int(long))
	for left: int in 3:
		for right: int in 3:
			check((lengths[left] + lengths[right]) / 2.0 < pitch, "cards of %d mm and %d mm side by side do not touch: %.1f mm for each, in places of %.1f mm" % [
					int(lengths[left] * 1000.0), int(lengths[right] * 1000.0), (lengths[left] + lengths[right]) * 500.0, pitch * 1000.0])
	# The longest card of the shop, with each card that is shorter than 250 mm.
	check((lengths[3] + lengths[0]) / 2.0 < pitch, "a card of 267 mm and a card of 229 mm side by side do not touch")


## The print on a part has the same values as its tag. A tag shows only where the print is no help.
func test_a_part_with_a_print_that_a_person_can_read_has_no_tag() -> void:
	var bench: WorldBench = _bench()
	var still: StillView = StillView.new()
	bench.light_source = still
	still.set_mix({"power": Color.WHITE, "night": Color.WHITE}, 1.0, true)
	for type: String in ["gpu", "memory", "storage"]:
		check(not bench.needs_tag(TestParts.make(type, {"id": "tag_" + type})), "a person can read the print on the %s" % type)
	for type: String in ["cpu", "cooler", "motherboard", "psu"]:
		check(bench.needs_tag(TestParts.make(type, {"id": "tag_" + type})), "the print on the %s is too small" % type)
	check(bench.needs_tag(TestParts.make("case", {"id": "tag_case"})), "a case has no print")
	check(bench.needs_tag(TestParts.make("gpu", {"id": "tag_small_card", "length_mm": 170.0, "fans": 1, "watts": 30})), "a short card has a small print")
	still.set_mix({"power": Color.BLACK, "night": Color.WHITE}, 1.0, true)
	check(bench.needs_tag(TestParts.make("gpu", {"id": "tag_gpu"})), "with no light, nobody can read the print")
	still.set_mix({"power": Color.BLACK, "day": Color.WHITE}, 1.0, true)
	check(not bench.needs_tag(TestParts.make("gpu", {"id": "tag_gpu"})), "the day is enough")
	bench.free()
	still.free()


## A card that is longer than a place takes the two places of its row.
func test_two_cards_that_are_longer_than_a_place_do_not_touch() -> void:
	var bench: WorldBench = _bench()
	var parts: Array[Part] = []
	for index: int in 3:
		parts.append(TestParts.make("gpu", {"id": "long_card_%d" % index, "length_mm": 266.7, "fans": 1}))
	parts.append(TestParts.make("gpu", {"id": "short_card", "length_mm": 228.6, "fans": 2}))
	parts.append(TestParts.make("gpu", {"id": "other_short_card", "length_mm": 257.0, "fans": 2}))
	bench.show_free(parts)
	for index: int in 3:
		var span: Vector3i = bench._span(index)
		equal([span.y, span.z], [1, 2], "the long card %d has one row and two columns" % index)
		for other: int in index:
			check(not bench.free_rect(index).grow(-1.0).intersects(bench.free_rect(other).grow(-1.0)), "the long cards %d and %d have their own places" % [index, other])
		equal(bench.free_at(bench.free_rect(index).get_center()), index, "a click finds the long card %d" % index)
	equal([bench._span(3).z, bench._span(4).z], [1, 1], "a card of 257 mm and a shorter one lie side by side")
	equal(bench._span(3).x / 2, bench._span(4).x / 2, "in one row")
	bench.free()


func test_the_mat_of_the_bench_has_no_pattern_that_repeats() -> void:
	var mat: StandardMaterial3D = WorldMats.bench_mat()
	# One picture is larger than the area of the mat that the view shows.
	var covers: float = 1.0 / mat.uv1_scale.x
	var shown: float = BenchLayout.case_place().origin.z + BenchLayout.USUAL_CASE.x / 2.0 - (BenchLayout.free_place(0).z - BenchLayout.FREE_CELL.x / 2.0)
	check(mat.uv1_triplanar and covers >= shown and covers >= GarageLayout.BENCH.size.x, "one picture covers the mat: %.2f m for %.2f m" % [covers, shown])
	var picture: Image = mat.albedo_texture.get_image()
	# The picture is not a grid: two halves of it are different.
	var different: int = 0
	for step: int in 64:
		var x: int = 4 + step * 3
		if absf(picture.get_pixel(x, 100).r - picture.get_pixel(x + picture.get_width() / 2, 100).r) > 0.004:
			different += 1
	check(different >= 16, "the left half and the right half of the picture are different: %d of 64 points" % different)
	equal(WorldMats.bench_mat(), mat, "the material is made one time")


func test_a_large_free_part_takes_two_places_and_covers_no_other_part() -> void:
	for window: Vector2 in WINDOWS:
		var bench: WorldBench = _bench(window)
		var parts: Array[Part] = [TestParts.make("motherboard", {"form": "ATX"}), TestParts.make("cpu"), TestParts.make("cooler"),
				TestParts.make("memory"), TestParts.make("storage"), TestParts.make("psu"), TestParts.make("gpu")]
		bench.show_free(parts)
		var board: Rect2 = bench.free_rect(0)
		check(board.size.y > bench.free_rect(1).size.y * 1.6, "the board takes two places from the person to the wall at %s: %s" % [window, board.size])
		for index: int in parts.size():
			var area: Rect2 = bench.free_rect(index)
			check(area.has_area() and Rect2(Vector2.ZERO, window).encloses(area), "the free %s has a place in the view at %s: %s" % [parts[index].type, window, area])
			equal(bench.free_at(area.get_center()), index, "a click on the free %s finds it" % parts[index].type)
			check(bench.tag_rect(index).intersects(area.grow(14.0 * window.y / 720.0)), "the tag of the free %s is at its place" % parts[index].type)
			for other: int in index:
				check(not area.grow(-1.0).intersects(bench.free_rect(other).grow(-1.0)), "the %s and the %s do not overlap at %s" % [parts[index].type, parts[other].type, window])
		bench.free()
	# A part that finds no place has no area, and the bench does not stop.
	var full: WorldBench = _bench()
	var many: Array[Part] = []
	for count: int in 5:
		many.append(TestParts.make("motherboard", {"form": "ATX", "name": "board %d" % count}))
	full.show_free(many)
	check(full.free_rect(3).has_area() and not full.free_rect(4).has_area(), "four boards fill the bench, and the fifth has no place")
	equal(full.free_at(full.free_rect(3).get_center()), 3, "the fourth board is at its place")
	full.free()


func test_the_person_bends_over_the_bench_and_the_case_fills_the_view() -> void:
	var eye: Transform3D = BenchLayout.eye()
	var down: float = rad_to_deg(asin(-(-eye.basis.z).y))
	check(down >= 60.0 and down <= 70.0, "the camera looks down at 60 to 70 degrees: %.1f" % down)
	check(eye.origin.y <= 1.85 and eye.origin.x < GarageLayout.BENCH.position.x, "the eyes are those of a person in front of the bench: %s" % eye.origin)
	check(BenchLayout.case_middle().x - BenchLayout.USUAL_CASE.y / 2.0 > GarageLayout.BENCH.position.x
			and BenchLayout.case_middle().x + BenchLayout.USUAL_CASE.y / 2.0 < GarageLayout.BENCH.end.x, "the case lies on the bench")
	for window: Vector2 in WINDOWS:
		var bench: WorldBench = _bench(window)
		bench.show_build(_build())
		var box: Rect2 = bench.slot_rect("case")
		var scale: float = minf(window.x / 1280.0, window.y / 720.0)
		check(box.size.y >= window.y * (0.55 if window.x / window.y >= 1.7 else 0.48), "the case takes more than half of the height at %s: %.2f" % [window, box.size.y / window.y])
		# No floor: the near edge and the far edge of the bench are outside of the view, or at its edge.
		var near_edge: Vector2 = BenchLayout.project(Vector3(GarageLayout.BENCH.position.x, BenchLayout.top(), BenchLayout.case_z()), window)
		check(near_edge.y >= window.y * 0.97, "the view shows no floor at %s: %s" % [window, near_edge])
		var far_edge: Vector2 = BenchLayout.project(Vector3(GarageLayout.BENCH.end.x, BenchLayout.top(), BenchLayout.case_z()), window)
		check(far_edge.y <= window.y * (0.16 if window.x / window.y >= 1.7 else 0.24), "the view shows only a strip of the wall at %s: %s" % [window, far_edge])
		check(box.position.y >= 0.0 and box.end.y <= window.y and box.size.y <= window.y * 0.8, "all of the case is in the view at %s: %s" % [window, box])
		var cpu: Rect2 = bench.slot_rect("cpu")
		check(cpu.size.x >= 40.0 * scale and cpu.size.y >= 40.0 * scale, "the place of the processor is 40 x 40 pixels or more at %s: %s" % [window, cpu.size])
		for index: int in bench.slot_count("memory"):
			var stick: Rect2 = bench.slot_rect("memory", index)
			check(stick.size.y >= 90.0 * scale and stick.size.x >= 7.0 * scale, "the memory slot %d is long enough to hit at %s: %s" % [index, window, stick.size])
			equal(bench.slot_at(stick.get_center()), "memory/%d" % index, "a click on the memory slot %d finds it" % index)
		# The paper and the switch are at the right of the case.
		var paper: Rect2 = bench.list_rect()
		var switch: Rect2 = bench.switch_rect()
		# The edge of the open side of the case that is at the right: no part of the paper and of the switch is behind it.
		var body: Vector3 = Vector3(0.47, BenchLayout.USUAL_CASE.y, BenchLayout.USUAL_CASE.z)
		var place: Transform3D = BenchLayout.case_place(body)
		near((place * Vector3(body.x / 2.0, 0.0, 0.0)).z, (BenchLayout.case_place() * Vector3(BenchLayout.USUAL_CASE.x / 2.0, 0.0, 0.0)).z, 0.0001,
				"the front of a long case is at the place of the front of a usual case")
		var rim_far: Vector2 = BenchLayout.project(place * Vector3(body.x / 2.0, body.y, body.z / 2.0), window)
		var rim_near: Vector2 = BenchLayout.project(place * Vector3(body.x / 2.0, 0.0, body.z / 2.0), window)
		check(rim_near.y > rim_far.y and rim_near.x > rim_far.x, "the front of the case is at the right, and it leans to the right at %s" % window)
		check(Rect2(Vector2.ZERO, window).encloses(paper), "the paper is in the view at %s: %s" % [window, paper])
		var sheet: AABB = BenchLayout.list_box()
		for corner: Vector3 in [sheet.position, sheet.position + Vector3(sheet.size.x, 0.0, 0.0)]:
			var seen: Vector2 = BenchLayout.project(corner, window)
			check(seen.x >= _line_x(rim_far, rim_near, seen.y) - 3.0 * scale, "the case hides no corner of the paper at %s: %s" % [window, seen])
		check(paper.size.x >= 160.0 * scale and paper.size.y >= 200.0 * scale, "the paper has room for a list at %s: %s" % [window, paper.size])
		check(Rect2(Vector2.ZERO, window).encloses(switch) and switch.size.x >= 44.0 * scale and switch.size.y >= 44.0 * scale, "the switch is large enough to click at %s: %s" % [window, switch])
		check(not switch.intersects(paper) and switch.position.y > paper.end.y, "the switch is below the paper at %s" % window)
		var knob: AABB = BenchLayout.switch_box()
		for corner: Vector3 in [knob.position, knob.position + Vector3(knob.size.x, 0.0, 0.0), knob.position + Vector3(0.0, knob.size.y, 0.0)]:
			var seen: Vector2 = BenchLayout.project(corner, window)
			check(seen.x >= _line_x(rim_far, rim_near, seen.y) - 3.0 * scale, "the case hides no corner of the switch at %s: %s" % [window, seen])
		var good: Vector2 = BenchLayout.project(BenchLayout.lamp_point("good"), window)
		var bad: Vector2 = BenchLayout.project(BenchLayout.lamp_point("bad"), window)
		check(switch.grow(4.0).has_point(good) and switch.grow(4.0).has_point(bad) and good.distance_to(bad) >= 30.0 * scale, "the two lamps are at different places on the switch box at %s" % window)
		bench.free()


## The place from left to right of a line of the screen, at one height.
func _line_x(from: Vector2, to: Vector2, y: float) -> float:
	return lerpf(from.x, to.x, clampf((y - from.y) / (to.y - from.y), 0.0, 1.0))


func test_the_sheet_on_the_wall_above_the_bench_has_an_area_for_text() -> void:
	var box: AABB = BenchLayout.wall_sheet_box()
	near(box.end.x, GarageLayout.BENCH.end.x, 0.01, "the sheet is on the wall behind the bench")
	check(box.position.y > BenchLayout.top() and box.position.y < BenchLayout.top() + 0.03, "its low edge is a little above the top of the bench")
	for window: Vector2 in WINDOWS:
		var bench: WorldBench = _bench(window)
		bench.show_build(_build())
		var scale: float = minf(window.x / 1280.0, window.y / 720.0)
		var area: Rect2 = bench.sheet_rect()
		check(Rect2(Vector2.ZERO, window).encloses(area), "the area of the sheet is in the view at %s: %s" % [window, area])
		equal(area.position.y, 0.0, "it starts at the top of the view")
		check(area.size.x >= 640.0 * scale and area.size.y >= 76.0 * scale, "it has room for a title and a row of values at %s: %s" % [window, area.size])
		check(area.end.y <= bench.slot_rect("case").position.y + 6.0 * scale, "the sheet is above the case at %s" % window)
		# Each corner of the area is on the paper of the sheet.
		var low_left: Vector2 = BenchLayout.project(Vector3(box.position.x, box.position.y, box.position.z), window)
		var low_right: Vector2 = BenchLayout.project(Vector3(box.position.x, box.position.y, box.end.z), window)
		check(area.position.x >= low_left.x - 1.0 and area.end.x <= low_right.x + 1.0 and area.end.y <= minf(low_left.y, low_right.y) + 1.0,
				"the area is on the paper at %s" % window)
		bench.free()


func test_a_narrow_window_has_the_text_on_the_sheet_and_not_above_it() -> void:
	var box: AABB = BenchLayout.wall_sheet_box()
	for window: Vector2 in [Vector2(1280.0, 960.0), Vector2(1280.0, 1024.0)]:
		var area: Rect2 = BenchLayout.wall_sheet_rect(window)
		var edge: float = BenchLayout.project(Vector3(box.position.x, box.end.y, box.get_center().z), window).y
		check(edge > 0.0 and area.position.y > edge, "the text starts below the top edge of the sheet at %s: %s" % [window, area])
		check(area.size.x >= 640.0 and area.size.y >= 76.0, "it has room for a title and a row of values at %s: %s" % [window, area.size])
		# The sides of the sheet lean, so the lowest line of the area is the narrow one.
		var low_left: Vector2 = BenchLayout.project(box.position, window)
		var high_left: Vector2 = BenchLayout.project(Vector3(box.position.x, box.end.y, box.position.z), window)
		var low_right: Vector2 = BenchLayout.project(Vector3(box.position.x, box.position.y, box.end.z), window)
		var high_right: Vector2 = BenchLayout.project(Vector3(box.position.x, box.end.y, box.end.z), window)
		check(area.end.y <= low_left.y and area.position.x >= _line_x(high_left, low_left, area.end.y) - 1.0
				and area.end.x <= _line_x(high_right, low_right, area.end.y) + 1.0, "the area is on the paper at %s" % window)


func test_the_bench_draws_for_a_new_light_only_some_times_in_a_second() -> void:
	var noon: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 0.0, 0.0])
	check(WorldBench.light_changes(PackedFloat32Array(), noon, 0.0), "the first light gives a picture")
	check(not WorldBench.light_changes(noon, noon, 60.0), "the same light gives no picture")
	var later: PackedFloat32Array = PackedFloat32Array([1.0, 0.96, 0.04, 0.0])
	check(not WorldBench.light_changes(noon, later, 0.1), "a small change of the day waits")
	check(WorldBench.light_changes(noon, later, WorldBench.LIGHT_SECONDS), "and it gives a picture after the wait")
	var trip: PackedFloat32Array = PackedFloat32Array([0.6, 1.0, 0.0, 0.0])
	check(WorldBench.light_changes(noon, trip, 0.0), "a trip of the breaker gives a picture at once")
	# At 100x, the light changes in each frame. In 900 frames of 8.33 ms the bench draws 24 times or less.
	var shown: PackedFloat32Array = noon
	var waited: float = 0.0
	var pictures: int = 0
	for frame: int in 900:
		var day: float = 0.5 + 0.5 * cos(float(frame) * 0.02)
		var now: PackedFloat32Array = PackedFloat32Array([1.0, day, 1.0 - day, 0.0])
		waited += 1.0 / 120.0
		if WorldBench.light_changes(shown, now, waited):
			shown = now
			waited = 0.0
			pictures += 1
	check(pictures >= 8 and pictures <= 24, "a day that changes fast gives few pictures of the bench: %d in 900 frames" % pictures)


func test_a_paper_on_a_pc_has_words() -> void:
	var body: Vector3 = Vector3(0.41, 0.46, 0.21)
	for seed: int in 16:
		var batch: WorldBatch = WorldBatch.new()
		WorldProps.pc_wear(batch, Transform3D.IDENTITY, body, seed)
		var words: Array = WorldProps.pc_wear_words(body, seed)
		equal(not words.is_empty(), [1, 4, 7].has(seed % 8), "the PC %d has words if it has a paper or a note" % seed)
		if not words.is_empty():
			var at: Vector3 = words[1]
			check(not (words[0] as String).is_empty() and batch.commit().get_aabb().grow(0.01).has_point(at), "the words of the PC %d are on its paper: %s" % [seed, at])
	equal(WorldProps.pc_wear_words(body, 4)[0], "No. 5", "the paper of the fifth PC has its number")


func test_the_lamps_of_the_switch_show_the_test() -> void:
	var bench: WorldBench = _bench()
	equal(bench.test_shown(), "", "at the start no lamp is on")
	for result: String in ["run", "good", "bad", ""]:
		bench.show_test(result)
		equal(bench.test_shown(), result, "the bench shows the test: '%s'" % result)
	bench.show_test("purple")
	equal(bench.test_shown(), "", "a word that is not a result turns the lamps off")
	bench.free()


## The bench draws above the room. A thing of the room between the camera of a move and the case must be in the
## picture of the bench, or the case covers it.
func test_the_vise_of_the_bench_is_at_the_place_of_the_vise_in_the_room() -> void:
	var vise: Node3D = WorldBench.make_vise()
	var world: GarageWorld = GarageWorld.new()
	world.build()
	var found: int = 0
	for node: Node in world.get_children():
		if node is Node3D and node.scene_file_path == vise.scene_file_path:
			found += 1
			check((node as Node3D).transform.is_equal_approx(vise.transform), "the two are at one place")
	equal(found, 1, "the room has one vise")
	# The bench has its own light. A second vise in it looks different, so it is only a hole.
	var parts: Array[Node] = vise.find_children("*", "MeshInstance3D", true, false)
	check(not parts.is_empty(), "the vise has a shape")
	for part: Node in parts:
		var look: ShaderMaterial = (part as MeshInstance3D).material_override as ShaderMaterial
		check(look != null and look.shader == WorldBench.HOLE, "the vise of the room shows through it")
	# A person at the bench does not see it, so it can go when the move ends.
	for window: Vector2 in WINDOWS:
		var seen: Vector2 = BenchLayout.project(vise.transform.origin + Vector3(0.0, 0.1, -0.1), window)
		check(seen.x > window.x, "it is outside of the view at %s: %s" % [window, seen])
	world.free()
	vise.free()


## The picture of the bench has its own shader, which does not read `modulate`. So the bench must give it the
## strength of a fade.
func test_the_picture_of_the_bench_fades_with_the_bench() -> void:
	var bench: WorldBench = _bench()
	bench._set_up()
	for strength: float in [0.0, 0.25, 1.0]:
		bench.modulate.a = strength
		bench._use_light()
		equal((bench._show.material as ShaderMaterial).get_shader_parameter("alpha"), strength, "the shader has the strength %.2f" % strength)
	bench.free()


## In a close view of the rack, a post of it stands before the bench.
func test_the_posts_of_the_rack_are_holes_in_the_picture_of_the_bench() -> void:
	var posts: Array[Node3D] = WorldBench.make_posts()
	equal(posts.size(), 2, "the two posts at the side of the bench")
	for post: Node3D in posts:
		var shape: MeshInstance3D = post as MeshInstance3D
		var look: ShaderMaterial = shape.material_override as ShaderMaterial
		check(look != null and look.shader == WorldBench.HOLE, "the post of the room shows through it")
		var box: AABB = shape.transform * shape.mesh.get_aabb()
		check(GarageLayout.RACK.grow(0.001).encloses(box), "it is a part of the rack: %s" % box)
		near(box.end.x, GarageLayout.RACK.end.x, 0.001, "at the side of the bench")
		post.free()


## A tag and a lamp are flat pictures at rest. During a move, they lie on the bench as the camera sees it.
func test_a_tag_and_a_lamp_lie_on_the_bench_during_a_move() -> void:
	var bench: WorldBench = _bench()
	var lamp: Vector3 = BenchLayout.lamp_point("bad")
	var rest: Vector2 = bench.see(lamp)
	check(bench.lay(lamp).is_equal_approx(Transform2D.IDENTITY), "at rest, nothing changes")
	bench.follow(GarageLayout.camera(), GarageLayout.FOV)
	var far: Transform2D = bench.lay(lamp)
	near((far * rest).distance_to(bench.see(lamp)), 0.0, 0.01, "the thing is at its place in the view of the camera")
	check(far.get_scale().x < 0.6, "it is small from far away: %s" % far.get_scale())
	# A short way along the bench goes the same way on the screen as the bench itself.
	var side: Vector3 = lamp + Vector3(0.01, 0.0, 0.01)
	near((far * BenchLayout.project(side, bench.size)).distance_to(bench.see(side)), 0.0, 0.5, "and it turns with the bench")
	check(not bench.shows(GarageLayout.camera().origin + GarageLayout.camera().basis.z), "a thing behind the camera does not draw")
	bench.stand()
	equal(bench.see(lamp), rest, "at the end, it is at its place again")
	bench.free()


## The office has the same bench at a different place of its room.
func test_the_bench_of_the_office_has_the_shapes_of_the_garage() -> void:
	var bench: WorldBench = _bench()
	var lamp: Vector3 = BenchLayout.lamp_point("bad")
	bench.way = OfficeLayout.BENCH_WAY
	bench.follow(OfficeLayout.view("office"), OfficeLayout.FOV)
	near(bench.see(lamp).distance_to(OfficeLayout.project("office", lamp + OfficeLayout.BENCH_WAY, bench.size)), 0.0, 0.05, "from the middle of the room")
	bench.stand()
	near(bench.see(lamp).distance_to(OfficeLayout.project("workshop", lamp + OfficeLayout.BENCH_WAY, bench.size)), 0.0, 0.05, "and at the bench")
	bench.free()


## A tag draws above the parts. From the side, a part must cover the tag behind it, so the tags go when the
## camera leaves, before anybody sees this. They do not go at once.
func test_the_tags_fade_when_the_camera_leaves_the_bench() -> void:
	var bench: WorldBench = _bench()
	equal(bench.tag_alpha(), 1.0, "at rest, the tags show")
	var rest: Transform3D = BenchLayout.eye()
	var before: float = 1.0
	for step: int in 21:
		var part: float = float(step) / 20.0
		bench.follow(WorldStage.eye_between(rest, GarageLayout.camera(), part * 0.1), BenchLayout.fov())
		var alpha: float = bench.tag_alpha()
		check(alpha <= before and before - alpha < 0.25, "they fade: %.2f after %.2f" % [alpha, before])
		if step == 0:
			equal(alpha, 1.0, "in the first frame of a move nothing changes")
		before = alpha
	equal(before, 0.0, "after a tenth of the way no tag shows")
	bench.stand()
	equal(bench.tag_alpha(), 1.0, "and they are back at the end")
	bench.free()


func test_a_slot_takes_a_mark() -> void:
	var bench: WorldBench = _bench()
	equal(bench.mark_of("gpu", 1), "", "at the start no slot has a mark")
	for mark: String in ["free", "over", "refused"]:
		bench.mark_slot("gpu", 1, mark)
		equal(bench.mark_of("gpu", 1), mark, "the slot has the mark %s" % mark)
	equal(bench.mark_of("gpu", 0), "", "the other card place has no mark")
	bench.mark_slot("gpu", 1, "purple")
	equal(bench.mark_of("gpu", 1), "", "a word that is not a mark removes the mark")
	bench.mark_slot("cpu", 0, "free")
	bench.mark_slot("psu", 0, "refused")
	bench.clear_marks()
	check(bench.mark_of("cpu").is_empty() and bench.mark_of("psu").is_empty(), "one call removes all marks")
	bench.free()


func test_the_hand_holds_a_part_and_puts_it_into_a_slot() -> void:
	var bench: WorldBench = _bench()
	var came: Array[String] = []
	bench.snapped.connect(func(slot: String, index: int) -> void: came.append("%s/%d" % [slot, index]))
	check(bench.held() == null, "at the start the hand is empty")
	bench.drop_into("gpu", 0)
	check(not bench.is_snapping(), "an empty hand puts nothing into a slot")
	var card: Part = TestParts.make("gpu")
	bench.hold(card)
	equal(bench.held(), card, "the hand holds the part")
	bench.move_hand(Vector2(300.0, 200.0))
	equal(bench.hand_point(), Vector2(300.0, 200.0), "the hand follows the pointer")
	bench.put_back()
	check(bench.held() == null and came.is_empty(), "the part goes back, and no slot gets it")
	bench.hold(card)
	bench.drop_into("gpu", 1)
	check(bench.is_snapping() and bench.held() == card, "the part moves into the slot")
	bench.advance(0.1)
	check(bench.is_snapping() and came.is_empty(), "the move has a short time")
	bench.advance(0.25)
	check(not bench.is_snapping() and bench.held() == null, "the move takes 0.35 seconds or less, and then the hand is empty")
	equal(came, ["gpu/1"] as Array[String], "the bench tells the slot one time")
	check(bench.shown_build() == null, "the bench changes no build itself")
	bench.free()


# ------------------------------------------------------------------- the rack

func test_each_pc_and_each_free_place_of_the_rack_has_its_area() -> void:
	for window: Vector2 in WINDOWS:
		for count: int in [0, 1, 8]:
			var state: GameState = _state(count)
			var shelf: WorldShelf = WorldShelf.new()
			shelf.size = window
			shelf.bind(state)
			var whole: Rect2 = Rect2(Vector2.ZERO, window)
			var areas: Array[Rect2] = []
			for index: int in GarageLayout.place_count():
				var area: Rect2 = shelf.machine_rect(state.machines[index].id) if index < count else shelf.free_rect(index)
				check(whole.grow(-4.0).encloses(area) and area.size.y >= window.y * 0.12, "the place %d is in the view of the rack at %s with %d PCs: %s" % [index, window, count, area])
				equal(shelf.free_rect(index).has_area(), index >= count, "the place %d is free only if it has no PC" % index)
				for other: Rect2 in areas:
					check(not area.grow(-2.0).intersects(other.grow(-2.0)), "two places of the rack do not overlap at %s" % window)
				areas.append(area)
			check(not shelf.machine_rect(999).has_area(), "a PC that is not in the rack has no area")
			shelf.free()


func test_the_near_view_shows_one_pc_large() -> void:
	for window: Vector2 in WINDOWS:
		var state: GameState = _state(8)
		var shelf: WorldShelf = WorldShelf.new()
		shelf.size = window
		shelf.bind(state)
		equal(shelf.near_id(), 0, "at the start the full rack shows")
		check(not shelf.near_rect().has_area(), "and no PC is near")
		for machine: Machine in state.machines:
			var far: Rect2 = shelf.machine_rect(machine.id)
			shelf.look_at(machine.id)
			equal(shelf.near_id(), machine.id, "the view is near %s" % machine.name)
			var near: Rect2 = shelf.near_rect()
			check(Rect2(Vector2.ZERO, window).grow(-8.0).encloses(near), "%s is fully in the near view at %s: %s" % [machine.name, window, near])
			check(near.size.y >= window.y * 0.55 and near.size.y > far.size.y * 2.0, "%s is large in the near view at %s" % [machine.name, window])
			check(GarageLayout.ROOM.grow(-0.1).has_point(shelf.eye().origin) and not GarageLayout.RACK.grow(0.1).has_point(shelf.eye().origin), "the camera stands in front of the rack")
			shelf.look_at_all()
		shelf.look_at(999)
		equal(shelf.near_id(), 0, "a PC that is not in the rack shows the full rack")
		shelf.free()


func test_the_stage_has_the_bench_and_the_shelf() -> void:
	var state: GameState = _state(2)
	var stage: WorldStage = WorldStage.new()
	stage.size = Vector2(1280.0, 720.0)
	stage.bind(state)
	equal(stage.bench.size, stage.size, "the bench has the size of the stage")
	equal(stage.shelf.size, stage.size, "the shelf has the size of the stage")
	check(stage.shelf.machine_rect(state.machines[1].id).has_area(), "the shelf knows the PCs of the game")
	check(stage.bench.slot_rect("case").has_area(), "the bench has a place for a case")
	stage.free()


# ------------------------------------------------------------------- the shapes on the bench

func test_a_new_part_makes_only_its_own_shape() -> void:
	var build: PcBuild = _build(["case", "motherboard", "cpu", "psu"] as Array[String])
	var pc: PcModel = PcModel.new()
	pc.set_build(build)
	var board: ArrayMesh = PartModel.slot_mesh(pc, "motherboard")
	check(board != null and PartModel.slot_mesh(pc, "case") != null and PartModel.slot_mesh(pc, "cpu") != null and PartModel.slot_mesh(pc, "psu") != null,
			"each part of the build has a shape")
	check(PartModel.slot_mesh(pc, "cables") != null, "a PC with a board and a power supply has cables")
	check(PartModel.slot_mesh(pc, "gpu") == null and PartModel.slot_mesh(pc, "cooler") == null and PartModel.slot_mesh(pc, "storage") == null, "an empty slot has no shape")
	var cables: ArrayMesh = PartModel.slot_mesh(pc, "cables")
	build.place(TestParts.make("gpu"))
	pc.set_build(build)
	check(PartModel.slot_mesh(pc, "gpu") != null, "the new card has a shape")
	check(PartModel.slot_mesh(pc, "motherboard") == board, "the board keeps its shape")
	check(PartModel.slot_mesh(pc, "cables") != cables, "the cables are new, because the card has a cable")
	check(PartModel.slot_mesh(pc, "gpu", 1) == null, "a second card that is not there has no shape")
	pc.free()
	var empty: PcModel = PcModel.new()
	empty.set_build(PcBuild.new())
	for slot: String in PcBuild.SLOTS + (["cables"] as Array[String]):
		check(PartModel.slot_mesh(empty, slot) == null, "an empty bench has no shape for %s" % slot)
	empty.free()


func test_a_part_goes_into_its_slot_as_a_thing_with_weight() -> void:
	var bench: WorldBench = _bench()
	bench.reads_mouse = false
	bench.show_build(_build(["case", "motherboard"] as Array[String]))
	var card: Part = TestParts.make("gpu")
	bench.hold(card)
	bench.move_hand(Vector2(300.0, 420.0))
	var hand: Vector3 = bench.hand_transform().origin
	check(GarageLayout.BENCH.grow(0.01).has_point(Vector3(hand.x, GarageLayout.BENCH.end.y, hand.z)), "the hand is above the bench")
	near(hand.y, GarageLayout.BENCH.end.y + WorldBench.HAND_HEIGHT, 0.0001, "and above the open case")
	var seen: Vector2 = BenchLayout.project(hand, bench.size)
	check(seen.x < 300.0 - 40.0 and seen.x > 300.0 - 260.0 and absf(seen.y - 420.0) < 60.0, "the part is at the left of the pointer, so it hides no slot below the pointer: %s" % seen)
	bench.move_hand(Vector2(-4000.0, 9000.0))
	check(GarageLayout.BENCH.grow(0.01).has_point(Vector3(bench.hand_transform().origin.x, GarageLayout.BENCH.end.y, bench.hand_transform().origin.z)),
			"a pointer that is far away keeps the part above the bench")
	bench.move_hand(Vector2(300.0, 420.0))
	bench.drop_into("gpu", 0)
	var goal: Vector3 = BenchLayout.case_place(BenchLayout.USUAL_CASE) * Vector3.ZERO
	var heights: Array[float] = []
	var last: Transform3D = bench.hand_transform()
	check(last.origin.distance_to(hand) < 0.0001, "the move starts in the hand")
	for step: int in 27:
		bench.advance(0.01)
		last = bench.hand_transform()
		heights.append(last.origin.y)
	goal = last.origin
	check(heights[5] - heights[6] < heights[15] - heights[16], "the part falls faster and faster")
	bench.show_build(_build(["case", "motherboard"] as Array[String]))
	var slot: Vector3 = BenchLayout.case_place(Vector3(0.0, 0.0, 0.0)) * Vector3.ZERO
	check(heights[26] < hand.y - 0.1, "the part goes down into the case: %.3f" % (hand.y - heights[26]))
	var low: float = heights[26]
	for value: float in heights:
		low = minf(low, value)
	check(heights[24] > low + 0.001 or heights[25] > low + 0.001, "after it lands, the part goes up a little one time")
	check(not last.basis.is_equal_approx(Basis.IDENTITY), "the part turns to how it sits in the case")
	check(goal.distance_to(slot) < 1.0, "the part ends at the case")
	bench.free()


## The first free case is whole in the view, and a click on it finds it.
func test_the_first_case_lies_in_the_middle_of_the_mat() -> void:
	var bench: WorldBench = WorldBench.new()
	bench.size = Vector2(1280.0, 720.0)
	bench.show_free([TestParts.make("case")] as Array[Part])
	var area: Rect2 = bench.free_rect(0)
	check(Rect2(Vector2.ZERO, bench.size).encloses(area), "the case is in the view: %s" % area)
	check(area.get_center().x > 450.0 and area.get_center().x < 700.0, "it is near the middle: %s" % area)
	equal(bench.free_at(area.get_center()), 0, "a click finds it")
	var build: PcBuild = PcBuild.new()
	build.place(TestParts.make("case", {"id": "other"}))
	bench.show_build(build)
	check(not bench.free_rect(0).intersects(bench.slot_rect("case").grow(-60.0)), "a second case lies beside the PC")
	bench.free()


func test_the_slip_of_paper_lies_in_front_of_the_case() -> void:
	for window: Vector2 in [Vector2(1280.0, 720.0), Vector2(1280.0, 800.0), Vector2(1720.0, 720.0)]:
		var bench: WorldBench = WorldBench.new()
		bench.size = window
		var slip: Rect2 = bench.slip_rect()
		check(Rect2(Vector2.ZERO, window).encloses(slip), "it is in the view at %s: %s" % [window, slip])
		check(slip.size.y >= 40.0, "it has room for a line of buttons: %s" % slip)
		check(not slip.intersects(bench.switch_rect()), "it is not at the switch")
		bench.free()
