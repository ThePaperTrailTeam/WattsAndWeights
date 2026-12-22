extends TestCase
## The size rules of the parts, the pictures of the parts, and the picture of a machine.
## Each test builds its own parts.


func _board(slots: int, cards: int = 2) -> Part:
	return TestParts.make("motherboard", {"memory_slots": slots, "pcie_slots": cards})


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return outer.grow(0.01).encloses(inner)


# ------------------------------------------------------------------- the size rules

func test_each_memory_slot_is_a_separate_place_on_the_board() -> void:
	for slots: int in [2, 4, 8]:
		var board: Part = _board(slots)
		var area: Rect2 = Rect2(Vector2.ZERO, PartSizes.size_mm(board, PartArt.View.FREE))
		equal(PartSizes.memory_count(board), slots, "a board with %d slots has %d places" % [slots, slots])
		for index: int in slots:
			var place: Rect2 = PartSizes.memory_slot(board, index)
			check(place.has_area(), "slot %d of %d has a size" % [index, slots])
			check(_inside(place, area), "slot %d of %d is on the board" % [index, slots])
			for other: int in index:
				check(not place.intersects(PartSizes.memory_slot(board, other)),
						"slots %d and %d of %d do not overlap" % [other, index, slots])


func test_two_sticks_on_four_slots_use_each_second_slot() -> void:
	var board: Part = _board(4)
	equal(PartSizes.memory_places(board, 2), PackedInt32Array([1, 3]), "2 sticks use the slots 1 and 3")
	var all: Array = Array(PartSizes.memory_places(board, 4))
	all.sort()
	equal(all, [0, 1, 2, 3], "4 sticks use all 4 slots")
	equal(PartSizes.memory_places(_board(8), 4), PackedInt32Array([1, 3, 5, 7]), "4 sticks on 8 slots")
	equal(PartSizes.memory_places(_board(2), 4).size(), 2, "a board with 2 slots holds 2 sticks")


func test_two_kits_of_two_sticks_fill_four_slots() -> void:
	var places: PackedInt32Array = PartSizes.memory_places(_board(4), 4)
	equal(Array(places.slice(0, 2)), [1, 3], "the first kit uses the slots 1 and 3")
	equal(Array(places.slice(2, 4)), [0, 2], "the second kit uses the slots 0 and 2")


func test_two_cards_do_not_cover_each_other_the_cooler_or_the_memory() -> void:
	for slots: int in [2, 4, 8]:
		for cards: int in [2, 4, 7]:
			var board: Part = _board(slots, cards)
			var card: Part = TestParts.make("gpu", {"length_mm": 320, "slots": 2})
			var size: Vector2 = PartSizes.size_mm(card, PartArt.View.INSTALLED)
			var first: Rect2 = Rect2(PartSizes.card_slot(board, 0), size)
			var second: Rect2 = Rect2(PartSizes.card_slot(board, 1), size)
			check(not first.intersects(second), "two cards do not overlap, %d card slots" % cards)
			for height: int in [120, 155, 170]:
				var cooler: Rect2 = PartSizes.cooler_place(board, TestParts.make("cooler", {"height_mm": height}))
				check(not first.intersects(cooler) and not second.intersects(cooler),
						"a card does not cover a cooler of %d mm" % height)
				for index: int in slots:
					check(not cooler.intersects(PartSizes.memory_slot(board, index)),
							"a cooler of %d mm does not cover slot %d of %d" % [height, index, slots])
			for index: int in slots:
				var stick: Rect2 = PartSizes.memory_slot(board, index)
				check(not first.intersects(stick) and not second.intersects(stick),
						"a card does not cover memory slot %d of %d" % [index, slots])


func test_no_part_of_a_legal_build_leaves_the_case() -> void:
	for form: String in ["ATX", "mATX"]:
		var box: Part = TestParts.make("case", {"forms": [form], "gpu_max_mm": 315, "cooler_max_mm": 170})
		var board: Part = TestParts.make("motherboard", {"form": form, "memory_slots": 4, "pcie_slots": 2})
		var shell: Rect2 = Rect2(Vector2.ZERO, PartSizes.size_mm(box, PartArt.View.FREE))
		var at: Vector2 = PartSizes.place_in_case(box, "motherboard", 0).position
		var places: Dictionary[String, Rect2] = {
			"board": Rect2(at, PartSizes.size_mm(board, PartArt.View.FREE)),
			"supply": PartSizes.place_in_case(box, "psu", 0),
			"first drive": PartSizes.place_in_case(box, "storage", 0),
			"second drive": PartSizes.place_in_case(box, "storage", 1),
			"processor": PartSizes.cpu_place(board),
			"cooler": PartSizes.cooler_place(board, TestParts.make("cooler", {"height_mm": 170})),
		}
		var card: Part = TestParts.make("gpu", {"length_mm": 315, "slots": 2})
		for index: int in 2:
			places["card %d" % index] = Rect2(PartSizes.card_slot(board, index), PartSizes.size_mm(card, PartArt.View.INSTALLED))
		for index: int in 4:
			places["stick %d" % index] = PartSizes.memory_slot(board, index)
		for name: String in places:
			var place: Rect2 = places[name]
			if name in ["processor", "cooler"] or name.begins_with("card") or name.begins_with("stick"):
				place.position += at
			check(_inside(place, shell), "the %s is in the case of a board %s" % [name, form])
		check(not places["supply"].intersects(places["first drive"]), "the supply and the drive have their own places")
		check(not places["first drive"].intersects(places["second drive"]), "two drives have their own places")


func test_the_installed_view_is_the_thin_side_of_three_types() -> void:
	var kit: Part = TestParts.make("memory", {"sticks": 4})
	check(PartSizes.size_mm(kit, PartArt.View.FREE).x > PartSizes.size_mm(kit, PartArt.View.INSTALLED).x,
			"installed sticks stand, so the kit is narrow")
	var card: Part = TestParts.make("gpu", {"length_mm": 250, "slots": 2})
	near(PartSizes.size_mm(card, PartArt.View.INSTALLED).x, 250.0, 0.01, "an installed card keeps its length")
	check(PartSizes.size_mm(card, PartArt.View.INSTALLED).y < PartSizes.size_mm(card, PartArt.View.FREE).y,
			"an installed card shows its thin side")
	var thick: Part = TestParts.make("gpu", {"slots": 3})
	check(PartSizes.size_mm(thick, PartArt.View.INSTALLED).y > PartSizes.size_mm(card, PartArt.View.INSTALLED).y,
			"a card of 3 slots is thicker than a card of 2 slots")
	var drive: Part = TestParts.make("storage")
	check(PartSizes.size_mm(drive, PartArt.View.INSTALLED).y < PartSizes.size_mm(drive, PartArt.View.FREE).y,
			"an installed drive shows its thin side")
	for type: String in ["cpu", "motherboard", "cooler", "psu", "case"]:
		var part: Part = TestParts.make(type)
		equal(PartSizes.size_mm(part, PartArt.View.INSTALLED), PartSizes.size_mm(part, PartArt.View.FREE),
				"a %s has one view" % type)


# ------------------------------------------------------------------- the drawing tools

func test_each_font_of_the_new_style_loads() -> void:
	var fonts: Dictionary[String, Font] = {
		"head": ArtFonts.head(), "head_tight": ArtFonts.head_tight(), "sans": ArtFonts.sans(),
		"sans_medium": ArtFonts.sans_medium(), "sans_bold": ArtFonts.sans_bold(), "serif": ArtFonts.serif(),
		"serif_bold": ArtFonts.serif_bold(), "serif_italic": ArtFonts.serif_italic(), "typed": ArtFonts.typed(),
		"typed_bold": ArtFonts.typed_bold(), "hand": ArtFonts.hand(),
	}
	for name: String in fonts:
		check(fonts[name] != null, "the font %s loads" % name)
		if fonts[name] != null:
			check(Ink.width_of(fonts[name], "750 W", 14) > 10.0, "the font %s has letters" % name)
	check(Ink.width_of(ArtFonts.head(), "RACK", 14) > Ink.width_of(ArtFonts.head_tight(), "RACK", 14),
			"the head type has more space between its letters")


func test_the_ink_counts_its_calls_with_no_canvas() -> void:
	var ink: Ink = Ink.new(null)
	ink.box(Rect2(0.0, 0.0, 10.0, 10.0), Tone.SPOT)
	ink.hatch_box(Rect2(0.0, 0.0, 10.0, 10.0), 3.0, 45.0, Tone.PRINT)
	ink.text(ArtFonts.sans(), Vector2.ZERO, "text", 12, Tone.BONE)
	equal(ink.calls, 3, "three calls with no canvas give the count 3")


func test_a_text_block_knows_its_lines_with_no_canvas() -> void:
	var font: Font = ArtFonts.sans()
	var text: String = "one two three four five six seven eight nine ten"
	var width: float = Ink.width_of(font, "one two three four", 14) + 1.0
	var lines: int = Ink.line_count(font, text, 14, width)
	check(lines >= 3, "a long text has 3 lines or more in a narrow block, got %d" % lines)
	var ink: Ink = Ink.new(null)
	near(ink.text_block(font, Vector2(0.0, 10.0), text, 14, Tone.BONE, width, 18.0), 10.0 + 18.0 * float(lines), 0.01,
			"the block ends one line below its last line")
	equal(Ink.line_count(font, "", 14, width), 0, "an empty text has no line")


func test_the_text_colors_of_the_new_style_have_enough_contrast() -> void:
	var pairs: Dictionary[String, Array] = {
		"bone on the darkest ink": [Tone.BONE, Tone.NIGHT_0], "bone on the wall": [Tone.BONE, Tone.NIGHT_1],
		"tint on the wall": [Tone.TINT, Tone.NIGHT_1], "dark on the spot color": [Tone.NIGHT_0, Tone.SPOT],
		"dark on red": [Tone.NIGHT_0, Tone.RED], "dark on bone": [Tone.NIGHT_0, Tone.BONE],
		"print on paper": [Tone.PRINT, Tone.PAPER], "blue on paper": [Tone.BLUE, Tone.PAPER],
		"paper on blue": [Tone.PAPER, Tone.BLUE], "paper on the red of the print": [Tone.PAPER, Tone.RED_PRINT],
		"pen on paper": [Tone.PEN, Tone.PAPER], "print on yellow": [Tone.PRINT, Tone.YELLOW],
	}
	for name: String in pairs:
		var value: float = Tone.contrast(pairs[name][0], pairs[name][1])
		check(value >= 4.5, "%s has a contrast of %.1f" % [name, value])
	near(Tone.contrast(Color.WHITE, Color.BLACK), 21.0, 0.01, "white on black is 21")


# ------------------------------------------------------------------- the pictures of the parts

const TYPES: Array[String] = ["gpu", "cpu", "motherboard", "cooler", "memory", "storage", "psu", "case"]
const VIEWS: Array[PartArt.View] = [PartArt.View.FREE, PartArt.View.INSTALLED]


func _art(type: String, view: PartArt.View = PartArt.View.FREE, changes: Dictionary = {}) -> PartArt:
	var art: PartArt = PartArt.new()
	art.part = TestParts.make(type, changes)
	art.view = view
	art.px_per_mm = 1.0
	return art


## The number of drawing calls of the body, the fans, and the lights of a picture.
func _calls(art: PartArt) -> int:
	var ink: Ink = Ink.new(null)
	art.paint(ink)
	for fan: PartArt.Fan in art.fans():
		fan.paint(ink)
	art.paint_live(ink)
	return ink.calls


func test_each_type_draws_in_each_view_and_state() -> void:
	for type: String in TYPES:
		for view: PartArt.View in VIEWS:
			for state: String in ["", "hovered", "selected", "refused", "powered", "hot", "dark", "lifted"]:
				var art: PartArt = _art(type, view)
				if not state.is_empty():
					art.set(state, true)
				art.load = 1.0 if state == "powered" else 0.0
				art.fan_speed = 1.0
				art.advance(2.0)
				check(_calls(art) > 0, "a %s draws in view %d with the state '%s'" % [type, view, state])
				art.free()


func test_a_small_picture_has_fewer_shapes() -> void:
	for type: String in ["gpu", "motherboard", "case", "cooler"]:
		var large: PartArt = _art(type)
		var small: PartArt = _art(type)
		small.px_per_mm = 0.25
		check(_calls(small) < _calls(large), "a %s at 25 percent has fewer shapes" % type)
		large.free()
		small.free()


func test_a_dark_part_shows_only_its_outline() -> void:
	for type: String in TYPES:
		var art: PartArt = _art(type)
		var normal: int = _calls(art)
		art.dark = true
		check(_calls(art) < normal, "a dark %s has fewer shapes" % type)
		check(art.fans().is_empty(), "a dark %s shows no fan" % type)
		check(art.lamp_colors().is_empty(), "a dark %s shows no light" % type)
		art.free()


func test_a_change_of_a_property_draws_again() -> void:
	var art: PartArt = _art("gpu")
	for name: String in ["hovered", "selected", "refused", "dark", "lifted", "powered", "hot"]:
		var before: int = art.redraws
		art.set(name, true)
		check(art.redraws > before, "a change of %s draws again" % name)
		before = art.redraws
		art.set(name, true)
		equal(art.redraws, before, "the same value of %s does not draw again" % name)
	var count: int = art.redraws
	art.view = PartArt.View.INSTALLED
	check(art.redraws > count, "a change of the view draws again")
	count = art.redraws
	art.px_per_mm = 0.5
	check(art.redraws > count, "a change of the scale draws again")
	count = art.redraws
	art.part = TestParts.make("gpu", {"fans": 3})
	check(art.redraws > count, "a change of the part draws again")
	count = art.redraws
	art.places = PackedInt32Array([1, 3])
	check(art.redraws > count, "a change of the places draws again")
	count = art.redraws
	art.load = 0.7
	art.advance(2.0)
	check(art.redraws > count, "a change of the load changes the lights")
	art.free()


func _distance_to_box(point: Vector2, box: Rect2) -> float:
	var near_point: Vector2 = Vector2(clampf(point.x, box.position.x, box.end.x), clampf(point.y, box.position.y, box.end.y))
	return point.distance_to(near_point)


func test_the_fans_of_a_card_stay_away_from_its_stripe_and_its_label() -> void:
	for count: int in [1, 2, 3, 4]:
		for length: int in [130, 170, 229, 250, 267, 330, 360]:
			var card: Part = TestParts.make("gpu", {"fans": count, "length_mm": length})
			var size: Vector2 = PartSizes.size_mm(card, PartArt.View.FREE)
			var fans: Array[Vector3] = PartArt.fans_of(card, PartArt.View.FREE)
			var label: Rect2 = PartArt.card_label(card)
			var band: PackedVector2Array = PartArt.card_band(card)
			var name: String = "%d fan(s) on %d mm" % [count, length]
			if length >= 229:
				equal(fans.size(), count, "a card of a usual length shows each fan, " + name)
			check(fans.size() >= 1 and fans.size() <= count, "a short card shows 1 fan or more, " + name)
			check(Rect2(Vector2.ZERO, size).encloses(label), "the label is on the card, " + name)
			for index: int in fans.size():
				var center: Vector2 = Vector2(fans[index].x, fans[index].y)
				var reach: float = fans[index].z + PartArt.FAN_RIM
				check(fans[index].z >= PartArt.FAN_SMALLEST, "a fan is large enough to see, " + name)
				check(center.x - reach >= 0.0 and center.x + reach <= size.x and center.y - reach >= 0.0
						and center.y + reach <= size.y, "fan %d is on the card, %s" % [index, name])
				check(_distance_to_box(center, label) > reach, "fan %d does not touch the label, %s" % [index, name])
				for corner: int in band.size():
					var near_point: Vector2 = Geometry2D.get_closest_point_to_segment(
							center, band[corner], band[(corner + 1) % band.size()])
					check(center.distance_to(near_point) > reach, "fan %d does not cover the stripe, %s" % [index, name])
				for other: int in index:
					check(center.distance_to(Vector2(fans[other].x, fans[other].y)) >= reach + fans[other].z,
							"fans %d and %d do not overlap, %s" % [other, index, name])
			for corner: Vector2 in band:
				check(not label.grow(1.0).has_point(corner), "the stripe does not touch the label, " + name)


func test_the_battery_of_a_board_covers_no_slot() -> void:
	for form: String in ["ATX", "mATX", "EATX"]:
		for cards: int in [1, 2, 4, 7]:
			for slots: int in [2, 4, 8]:
				var board: Part = TestParts.make("motherboard", {"form": form, "pcie_slots": cards, "memory_slots": slots})
				var battery: Rect2 = PartArt.board_battery(board)
				var name: String = "%s, %d card slots, %d memory slots" % [form, cards, slots]
				check(Rect2(Vector2.ZERO, PartSizes.size_mm(board, PartArt.View.FREE)).encloses(battery),
						"the battery is on the board, " + name)
				for index: int in cards:
					check(not battery.intersects(PartSizes.card_slot_bar(board, index).grow(1.0)),
							"the battery does not cover card slot %d, %s" % [index, name])
				for index: int in slots:
					check(not battery.intersects(PartSizes.memory_slot(board, index)),
							"the battery does not cover memory slot %d, %s" % [index, name])
				check(not battery.intersects(PartSizes.cpu_place(board).grow(6.0)), "the battery is not on the socket, " + name)


func test_the_shadow_of_a_lifted_part_touches_the_part() -> void:
	for scale: float in [0.25, 0.47, 1.0, 1.13, 2.0]:
		var move: Vector2 = PartArt.shadow_offset(scale)
		check(move.x > 0.0 and move.y > 0.0, "the shadow is below and right of the part at %.2f" % scale)
		check(move.x <= PartArt.PAD and move.y <= PartArt.PAD, "the shadow stays in the picture at %.2f" % scale)
		var thin: Vector2 = PartSizes.size_mm(TestParts.make("storage"), PartArt.View.INSTALLED) * scale
		check(move.y < thin.y, "the shadow touches the thinnest part at %.2f" % scale)


func test_a_scale_of_zero_fits_the_control() -> void:
	var art: PartArt = _art("gpu", PartArt.View.FREE, {"length_mm": 250})
	art.px_per_mm = 0.0
	art.size = Vector2(220.0, 120.0)
	var real: Vector2 = PartSizes.size_mm(art.part, PartArt.View.FREE)
	near(art.scale_now(), minf(200.0 / real.x, 100.0 / real.y), 0.001, "the picture fills the control")
	art.size = Vector2(420.0, 300.0)
	check(art.body_rect().get_center().distance_to(Vector2(210.0, 150.0)) < 0.01, "the picture has its center in the control")
	check(Rect2(Vector2.ZERO, art.size).encloses(art.body_rect()), "the picture stays in the control")
	art.px_per_mm = 0.5
	near(art.scale_now(), 0.5, 0.0001, "a scale that is set stays")
	equal(art.body_rect().position, Vector2(PartArt.PAD, PartArt.PAD), "a picture with a set scale starts at its top left")
	equal(art.get_minimum_size(), real * 0.5 + Vector2(PartArt.PAD, PartArt.PAD) * 2.0, "a set scale gives the size")
	art.free()


func test_a_fan_takes_time_to_start_and_to_stop() -> void:
	var art: PartArt = _art("cooler")
	art.fan_speed = 1.0
	check(not art.is_moving(), "a fan with no power does not move")
	art.powered = true
	art.advance(0.1)
	check(art.fan_turns() > 0.0 and art.fan_turns() < 1.0, "a fan is slow just after the start")
	art.advance(10.0)
	near(art.fan_turns(), 1.0, 0.001, "a fan reaches its speed")
	check(art.is_moving(), "a fan that turns moves")
	art.spin_seconds = 2.7
	art.powered = false
	art.advance(1.0)
	check(art.fan_turns() > 0.0 and art.fan_turns() < 1.0, "a fan turns down after the power goes")
	art.advance(1.8)
	near(art.fan_turns(), 0.0, 0.001, "a fan stands still after its time to stop")
	check(not art.is_moving(), "a part with no power and a still fan does not move")
	art.free()


func test_the_last_light_is_red_only_at_full_load() -> void:
	for type: String in ["psu", "gpu"]:
		var art: PartArt = _art(type, PartArt.View.FREE, {"capacity_w": 750})
		art.powered = true
		art.load = 0.6
		art.advance(3.0)
		var lit: Array[Color] = art.lamp_colors()
		check(not lit.is_empty(), "a %s at work has lights" % type)
		check(not lit.has(Tone.RED), "a %s at 60 percent has no red light" % type)
		art.load = 1.0
		art.advance(3.0)
		equal(art.lamp_colors().count(Tone.RED), 1, "a %s at full load has one red light" % type)
		check(art.lamp_colors().size() > lit.size(), "a %s at full load has more lights" % type)
		art.powered = false
		art.advance(3.0)
		check(art.lamp_colors().is_empty(), "a %s with no power has no light" % type)
		art.free()


func test_the_lights_wait_for_their_turn() -> void:
	var art: PartArt = _art("psu")
	art.lit = false
	art.powered = true
	art.load = 0.5
	art.advance(3.0)
	check(art.lamp_colors().is_empty(), "a part that is not lit yet has no light")
	art.lit = true
	art.advance(3.0)
	check(not art.lamp_colors().is_empty(), "the lights come on when their turn comes")
	art.free()


func test_the_light_of_a_drive_blinks_while_it_works() -> void:
	for view: PartArt.View in VIEWS:
		var art: PartArt = _art("storage", view)
		art.powered = true
		art.load = 0.5
		var seen: Dictionary[bool, bool] = {}
		for step: int in 80:
			art.advance(0.05)
			seen[not art.lamp_colors().is_empty()] = true
		check(seen.has(true) and seen.has(false), "the light of a drive at work goes on and off, view %d" % view)
		art.load = 0.0
		seen.clear()
		for step: int in 40:
			art.advance(0.05)
			seen[not art.lamp_colors().is_empty()] = true
		check(not seen.has(true), "the light of a drive with no work is off, view %d" % view)
		art.free()


func test_installed_memory_shows_one_edge_for_each_place() -> void:
	var art: PartArt = _art("memory", PartArt.View.INSTALLED, {"sticks": 2})
	equal(art.edges().size(), 2, "a kit of 2 sticks shows 2 edges")
	art.places = PackedInt32Array([1, 3])
	var edges: Array[Rect2] = art.edges()
	equal(edges.size(), 2, "2 places give 2 edges")
	near(edges[1].position.x - edges[0].position.x, 2.0 * PartSizes.STICK_PITCH, 0.001,
			"the edges are at the slots 1 and 3")
	check(not edges[0].intersects(edges[1]), "two edges do not overlap")
	equal(art.get_minimum_size().x, 4.0 * PartSizes.STICK_PITCH + PartArt.PAD * 2.0, "the picture reaches from slot 0 to slot 3")
	art.free()


# ------------------------------------------------------------------- the picture of a machine

## A build with 2 memory kits, 2 cards, and 2 drives on a board with 4 memory slots.
func _full_build() -> PcBuild:
	var build: PcBuild = PcBuild.new()
	for part: Part in [
		TestParts.make("case"), TestParts.make("motherboard", {"pcie_slots": 2, "memory_slots": 4}),
		TestParts.make("cpu"), TestParts.make("cooler"), TestParts.make("psu", {"capacity_w": 750}),
		TestParts.make("memory", {"id": "kit_a", "sticks": 2}), TestParts.make("memory", {"id": "kit_b", "sticks": 2}),
		TestParts.make("gpu", {"id": "card_a"}), TestParts.make("gpu", {"id": "card_b"}),
		TestParts.make("storage", {"id": "drive_a"}), TestParts.make("storage", {"id": "drive_b"}),
	]:
		build.place(part)
	return build


func _machine(build: PcBuild) -> MachineArt:
	var machine: MachineArt = MachineArt.new()
	machine.px_per_mm = 0.5
	machine.build = build
	return machine


func _arts_of(machine: MachineArt, type: String) -> Array[PartArt]:
	var out: Array[PartArt] = []
	for art: PartArt in machine.arts():
		if art.part.type == type:
			out.append(art)
	return out


func test_a_machine_shows_each_part_of_its_build_in_the_case() -> void:
	var build: PcBuild = _full_build()
	equal(build.parts_in("memory").size(), 2, "the test build has 2 memory kits")
	equal(build.parts_in("gpu").size(), 2, "the test build has 2 cards")
	var machine: MachineArt = _machine(build)
	equal(machine.arts().size(), build.all_parts().size(), "one picture for each part")
	equal(machine.size, PartSizes.size_mm(build.parts_in("case")[0], PartArt.View.FREE) * 0.5, "the machine has the size of its case")
	var shell: Rect2 = Rect2(Vector2.ZERO, machine.size).grow(0.01)
	for art: PartArt in machine.arts():
		var thin: bool = art.part.type in ["memory", "gpu", "storage"]
		equal(art.view, PartArt.View.INSTALLED if thin else PartArt.View.FREE, "the view of a %s in a machine" % art.part.type)
		var body: Rect2 = Rect2(art.position + Vector2(PartArt.PAD, PartArt.PAD), art.size - Vector2(PartArt.PAD, PartArt.PAD) * 2.0)
		check(shell.encloses(body), "the picture of the %s is in the case" % art.part.id)
	machine.free()


func test_two_kits_of_two_sticks_show_four_edges_in_four_slots() -> void:
	var machine: MachineArt = _machine(_full_build())
	var kits: Array[PartArt] = _arts_of(machine, "memory")
	equal(kits.size(), 2, "two kits")
	equal(Array(kits[0].places), [1, 3], "the first kit is in the slots 1 and 3")
	equal(Array(kits[1].places), [0, 2], "the second kit is in the slots 0 and 2")
	var seen: Array[float] = []
	for kit: PartArt in kits:
		for edge: Rect2 in kit.edges():
			var x: float = kit.position.x + edge.position.x * 0.5
			check(not seen.has(snappedf(x, 0.01)), "each stick has its own slot")
			seen.append(snappedf(x, 0.01))
	equal(seen.size(), 4, "four edges show")
	machine.free()


func test_two_cards_in_a_machine_lie_one_below_the_other() -> void:
	var machine: MachineArt = _machine(_full_build())
	var cards: Array[PartArt] = _arts_of(machine, "gpu")
	equal(cards.size(), 2, "two cards")
	near(cards[1].position.y - cards[0].position.y, PartSizes.CARD_PITCH * 0.5, 0.01, "the second card is two slots lower")
	var cooler: PartArt = _arts_of(machine, "cooler")[0]
	check(cooler.position.y + cooler.size.y - PartArt.PAD <= cards[0].position.y + PartArt.PAD + 0.01,
			"the first card is below the cooler")
	machine.free()


func test_a_machine_starts_in_six_seconds_and_in_order() -> void:
	near(MachineArt.START_SECONDS, 6.0, 0.001, "a start has the length of its sound")
	var machine: MachineArt = _machine(_full_build())
	check(not machine.powered and not machine.is_starting(), "a new machine is off")
	machine.load = 0.5
	machine.start()
	check(machine.is_starting(), "the machine starts")
	machine.advance(0.5)
	for art: PartArt in machine.arts():
		check(art.powered, "the fan of the %s has power from the start" % art.part.id)
		check(not art.lit, "the lights of the %s wait" % art.part.id)
	var order: Array[String] = ["psu", "motherboard", "cpu", "memory", "storage", "gpu", "case"]
	var came: Array[String] = []
	var time: float = 0.5
	while time < 5.9:
		machine.advance(0.1)
		time += 0.1
		for type: String in order:
			if not came.has(type) and _arts_of(machine, type)[0].lit:
				came.append(type)
	equal(came, order, "the lights come on in this order")
	check(machine.is_starting(), "the start is not over before 6 seconds")
	machine.advance(0.3)
	check(not machine.is_starting() and machine.powered, "the machine is on after 6 seconds")
	machine.free()


func test_a_machine_stops_in_2_7_seconds() -> void:
	near(MachineArt.STOP_SECONDS, 2.7, 0.001, "the fans turn down in 2.7 seconds")
	var machine: MachineArt = _machine(_full_build())
	machine.load = 0.8
	machine.powered = true
	for art: PartArt in machine.arts():
		art.settle()
	var cooler: PartArt = _arts_of(machine, "cooler")[0]
	check(cooler.fan_turns() > 0.0, "the fan of a machine at work turns")
	machine.stop()
	check(not machine.powered, "a stopped machine has no power")
	for art: PartArt in machine.arts():
		art.advance(0.01)
		check(art.lamp_colors().is_empty(), "the lights of the %s go out at once" % art.part.id)
	check(cooler.fan_turns() > 0.0, "the fan still turns just after the stop")
	cooler.advance(MachineArt.STOP_SECONDS)
	near(cooler.fan_turns(), 0.0, 0.001, "the fan stands still after 2.7 seconds")
	machine.free()


func test_power_with_no_start_turns_all_lights_on_at_once() -> void:
	var machine: MachineArt = _machine(_full_build())
	machine.load = 1.0
	machine.powered = true
	check(not machine.is_starting(), "a machine of a loaded game does not play the start")
	for art: PartArt in machine.arts():
		check(art.powered and art.lit, "the %s is on" % art.part.id)
		near(art.load, 1.0, 0.001, "the %s has the load of the machine" % art.part.id)
	machine.start()
	machine.powered = false
	check(not machine.is_starting(), "a loss of power ends a start")
	machine.free()


func test_only_a_change_makes_a_machine_draw_again() -> void:
	var machine: MachineArt = _machine(_full_build())
	machine.powered = true
	machine.load = 0.5
	machine.hot = true
	var count: int = 0
	for art: PartArt in machine.arts():
		count += art.redraws
	machine.powered = true
	machine.load = 0.5
	machine.hot = true
	machine.dark = false
	var again: int = 0
	for art: PartArt in machine.arts():
		again += art.redraws
	equal(again, count, "the same values do not draw a part again")
	equal(_arts_of(machine, "case")[0].hot, true, "the case shows that the machine is hot")
	equal(_arts_of(machine, "psu")[0].hot, false, "no other part shows it a second time")
	machine.free()


func test_a_dark_machine_shows_only_its_case() -> void:
	var machine: MachineArt = _machine(_full_build())
	machine.dark = true
	for art: PartArt in machine.arts():
		equal(art.visible, art.part.type == "case", "in the dark, the %s shows: %s" % [art.part.id, art.part.type == "case"])
		check(art.dark, "the %s is dark" % art.part.id)
	machine.dark = false
	for art: PartArt in machine.arts():
		check(art.visible and not art.dark, "with light, the %s shows again" % art.part.id)
	machine.free()


func test_a_machine_with_few_parts_has_no_error() -> void:
	var build: PcBuild = PcBuild.new()
	var machine: MachineArt = _machine(build)
	equal(machine.arts().size(), 0, "a build with no case shows nothing")
	build.place(TestParts.make("case"))
	build.place(TestParts.make("psu"))
	machine.refresh()
	equal(machine.arts().size(), 2, "a case and a supply show after `refresh`")
	machine.start()
	machine.advance(7.0)
	check(machine.powered, "a machine with no board starts with no error")
	machine.free()


# ------------------------------------------------------------------- the screens that show a part

func _pictures(node: Node, out: Array[Node]) -> void:
	if node is PartArt or node is PartView:
		out.append(node)
	for child: Node in node.get_children():
		if not child is PartArt.Live and not child is PartArt.Fan:
			_pictures(child, out)


func test_a_shop_card_shows_the_free_part_in_the_new_style() -> void:
	var part: Part = TestParts.make("gpu")
	for is_large: bool in [false, true]:
		var card: ShopCard = ShopCard.make(part, is_large)
		var found: Array[Node] = []
		_pictures(card, found)
		equal(found.size(), 1, "a shop card has one picture, large: %s" % is_large)
		if found.size() == 1:
			check(found[0] is PartArt, "the picture has the new style")
			var art: PartArt = found[0] as PartArt
			check(art != null and art.part == part and art.view == PartArt.View.FREE,
					"the picture shows the free part of the card")
			check(art != null and art.px_per_mm == 0.0, "the picture fills its place on the card")
		card.free()


func test_the_parts_list_shows_each_part_in_the_new_style() -> void:
	var list: PartsList = PartsList.new()
	var parts: Array[Part] = [TestParts.make("gpu"), TestParts.make("memory")]
	list.show_parts(parts, {"gpu": 1, "memory": 2}, "")
	var found: Array[Node] = []
	_pictures(list, found)
	equal(found.size(), 2, "one picture for each part of the list")
	for node: Node in found:
		check(node is PartArt and (node as PartArt).view == PartArt.View.FREE, "a part of the list is free and has the new style")
	list.free()
