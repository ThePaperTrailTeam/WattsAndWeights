extends TestCase
## The size rules of the parts, the fonts and the ink, and the pictures in the shop.
## Each test builds its own parts.


func _board(slots: int, cards: int = 2) -> Part:
	return TestParts.make("motherboard", {"memory_slots": slots, "pcie_slots": cards})


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return outer.grow(0.01).encloses(inner)


# ------------------------------------------------------------------- the size rules

func test_each_memory_slot_is_a_separate_place_on_the_board() -> void:
	for slots: int in [2, 4, 8]:
		var board: Part = _board(slots)
		var area: Rect2 = Rect2(Vector2.ZERO, PartSizes.size_mm(board, PartSizes.View.FREE))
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
			var size: Vector2 = PartSizes.size_mm(card, PartSizes.View.INSTALLED)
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
		var shell: Rect2 = Rect2(Vector2.ZERO, PartSizes.size_mm(box, PartSizes.View.FREE))
		var at: Vector2 = PartSizes.place_in_case(box, "motherboard", 0).position
		var places: Dictionary[String, Rect2] = {
			"board": Rect2(at, PartSizes.size_mm(board, PartSizes.View.FREE)),
			"supply": PartSizes.place_in_case(box, "psu", 0),
			"first drive": PartSizes.place_in_case(box, "storage", 0),
			"second drive": PartSizes.place_in_case(box, "storage", 1),
			"processor": PartSizes.cpu_place(board),
			"cooler": PartSizes.cooler_place(board, TestParts.make("cooler", {"height_mm": 170})),
		}
		var card: Part = TestParts.make("gpu", {"length_mm": 315, "slots": 2})
		for index: int in 2:
			places["card %d" % index] = Rect2(PartSizes.card_slot(board, index), PartSizes.size_mm(card, PartSizes.View.INSTALLED))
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
	check(PartSizes.size_mm(kit, PartSizes.View.FREE).x > PartSizes.size_mm(kit, PartSizes.View.INSTALLED).x,
			"installed sticks stand, so the kit is narrow")
	var card: Part = TestParts.make("gpu", {"length_mm": 250, "slots": 2})
	near(PartSizes.size_mm(card, PartSizes.View.INSTALLED).x, 250.0, 0.01, "an installed card keeps its length")
	check(PartSizes.size_mm(card, PartSizes.View.INSTALLED).y < PartSizes.size_mm(card, PartSizes.View.FREE).y,
			"an installed card shows its thin side")
	var thick: Part = TestParts.make("gpu", {"slots": 3})
	check(PartSizes.size_mm(thick, PartSizes.View.INSTALLED).y > PartSizes.size_mm(card, PartSizes.View.INSTALLED).y,
			"a card of 3 slots is thicker than a card of 2 slots")
	var drive: Part = TestParts.make("storage")
	check(PartSizes.size_mm(drive, PartSizes.View.INSTALLED).y < PartSizes.size_mm(drive, PartSizes.View.FREE).y,
			"an installed drive shows its thin side")
	for type: String in ["cpu", "motherboard", "cooler", "psu", "case"]:
		var part: Part = TestParts.make(type)
		equal(PartSizes.size_mm(part, PartSizes.View.INSTALLED), PartSizes.size_mm(part, PartSizes.View.FREE),
				"a %s has one view" % type)


# ------------------------------------------------------------------- the drawing tools

func test_each_font_of_the_new_style_loads() -> void:
	var fonts: Dictionary[String, Font] = {
		"head": ArtFonts.head(), "head_tight": ArtFonts.head_tight(), "sans": ArtFonts.sans(),
		"sans_medium": ArtFonts.sans_medium(), "sans_bold": ArtFonts.sans_bold(),
		"typed": ArtFonts.typed(),
		"typed_bold": ArtFonts.typed_bold(), "hand": ArtFonts.hand(),
	}
	for name: String in fonts:
		check(fonts[name] != null, "the font %s loads" % name)
		if fonts[name] != null:
			check(Ink.width_of(fonts[name], "750 W", 14) > 10.0, "the font %s has letters" % name)
	check(Ink.width_of(ArtFonts.head(), "RACK", 14) > Ink.width_of(ArtFonts.head_tight(), "RACK", 14),
			"the head type has more space between its letters")
	# The papers of the room use the height of the ink, so each real letter must be in it.
	for pair: Array in [[ArtFonts.hand(), ArtFonts.HAND_INK], [ArtFonts.typed(), ArtFonts.TYPED_INK], [ArtFonts.typed_bold(), ArtFonts.TYPED_INK]]:
		var ink: Vector2 = pair[1]
		var line: TextLine = TextLine.new()
		line.add_string("HTbdfhklBuyPC1,gpqyj", pair[0], 200)
		var server: TextServer = TextServerManager.get_primary_interface()
		for glyph: Dictionary in server.shaped_text_get_glyphs(line.get_rid()):
			server.font_render_glyph(glyph["font_rid"], Vector2i(200, 0), glyph["index"])
			var top: float = server.font_get_glyph_offset(glyph["font_rid"], Vector2i(200, 0), glyph["index"]).y
			var low: float = top + server.font_get_glyph_size(glyph["font_rid"], Vector2i(200, 0), glyph["index"]).y
			# The engine keeps an empty edge of some pixels around a letter.
			check(-top <= ink.x * 200.0 + 4.0 and low <= ink.y * 200.0 + 4.0, "a letter is in the ink of its font: %.0f, %.0f" % [-top, low])


func test_the_ink_counts_its_calls_with_no_canvas() -> void:
	var ink: Ink = Ink.new(null)
	ink.box(Rect2(0.0, 0.0, 10.0, 10.0), Tone.SPOT)
	ink.text(ArtFonts.sans(), Vector2.ZERO, "text", 12, Tone.BONE)
	equal(ink.calls, 2, "two calls with no canvas give the count 2")


func test_the_text_colors_of_the_new_style_have_enough_contrast() -> void:
	var pairs: Dictionary[String, Array] = {
		"bone on the darkest ink": [Tone.BONE, Tone.NIGHT_0], "bone on the wall": [Tone.BONE, Tone.NIGHT_1],
		"tint on the wall": [Tone.TINT, Tone.NIGHT_1], "dark on the spot color": [Tone.NIGHT_0, Tone.SPOT],
		"dark on red": [Tone.NIGHT_0, Tone.RED], "dark on bone": [Tone.NIGHT_0, Tone.BONE],
		"print on paper": [Tone.PRINT, Tone.PAPER], "blue on paper": [Tone.BLUE, Tone.PAPER],
		"paper on blue": [Tone.PAPER, Tone.BLUE], "paper on the red of the print": [Tone.PAPER, Tone.RED_PRINT],
		"pen on paper": [Tone.PEN, Tone.PAPER],
	}
	for name: String in pairs:
		var value: float = Tone.contrast(pairs[name][0], pairs[name][1])
		check(value >= 4.5, "%s has a contrast of %.1f" % [name, value])
	near(Tone.contrast(Color.WHITE, Color.BLACK), 21.0, 0.01, "white on black is 21")


# ------------------------------------------------------------------- the screens that show a part

func test_the_shop_and_the_inventory_show_the_picture_of_the_part() -> void:
	var shop: ShopApp = ShopApp.new()
	var part: Part = TestParts.make("gpu")
	shop._show_part(part)
	check(shop._picture.texture == PartPictures.picture(part, PartView.PIXELS), "the shop")
	shop.free()
	var catalog: Catalog = Catalog.new()
	catalog.add(part)
	var state: GameState = GameState.create(catalog, 1)
	var inventory: InventoryApp = InventoryApp.new()
	inventory.bind(state)
	equal(inventory.picture.texture, null, "no part, no picture")
	state.inventory.append(part.id)
	inventory.refresh()
	inventory.select("free/gpu")
	check(inventory.picture.texture == PartPictures.picture(part, PartView.PIXELS), "the inventory")
	inventory.free()
	PartPictures.clear()
