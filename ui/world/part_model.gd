class_name PartModel
extends RefCounted
## The 3D shape of each PC part, from the values of `Part`. All functions are static.
## A PC adds its parts to one batch with `add_build`. `make` gives one part alone, for a
## picture or for the hand of the player. No part has a logo or the design of a maker.
## The marks of a part come from its values: the watts, the fans, the length, the memory,
## the cores, and the year.

## The numbers of the things that the last shapes have, such as `stick` or `card_fan`. A
## test sets it to an empty dictionary, builds a shape, and reads it.
static var tally: Dictionary[String, int] = {}
static var _slot_meshes: Dictionary[String, ArrayMesh] = {}
static var _texts: Dictionary[String, ArrayMesh] = {}
static var _letters: Dictionary[int, Array] = {}
## The middle and the height of a capital letter, in the pixels of `LETTER_SIZE`.
static var _capital: Vector2 = Vector2.ZERO


static func _count(name: String) -> void:
	tally[name] = tally.get(name, 0) + 1


## How a free part lies on a table, for each type: the three axes of the shape as the
## person at the table sees them. The long side of each part is along Z.
static func free_basis(type: String) -> Basis:
	match type:
		"gpu":
			# The fans look up.
			return Basis(Vector3(0.0, 0.0, 1.0), Vector3(0.0, -1.0, 0.0), Vector3(1.0, 0.0, 0.0))
		"memory":
			# The sticks lie flat, one at the side of the other.
			return Basis(Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0))
		"psu":
			# The fan looks up.
			return Basis(Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0))
	# The side that a person sees in an open case looks up.
	return Basis(Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0))


## How one free part lies on a table. A tall cooler lies on its side with its fan up,
## so that it does not hide the part behind it.
static func free_turn(part: Part) -> Basis:
	if part.type == "cooler" and part.num("height_mm") >= 100.0:
		return Basis(Vector3(0.0, 1.0, 0.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0))
	return free_basis(part.type)


## The size of a free part as it lies on a table. It needs no shape.
static func free_size(part: Part) -> Vector3:
	var flat: Vector2 = PartSizes.size_mm(part, PartSizes.View.FREE) / 1000.0
	match part.type:
		"gpu":
			return Vector3(PartSizes.CARD_HIGH / 1000.0, PartSizes.card_thick(part) / 1000.0, flat.x)
		"memory":
			return Vector3(0.07, 0.007, PartSizes.STICK_FLAT.x / 1000.0)
		"psu":
			return Vector3(0.15, PartSizes.SUPPLY_HIGH / 1000.0, PartSizes.supply_depth(part) / 1000.0)
		"cooler":
			var high: float = clampf(part.num("height_mm"), 40.0, 190.0) / 1000.0
			return Vector3(0.125, 0.08, high) if high >= 0.1 else Vector3(flat.y, high, flat.x)
		"case":
			return Vector3(flat.y, 0.21, flat.x)
	return Vector3(flat.y, 0.03, flat.x)


## The text of the small label of a free part, from its values. Each type has a text.
static func label_text(part: Part) -> String:
	match part.type:
		"case":
			return "case  %d mm card" % int(part.num("gpu_max_mm"))
		"motherboard":
			return "%s  %d slots" % [part.text("form"), PartSizes.memory_count(part)]
		"cooler":
			return "cooler  %d mm" % int(part.num("height_mm"))
		"cpu":
			return "%d cores\n%s" % [int(part.num("cores")), part.launch.left(4)]
		"gpu":
			return "%d GB  %d W" % [int(part.num("vram_gb")), int(part.watts)]
		"psu":
			return "%d W" % int(part.num("capacity_w"))
		"storage":
			return "%d GB" % int(part.num("size_gb"))
		"memory":
			var sticks: int = PartSizes.stick_count(part)
			return "%d x %d GB" % [sticks, int(part.num("size_gb")) / sticks]
	return ""

static func steel() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.075, 0.078, 0.086), 0.52, 0.3, 10.0, 0.3, 50.0, 0.7)


static func plastic() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.03, 0.03, 0.034), 0.45, 0.0, 30.0, 0.15, 20.0, 0.4)


static func gray() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.2, 0.21, 0.23), 0.4, 0.9, 16.0, 0.2, 40.0)


## The bright metal of the inner plates of a case.
static func zinc() -> StandardMaterial3D:
	# It is not a mirror: a lamp above the open case must not make it white.
	return WorldMats.paint(Color(0.13, 0.135, 0.15), 0.7, 0.4, 30.0, 0.15, 20.0, 0.3)


static func alu() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.5, 0.51, 0.53), 0.46, 1.0, 40.0, 0.15, 20.0)


static func copper() -> StandardMaterial3D:
	# It is dull, so that a small end of a pipe is not a bright orange dot below a lamp.
	return WorldMats.paint(Color(0.5, 0.26, 0.15), 0.55, 0.8, 40.0, 0.15, 20.0)


static func rubber() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.012, 0.012, 0.013), 0.85, 0.0, 12.0, 0.4, 60.0)


static func sleeve() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.016, 0.016, 0.018), 0.75, 0.0, 5.0, 0.6, 120.0)


static func mesh_sheet() -> StandardMaterial3D:
	return WorldMats.holes(Color(0.12, 0.125, 0.135), 0.003, 0.45, 0.5)


static func blade() -> StandardMaterial3D:
	var made: StandardMaterial3D = WorldMats.paint(Color(0.05, 0.05, 0.055), 0.35, 0.0, 40.0, 0.1, 20.0)
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	return made


## One part alone, with its middle at the origin. An installed part has the axes of a PC:
## the front is +X and the open side is +Z. A free part lies on the plane Y = 0 as
## `free_basis` tells, and it has a small label with its values.
static func make(part: Part, is_installed: bool, with_label: bool = true) -> Node3D:
	var pc: PcModel = PcModel.new()
	var holder: PcBuild = PcBuild.new()
	pc.build = holder
	var batch: WorldBatch = WorldBatch.new()
	match part.type:
		"case":
			pc.build.place(part)
			pc.set_build(pc.build)
			add_case(batch, pc)
		"motherboard":
			add_board(batch, pc, part)
		"cpu":
			add_cpu(batch, pc, null, part)
		"cooler":
			add_cooler(batch, pc, null, part)
		"memory":
			add_memory(batch, pc, null, [part] as Array[Part])
		"gpu":
			add_card(batch, pc, null, part, 0)
		"storage":
			add_drive(batch, pc, 0, part)
		"psu":
			add_supply(batch, part)
	var out: Node3D = Node3D.new()
	var body: Node3D = Node3D.new()
	out.add_child(body)
	var mesh: MeshInstance3D = batch.node(body)
	var box: AABB = mesh.get_aabb()
	mesh.position = -box.get_center()
	var size: Vector3 = box.size
	if not is_installed:
		body.basis = free_turn(part)
		var lying: AABB = Transform3D(body.basis, Vector3.ZERO) * AABB(-box.size / 2.0, box.size)
		body.position.y = -lying.position.y
		size = lying.size
		if with_label:
			_add_label(out, part, size)
	out.set_meta("size", size)
	pc.free()
	return out


## A small label of paper on the top of a free part, with its values.
static func _add_label(out: Node3D, part: Part, size: Vector3) -> void:
	var text: String = label_text(part)
	# A case, a board, and a cooler have no flat place for a label on their top. A card
	# has its values as a print on its metal.
	if text.is_empty() or ["case", "motherboard", "cooler", "gpu"].has(part.type):
		return
	# The place on the top, as parts of the size, and the width of the label.
	var at: Vector2 = Vector2.ZERO
	var wide: float = 0.05
	match part.type:
		"cpu":
			wide = 0.024
		"gpu":
			at = Vector2(0.18, -0.26)
			wide = 0.1
		"psu":
			at = Vector2(-0.26, -0.3)
			wide = 0.05
		"memory":
			at = Vector2(0.0, 0.1)
			wide = 0.062
	var lines: PackedStringArray = text.split("\n")
	var longest: int = 1
	for line: String in lines:
		longest = maxi(longest, line.length())
	var high: float = wide / float(longest) * 1.9 * float(lines.size()) + wide * 0.12
	var top: Vector3 = Vector3(at.x * size.x, size.y + 0.0004, at.y * size.z)
	var paper: MeshInstance3D = MeshInstance3D.new()
	paper.mesh = WorldKit.bevel_box(Vector3(high, 0.0005, wide + 0.006), 0.0)
	paper.material_override = WorldMats.paint(Color(0.86, 0.85, 0.78), 0.8, 0.0, 8.0, 0.2, 30.0)
	paper.position = top
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.add_child(paper)
	var label: Label3D = Label3D.new()
	label.text = text
	label.font = ArtFonts.typed_bold()
	label.font_size = 96
	label.outline_size = 0
	label.line_spacing = -18.0
	label.pixel_size = wide / (float(longest) * 60.0)
	label.modulate = Color(0.06, 0.06, 0.08)
	label.shaded = true
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The text lies on the part, and a person at the table reads it.
	label.basis = Basis(Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0))
	label.position = top + Vector3(0.0, 0.0005, 0.0)
	out.add_child(label)


## The shape of the part or parts of one slot of a PC, in the space of the PC, or null if
## the slot is empty. The slot `cables` gives the cables, if the PC has a board and a
## power supply. A scene that shows a PC part by part uses this: a new part makes only
## its own shape. The memory is one shape for all kits.
static func slot_mesh(pc: PcModel, slot: String, index: int = 0) -> ArrayMesh:
	if pc.build == null:
		return null
	var parts: Array[Part] = pc.build.parts_in(slot) if PcBuild.SLOTS.has(slot) else ([] as Array[Part])
	var board: Part = pc.board_or_usual()
	var ids: PackedStringArray = PackedStringArray()
	for item: Part in pc.build.all_parts():
		if item.type == slot or item.type == "case" or item.type == "motherboard" or slot == "cables":
			ids.append(item.id)
	var key: String = "%s/%d|%s" % [slot, index, "/".join(ids)]
	if _slot_meshes.has(key):
		return _slot_meshes[key]
	var batch: WorldBatch = WorldBatch.new()
	match slot:
		"case":
			if not parts.is_empty():
				add_case(batch, pc)
		"motherboard":
			if not parts.is_empty():
				add_board(batch, pc, parts[0])
		"cpu":
			if not parts.is_empty():
				add_cpu(batch, pc, board, parts[0])
		"cooler":
			if not parts.is_empty():
				add_cooler(batch, pc, board, parts[0])
		"memory":
			if not parts.is_empty():
				add_memory(batch, pc, board, parts)
		"gpu":
			if index < parts.size():
				add_card(batch, pc, board, parts[index], index)
		"storage":
			if index < mini(parts.size(), 2):
				add_drive(batch, pc, index, parts[index])
		"psu":
			if not parts.is_empty():
				add_supply(batch, parts[0], Transform3D(Basis(Vector3.RIGHT, PI), pc.slot_box("psu").get_center()
						- Vector3((0.165 - PartSizes.supply_depth(parts[0]) / 1000.0) / 2.0, 0.0, 0.0)))
		"cables":
			if pc.part("motherboard") != null and pc.part("psu") != null:
				add_cables(batch, pc, board)
	if _slot_meshes.size() > 200:
		_slot_meshes.clear()
	_slot_meshes[key] = null if batch.is_empty() else batch.commit()
	return _slot_meshes[key]


## The number of steps in which a scene builds one PC, so that no frame is long.
const STEPS: int = 4


## Adds all parts of the build of a PC.
static func add_build(batch: WorldBatch, pc: PcModel) -> void:
	for step: int in STEPS:
		add_step(batch, pc, step)


## Adds one group of the parts of a PC: the case, the board, the cooler, or all others.
static func add_step(batch: WorldBatch, pc: PcModel, step: int) -> void:
	var board: Part = pc.part("motherboard")
	match step:
		0:
			if pc.part("case") != null:
				add_case(batch, pc, false)
		1:
			if board != null:
				add_board(batch, pc, board, false)
		2:
			if board != null and pc.part("cooler") != null:
				add_cooler(batch, pc, board, pc.part("cooler"), false)
			elif board != null and pc.part("cpu") != null:
				add_cpu(batch, pc, board, pc.part("cpu"), false)
		_:
			if board != null:
				add_memory(batch, pc, board, pc.build.parts_in("memory"), false)
				var cards: Array[Part] = pc.build.parts_in("gpu")
				for index: int in cards.size():
					# A scene that shows a full PC is far from it.
					add_card(batch, pc, board, cards[index], index, false)
				add_cables(batch, pc, board, false)
			var drives: Array[Part] = pc.build.parts_in("storage")
			for index: int in mini(drives.size(), 2):
				add_drive(batch, pc, index, drives[index], false)
			var supply: Part = pc.part("psu")
			if supply != null:
				# In a case, the fan of the supply looks down.
				add_supply(batch, supply, Transform3D(Basis(Vector3.RIGHT, PI), pc.slot_box("psu").get_center()
						- Vector3((0.165 - PartSizes.supply_depth(supply) / 1000.0) / 2.0, 0.0, 0.0)), false)


# ------------------------------------------------------------------- the things of each part

## The metal of a screw and of a bracket.
static func bright() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.46, 0.47, 0.49), 0.38, 0.8, 16.0, 0.08, 20.0)


## A place with no light: a slit, a hole, or the cross of a screw.
static func soot() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.008, 0.008, 0.009), 0.8, 0.0, 12.0, 0.1, 30.0)


## A screw with a cross in its head. The head is at `at`, and its axis is the Y axis of
## `at`. `turn` is the angle of the cross in degrees. A screw that is far from the eye
## (`is_near` false) is a plain head.
static func add_screw(batch: WorldBatch, at: Transform3D, turn: float, is_near: bool = true) -> void:
	_count("screw")
	if not is_near:
		batch.rod(0.0027, 0.0014, bright(), Vector3(0.0, 0.0007, 0.0), Vector3.ZERO, 8, at)
		return
	batch.add(WorldKit.lathe(PackedVector2Array([Vector2(0.0036, 0.00015), Vector2(0.0029, 0.0002)]), 20), soot(), at)
	batch.add(WorldKit.lathe(PackedVector2Array([Vector2(0.0027, 0.0), Vector2(0.0027, 0.0007), Vector2(0.0022, 0.0013),
			Vector2(0.0012, 0.0016), Vector2(0.0, 0.0016)]), 20), bright(), at)
	for bar: int in 2:
		batch.box(Vector3(0.0026, 0.0002, 0.0006), soot(), Vector3(0.0, 0.00158, 0.0), 0.0, Vector3(0.0, turn + 90.0 * float(bar), 0.0), at)


static func print_ink() -> StandardMaterial3D:
	return WorldMats.ink(Color(0.02, 0.02, 0.024))


## The size of the font from which the letters of a print come, in pixels.
const LETTER_SIZE: int = 32


## The flat shapes of some letters as one text, in the pixels of `LETTER_SIZE`. One
## text of many letters needs the time of one letter, so the usual letters come together.
static func _text_arrays(text: String) -> Array:
	var source: TextMesh = TextMesh.new()
	source.font = ThemeDB.fallback_font
	source.font_size = LETTER_SIZE
	source.pixel_size = 1.0
	source.depth = 0.0
	source.curve_step = 1.5
	source.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	source.text = text
	# The arrays come from the text itself, with no way through the graphics card.
	var st: SurfaceTool = SurfaceTool.new()
	st.create_from_arrays(source.get_mesh_arrays())
	st.deindex()
	return st.commit_to_arrays()


## Makes the letters from `!` to `~` from one text with a wide gap after each letter.
## The ink of the text is then one group for each letter, in the order of the letters.
static func _make_letters() -> void:
	var gap: float = ThemeDB.fallback_font.get_char_size(32, LETTER_SIZE).x * 3.0
	var text: String = ""
	for code: int in range(33, 127):
		text += String.chr(code) + "   "
	var arrays: Array = _text_arrays(text)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var places: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	# The left end and the right end of each triangle, from left to right.
	var spans: Array[Vector2] = []
	for index: int in range(0, points.size(), 3):
		spans.append(Vector2(minf(points[index].x, minf(points[index + 1].x, points[index + 2].x)),
				maxf(points[index].x, maxf(points[index + 1].x, points[index + 2].x))))
	var sorted: Array[Vector2] = spans.duplicate()
	sorted.sort()
	# A group ends where the next ink is more than a part of the gap away.
	var borders: PackedFloat32Array = PackedFloat32Array()
	var end: float = -INF
	for span: Vector2 in sorted:
		if span.x > end + gap * 0.4:
			borders.append(span.x - gap * 0.2)
		end = maxf(end, span.y)
	if borders.size() != 127 - 33:
		# The text did not give one group for each letter. Each letter is then made alone.
		return
	var shapes: Array[WorldKit.Points] = []
	for code: int in range(33, 127):
		var shape: WorldKit.Points = WorldKit.Points.new()
		shape.arrays = []
		shape.arrays.resize(Mesh.ARRAY_MAX)
		shape.arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array()
		shape.arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array()
		shape.arrays[Mesh.ARRAY_TANGENT] = PackedFloat32Array()
		shape.arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
		shapes.append(shape)
	# The triangles of one letter follow each other in most cases, so a letter gets them in runs.
	var from: int = 0
	var letter: int = borders.bsearch(spans[0].x, false) - 1
	for index: int in spans.size() + 1:
		var now: int = borders.bsearch(spans[index].x, false) - 1 if index < spans.size() else -1
		if now == letter:
			continue
		# A packed array in an array is a copy, so each one goes back after its change.
		var into: Array = shapes[letter].arrays
		var run_points: PackedVector3Array = into[Mesh.ARRAY_VERTEX]
		run_points.append_array(points.slice(from * 3, index * 3))
		into[Mesh.ARRAY_VERTEX] = run_points
		var run_normals: PackedVector3Array = into[Mesh.ARRAY_NORMAL]
		run_normals.append_array(normals.slice(from * 3, index * 3))
		into[Mesh.ARRAY_NORMAL] = run_normals
		var run_tangents: PackedFloat32Array = into[Mesh.ARRAY_TANGENT]
		run_tangents.append_array(tangents.slice(from * 12, index * 12))
		into[Mesh.ARRAY_TANGENT] = run_tangents
		var run_places: PackedVector2Array = into[Mesh.ARRAY_TEX_UV]
		run_places.append_array(places.slice(from * 3, index * 3))
		into[Mesh.ARRAY_TEX_UV] = run_places
		from = index
		letter = now
	for index: int in shapes.size():
		_keep_letter(33 + index, shapes[index])
	_keep_letter(32, null)


## Keeps one letter: its shape, the way to the next letter, and the left end and the
## right end of its ink. The ink is in the middle of the way to the next letter.
static func _keep_letter(code: int, shape: WorldKit.Points) -> void:
	var wide: float = ThemeDB.fallback_font.get_char_size(code, LETTER_SIZE).x
	var ink: Vector2 = Vector2.ZERO
	if shape != null:
		var points: PackedVector3Array = shape.arrays[Mesh.ARRAY_VERTEX]
		ink = Vector2(points[0].x, points[0].x)
		for point: Vector3 in points:
			ink = Vector2(minf(ink.x, point.x), maxf(ink.y, point.x))
		# The shape comes from a place in a text. Its ink goes to the middle of its own width.
		var move: float = (wide - (ink.y - ink.x)) / 2.0 - ink.x
		shape.arrays[Mesh.ARRAY_VERTEX] = Transform3D(Basis.IDENTITY, Vector3(move, 0.0, 0.0)) * points
		ink += Vector2(move, move)
	_letters[code] = [shape, wide, ink.x, ink.y]


## One letter: see `_keep_letter`. A letter that is not from `!` to `~` is made alone.
static func _letter(code: int) -> Array:
	if _letters.is_empty():
		_make_letters()
	if not _letters.has(code):
		var shape: WorldKit.Points = null
		if not String.chr(code).strip_edges().is_empty():
			shape = WorldKit.Points.new()
			shape.arrays = _text_arrays(String.chr(code))
		_keep_letter(code, shape)
	return _letters[code]


## The shape of a text with letters that are one meter high, flat in the plane of X and
## Z. The letters look to +Y, and a person reads them along +X. The middle of the text,
## and of its capital letters, is at the origin.
static func _text_shape(text: String) -> ArrayMesh:
	if not _texts.has(text):
		if _capital.is_zero_approx():
			var capital: AABB = AABB()
			var points: PackedVector3Array = (_letter("H".unicode_at(0))[0] as WorldKit.Points).arrays[Mesh.ARRAY_VERTEX]
			for index: int in points.size():
				capital = AABB(points[index], Vector3.ZERO) if index == 0 else capital.expand(points[index])
			_capital = Vector2(capital.get_center().y, capital.size.y)
		# The middle of the ink of the text goes to the origin.
		var ink: Vector2 = Vector2(INF, -INF)
		var wide: float = 0.0
		for index: int in text.length():
			var letter: Array = _letter(text.unicode_at(index))
			if letter[0] != null:
				ink = Vector2(minf(ink.x, wide + (letter[2] as float)), maxf(ink.y, wide + (letter[3] as float)))
			wide += letter[1]
		# The text lies down, and it gets the height of one meter.
		var lie: Basis = Basis(Vector3.RIGHT, -PI / 2.0).scaled(Vector3.ONE / _capital.y)
		var flat: SurfaceTool = SurfaceTool.new()
		flat.begin(Mesh.PRIMITIVE_TRIANGLES)
		var at: float = -(ink.x + ink.y) / 2.0 if ink.x <= ink.y else 0.0
		for index: int in text.length():
			var letter: Array = _letter(text.unicode_at(index))
			if letter[0] != null:
				flat.append_from(letter[0], 0, Transform3D(lie, Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(at, -_capital.x, 0.0)))
			at += letter[1]
		if _texts.size() > 200:
			_texts.clear()
		_texts[text] = WorldKit.finish(flat, false)
	return _texts[text]


## A print on a part: a text of flat ink. Its middle is at `at`, a person reads it along
## the X axis of `at`, and it looks to the Y axis of `at`. `high` is the height of a
## capital letter. The print is a part of the shape, so a part in a PC keeps it.
static func add_print(out: WorldBatch, text: String, at: Transform3D, high: float, ink: Material = null) -> void:
	_count("print")
	out.add(_text_shape(text), print_ink() if ink == null else ink, at * Transform3D(Basis.from_scale(Vector3(high, high, high)), Vector3.ZERO))


## The turn of a thing that lies on a face that looks to +Z: a person reads a print
## along +X with its top at +Y, and the axis of a screw or of a plug is +Z.
const ON_FACE: Basis = Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(0.0, -1.0, 0.0))


## The pale plastic of a plug or of a clip. It is not white in the light of a lamp.
static func bone() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.3, 0.285, 0.24), 0.55, 0.0, 30.0, 0.1, 20.0)


## The second color of the slots of a board, so that a person can count the slots.
static func slot_gray() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.15, 0.155, 0.165), 0.55, 0.0, 30.0, 0.1, 20.0)


## The paper of a label that the maker of a part puts on it. It is gray, so that a
## lamp does not make it white.
static func label() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.17, 0.17, 0.16), 0.8, 0.0, 8.0, 0.15, 30.0)


## The pale print on a board.
static func silk() -> StandardMaterial3D:
	return WorldMats.ink(Color(0.55, 0.56, 0.53))


## A field of holes for pins, or of pins, in gold.
static func pins() -> StandardMaterial3D:
	return WorldMats.holes(Color(0.5, 0.38, 0.16), 0.0013, 0.4, 0.7)


## The wire of a guard above a fan. It is not bright, so that a lamp does not make it white.
static func wire() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.26, 0.27, 0.29), 0.42, 0.8, 16.0, 0.08, 20.0)


## The dark metal of the cover of a stick of memory.
static func spreader() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.07, 0.07, 0.075), 0.36, 0.85, 30.0, 0.2, 30.0)


## A plug for the power, with a place for each pin: `columns` by `rows` cells in a body.
## Its base is at `at`, its open side looks to the Y axis of `at`, and the columns go
## along X. A plug that is far from the eye is a plain body.
static func add_plug(batch: WorldBatch, at: Transform3D, columns: int, rows: int, body: Material, is_near: bool = true) -> void:
	_count("plug")
	var cell: float = 0.0042
	var size: Vector3 = Vector3(float(columns) * cell + 0.0016, 0.013, float(rows) * cell + 0.0016)
	if not is_near:
		batch.box(size, body, Vector3(0.0, size.y / 2.0, 0.0), 0.0008, Vector3.ZERO, at)
		return
	var deep: float = 0.004
	batch.box(Vector3(size.x, size.y - deep, size.z), body, Vector3(0.0, (size.y - deep) / 2.0, 0.0), 0.0005, Vector3.ZERO, at)
	# The walls between the cells, and one pin in each cell.
	batch.add(WorldKit.box_row(Vector3(0.0008, deep, size.z), columns + 1, Vector3(cell, 0.0, 0.0)), body,
			at * Transform3D(Basis.IDENTITY, Vector3(-float(columns) * cell / 2.0, size.y - deep / 2.0, 0.0)))
	batch.add(WorldKit.box_row(Vector3(size.x, deep, 0.0008), rows + 1, Vector3(0.0, 0.0, cell)), body,
			at * Transform3D(Basis.IDENTITY, Vector3(0.0, size.y - deep / 2.0, -float(rows) * cell / 2.0)))
	for row: int in rows:
		batch.add(WorldKit.box_row(Vector3(0.001, 0.003, 0.001), columns, Vector3(cell, 0.0, 0.0)), gold(),
				at * Transform3D(Basis.IDENTITY, Vector3(-float(columns - 1) * cell / 2.0, size.y - deep + 0.0015, (float(row) - float(rows - 1) / 2.0) * cell)))
	# The catch that holds the plug of the cable.
	batch.box(Vector3(0.004, 0.006, 0.0012), body, Vector3(0.0, size.y - 0.004, size.z / 2.0 + 0.0006), 0.0003, Vector3.ZERO, at)


## A row of pins in a low body, for thin wires. `at` is its middle on the board.
static func add_header(batch: WorldBatch, at: Vector3, count: int) -> void:
	batch.box(Vector3(float(count) * 0.00254 + 0.001, 0.0056, 0.0025), plastic(), at + Vector3(0.0, 0.0, 0.00125), 0.0003)
	for row: int in 2:
		batch.add(WorldKit.box_row(Vector3(0.0006, 0.0006, 0.006), count, Vector3(0.00254, 0.0, 0.0)), gold(),
				Transform3D(Basis.IDENTITY, at + Vector3(-float(count - 1) * 0.00127, (float(row) - 0.5) * 0.00254, 0.0055)))


## A cooler for a chip: a base, and plates with a cut between each two of them. `at`
## is its middle and `size` its full size. The plates follow each other along `axis`:
## 0 is X, and 1 is Y. A cooler that is near has one cut across its plates too.
static func add_sink(batch: WorldBatch, at: Vector3, size: Vector3, count: int, axis: int, is_near: bool = true) -> void:
	_count("sink")
	batch.box(Vector3(size.x, size.y, size.z * 0.3), gray(), at - Vector3(0.0, 0.0, size.z * 0.35), 0.001)
	var across: int = 1 - axis
	var pitch: float = size[axis] / float(count)
	var parts: int = 2 if is_near else 1
	var cut: float = 0.0025 if is_near else 0.0
	var plate: Vector3 = size
	plate[axis] = pitch * 0.5
	plate[across] = (size[across] - cut) / float(parts)
	plate.z = size.z * 0.7
	var step: Vector3 = Vector3.ZERO
	step[axis] = pitch
	for part: int in parts:
		var first: Vector3 = at + Vector3(0.0, 0.0, size.z * 0.15)
		first[axis] -= size[axis] / 2.0 - pitch / 2.0
		first[across] += (float(part) - float(parts - 1) / 2.0) * (plate[across] + cut)
		batch.add(WorldKit.box_row(plate, count, step, 0.0005), gray(), Transform3D(Basis.IDENTITY, first))


# ------------------------------------------------------------------- the case

## The case of a PC: panels of steel with folded edges at the open side, slats for the
## air in the rear and in the cover of the power supply, thumb screws for the side
## panel, and feet of rubber. A case that is far from the eye has plain panels.
static func add_case(batch: WorldBatch, pc: PcModel, is_near: bool = true) -> void:
	var d: float = pc.depth
	var h: float = pc.height
	var w: float = pc.width
	var y0: float = PcModel.Y0
	var t: float = PcModel.T
	var mid: float = y0 + h / 2.0
	batch.box(Vector3(d, t, w), steel(), Vector3(0.0, y0 + t / 2.0, 0.0), 0.001)
	batch.box(Vector3(d, t, w), steel(), Vector3(0.0, y0 + h - t / 2.0, 0.0), 0.0015)
	batch.box(Vector3(d, h, t), steel(), Vector3(0.0, mid, -w / 2.0 + t / 2.0), 0.0015)
	# The rear. A case that is near has an opening with slats in front of its fan.
	var fan: Vector3 = pc.rear_fan()
	var rear: float = -d / 2.0 + t / 2.0
	if is_near:
		var side: float = 0.112
		var low: float = fan.y - side / 2.0
		var high: float = fan.y + side / 2.0
		batch.box(Vector3(t, low - y0, w), steel(), Vector3(rear, (y0 + low) / 2.0, 0.0), 0.001)
		batch.box(Vector3(t, y0 + h - high, w), steel(), Vector3(rear, (high + y0 + h) / 2.0, 0.0), 0.001)
		for end: float in [-1.0, 1.0]:
			var edge: float = end * w / 2.0
			var inner: float = fan.z + end * side / 2.0
			batch.box(Vector3(t, side, absf(edge - inner)), steel(), Vector3(rear, fan.y, (edge + inner) / 2.0), 0.0)
		batch.add(WorldKit.box_row(Vector3(t * 0.6, side, 0.0028), 9, Vector3(0.0, 0.0, side / 9.0), 0.0006), steel(),
				Transform3D(Basis.IDENTITY, Vector3(rear, fan.y, fan.z - side / 2.0 + side / 18.0)))
	else:
		batch.box(Vector3(t, h, w), steel(), Vector3(rear, mid, 0.0), 0.001)
	# The front: a frame with a sheet of fine mesh.
	batch.box(Vector3(0.024, h, w), plastic(), Vector3(d / 2.0 - 0.012, mid, 0.0), 0.004)
	batch.box(Vector3(0.003, h - 0.03, w - 0.03), mesh_sheet(), Vector3(d / 2.0 + 0.0008, mid, 0.0), 0.001)
	# The folded edge of the open side: a lip, and its return to the inner side.
	for y: float in [y0 + 0.005, y0 + h - 0.005]:
		batch.box(Vector3(d - 0.02, 0.01, 0.006), steel(), Vector3(-0.008, y, w / 2.0 - 0.003), 0.001)
		if is_near:
			batch.box(Vector3(d - 0.03, 0.002, 0.012), steel(), Vector3(-0.008, y + signf(mid - y) * 0.006, w / 2.0 - 0.009), 0.0006)
	batch.box(Vector3(0.01, h, 0.006), steel(), Vector3(-d / 2.0 + 0.005, mid, w / 2.0 - 0.003), 0.001)
	if is_near:
		batch.box(Vector3(0.002, h - 0.02, 0.012), steel(), Vector3(-d / 2.0 + 0.011, mid, w / 2.0 - 0.009), 0.0006)
		batch.box(Vector3(0.002, h - 0.02, 0.012), steel(), Vector3(d / 2.0 - 0.025, mid, w / 2.0 - 0.009), 0.0006)
	# The plate that holds the board, with two rubber rings for the cables.
	var tray: float = pc.tray_z()
	batch.box(Vector3(d - 0.03, h - 0.012, 0.002), zinc(), Vector3(-0.003, mid, tray), 0.0005)
	# The two places for the drives: a frame of bright metal on the plate, at each place.
	for drive: int in 2:
		var bay: Vector3 = pc.slot_center("storage", drive)
		for end: float in [-0.037, 0.037]:
			batch.box(Vector3(0.003, 0.1, 0.004), alu(), Vector3(bay.x + end, bay.y, tray + 0.003), 0.0005)
		batch.box(Vector3(0.074, 0.003, 0.004), alu(), Vector3(bay.x, bay.y - 0.051, tray + 0.003), 0.0005)
	for y: float in [y0 + h - 0.1, y0 + h - 0.23]:
		batch.box(Vector3(0.024, 0.075, 0.004), rubber(), Vector3(d / 2.0 - 0.115, y, tray + 0.002), 0.002)
		if is_near:
			# The slit of the ring, through which the cables go.
			batch.box(Vector3(0.003, 0.062, 0.0006), soot(), Vector3(d / 2.0 - 0.115, y, tray + 0.0041), 0.0)
	# The cover of the power supply, with a sheet of mesh and dust on it.
	# The cover is open at the side, behind the cage of the drives, so that the supply shows.
	var cover: float = pc.floor_y() - y0 - t
	batch.box(Vector3(d - 0.03, 0.003, w - 0.03), steel(), Vector3(-0.003, pc.floor_y() - 0.0015, 0.004), 0.001)
	# The floor of the place for the power supply is bright metal, so that the empty place shows.
	batch.box(Vector3(0.17, 0.002, w - 0.04), zinc(), Vector3(-d / 2.0 + 0.1, y0 + t + 0.001, 0.0), 0.0005)
	if is_near:
		# The block at the front has slats for the air in the side that a person sees.
		batch.box(Vector3(0.15, cover, w - 0.036), steel(), Vector3(d / 2.0 - 0.1, y0 + t + cover / 2.0, 0.001), 0.003)
		var slats: int = int((cover - 0.03) / 0.011)
		batch.add(WorldKit.box_row(Vector3(0.118, 0.006, 0.004), slats, Vector3(0.0, 0.011, 0.0), 0.001), steel(),
				Transform3D(Basis.IDENTITY, Vector3(d / 2.0 - 0.1, y0 + t + cover / 2.0 - float(slats - 1) * 0.0055, w / 2.0 - 0.013)))
		for end: float in [-1.0, 1.0]:
			batch.box(Vector3(0.012, cover - 0.012, 0.004), steel(), Vector3(d / 2.0 - 0.1 + end * 0.066, y0 + t + cover / 2.0, w / 2.0 - 0.013), 0.001)
	else:
		batch.box(Vector3(0.15, cover, w - 0.03), steel(), Vector3(d / 2.0 - 0.1, y0 + t + cover / 2.0, 0.004), 0.003)
	batch.box(Vector3(0.16, 0.0015, 0.09), mesh_sheet(), Vector3(-0.07, pc.floor_y() + 0.0005, 0.02), 0.0005)
	batch.box(Vector3(d - 0.04, 0.0005, w - 0.04), WorldMats.dust(), Vector3(-0.01, pc.floor_y() + 0.0015, 0.004), 0.0)
	# The top: a filter, the button in its ring, the ports, and dust.
	batch.box(Vector3(d * 0.65, 0.0016, w * 0.7), mesh_sheet(), Vector3(-0.03, y0 + h + 0.0004, 0.0), 0.0006)
	batch.rod(0.011, 0.0016, plastic(), Vector3(d / 2.0 - 0.04, y0 + h + 0.0008, w * 0.28), Vector3.ZERO, 20)
	batch.rod(0.009, 0.003, gray(), Vector3(d / 2.0 - 0.04, y0 + h + 0.0012, w * 0.28), Vector3.ZERO, 20)
	for port: int in 2:
		batch.box(Vector3(0.007, 0.0012, 0.014), WorldMats.paint(Color(0.02, 0.05, 0.2), 0.4),
				Vector3(d / 2.0 - 0.04, y0 + h + 0.0004, 0.02 - float(port) * 0.024), 0.0003)
	batch.box(Vector3(d - 0.01, 0.0005, w - 0.01), WorldMats.dust(), Vector3(0.0, y0 + h + 0.0013, 0.0), 0.0)
	# The feet: a ring of plastic with a pad of rubber below it.
	var foot: PackedVector2Array = PackedVector2Array([Vector2(0.0, -0.007), Vector2(0.013, -0.007), Vector2(0.0155, -0.0045), Vector2(0.016, 0.0), Vector2(0.016, 0.004)])
	for x: float in [-d / 2.0 + 0.05, d / 2.0 - 0.05]:
		for z: float in [-w / 2.0 + 0.035, w / 2.0 - 0.035]:
			if is_near:
				batch.add(WorldKit.lathe(foot, 20), rubber(), Transform3D(Basis.IDENTITY, Vector3(x, 0.007, z)))
				batch.rod(0.018, 0.003, plastic(), Vector3(x, 0.0125, z), Vector3.ZERO, 20)
			else:
				batch.rod(0.016, 0.012, rubber(), Vector3(x, 0.007, z), Vector3.ZERO, 14)
	# The thumb screws of the side panel, at the rear of the open side.
	var knob: PackedVector2Array = PackedVector2Array([Vector2(0.0025, 0.0), Vector2(0.0025, 0.002), Vector2(0.006, 0.002), Vector2(0.006, 0.0036),
			Vector2(0.0054, 0.004), Vector2(0.006, 0.0044), Vector2(0.006, 0.006), Vector2(0.0054, 0.0064), Vector2(0.006, 0.0068), Vector2(0.006, 0.0082),
			Vector2(0.005, 0.009), Vector2(0.0, 0.009)])
	for y: float in [y0 + 0.02, y0 + h - 0.02]:
		_count("thumb_screw")
		if is_near:
			# The axis of the knob looks to the rear.
			batch.add(WorldKit.lathe(knob, 16), bright(), Transform3D(Basis(Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, -1.0, 0.0)),
					Vector3(-d / 2.0, y, w / 2.0 - 0.012)))
		else:
			batch.rod(0.005, 0.008, bright(), Vector3(-d / 2.0 - 0.004, y, w / 2.0 - 0.012), Vector3(0.0, 0.0, 90.0), 8)
		batch.rod(0.004, 0.002, gray(), Vector3(d / 2.0 - 0.04, y, w / 2.0 - 0.0005), Vector3(90.0, 0.0, 0.0), 10)
	# The fan at the rear.
	add_fan(batch, WorldBatch.place(fan, Vector3(0.0, 90.0, 0.0)), 0.12, is_near)
	if not is_near:
		batch.add(WorldKit.fan_blades(7, 0.019, 0.0545, 0.006), blade(), WorldBatch.place(fan, Vector3(0.0, 90.0, 25.0)))


## One fan with its frame, its hub, and its arms. Its axis is Z. A fan that is near
## has thick blades too, and `text` is print on its hub. A scene that turns the blades
## adds blades of its own to a fan that is far.
static func add_fan(batch: WorldBatch, at: Transform3D, side: float, is_near: bool = false, text: String = "") -> void:
	_count("fan")
	batch.add(WorldKit.fan_frame(side, 0.025, side * 0.47), plastic(), at)
	batch.rod(side * 0.17, 0.02, plastic(), Vector3.ZERO, Vector3(90.0, 0.0, 0.0), 20, at)
	batch.rod(side * 0.13, 0.0006, brushed(), Vector3(0.0, 0.0, 0.0102), Vector3(90.0, 0.0, 0.0), 20, at)
	for arm: int in 4:
		var angle: float = TAU * float(arm) / 4.0 + 0.5
		batch.box(Vector3(side * 0.5, 0.004, 0.003), plastic(),
				Vector3(side * 0.25, 0.0, -0.011).rotated(Vector3.BACK, angle), 0.001, Vector3(0.0, 0.0, rad_to_deg(angle)), at)
	if not is_near:
		return
	# The blades turn around Z: the Y of the rotor is the Z of the fan.
	batch.add(WorldKit.rotor(9, side * 0.17, side * 0.455, 0.012), card_blade(), at * Transform3D(ON_FACE, Vector3.ZERO))
	if not text.is_empty():
		add_print(batch, text, at * Transform3D(ON_FACE, Vector3(0.0, 0.0, 0.0106)), side * 0.034)


# ------------------------------------------------------------------- the board

## A board. The data gives its size, its memory slots, and its card slots. Each slot has
## a groove for its part and a catch, the plugs have a place for each pin, and the form
## and the number of the memory slots are print on the board.
static func add_board(batch: WorldBatch, pc: PcModel, board: Part, is_near: bool = true) -> void:
	var size: Vector2 = PartSizes.size_mm(board, PartSizes.View.FREE)
	batch.box(Vector3(size.x / 1000.0, size.y / 1000.0, 0.0016), WorldMats.board(size / 1000.0),
			pc.from_board(size.x / 2.0, size.y / 2.0, -0.0008), 0.0003)
	var socket: Vector2 = PartSizes.socket(board)
	# The cover of the ports at the rear: a body with a step, and a line of metal.
	batch.box(Vector3(0.046, 0.15, 0.028), plastic(), pc.from_board(23.0, 78.0, 0.014), 0.004)
	batch.box(Vector3(0.03, 0.142, 0.009), plastic(), pc.from_board(17.0, 78.0, 0.0315), 0.003)
	batch.box(Vector3(0.004, 0.11, 0.002), brushed(), pc.from_board(39.0, 78.0, 0.0285), 0.0005)
	# The two coolers of the power stage.
	add_sink(batch, pc.from_board(58.0, socket.y + 4.0, 0.013), Vector3(0.018, 0.075, 0.026), 14, 1, is_near)
	add_sink(batch, pc.from_board(socket.x + 5.0, 24.0, 0.011), Vector3(0.07, 0.016, 0.022), 16, 0, is_near)
	# The socket: a frame of metal, a body with a hole for each pin, a lever, and the two
	# bars that hold the clip of a cooler.
	batch.box(Vector3(0.056, 0.056, 0.0024), zinc(), pc.from_board(socket.x, socket.y, 0.0012), 0.001)
	batch.box(Vector3(0.044, 0.044, 0.0036), bone(), pc.from_board(socket.x, socket.y, 0.0018), 0.001)
	for end: float in [-1.0, 1.0]:
		batch.box(Vector3(0.062, 0.008, 0.008), plastic(), pc.from_board(socket.x, socket.y + end * 34.0, 0.004), 0.001)
	if is_near:
		batch.box(Vector3(0.038, 0.038, 0.0003), pins(), pc.from_board(socket.x, socket.y, 0.00375), 0.0)
		batch.box(Vector3(0.0018, 0.05, 0.0018), bright(), pc.from_board(socket.x + 25.0, socket.y + 2.0, 0.0034), 0.0006)
		batch.box(Vector3(0.006, 0.0018, 0.0018), bright(), pc.from_board(socket.x + 28.0, socket.y + 27.0, 0.0034), 0.0006)
	# The slots of the memory. They have two colors in turn, and a pale catch at each
	# end, so that a person finds them at once, and counts them.
	for slot: int in PartSizes.memory_count(board):
		_count("memory_slot")
		var place: Rect2 = PartSizes.memory_slot(board, slot)
		var middle: Vector2 = place.get_center()
		var tone: StandardMaterial3D = plastic() if slot % 2 == 0 else slot_gray()
		var long: float = place.size.y / 1000.0 + 0.008
		if is_near:
			# Two walls with a groove for the stick between them.
			for side: float in [-1.0, 1.0]:
				batch.box(Vector3(0.0022, long, 0.009), tone, pc.from_board(middle.x + side * 2.15, middle.y, 0.0045), 0.0005)
			batch.box(Vector3(0.0022, long, 0.004), soot(), pc.from_board(middle.x, middle.y, 0.002), 0.0)
		else:
			batch.box(Vector3(0.0065, long, 0.009), tone, pc.from_board(middle.x, middle.y, 0.0045), 0.0008)
		for end: float in [-1.0, 1.0]:
			batch.box(Vector3(0.0075, 0.006, 0.012), bone(), pc.from_board(middle.x, middle.y + end * (place.size.y / 2.0 + 5.0), 0.006), 0.001)
	# The slots of the cards, each with a groove and a catch at its end.
	for slot: int in PartSizes.card_count(board):
		_count("card_slot")
		var bar: Rect2 = PartSizes.card_slot_bar(board, slot)
		var middle: Vector2 = bar.get_center()
		if is_near:
			for side: float in [-1.0, 1.0]:
				batch.box(Vector3(bar.size.x / 1000.0, 0.0016, 0.011), plastic(), pc.from_board(middle.x, middle.y + side * 2.95, 0.0055), 0.0004)
				batch.box(Vector3(0.0016, bar.size.y / 1000.0, 0.011), plastic(), pc.from_board(middle.x + side * (bar.size.x / 2.0 - 0.8), middle.y, 0.0055), 0.0004)
			batch.box(Vector3(bar.size.x / 1000.0 - 0.002, 0.0043, 0.004), soot(), pc.from_board(middle.x, middle.y, 0.002), 0.0)
		else:
			batch.box(Vector3(bar.size.x / 1000.0, bar.size.y / 1000.0, 0.011), plastic(), pc.from_board(middle.x, middle.y, 0.0055), 0.0008)
		batch.box(Vector3(0.007, 0.0085, 0.013), bone(), pc.from_board(bar.end.x + 3.5, middle.y, 0.0065), 0.001)
	# The plugs of the power: 24 places for the board, and 8 for the processor.
	add_plug(batch, Transform3D(Basis(Vector3(0.0, -1.0, 0.0), Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0)),
			pc.from_board(size.x - 8.0, socket.y + 12.0)), 12, 2, bone(), is_near)
	add_plug(batch, Transform3D(ON_FACE, pc.from_board(45.0, 7.0)), 4, 2, bone(), is_near)
	# The cooler of the chipset, with cuts in its top.
	var chip: Vector3 = pc.from_board(size.x - 62.0, size.y - 62.0)
	var turn: Basis = Basis(Vector3.BACK, deg_to_rad(12.0))
	batch.box(Vector3(0.05, 0.046, 0.005), gray(), chip + Vector3(0.0, 0.0, 0.0025), 0.0012, Vector3(0.0, 0.0, 12.0))
	if is_near:
		batch.add(WorldKit.box_row(Vector3(0.046, 0.0026, 0.0022), 8, Vector3(0.0, 0.0052, 0.0), 0.0005), gray(),
				Transform3D(turn, chip + Vector3(0.0, 0.0, 0.006)) * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.0182, 0.0)))
	else:
		batch.box(Vector3(0.05, 0.046, 0.002), gray(), chip + Vector3(0.0, 0.0, 0.006), 0.0008, Vector3(0.0, 0.0, 12.0))
	# The battery in its holder, the ports of the drives, and the small parts.
	batch.rod(0.0115, 0.0024, plastic(), pc.from_board(150.0, size.y - 95.0, 0.0012), Vector3(90.0, 0.0, 0.0), 16)
	batch.rod(0.01, 0.003, alu(), pc.from_board(150.0, size.y - 95.0, 0.0036), Vector3(90.0, 0.0, 0.0), 16)
	for port: int in 3:
		batch.box(Vector3(0.012, 0.016, 0.007), plastic(), pc.from_board(size.x - 8.0, size.y - 100.0 + float(port) * 21.0, 0.0035), 0.0008)
		if is_near:
			batch.box(Vector3(0.0012, 0.011, 0.0016), bone(), pc.from_board(size.x - 1.6, size.y - 100.0 + float(port) * 21.0, 0.0035), 0.0)
	var can: StandardMaterial3D = WorldMats.paint(Color(0.05, 0.05, 0.055), 0.3, 0.6)
	for spot: Vector2 in [Vector2(-35.0, -30.0), Vector2(-35.0, -12.0), Vector2(-35.0, 6.0), Vector2(-35.0, 24.0),
			Vector2(-20.0, -43.0), Vector2(0.0, -44.0), Vector2(20.0, -43.0), Vector2(52.0, -60.0), Vector2(-50.0, 70.0)]:
		batch.rod(0.004, 0.01, can, pc.from_board(socket.x + spot.x, socket.y + spot.y, 0.005), Vector3(90.0, 0.0, 0.0), 12 if is_near else 8)
		batch.rod(0.0036, 0.0004, alu(), pc.from_board(socket.x + spot.x, socket.y + spot.y, 0.0102), Vector3(90.0, 0.0, 0.0), 12 if is_near else 8)
	if not is_near:
		return
	# The pins for the wires of the front, of the ports, and of a fan.
	add_header(batch, pc.from_board(size.x - 26.0, size.y - 12.0), 9)
	add_header(batch, pc.from_board(62.0, size.y - 6.0), 5)
	add_header(batch, pc.from_board(112.0, size.y - 6.0), 5)
	add_header(batch, pc.from_board(socket.x + 44.0, 8.0), 2)
	# Two rows of small parts below the socket, and two chips.
	for row: int in 2:
		batch.add(WorldKit.box_row(Vector3(0.002, 0.0012, 0.0008), 12, Vector3(0.0045, 0.0, 0.0)), plastic(),
				Transform3D(Basis.IDENTITY, pc.from_board(socket.x - 25.0, socket.y + 42.0 + float(row) * 5.0, 0.0004)))
	for spot: Vector2 in [Vector2(56.0, 140.0), Vector2(size.x - 60.0, 150.0)]:
		batch.box(Vector3(0.009, 0.009, 0.0012), plastic(), pc.from_board(spot.x, spot.y, 0.0006), 0.0002)
	add_print(batch, label_text(board), Transform3D(ON_FACE, pc.from_board(74.0, size.y - 24.0, 0.00012)), 0.0058, silk())


## A processor with no cooler: the lid shows. The lid has a step, and its cores and its
## year are print on it. It has also one small dot for each year after 2015, and one
## short line for each two cores. Gold contacts are along its edges, and a field of
## pins is below it.
static func add_cpu(batch: WorldBatch, pc: PcModel, board: Part, cpu: Part = null, is_near: bool = true) -> void:
	var at: Vector3 = pc.slot_center("cpu") if board != null else Vector3.ZERO
	# The chip lies on the socket, 4 mm above the board.
	var low: Vector3 = Vector3(at.x, at.y, at.z - 0.0158)
	batch.box(Vector3(0.04, 0.04, 0.0014), WorldMats.board(Vector2(0.04, 0.04)), low + Vector3(0.0, 0.0, 0.0007), 0.0003)
	batch.box(Vector3(0.036, 0.036, 0.0008), alu(), low + Vector3(0.0, 0.0, 0.0018), 0.0003)
	batch.box(Vector3(0.031, 0.031, 0.0024), brushed(), low + Vector3(0.0, 0.0, 0.0034), 0.0009)
	var top: Vector3 = low + Vector3(0.0, 0.0, 0.0046)
	# The mark of the first pin, at one corner.
	batch.box(Vector3(0.0028, 0.0028, 0.0002), gold(), low + Vector3(-0.0172, 0.0172, 0.0015), 0.0, Vector3(0.0, 0.0, 45.0))
	var year: int = cpu.launch.left(4).to_int() if cpu != null else 2016
	for dot: int in clampi(year - 2015, 1, 8):
		_count("cpu_dot")
		batch.rod(0.0008, 0.0003, soot(), top + Vector3(-0.0105 + float(dot) * 0.003, -0.0122, 0.00005), Vector3(90.0, 0.0, 0.0), 8)
	@warning_ignore("integer_division")
	var lines: int = clampi(int(cpu.num("cores")) / 2 if cpu != null else 2, 1, 8)
	for line: int in lines:
		_count("cpu_line")
		batch.box(Vector3(0.0026, 0.0007, 0.0002), soot(), top + Vector3(-0.0119 + float(line) * 0.0034, 0.0122, 0.00005), 0.0)
	if not is_near:
		return
	for side: int in 4:
		batch.add(WorldKit.box_row(Vector3(0.0007, 0.0012, 0.0002), 22, Vector3(0.0015, 0.0, 0.0)), gold(),
				Transform3D(Basis(Vector3.BACK, PI / 2.0 * float(side)), low + Vector3(0.0, 0.0, 0.0015)) * Transform3D(Basis.IDENTITY, Vector3(-0.01575, 0.019, 0.0)))
	batch.box(Vector3(0.036, 0.036, 0.0005), pins(), low - Vector3(0.0, 0.0, 0.00025), 0.0)
	if cpu != null:
		add_print(batch, "%d cores" % int(cpu.num("cores")), Transform3D(ON_FACE, top + Vector3(0.0, 0.0038, 0.00012)), 0.0042)
		add_print(batch, cpu.launch.left(4), Transform3D(ON_FACE, top + Vector3(0.0, -0.0048, 0.00012)), 0.0042)


## A cooler of a processor. A high one is a tower: plates with a bent edge on copper
## pipes that end in caps, and a fan that looks to the front of the case. A low one is
## a round block of plates below a fan. A clip of steel holds it on the board, and its
## height is print on the hub of its fan.
static func add_cooler(batch: WorldBatch, pc: PcModel, board: Part, cooler: Part, is_near: bool = true) -> void:
	var socket: Vector3 = pc.slot_center("cpu") if board != null else Vector3(0.0, 0.0, 0.02)
	var zb: float = socket.z - 0.02
	var full: float = clampf(cooler.num("height_mm"), 40.0, 190.0) / 1000.0
	var text: String = "%d mm" % int(cooler.num("height_mm")) if is_near else ""
	# The base of copper, a plate, and the clip: a bar with a hook at each end.
	batch.box(Vector3(0.042, 0.042, 0.011), copper(), Vector3(socket.x, socket.y, zb + 0.0145), 0.0015)
	batch.box(Vector3(0.046, 0.046, 0.003), alu(), Vector3(socket.x, socket.y, zb + 0.0215), 0.001)
	batch.box(Vector3(0.008, 0.082, 0.0016), bright(), Vector3(socket.x, socket.y, zb + 0.0238), 0.0004)
	for end: float in [-1.0, 1.0]:
		batch.box(Vector3(0.008, 0.0016, 0.016), bright(), Vector3(socket.x, socket.y + end * 0.0402, zb + 0.0166), 0.0004)
		batch.box(Vector3(0.008, 0.005, 0.0016), bright(), Vector3(socket.x, socket.y + end * 0.0385, zb + 0.0094), 0.0004)
	if full < 0.1:
		# A low cooler: a round block of plates, and a fan that looks out of the case.
		for ring: int in 10:
			batch.rod(0.044, 0.0012, alu(), Vector3(socket.x, socket.y, zb + 0.026 + float(ring) * maxf(full - 0.054, 0.004) / 10.0),
					Vector3(90.0, 0.0, 0.0), 24)
		add_fan(batch, WorldBatch.place(Vector3(socket.x, socket.y, zb + full - 0.0125)), 0.095, is_near, text)
		return
	# The pipes go up through the plates, and each one ends in a cap above the top plate.
	var cap: PackedVector2Array = PackedVector2Array([Vector2(0.0036, 0.0), Vector2(0.0036, 0.0012), Vector2(0.0028, 0.0022), Vector2(0.0014, 0.0027), Vector2(0.0, 0.0028)])
	for x: float in [-0.014, 0.014]:
		for y: float in [-0.03, -0.012, 0.012, 0.03]:
			batch.rod(0.003, full - 0.02, copper(), Vector3(socket.x + x, socket.y + y, zb + 0.022 + (full - 0.02) / 2.0),
					Vector3(90.0, 0.0, 0.0), 10 if is_near else 6)
			if is_near:
				batch.add(WorldKit.lathe(cap, 12), copper(), Transform3D(ON_FACE, Vector3(socket.x + x, socket.y + y, zb + full + 0.0014)))
	# The plates. Each one has a bent edge at its two short sides, which closes the gap to the next one.
	var gap: float = 0.003 if is_near else 0.006
	var count: int = int((full - 0.045) / gap)
	batch.add(WorldKit.box_row(Vector3(0.05, 0.116, 0.0007 if is_near else 0.0018), count, Vector3(0.0, 0.0, gap)), fin(),
			Transform3D(Basis.IDENTITY, Vector3(socket.x, socket.y, zb + 0.042)))
	if is_near:
		for end: float in [-1.0, 1.0]:
			batch.add(WorldKit.box_row(Vector3(0.05, 0.0006, gap * 0.55), count - 1, Vector3(0.0, 0.0, gap)), fin(),
					Transform3D(Basis.IDENTITY, Vector3(socket.x, socket.y + end * 0.0577, zb + 0.042 + gap * 0.28)))
	batch.box(Vector3(0.052, 0.118, 0.002), gray(), Vector3(socket.x, socket.y, zb + full + 0.0005), 0.0008)
	if is_near:
		add_print(batch, text, Transform3D(ON_FACE, Vector3(socket.x, socket.y, zb + full + 0.00165)), 0.0038, silk())
	add_fan(batch, WorldBatch.place(Vector3(socket.x + 0.039, socket.y, zb + full - 0.06), Vector3(0.0, 90.0, 0.0)), 0.12, is_near, text)
	var wire: StandardMaterial3D = WorldMats.paint(Color(0.6, 0.6, 0.62), 0.3, 1.0)
	for y: float in [-0.056, 0.056]:
		batch.add(WorldKit.tube(PackedVector3Array([
			Vector3(socket.x + 0.05, socket.y + y, zb + full - 0.11), Vector3(socket.x, socket.y + y * 1.06, zb + full - 0.09),
			Vector3(socket.x, socket.y + y * 1.06, zb + full - 0.03), Vector3(socket.x + 0.05, socket.y + y, zb + full - 0.01),
		]), 0.0008, 3, 0.03), wire)


## The sticks of all kits, in the slots that a person fills first. A stick has a row
## of chips on each side, a rail with teeth on its top, and a plate of metal with the
## size of the stick as print. A free stick shows its gold contacts.
static func add_memory(batch: WorldBatch, pc: PcModel, board: Part, kits: Array[Part], is_near: bool = true) -> void:
	var texts: PackedStringArray = PackedStringArray()
	for kit: Part in kits:
		for stick: int in PartSizes.stick_count(kit):
			@warning_ignore("integer_division")
			texts.append("%d GB" % (int(kit.num("size_gb")) / PartSizes.stick_count(kit)))
	var places: PackedInt32Array = PartSizes.memory_places(board, texts.size()) if board != null else PackedInt32Array(range(texts.size()))
	var long: float = PartSizes.STICK_EDGE.y / 1000.0
	for index: int in places.size():
		_count("stick")
		# The sticks of a free kit lie at the side of each other.
		var at: Vector3 = Vector3(0.0, 0.0, float(index) * 0.037)
		if board != null:
			var place: Rect2 = PartSizes.memory_slot(board, places[index])
			at = pc.from_board(place.get_center().x, place.get_center().y)
		batch.box(Vector3(0.0012, long, 0.03), WorldMats.board(Vector2(0.03, long)), at + Vector3(0.0, 0.0, 0.02), 0.0003)
		batch.box(Vector3(0.0062, long - 0.002, 0.0065), spreader(), at + Vector3(0.0, 0.0, 0.03375), 0.001)
		if is_near:
			batch.add(WorldKit.box_row(Vector3(0.0062, 0.0045, 0.003), 14, Vector3(0.0, 0.009, 0.0), 0.0006), spreader(),
					Transform3D(Basis.IDENTITY, at + Vector3(0.0, -0.0585, 0.0383)))
		else:
			batch.box(Vector3(0.0062, 0.04, 0.004), gray(), at + Vector3(0.0, 0.0, 0.0385), 0.001)
		for side: float in [-1.0, 1.0]:
			if is_near:
				batch.add(WorldKit.box_row(Vector3(0.0009, 0.0115, 0.0085), 8, Vector3(0.0, 0.0152, 0.0)), plastic(),
						Transform3D(Basis.IDENTITY, at + Vector3(side * 0.00105, -0.0532, 0.018)))
				if board == null:
					# The contacts of a stick in a slot are in the slot.
					batch.add(WorldKit.box_row(Vector3(0.0001, 0.0012, 0.003), 56, Vector3(0.0, 0.0023, 0.0)), gold(),
							Transform3D(Basis.IDENTITY, at + Vector3(side * 0.00065, -0.06325, 0.0068)))
			batch.box(Vector3(0.0014, 0.052, 0.021), brushed(), at + Vector3(side * 0.0019, 0.0, 0.0205), 0.0005)
		if is_near:
			# The print is on the side that looks up when the stick lies on a table.
			add_print(batch, texts[index], Transform3D(Basis(Vector3(0.0, 1.0, 0.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0)),
					at + Vector3(0.00275, 0.0, 0.0205)), 0.0075)


# ------------------------------------------------------------------- the card

## The width of the cover of a card, and the height of the sides of the cover.
const CARD_WIDE: float = 0.108
const CARD_SKIRT: float = 0.02
## The first gold contact of a card is this far from the end with the bracket. The slot
## of the board is there.
const CARD_CONTACTS: float = 0.061
## The two groups of contacts: their widths, with a small gap between them.
const CARD_TABS: Array[float] = [0.0118, 0.0716]
## An installed card stands this far above the board, from the board to the middle of
## its cover. Its contacts are then in the slot.
const CARD_LIFT: float = 0.0695


static func card_shell() -> StandardMaterial3D:
	return WorldMats.coat(Color(0.028, 0.029, 0.032), 0.52, 0.0, 6.0, 0.14, Vector3(60.0, 60.0, 60.0), 0.35)


## The cover of a strong card is metal with paint.
static func card_metal() -> StandardMaterial3D:
	return WorldMats.coat(Color(0.2, 0.205, 0.22), 0.46, 0.55, 16.0, 0.1, Vector3(8.0, 220.0, 8.0))


## Metal with fine lines from a brush. It is not a mirror, so that a dark print on it is
## clear from each angle, also with no reflection of a room.
static func brushed() -> StandardMaterial3D:
	return WorldMats.coat(Color(0.3, 0.305, 0.32), 0.42, 0.45, 16.0, 0.14, Vector3(6.0, 260.0, 6.0))


static func card_blade() -> StandardMaterial3D:
	return WorldMats.coat(Color(0.02, 0.02, 0.023), 0.52, 0.0, 6.0, 0.05, Vector3(90.0, 90.0, 90.0), 0.35)


static func fin() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.36, 0.37, 0.39), 0.5, 0.75, 16.0, 0.06, 20.0)


## The plates of a cooler below a cover. They are dull and dark, because thin bright
## plates below a fan become bright dots in a small picture.
static func fin_shade() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.17, 0.175, 0.185), 0.62, 0.5, 16.0, 0.06, 20.0)


static func pipe() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.78, 0.4, 0.24), 0.3, 0.85, 16.0, 0.06, 20.0)


static func gold() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.95, 0.68, 0.28), 0.28, 0.85, 16.0, 0.03, 20.0)


static func card_board() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.012, 0.03, 0.026), 0.4, 0.0, 16.0, 0.08, 40.0)


## One card. Its fans look down, to the cover of the power supply, as in a real tower.
## The data gives the length, the thickness, and the fans. The watts give the cover, the
## plate on the back, the slits, and the plugs. The memory and the watts are print on
## metal. A weak card with one fan shows the plates of its cooler at the two sides of
## the fan. A strong card with one fan has the fan at its end. A card that is far from
## the eye (`is_near` false) has the same parts with less detail.
static func add_card(batch: WorldBatch, pc: PcModel, board: Part, card: Part, index: int, is_near: bool = true) -> void:
	_count("card")
	var length: float = PartSizes.size_mm(card, PartSizes.View.INSTALLED).x / 1000.0
	# The space of the card: X along its length with the bracket at -X, Y from its back to
	# the top of its cover, and Z to the edge with the gold contacts. In a PC, the fans look down.
	var top: float = PartSizes.card_thick(card) / 1000.0
	var origin: Vector3 = Vector3.ZERO
	if board != null:
		var slot: Vector2 = PartSizes.card_slot(board, index)
		origin = pc.from_board(slot.x, slot.y, CARD_LIFT) + Vector3(length / 2.0, 0.0, 0.0)
	var at: Transform3D = Transform3D(Basis(Vector3.RIGHT, PI), origin)
	var fans: int = clampi(int(card.num("fans")), 0, 3)
	var is_strong: bool = card.watts >= 200.0
	var is_blower: bool = fans == 1 and is_strong
	var hole: float = 0.04 if is_blower else minf(0.0442, length / float(maxi(fans, 1)) * 0.43)
	# A weak card with one fan has a short cover, if its cooler then has room at the two sides.
	var has_sides: bool = fans == 1 and not is_strong and length - (hole * 2.0 + 0.034) >= 0.09
	var shell: StandardMaterial3D = card_metal() if is_strong else card_shell()
	_card_board(batch, at, length, card.watts, is_near)
	var cover_long: float = hole * 2.0 + 0.034 if has_sides else length
	var shift: float = length * 0.28 if is_blower else 0.0
	# A thin card has lower sides.
	var skirt: float = minf(CARD_SKIRT, top - 0.0085)
	batch.add(WorldKit.cover(Vector2(cover_long, CARD_WIDE), top - skirt, top, fans, hole, shift, 64 if is_near else 24), shell, at)
	_card_cooler(batch, at, length, top, cover_long, is_near)
	# The slits in the flat part of the two long sides of the cover: more watts need more air.
	var slits: int = clampi(int(card.watts / 6.0), 8, int((cover_long - 0.03) / 0.0042))
	var wall: float = skirt - WorldKit.COVER_EDGE
	for side: float in ([-1.0, 1.0] if is_near else []):
		# Each slit leans, and the row goes along the card.
		var lean: Basis = Basis(Vector3.BACK, deg_to_rad(-28.0 * side))
		batch.add(WorldKit.box_row(Vector3(0.0016, minf(0.0075, wall - 0.003), 0.0004), slits, lean.inverse() * Vector3(0.0042, 0.0, 0.0)), soot(),
				at * Transform3D(lean, Vector3(-float(slits - 1) / 2.0 * 0.0042, top - WorldKit.COVER_EDGE - wall / 2.0, side * (CARD_WIDE / 2.0 + 0.00005))))
	for fan: int in fans:
		_count("card_fan")
		var x: float = shift if fans == 1 else -length / 2.0 + length / float(fans) * (float(fan) + 0.5)
		_card_fan(batch, at * Transform3D(Basis(Vector3.UP, deg_to_rad(float(fan) * 17.0)), Vector3(x, top - 0.0078, 0.0)), hole, is_blower, shell, is_near)
	# The metal with the print: between two fans, at the two sides of one fan, or on the
	# closed part of the cover. Each plate has room for its text.
	var memory: String = "%d GB" % int(card.num("vram_gb"))
	var power: String = "%d W" % int(card.watts)
	var plates: Array[Transform3D] = []
	var letter: float = 0.0085
	if fans >= 2:
		for gap: int in fans - 1:
			var x: float = -length / 2.0 + length / float(fans) * float(gap + 1)
			batch.add(WorldKit.waist(length / float(fans), hole + 0.0058, 0.0012, -CARD_WIDE / 2.0 + 0.0065, CARD_WIDE / 2.0 - 0.0065,
					24 if is_near else 8), brushed(), at * Transform3D(Basis.IDENTITY, Vector3(x, top + 0.0006, 0.0)))
			# Two fans have one plate with the two texts. Three fans have a text on each plate.
			if gap == 0:
				plates.append(Transform3D(Basis.IDENTITY, Vector3(x, top + 0.0006, -0.0395)))
			if gap == fans - 2:
				plates.append(Transform3D(Basis.IDENTITY, Vector3(x, top + 0.0006, 0.04)))
	elif fans == 1 and not is_blower:
		# The plates lie on the cooler, or on the cover if the card is short.
		var from: float = cover_long / 2.0 + 0.008 if has_sides else hole + 0.0072
		var to: float = length / 2.0 - (0.013 if has_sides else 0.008)
		var wide: float = minf(to - from, 0.046)
		var y: float = top - 0.003 if has_sides else top
		letter = minf(0.0075, wide / 5.2)
		for side: float in [-1.0, 1.0]:
			batch.box(Vector3(wide, 0.0012, 0.03), brushed(), Vector3(side * (from + to) / 2.0, y + 0.0006, 0.0), 0.0003, Vector3.ZERO, at)
			plates.append(Transform3D(Basis.IDENTITY, Vector3(side * (from + to) / 2.0, y + 0.0012, 0.0)))
	else:
		# The closed part of the cover: all of it, or the part between the bracket and the fan.
		var free: float = length if fans == 0 else length / 2.0 + shift - hole - 0.012
		var middle: float = -length / 2.0 + free / 2.0
		var wide: float = minf(free - 0.03, 0.112)
		letter = minf(0.0075, (wide / 2.0 - 0.004) / 5.2)
		batch.box(Vector3(wide, 0.0012, 0.03), brushed(), Vector3(middle, top + 0.0006, 0.0), 0.0003, Vector3.ZERO, at)
		for side: float in [-1.0, 1.0]:
			plates.append(Transform3D(Basis.IDENTITY, Vector3(middle + side * wide / 4.0, top + 0.0012, 0.0)))
	if is_near:
		for plate: int in plates.size():
			# The text is 0.15 mm above the metal, so that the two do not fight for a pixel.
			add_print(batch, memory if plate % 2 == 0 else power, at * plates[plate].translated(Vector3(0.0, 0.00015, 0.0)), letter)
	# The screws of the cover.
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_count("card_screw")
			add_screw(batch, at * Transform3D(Basis.IDENTITY, Vector3(x * (cover_long / 2.0 - 0.0105), top, z * (CARD_WIDE / 2.0 - 0.0105))),
					20.0 + 31.0 * x + 17.0 * z, is_near)
	_card_bracket(batch, at, length, top, is_near)
	# The plugs for the power, in the long side that a person sees in an open case: more
	# watts need more of them. A plug has eight places, or six.
	var plugs: Array[int] = []
	if card.watts > 225.0:
		plugs = [4, 3]
	elif card.watts > 150.0:
		plugs = [4]
	elif card.watts > 75.0:
		plugs = [3]
	for plug: int in plugs.size():
		_count("card_plug")
		var columns: int = plugs[plug]
		var middle: Vector3 = Vector3(length * 0.3 - float(plug) * 0.023, 0.0098, -CARD_WIDE / 2.0 + 0.0045)
		batch.box(Vector3(float(columns) * 0.0043 + 0.0023, 0.0105, 0.012), soot(), middle, 0.0006, Vector3.ZERO, at)
		for row: int in (2 if is_near else 0):
			batch.add(WorldKit.box_row(Vector3(0.0034, 0.0034, 0.0004), columns, Vector3(0.0043, 0.0, 0.0)), fin(),
					at * Transform3D(Basis.IDENTITY, middle + Vector3(-float(columns - 1) / 2.0 * 0.0043, -0.0021 + 0.0043 * float(row), -0.0061)))


## The board of a card, its small parts, its gold contacts, and the plate on its back.
static func _card_board(batch: WorldBatch, at: Transform3D, length: float, watts: float, is_near: bool) -> void:
	batch.box(Vector3(length, 0.0016, CARD_WIDE), card_board(), Vector3(0.0, 0.0028, 0.003), 0.0003, Vector3.ZERO, at)
	if watts >= 150.0:
		# A card with more watts has a plate on its back.
		batch.box(Vector3(length - 0.004, 0.0016, CARD_WIDE - 0.006), brushed() if watts >= 200.0 else steel(), Vector3(0.0, 0.0008, 0.0), 0.0005, Vector3.ZERO, at)
	var left: float = -length / 2.0 + CARD_CONTACTS
	for wide: float in CARD_TABS:
		var middle: float = left + wide / 2.0
		left += wide + 0.0018
		batch.box(Vector3(wide, 0.0016, 0.0085), card_board(), Vector3(middle, 0.0028, 0.0607), 0.0003, Vector3.ZERO, at)
		var count: int = int(wide / 0.001) - 1 if is_near else 1
		for face: float in [-1.0, 1.0]:
			batch.add(WorldKit.box_row(Vector3(0.0007 if is_near else wide - 0.002, 0.0001, 0.0052), count, Vector3(0.001, 0.0, 0.0)), gold(),
					at * Transform3D(Basis.IDENTITY, Vector3(middle - float(count - 1) / 2.0 * 0.001, 0.0028 + face * 0.00083, 0.0615)))
	if not is_near:
		return
	# The small parts along the edge of the board. Their places are the same on each card.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var count: int = int((length - 0.016) / 0.0046)
	for small: int in count:
		var x: float = -length / 2.0 + 0.008 + float(small) * (length - 0.016) / float(count)
		var size: Vector3 = Vector3(0.0022, 0.0011, 0.0013) if rng.randf() > 0.7 else Vector3(0.0011, 0.0006, 0.0007)
		var middle: Vector3 = Vector3(x, 0.0036 + size.y / 2.0, 0.0552 if rng.randf() > 0.4 else 0.0538)
		batch.box(size * Vector3(1.0, 0.98, 0.98), fin(), middle, 0.0, Vector3.ZERO, at)
		batch.box(size * Vector3(0.55, 1.03, 1.03), soot(), middle, 0.0, Vector3.ZERO, at)


## The cooler of a card: thin plates with a gap between them, and copper pipes that
## come out of the plates at the far end. The plates are higher where no cover is.
static func _card_cooler(batch: WorldBatch, at: Transform3D, length: float, top: float, cover_long: float, is_near: bool) -> void:
	var low: float = 0.0062
	var high: float = top - 0.0145
	var deep: float = CARD_WIDE - 0.007
	# A thin card has no room for plates below its fan.
	var has_room: bool = high - low >= 0.004
	if not is_near:
		# From far, the plates are one block.
		if has_room:
			batch.box(Vector3(cover_long - 0.012, high - low, deep), fin_shade(), Vector3(0.0, (low + high) / 2.0, 0.0), 0.0, Vector3.ZERO, at)
		for side: float in ([-1.0, 1.0] if cover_long < length else []):
			var long: float = (length - cover_long) / 2.0 - 0.004
			batch.box(Vector3(long, top - 0.003 - low, deep), fin(), Vector3(side * (cover_long / 2.0 + long / 2.0 - 0.002), (low + top - 0.003) / 2.0, 0.0), 0.0, Vector3.ZERO, at)
		return
	# The plates stand on a base, so that the gap between two plates is not black.
	if has_room:
		batch.box(Vector3(length - 0.014, 0.003, deep), fin_shade(), Vector3(0.0, low + 0.0015, 0.0), 0.0, Vector3.ZERO, at)
	var gap: float = 0.0019
	var count: int = int((length - 0.014) / gap)
	# The plates below the cover, and then the higher plates at each side of a short cover.
	var covered: int = mini(count, int((cover_long + 0.002) / gap))
	covered -= (count - covered) % 2
	if has_room:
		batch.add(WorldKit.box_row(Vector3(0.0004, high - low, deep), covered, Vector3(gap, 0.0, 0.0)), fin_shade(),
				at * Transform3D(Basis.IDENTITY, Vector3(-float(covered - 1) / 2.0 * gap, (low + high) / 2.0, 0.0)))
	@warning_ignore("integer_division")
	var open: int = (count - covered) / 2
	for side: float in ([-1.0, 1.0] if open > 0 else []):
		var first: float = -float(count - 1) / 2.0 * gap if side < 0.0 else (float(count - 1) / 2.0 - float(open - 1)) * gap
		batch.add(WorldKit.box_row(Vector3(0.0004, top - 0.003 - low, deep), open, Vector3(gap, 0.0, 0.0)), fin(),
				at * Transform3D(Basis.IDENTITY, Vector3(first, (low + top - 0.003) / 2.0, 0.0)))
	if top < 0.03:
		# The pipes need the height of a card of two slots.
		return
	# One pipe goes out of the plates, makes a half circle, and goes back in.
	var path: PackedVector3Array = PackedVector3Array([Vector3(-0.014, 0.0105, 0.0)])
	for step: int in 7:
		var angle: float = -PI / 2.0 + PI * float(step) / 6.0
		path.append(Vector3(-0.001 + cos(angle) * 0.006, 0.0165 + sin(angle) * 0.006, 0.0))
	path.append(Vector3(-0.014, 0.0225, 0.0))
	var bend: ArrayMesh = WorldKit.tube(path, 0.003, 10, 0.003)
	for z: float in [-0.034, -0.02, 0.006, 0.03]:
		batch.add(bend, pipe(), at * Transform3D(Basis.IDENTITY, Vector3(length / 2.0 - 0.008, 0.0, z)))


## One fan of a card, in an opening of the radius `hole`. `at` is the middle of the
## fan, and its axis is Y. The fan of a strong card with one fan has many short blades,
## because it pushes the air along the card.
static func _card_fan(batch: WorldBatch, at: Transform3D, hole: float, is_blower: bool, shell: Material, is_near: bool) -> void:
	var hub: float = hole * 0.55 if is_blower else 0.0155
	var sides: int = 40 if is_near else 14
	for arm: int in 3:
		var angle: float = TAU * float(arm) / 3.0 + 0.4
		batch.box(Vector3(hole, 0.0022, 0.0045), shell, Vector3(hole / 2.0, -0.0059, 0.0).rotated(Vector3.UP, angle), 0.0006,
				Vector3(0.0, rad_to_deg(angle), 0.0), at)
	batch.add(WorldKit.rotor(23 if is_blower else 11, hub, hole - 0.0014, 0.0085, 8 if is_near else 3), card_blade(), at)
	# The hub, its cap of metal, and a dark ring on the cap.
	var scale: float = (hub + 0.0011) / 0.0166
	batch.add(WorldKit.lathe(PackedVector2Array([Vector2(0.0166 * scale, -0.0055), Vector2(0.0166 * scale, 0.0032), Vector2(0.0161 * scale, 0.0043),
			Vector2(0.015 * scale, 0.0049), Vector2(0.0136 * scale, 0.005)]), sides), card_blade(), at)
	batch.add(WorldKit.lathe(PackedVector2Array([Vector2(0.0136 * scale, 0.005), Vector2(0.0133 * scale, 0.0046), Vector2(0.0, 0.0046)]), sides), brushed(), at)
	if is_near:
		batch.add(WorldKit.lathe(PackedVector2Array([Vector2(0.0112 * scale, 0.00468), Vector2(0.0104 * scale, 0.00468)]), sides), soot(), at)


## The bracket of a card: a plate with a bent edge, two tongues for the slot of the case,
## slits for the air, and the ports for the monitors.
static func _card_bracket(batch: WorldBatch, at: Transform3D, length: float, top: float, is_near: bool) -> void:
	var x: float = -length / 2.0 - 0.0012
	batch.box(Vector3(0.001, top + 0.002, 0.112), bright(), Vector3(x, top / 2.0, 0.0), 0.0003, Vector3.ZERO, at)
	# The bent edge is short: in a PC, it is in the wall of the case.
	batch.box(Vector3(0.004, top + 0.002, 0.001), bright(), Vector3(x - 0.0015, top / 2.0, -0.056), 0.0003, Vector3.ZERO, at)
	for y: float in [0.009, top - 0.011]:
		batch.box(Vector3(0.001, 0.011, 0.01), bright(), Vector3(x, y, 0.0605), 0.0003, Vector3.ZERO, at)
	if not is_near:
		return
	batch.add(WorldKit.box_row(Vector3(0.0012, 0.0125, 0.0028), 11, Vector3(0.0, 0.0, 0.0088)), soot(), at * Transform3D(Basis.IDENTITY, Vector3(x, top - 0.0115, -0.044)))
	for port: int in 3:
		batch.box(Vector3(0.0014, 0.0062, 0.017), soot(), Vector3(x, 0.0115, -0.032 + float(port) * 0.026), 0.0005, Vector3.ZERO, at)


## A drive of the small kind: a dark case with a label, a band, a plug with gold
## contacts, and four screws in holes. Its size is print on the label. A drive of
## 1,000 GB or more has a red band.
static func add_drive(batch: WorldBatch, pc: PcModel, index: int, drive: Part = null, is_near: bool = true) -> void:
	_count("drive")
	var at: Vector3 = pc.slot_center("storage", index)
	batch.box(Vector3(0.07, 0.1, 0.007), steel(), at, 0.0015)
	batch.box(Vector3(0.058, 0.066, 0.0003), label(), at + Vector3(0.0, 0.004, 0.00365), 0.0)
	var is_large: bool = drive != null and drive.num("size_gb") >= 1000.0
	batch.box(Vector3(0.058, 0.009, 0.0004), WorldMats.paint(Color(0.5, 0.11, 0.07) if is_large else Color(0.1, 0.21, 0.42), 0.6), at + Vector3(0.0, 0.0325, 0.0037), 0.0)
	batch.box(Vector3(0.042, 0.006, 0.004), plastic(), at + Vector3(0.008, -0.0485, -0.001), 0.0005)
	for x: float in [-0.0305, 0.0305]:
		for y: float in [-0.0445, 0.0445]:
			# A screw in a hole: its head is almost level with the case.
			batch.rod(0.0034, 0.0003, soot(), at + Vector3(x, y, 0.00352), Vector3(90.0, 0.0, 0.0), 12)
			add_screw(batch, Transform3D(ON_FACE, at + Vector3(x, y, 0.0023)), 15.0 + 900.0 * x + 700.0 * y, is_near)
	if not is_near:
		return
	batch.add(WorldKit.box_row(Vector3(0.0009, 0.0026, 0.0003), 14, Vector3(0.0026, 0.0, 0.0)), gold(),
			Transform3D(Basis.IDENTITY, at + Vector3(-0.0089, -0.0497, 0.0011)))
	if drive != null:
		add_print(batch, label_text(drive), Transform3D(ON_FACE, at + Vector3(0.0, 0.002, 0.00392)), 0.0085)


## A power supply, with its middle at `at`. Its fan looks to +Y, below a guard of wire.
## The two long sides have a label with the watts and a table of its values as print,
## and one dark slot for each 150 W. A supply with more watts is longer, and the band
## of its label has a different color. A supply of 650 W or more has plugs for its
## cables, and a weaker one has fixed cables.
static func add_supply(batch: WorldBatch, supply: Part, at: Transform3D = Transform3D.IDENTITY, is_near: bool = true) -> void:
	_count("supply")
	var long: float = PartSizes.supply_depth(supply) / 1000.0
	var high: float = PartSizes.SUPPLY_HIGH / 1000.0
	var wide: float = 0.15
	var capacity: float = supply.num("capacity_w")
	var hole: float = 0.057
	# The body is a cover with a sharp edge and an opening for the fan. A dark block
	# in it is the floor below the fan and the bottom.
	batch.add(WorldKit.cover(Vector2(long, wide), -high / 2.0, high / 2.0, 1, hole, 0.0, 64 if is_near else 24, 0.0025, 0.002), steel(), at)
	batch.box(Vector3(long - 0.006, high - 0.0145, wide - 0.006), soot(), Vector3(0.0, -0.00675, 0.0), 0.0, Vector3.ZERO, at)
	# The fan, in the opening.
	var well: Transform3D = at * Transform3D(Basis.IDENTITY, Vector3(0.0, high / 2.0 - 0.0075, 0.0))
	batch.add(WorldKit.rotor(9, 0.019, hole - 0.0015, 0.009, 8 if is_near else 3), card_blade(), well)
	batch.add(WorldKit.lathe(PackedVector2Array([Vector2(0.02, -0.006), Vector2(0.02, 0.004), Vector2(0.0185, 0.0052), Vector2(0.0, 0.0052)]),
			32 if is_near else 12), card_blade(), well)
	# The guard: three rings of wire, two wires across them, and a disc with the watts.
	var guard: float = high / 2.0 + 0.0022
	for ring: float in [0.022, 0.039, 0.056]:
		var wire: PackedVector2Array = PackedVector2Array()
		for step: int in 7:
			wire.append(Vector2(ring + cos(TAU * float(step) / 6.0) * 0.0011, sin(TAU * float(step) / 6.0) * 0.0011))
		batch.add(WorldKit.lathe(wire, 40 if is_near else 16), wire(), at * Transform3D(Basis.IDENTITY, Vector3(0.0, guard, 0.0)))
	batch.rod(0.001, 0.114, wire(), Vector3(0.0, guard, 0.0), Vector3(0.0, 0.0, 90.0), 6, at)
	batch.rod(0.001, 0.114, wire(), Vector3(0.0, guard, 0.0), Vector3(90.0, 0.0, 0.0), 6, at)
	batch.rod(0.017, 0.003, brushed(), Vector3(0.0, guard + 0.0008, 0.0), Vector3.ZERO, 24 if is_near else 12, at)
	if is_near:
		add_print(batch, "%d W" % int(capacity), at * Transform3D(Basis.IDENTITY, Vector3(0.0, guard + 0.0025, 0.0)), 0.0048)
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				add_screw(batch, at * Transform3D(Basis.IDENTITY, Vector3(x * (long / 2.0 - 0.008), high / 2.0, z * (wide / 2.0 - 0.008))), 30.0 + 25.0 * x + 50.0 * z)
	# The label on the two long sides. The one that a person sees in an open case is
	# the right way up there, and the other one when the supply lies on a table.
	var tone: Color = Color(0.3, 0.31, 0.33) if capacity < 500.0 else (Color(0.12, 0.26, 0.5) if capacity < 700.0 else Color(0.55, 0.42, 0.1))
	var bars: int = clampi(roundi(capacity / 150.0), 1, 10)
	for side: float in [-1.0, 1.0]:
		# In the space of the label, X goes along the supply, Y out of the side, and Z down the label.
		var face: Transform3D = at * Transform3D(Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, side), Vector3(0.0, -side, 0.0)),
				Vector3(0.0, 0.0, side * (wide / 2.0 + 0.0002)))
		batch.box(Vector3(long * 0.82, 0.0004, high * 0.6), label(), Vector3.ZERO, 0.0, Vector3.ZERO, face)
		batch.box(Vector3(long * 0.82, 0.0005, 0.006), WorldMats.paint(tone, 0.5, 0.0, 8.0, 0.15, 20.0), Vector3(0.0, 0.0, -high * 0.3 + 0.003), 0.0, Vector3.ZERO, face)
		for bar: int in bars:
			if side > 0.0:
				_count("supply_bar")
			batch.box(Vector3(0.0045, 0.0006, 0.008), soot(), Vector3(-long * 0.37 + float(bar) * 0.0075, 0.0, 0.017), 0.0, Vector3.ZERO, face)
		if not is_near:
			continue
		add_print(batch, "%d W" % int(capacity), face * Transform3D(Basis.IDENTITY, Vector3(-long * 0.2, 0.0004, 0.001)), 0.012)
		# The table: the volts at the left, and the amperes at the right. They come from the watts.
		var left: float = long * 0.08
		var right: float = long * 0.37
		var rows: Array[PackedStringArray] = [PackedStringArray(["12 V", "%d A" % int(capacity / 12.0)]), PackedStringArray(["230 V", "%.1f A" % (capacity / 0.85 / 230.0)])]
		for line: int in 3:
			batch.box(Vector3(right - left, 0.0005, 0.0005), soot(), Vector3((left + right) / 2.0, 0.0002, -0.012 + float(line) * 0.012), 0.0, Vector3.ZERO, face)
			batch.box(Vector3(0.0005, 0.0005, 0.024), soot(), Vector3(lerpf(left, right, float(line) / 2.0), 0.0002, 0.0), 0.0, Vector3.ZERO, face)
		for row: int in 2:
			for column: int in 2:
				add_print(batch, rows[row][column], face * Transform3D(Basis.IDENTITY, Vector3(lerpf(left, right, 0.25 + 0.5 * float(column)), 0.0004, -0.006 + float(row) * 0.012)), 0.0048)
	# The back: a sheet with holes for the air, the socket for the cable, and the switch.
	batch.box(Vector3(0.0008, high * 0.72, wide * 0.44), mesh_sheet(), Vector3(-long / 2.0 - 0.0002, 0.0, -0.036), 0.0, Vector3.ZERO, at)
	batch.box(Vector3(0.0016, 0.024, 0.032), plastic(), Vector3(-long / 2.0 - 0.0005, 0.006, 0.037), 0.0008, Vector3.ZERO, at)
	batch.box(Vector3(0.0018, 0.013, 0.02), plastic(), Vector3(-long / 2.0 - 0.0006, -0.022, 0.037), 0.0006, Vector3.ZERO, at)
	batch.box(Vector3(0.002, 0.005, 0.014), WorldMats.paint(Color(0.45, 0.08, 0.06), 0.4), Vector3(-long / 2.0 - 0.0008, -0.022, 0.037), 0.0004, Vector3.ZERO, at)
	if is_near:
		batch.add(WorldKit.box_row(Vector3(0.001, 0.007, 0.002), 3, Vector3(0.0, 0.0, 0.008)), bright(), at * Transform3D(Basis.IDENTITY, Vector3(-long / 2.0 - 0.0012, 0.006, 0.029)))
	if capacity >= 650.0:
		# The plugs look to the front of the case: X of a plug is Z of the supply.
		for row: int in 2:
			for column: int in 4:
				_count("supply_plug")
				add_plug(batch, at * Transform3D(Basis(Vector3(0.0, 0.0, 1.0), Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0)),
						Vector3(long / 2.0 - 0.0125, -0.017 + float(row) * 0.032, -0.046 + float(column) * 0.03)), 4 if column % 2 == 0 else 3, 2, plastic(), is_near)
	else:
		batch.box(Vector3(0.002, 0.03, 0.06), rubber(), Vector3(long / 2.0 + 0.0006, -0.004, 0.0), 0.0008, Vector3.ZERO, at)
		for cable: int in 3:
			_count("supply_cable")
			batch.add(WorldKit.tube(PackedVector3Array([
				Vector3(long / 2.0 - 0.004, -0.012 + float(cable) * 0.012, -0.024 + float(cable) * 0.022),
				Vector3(long / 2.0 + 0.03, -0.016 + float(cable) * 0.01, -0.03 + float(cable) * 0.03),
				Vector3(long / 2.0 + 0.06, -0.034, -0.036 + float(cable) * 0.04),
			]), 0.006, 6, 0.02), sleeve(), at)


# ------------------------------------------------------------------- the cables

## The cables of a PC with a board and a power supply. A cable for the power has a
## plug at the part and some thick wires, and each drive has a thin cable to the board.
static func add_cables(batch: WorldBatch, pc: PcModel, board: Part, is_near: bool = true) -> void:
	var size: Vector2 = PartSizes.size_mm(board, PartSizes.View.FREE)
	var socket: Vector2 = PartSizes.socket(board)
	var tray: float = pc.tray_z() - pc.board_z()
	# The wide cable of the board goes through the rubber ring.
	var plug_y: float = socket.y + 12.0
	batch.box(Vector3(0.0105, 0.053, 0.011), plastic(), pc.from_board(size.x - 8.0, plug_y, 0.0185), 0.001)
	var wires: int = 4 if is_near else 1
	for wire: int in wires:
		var move: float = (float(wire) - float(wires - 1) / 2.0) * 10.0
		batch.add(WorldKit.tube(PackedVector3Array([
			pc.from_board(size.x - 8.0, plug_y + move, 0.022), pc.from_board(size.x + 6.0, plug_y - 6.0 + move, 0.042),
			pc.from_board(size.x + 24.0, plug_y - 16.0 + move * 0.6, 0.03), pc.from_board(size.x + 32.0, plug_y - 18.0 + move * 0.3, tray + 0.004),
		]), 0.0042 if is_near else 0.0085, 6, 0.02), sleeve())
	# The cable of the processor comes over the top edge of the board.
	batch.box(Vector3(0.019, 0.0105, 0.011), plastic(), pc.from_board(45.0, 7.0, 0.0185), 0.001)
	wires = 2 if is_near else 1
	for wire: int in wires:
		var move: float = (float(wire) - float(wires - 1) / 2.0) * 8.0
		batch.add(WorldKit.tube(PackedVector3Array([
			pc.from_board(45.0 + move, 7.0, 0.022), pc.from_board(50.0 + move, -7.0, 0.034),
			pc.from_board(80.0 + move * 0.5, -11.0, 0.014), pc.from_board(120.0, -12.0 + move * 0.3, tray + 0.004),
		]), 0.0036 if is_near else 0.0055, 5, 0.02), sleeve())
	# The cable of each card comes up from the cover of the power supply, with too much length.
	var cards: Array[Part] = pc.build.parts_in("gpu")
	for index: int in cards.size():
		var length: float = PartSizes.size_mm(cards[index], PartSizes.View.INSTALLED).x
		var at: Vector2 = PartSizes.card_slot(board, index)
		var plug: Vector3 = pc.from_board(at.x + length * 0.8, at.y + 6.0, 0.12)
		_count("card_cable")
		batch.box(Vector3(0.019, 0.0105, 0.012), plastic(), plug + Vector3(0.0, -0.004, 0.006), 0.001)
		for wire: int in wires:
			var move: float = (float(wire) - float(wires - 1) / 2.0) * 0.008
			batch.add(WorldKit.tube(PackedVector3Array([
				plug + Vector3(move, -0.004, 0.01), plug + Vector3(0.005 + move, -0.008, 0.026), plug + Vector3(0.035 + move, -0.06, 0.03),
				Vector3(plug.x + 0.06 + move, (plug.y + pc.floor_y()) / 2.0, plug.z - 0.005), Vector3(plug.x + 0.05 + move, pc.floor_y() - 0.004, plug.z - 0.06),
			]), 0.0036 if is_near else 0.0055, 5, 0.02), sleeve())
	# The thin cable of each drive goes to a port at the edge of the board.
	var data: StandardMaterial3D = WorldMats.paint(Color(0.32, 0.05, 0.04), 0.6, 0.0, 8.0, 0.2, 60.0)
	for index: int in mini(pc.build.parts_in("storage").size(), 2):
		_count("drive_cable")
		var drive: Vector3 = pc.slot_center("storage", index) + Vector3(0.008, -0.052, 0.0)
		var port: Vector3 = pc.from_board(size.x - 2.0, size.y - 100.0 + float(index) * 21.0, 0.0035)
		batch.add(WorldKit.tube(PackedVector3Array([
			drive, drive + Vector3(-0.004, -0.014, 0.006), Vector3((drive.x + port.x) / 2.0, (drive.y + port.y) / 2.0 - 0.012, port.z + 0.012),
			port + Vector3(0.016, 0.0, 0.004), port,
		]), 0.0024, 5, 0.012), data)
	# The thin wires of the front buttons.
	var colors: Array[Color] = [Color(0.4, 0.05, 0.04), Color(0.4, 0.4, 0.38), Color(0.05, 0.16, 0.4)]
	for index: int in 3:
		var move: float = float(index) * 3.0
		batch.add(WorldKit.tube(PackedVector3Array([
			pc.from_board(size.x - 29.0 + move, size.y - 12.0, 0.006), pc.from_board(size.x - 14.0 + move, size.y - 6.0, 0.02),
			pc.from_board(size.x + 26.0, size.y - 10.0 - move, 0.016), pc.from_board(size.x + 60.0, size.y - 40.0 - move, 0.012),
			Vector3(pc.depth / 2.0 - 0.03, pc.from_board(0.0, size.y - 130.0).y, pc.board_z() + 0.03),
		]), 0.0011, 3, 0.03), WorldMats.paint(colors[index], 0.5))
