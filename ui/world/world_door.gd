class_name WorldDoor
extends Node3D
## The outside of the garage at night: the front wall, the ground, the lamp, and the
## roll-up door with the name of the shop in old paint. A sheet of paper and a smaller
## note are on the door, each with tape, folds, and a shadow. The door is in the front
## wall, behind the camera of the garage, so the player walks in through it and stands
## at the normal place. All sizes are in meters.

## The hole of the door: its width, its height, and the X of its middle. The middle is
## the X of the camera of the garage, so the walk goes straight in.
const WIDE: float = 2.6
const HIGH: float = 2.25
const MIDDLE: float = 0.55
## The outer side of the front wall, and the outer side of the slats.
const WALL_Z: float = 5.6
const CREST_Z: float = 5.52
## One slat: its height, and how far its middle comes out.
const SLAT: float = 0.075
const BULGE: float = 0.01
const ROWS: int = 31
## The door does not close fully: light comes through this gap below its rubber edge.
const GAP: float = 0.05
const BAR: float = 0.06
## The camera in front of the door: at the height of the eyes, and it looks down a little.
const EYE_AT: Vector3 = Vector3(0.55, 1.5, 9.0)
const TILT: float = 10.5
const FOV: float = 38.0
## The name in paint: the middle of its letters, and the height of a capital letter.
const NAME: String = "WATTS & WEIGHTS"
const NAME_AT: Vector2 = Vector2(0.55, 1.79)
const NAME_LETTER: float = 0.25
## The sheet with the choices, and the smaller note: the middle, the size, and the turn.
const SHEET_AT: Vector2 = Vector2(0.55, 1.2)
const SHEET: Vector2 = Vector2(0.5, 0.68)
const SHEET_TURN: float = 1.2
const NOTE_AT: Vector2 = Vector2(1.13, 0.98)
const NOTE: Vector2 = Vector2(0.48, 0.37)
const NOTE_TURN: float = -4.0
## The strips of tape on the two papers: the place on the paper from its middle, as a part of its size,
## and the turn in degrees. And the size of a strip.
const SHEET_TAPES: Array[Vector3] = [Vector3(-0.42, 0.47, 38.0), Vector3(0.43, 0.46, -44.0)]
const NOTE_TAPES: Array[Vector3] = [Vector3(-0.02, 0.47, 3.0)]
const TAPE: Vector2 = Vector2(0.11, 0.038)
## The lamp on the wall at the right of the door.
const LAMP_AT: Vector3 = Vector3(2.3, 1.7, 5.6)
const LAMP_COLOR: Color = Color(0.8, 0.9, 1.0)
const GAP_COLOR: Color = Color(1.0, 0.8, 0.55)
## The light below the door with no save, with a save and no PC, and with a full rack.
const LEVEL_NO_SAVE: float = 0.07
const LEVEL_SAVE: float = 0.2
const FULL_RACK: int = 8
## The layers of the things that a decal or a light of the gap can change.
const ON_DOOR: int = 2
const ON_WALL: int = 4
const ON_GROUND: int = 8

## The part of the door that moves.
var curtain: Node3D
var _glass: StandardMaterial3D
var _glow: Decal
var _lit: StandardMaterial3D
var _strips: Array[MeshInstance3D] = []
var _open: float = 0.0


## The camera in front of the closed door.
static func eye() -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(-TILT), 0.0, 0.0)), EYE_AT)


## How strong the light of the garage is below the door: the weight of the light layer
## `power` at the door. It grows with the number of PCs in the last save.
static func light_level(has_save: bool, pcs: int) -> float:
	if not has_save:
		return LEVEL_NO_SAVE
	return LEVEL_SAVE + (1.0 - LEVEL_SAVE) * pow(clampf(float(pcs) / float(FULL_RACK), 0.0, 1.0), 0.8)


## The weights of the light layers outside the door: the night, and the lamps of the
## garage at `level`.
static func mix(level: float) -> Dictionary[String, Color]:
	return {"day": Color.BLACK, "dusk": Color.BLACK, "night": Color.WHITE, "power": Color(level, level, level)}


## The four corners of the hole of the door below the lower edge of the door, in the
## plane of the slats: top left, top right, bottom right, bottom left. `open` is the
## part of the door that is up. With `full`, the corners are those of the full hole.
static func opening_corners(open: float, full: bool = false) -> PackedVector3Array:
	var top: float = HIGH if full else minf(open * HIGH + GAP - 0.03, HIGH)
	var left: float = MIDDLE - WIDE / 2.0
	var right: float = MIDDLE + WIDE / 2.0
	return PackedVector3Array([Vector3(left, top, CREST_Z), Vector3(right, top, CREST_Z), Vector3(right, 0.0, CREST_Z), Vector3(left, 0.0, CREST_Z)])


## The four corners of a paper on the door in the world: top left, top right, bottom
## right, bottom left. `open` is the part of the door that is up.
static func paper_corners(at: Vector2, size: Vector2, turn: float, open: float = 0.0) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var base: Transform3D = paper_place(at, turn, open)
	for corner: Vector2 in [Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, -0.5)]:
		out.append(base * Vector3(corner.x * size.x, corner.y * size.y, 0.004))
	return out


## The place of a paper on the door: its middle, with +X to its right and +Y to its top.
static func paper_place(at: Vector2, turn: float, open: float = 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(turn))), Vector3(at.x, at.y + open * HIGH, CREST_Z + 0.0015))


## How far the outer side of the door is behind the plane of the slats at a point. Each
## slat is round, and one place has a dent from a car.
static func depth(x: float, y: float) -> float:
	var row: float = (y - GAP - BAR) / SLAT
	var part: float = row - floorf(row)
	var out: float = BULGE * (1.0 - pow(maxf(sin(PI * part), 0.0), 0.55))
	var dent: Vector2 = Vector2((x - (MIDDLE - 0.62)) / 0.3, (y - 0.52) / 0.16)
	out += 0.016 * exp(-dent.length_squared())
	var scrape: Vector2 = Vector2((x - (MIDDLE + 0.85)) / 0.12, (y - 0.3) / 0.22)
	out += 0.007 * exp(-scrape.length_squared())
	return out


## Opens the door: 0 is closed, and 1 is fully up.
func set_open(part: float) -> void:
	_open = clampf(part, 0.0, 1.0)
	if curtain != null:
		curtain.position.y = _open * HIGH
	# The bright line is the floor as the gap shows it. An open door shows the real floor.
	for strip: MeshInstance3D in _strips:
		strip.visible = _open < 0.04


func open_part() -> float:
	return _open


## Builds all shapes. `world` gives the lights their layers.
func build(world: GarageWorld) -> void:
	_wall()
	_ground()
	_curtain()
	_papers()
	_lamp(world)
	_gap(world)
	_things(world)
	_stains()


## Shows the lamp in one light layer only: it is on at night.
func show_layer(layer: String) -> void:
	_glass.emission_energy_multiplier = float(_glass.get_meta("energy")) if layer == "night" else 0.0
	_glow.emission_energy = float(_glow.get_meta("energy")) if layer == "power" else 0.0
	_lit.emission_energy_multiplier = float(_lit.get_meta("energy")) if layer == "power" else 0.0


func show_live(weights: Dictionary[String, Color]) -> void:
	_glass.emission_energy_multiplier = float(_glass.get_meta("energy")) * (weights.get("night", Color.BLACK) as Color).r
	# The glow is the light that comes below the door, so it goes away while the door opens.
	var power: float = (weights.get("power", Color.BLACK) as Color).r
	_glow.emission_energy = float(_glow.get_meta("energy")) * power * (1.0 - 0.8 * smoothstep(0.0, 0.7, _open))
	# The bright line is the floor as the gap shows it. An open door shows the real floor.
	_lit.emission_energy_multiplier = float(_lit.get_meta("energy")) * power * (1.0 - smoothstep(0.0, 0.12, _open))


# ------------------------------------------------------------------- the wall and the ground

func _wall() -> void:
	var brick: StandardMaterial3D = WorldMats.scan("painted_worn_brick", "2k", 1.8, Color(0.74, 0.7, 0.64))
	var concrete: StandardMaterial3D = WorldMats.scan("concrete_wall_004", "1k", 2.0)
	var left: float = MIDDLE - WIDE / 2.0
	var right: float = MIDDLE + WIDE / 2.0
	var top: float = 3.4
	var batch: WorldBatch = WorldBatch.new()
	# The outer half of the wall is brick, and the inner half is concrete.
	for half: int in 2:
		var material: Material = brick if half == 0 else concrete
		var z: float = WALL_Z - 0.05 if half == 0 else WALL_Z - 0.15
		var from: float = -5.0 if half == 0 else GarageLayout.ROOM.position.x - 0.2
		var to: float = 6.2 if half == 0 else GarageLayout.ROOM.end.x + 0.2
		batch.box(Vector3(left - from, top, 0.1), material, Vector3((left + from) / 2.0, top / 2.0, z), 0.0)
		batch.box(Vector3(to - right, top, 0.1), material, Vector3((to + right) / 2.0, top / 2.0, z), 0.0)
		batch.box(Vector3(WIDE, top - HIGH, 0.1), material, Vector3(MIDDLE, (top + HIGH) / 2.0, z), 0.0)
	# The steel guides of the door, and the beam above it.
	var steel: StandardMaterial3D = WorldMats.scan("rusty_metal_02", "1k", 0.9, Color(0.62, 0.64, 0.66))
	for x: float in [left + 0.02, right - 0.02]:
		batch.box(Vector3(0.075, HIGH, 0.07), steel, Vector3(x, HIGH / 2.0, CREST_Z + 0.012), 0.004)
	batch.box(Vector3(WIDE + 0.5, 0.26, 0.04), concrete, Vector3(MIDDLE, HIGH + 0.13, WALL_Z + 0.02), 0.01)
	# A pipe for the rain at the left, with two clamps.
	batch.rod(0.045, top, steel, Vector3(-1.32, top / 2.0, WALL_Z + 0.06))
	for y: float in [0.5, 1.9]:
		batch.box(Vector3(0.14, 0.03, 0.08), steel, Vector3(-1.32, y, WALL_Z + 0.04), 0.004)
	batch.node(self).layers = 1 | ON_WALL


func _ground() -> void:
	var batch: WorldBatch = WorldBatch.new()
	var asphalt: StandardMaterial3D = WorldMats.scan("asphalt_03", "1k", 2.05, Color(0.8, 0.82, 0.88))
	batch.box(Vector3(13.0, 0.2, 9.0), asphalt, Vector3(0.6, -0.1, WALL_Z + 4.5), 0.0)
	# The concrete in front of the door, with a round edge.
	var slab: StandardMaterial3D = WorldMats.scan("garage_floor", "2k", 1.9)
	batch.box(Vector3(WIDE + 0.36, 0.1, 0.42), slab, Vector3(MIDDLE, -0.044, WALL_Z + 0.2), 0.008)
	batch.node(self).layers = ON_GROUND


# ------------------------------------------------------------------- the door

func _curtain() -> void:
	curtain = Node3D.new()
	curtain.name = "Curtain"
	add_child(curtain)
	var metal: StandardMaterial3D = WorldMats.scan("painted_metal_shutter", "1k", float(ROWS) * SLAT, Color(0.86, 0.9, 0.98))
	metal.uv1_scale = Vector3.ONE
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns: int = 44
	var steps: PackedFloat32Array = PackedFloat32Array([0.0, 0.04, 0.12, 0.28, 0.5, 0.72, 0.88, 0.96, 1.0])
	var from: float = MIDDLE - WIDE / 2.0 - 0.02
	var low: float = GAP + BAR
	for row: int in ROWS:
		for step: int in steps.size() - 1:
			for column: int in columns:
				for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					var x: float = from + (WIDE + 0.04) * float(column + corner.x) / float(columns)
					var part: float = steps[step + corner.y]
					var y: float = low + (float(row) + part) * SLAT
					var slope_y: float = (depth(x, y + 0.001) - depth(x, y - 0.001)) / 0.002
					var slope_x: float = (depth(x + 0.01, y) - depth(x - 0.01, y)) / 0.02
					st.set_normal(Vector3(slope_x, slope_y, 1.0).normalized())
					# One row of the picture is one slat: the dark line of the picture is at the joint.
					var from_top: float = float(ROWS - 1 - row) + 1.0 - part
					st.set_uv(Vector2(x / (float(ROWS) * SLAT), (17.0 + 33.03 * from_top) / 1024.0))
					st.add_vertex(Vector3(x, y, CREST_Z - depth(x, y)))
	st.generate_tangents()
	var slats: MeshInstance3D = MeshInstance3D.new()
	slats.mesh = st.commit()
	slats.material_override = metal
	slats.layers = 1 | ON_DOOR
	curtain.add_child(slats)
	# The bar at the bottom, its rubber edge, a handle, and a bolt.
	var batch: WorldBatch = WorldBatch.new()
	var steel: StandardMaterial3D = WorldMats.scan("rusty_metal_02", "1k", 0.9, Color(0.55, 0.57, 0.6))
	var rubber: StandardMaterial3D = WorldMats.paint(Color(0.05, 0.05, 0.05), 0.9, 0.0, 10.0, 0.5, 40.0)
	batch.box(Vector3(WIDE - 0.1, BAR, 0.03), steel, Vector3(MIDDLE, GAP + BAR / 2.0, CREST_Z - 0.004), 0.004)
	batch.box(Vector3(WIDE - 0.12, 0.016, 0.022), rubber, Vector3(MIDDLE, GAP - 0.006, CREST_Z - 0.008), 0.003)
	# The rubber is old: parts of it hang lower, and parts are gone.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	var x_now: float = MIDDLE - WIDE / 2.0 + 0.08
	while x_now < MIDDLE + WIDE / 2.0 - 0.12:
		var wide: float = rng.randf_range(0.05, 0.24)
		var hang: float = rng.randf_range(0.004, 0.02) if rng.randf() < 0.75 else 0.034
		batch.box(Vector3(wide, hang, 0.02), rubber, Vector3(x_now + wide / 2.0, GAP - 0.012 - hang / 2.0, CREST_Z - 0.008), 0.002, Vector3(0.0, 0.0, rng.randf_range(-1.5, 1.5)))
		x_now += wide + (0.0 if rng.randf() < 0.7 else rng.randf_range(0.02, 0.07))
	var grip: PackedVector3Array = PackedVector3Array()
	for point: Vector3 in [Vector3(-0.09, 0.0, 0.0), Vector3(-0.09, 0.0, 0.035), Vector3(0.09, 0.0, 0.035), Vector3(0.09, 0.0, 0.0)]:
		grip.append(Vector3(MIDDLE - 0.5, GAP + BAR + 0.115, CREST_Z) + point)
	batch.add(WorldKit.tube(grip, 0.007, 8, 0.01), steel)
	batch.box(Vector3(0.16, 0.05, 0.012), steel, Vector3(MIDDLE + 0.98, GAP + BAR + 0.19, CREST_Z + 0.004), 0.002)
	batch.rod(0.008, 0.2, steel, Vector3(MIDDLE + 1.02, GAP + BAR + 0.19, CREST_Z + 0.014), Vector3(0.0, 0.0, 90.0))
	batch.node(curtain)
	_name()


## The name of the shop: old paint from a stencil. It lies on the slats, so it is a decal.
func _name() -> void:
	var px: int = 220
	var image: Image = text_image(ArtFonts.head_tight(), NAME, px, 6.0)
	var capital: float = float(px) * 0.7
	var meter: float = NAME_LETTER / capital
	var flakes: FastNoiseLite = FastNoiseLite.new()
	flakes.seed = 31
	flakes.frequency = 0.035
	flakes.fractal_octaves = 4
	var thin: FastNoiseLite = FastNoiseLite.new()
	thin.seed = 8
	thin.frequency = 0.006
	var top: float = NAME_AT.y + float(image.get_height()) * meter / 2.0
	for y: int in image.get_height():
		# The paint is thin at the joint between two slats.
		var row: float = (top - float(y) * meter - GAP - BAR) / SLAT
		var part: float = row - floorf(row)
		var joint: float = smoothstep(0.0, 0.14, minf(part, 1.0 - part))
		for x: int in image.get_width():
			var cover: float = image.get_pixel(x, y).a
			if cover <= 0.0:
				continue
			var flake: float = flakes.get_noise_2d(float(x), float(y) * 2.2)
			var keep: float = smoothstep(-0.42, -0.2, flake - 0.25 * thin.get_noise_2d(float(x), float(y)))
			# Thin lines across the letters, where the slats rubbed in the roll.
			keep *= 0.82 + 0.18 * smoothstep(-0.2, 0.3, flakes.get_noise_2d(float(x) * 0.05, float(y) * 9.0))
			var tone: float = 0.9 + 0.1 * thin.get_noise_2d(float(x) * 3.0, float(y) * 3.0 + 70.0)
			image.set_pixel(x, y, Color(0.95 * tone, 0.92 * tone, 0.8 * tone, cover * keep * lerpf(0.55, 0.97, joint)))
	image.generate_mipmaps()
	var decal: Decal = Decal.new()
	decal.texture_albedo = ImageTexture.create_from_image(image)
	decal.size = Vector3(float(image.get_width()) * meter, 0.08, float(image.get_height()) * meter)
	decal.position = Vector3(NAME_AT.x, NAME_AT.y, CREST_Z)
	decal.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	decal.cull_mask = ON_DOOR
	decal.upper_fade = 0.0001
	decal.lower_fade = 0.0001
	curtain.add_child(decal)


## The picture of a text: white letters with no background. `space` adds room between
## the letters, in pixels.
static func text_image(font: Font, text: String, px: int, space: float = 0.0) -> Image:
	var server: TextServer = TextServerManager.get_primary_interface()
	var line: TextLine = TextLine.new()
	line.add_string(text, font, px)
	var glyphs: Array[Dictionary] = server.shaped_text_get_glyphs(line.get_rid())
	var wide: int = ceili(line.get_size().x + space * float(glyphs.size())) + 16
	var high: int = ceili(line.get_size().y) + 16
	var out: Image = Image.create(wide, high, true, Image.FORMAT_RGBA8)
	var pen: Vector2 = Vector2(8.0, 8.0 + line.get_line_ascent())
	for glyph: Dictionary in glyphs:
		var source: RID = glyph["font_rid"]
		var index: int = glyph["index"]
		var size: Vector2i = Vector2i(int(glyph["font_size"]), 0)
		if source.is_valid() and index != 0:
			server.font_render_glyph(source, size, index)
			var sheet: int = server.font_get_glyph_texture_idx(source, size, index)
			if sheet < 0:
				pen.x += float(glyph["advance"]) + space
				continue
			var atlas: Image = server.font_get_texture_image(source, size, sheet)
			var area: Rect2 = server.font_get_glyph_uv_rect(source, size, index)
			var at: Vector2 = pen + (glyph["offset"] as Vector2) + server.font_get_glyph_offset(source, size, index)
			for y: int in int(area.size.y):
				for x: int in int(area.size.x):
					var cover: float = atlas.get_pixel(int(area.position.x) + x, int(area.position.y) + y).a
					var to: Vector2i = Vector2i(roundi(at.x) + x, roundi(at.y) + y)
					if cover > 0.0 and to.x >= 0 and to.y >= 0 and to.x < wide and to.y < high:
						out.set_pixelv(to, Color(1.0, 1.0, 1.0, maxf(cover, out.get_pixelv(to).a)))
		pen.x += float(glyph["advance"]) + space
	return out


# ------------------------------------------------------------------- the papers

## A sheet of paper that somebody folded in four, opened again, and put on a surface
## with tape. It looks to +Z, and its middle is at the origin. `lift` is how far its
## lower edge is from the surface, and `curl` how far one lower corner comes up more.
## `rough` is how far the edge is from a straight line, and `fold` how high the folds are.
static func paper_mesh(size: Vector2, seed_value: int, lift: float, curl: float, rough: float = 0.0012, fold: float = 1.0) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns: int = 18
	var rows: int = 24
	var points: Dictionary[Vector2i, Vector3] = {}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var phase: float = rng.randf() * TAU
	for row: int in rows + 1:
		for column: int in columns + 1:
			var u: float = float(column) / float(columns)
			var v: float = float(row) / float(rows)
			var out: float = 0.0006
			out += fold * (0.004 * exp(-pow((v - 0.5) * size.y / 0.014, 2.0)) + 0.003 * exp(-pow((u - 0.5) * size.x / 0.014, 2.0)))
			out += lift * pow(smoothstep(0.3, 1.0, v), 2.0)
			out += curl * smoothstep(0.55, 1.0, u) * smoothstep(0.6, 1.0, v)
			out += 0.0012 * (1.0 + sin(u * 9.0 + phase) * sin(v * 7.0 + phase * 2.0))
			var edge: Vector2 = Vector2.ZERO
			if row == 0 or row == rows or column == 0 or column == columns:
				edge = Vector2(rng.randf_range(-rough, rough), rng.randf_range(-rough, rough))
			points[Vector2i(column, row)] = Vector3((u - 0.5) * size.x + edge.x, (0.5 - v) * size.y + edge.y, out)
	for row: int in rows:
		for column: int in columns:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var cell: Vector2i = Vector2i(column + corner.x, row + corner.y)
				var right: Vector3 = points[Vector2i(mini(cell.x + 1, columns), cell.y)] - points[Vector2i(maxi(cell.x - 1, 0), cell.y)]
				var down: Vector3 = points[Vector2i(cell.x, mini(cell.y + 1, rows))] - points[Vector2i(cell.x, maxi(cell.y - 1, 0))]
				st.set_normal(down.cross(right).normalized())
				st.set_uv(Vector2(float(cell.x) / float(columns), float(cell.y) / float(rows)))
				st.add_vertex(points[cell])
	st.generate_tangents()
	return st.commit()


## The paper of a sheet with one color.
static func paper(face: Color) -> StandardMaterial3D:
	var made: StandardMaterial3D = WorldMats.sheet_paper().duplicate()
	made.albedo_color = PaperArt.sheet_tone(face)
	made.normal_scale = 0.14
	return made


func _papers() -> void:
	_paper(SHEET_AT, SHEET, SHEET_TURN, 5, 0.006, 0.012, Color(0.9, 0.89, 0.83),
			SHEET_TAPES)
	_paper(NOTE_AT, NOTE, NOTE_TURN, 9, 0.004, 0.016, Color(0.93, 0.87, 0.6),
			NOTE_TAPES)


## The four corners of a strip of tape on a paper of this size, in meters from the top left corner of the
## paper to the right and down.
static func tape_corners(tape: Vector3, size: Vector2) -> PackedVector2Array:
	var middle: Vector2 = Vector2((0.5 + tape.x) * size.x, (0.5 - tape.y) * size.y)
	var out: PackedVector2Array = PackedVector2Array()
	for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		out.append(middle + (corner * TAPE).rotated(deg_to_rad(-tape.z)))
	return out


## One paper on the door, with its tape and its shadow. Each tape is its place on the
## paper (from -0.5 to 0.5) and its turn in degrees.
func _paper(at: Vector2, size: Vector2, turn: float, seed_value: int, lift: float, curl: float, face: Color, tapes: Array) -> void:
	var base: Transform3D = paper_place(at, turn)
	var sheet: MeshInstance3D = MeshInstance3D.new()
	sheet.mesh = paper_mesh(size, seed_value, lift, curl)
	sheet.material_override = paper(face)
	sheet.transform = base
	curtain.add_child(sheet)
	var batch: WorldBatch = WorldBatch.new()
	for tape: Vector3 in tapes:
		var strip: QuadMesh = QuadMesh.new()
		strip.size = TAPE
		batch.add(strip, WorldMats.masking_tape(), base * WorldBatch.place(Vector3(tape.x * size.x, tape.y * size.y, 0.006), Vector3(0.0, 0.0, tape.z)))
	batch.node(curtain, false)
	# The shadow of the paper on the slats: thin at the tape, and wide below the edge that lifts.
	var shade: Decal = Decal.new()
	shade.texture_albedo = WorldMats.contact_shadow().albedo_texture
	shade.size = Vector3(size.x + 0.05, 0.06, size.y + 0.06)
	shade.transform = base * Transform3D(Basis.from_euler(Vector3(deg_to_rad(90.0), 0.0, 0.0)), Vector3(-0.012, -0.022, 0.0))
	shade.cull_mask = ON_DOOR
	shade.albedo_mix = 1.0
	shade.modulate = Color(1.0, 1.0, 1.0, 1.0)
	shade.upper_fade = 0.0001
	shade.lower_fade = 0.0001
	curtain.add_child(shade)


# ------------------------------------------------------------------- the lights

func _lamp(world: GarageWorld) -> void:
	var batch: WorldBatch = WorldBatch.new()
	var body: StandardMaterial3D = WorldMats.paint(Color(0.16, 0.17, 0.17), 0.55, 0.6, 12.0, 0.5, 40.0, 0.6)
	var steel: StandardMaterial3D = WorldMats.scan("rusty_metal_02", "1k", 0.9, Color(0.62, 0.64, 0.66))
	_glass = WorldMats.lamp(LAMP_COLOR, 3.2).duplicate()
	_glass.set_meta("energy", 3.2)
	var turn: Vector3 = Vector3(90.0, 0.0, 0.0)
	batch.add(WorldKit.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.095, 0.0), Vector2(0.095, 0.022), Vector2(0.08, 0.034), Vector2(0.0, 0.034)]), 28), body, WorldBatch.place(LAMP_AT, turn))
	batch.add(WorldKit.lathe(PackedVector2Array([Vector2(0.072, 0.03), Vector2(0.07, 0.06), Vector2(0.056, 0.086), Vector2(0.03, 0.1), Vector2(0.0, 0.104)]), 28), _glass, WorldBatch.place(LAMP_AT, turn))
	# The cage: two bars across the glass, and a ring around it.
	for angle: float in [0.0, 90.0]:
		var bar: PackedVector3Array = PackedVector3Array()
		for index: int in 9:
			var part: float = float(index) / 8.0 * PI
			bar.append(LAMP_AT + Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(angle))) * Vector3(cos(part) * 0.082, 0.0, 0.03 + sin(part) * 0.086))
		batch.add(WorldKit.tube(bar, 0.004, 6, 0.01), body)
	var ring: PackedVector3Array = PackedVector3Array()
	for index: int in 25:
		var part: float = float(index) / 24.0 * TAU
		ring.append(LAMP_AT + Vector3(cos(part) * 0.08, sin(part) * 0.08, 0.05))
	batch.add(WorldKit.tube(ring, 0.004, 6, 0.01), body)
	# The pipe of its cable goes up the wall.
	batch.rod(0.011, 1.5, steel, Vector3(LAMP_AT.x, LAMP_AT.y + 0.84, WALL_Z + 0.012))
	batch.node(self, false)
	var light: OmniLight3D = world._omni("night", LAMP_AT + Vector3(0.0, -0.02, 0.2), LAMP_COLOR, 2.6, 7.5, true, 0.06)
	light.omni_attenuation = 1.0
	light.light_specular = 0.6
	world.add_bloom("night", Transform3D(Basis.IDENTITY, LAMP_AT + Vector3(0.0, 0.0, 0.12)), LAMP_COLOR * 0.9, Vector2(1.1, 1.1))
	# A lamp of the street is behind the player at the left. Its light is warm and weak.
	var street: OmniLight3D = world._omni("night", Vector3(-4.2, 4.2, 12.5), Color(1.0, 0.72, 0.45), 0.7, 16.0, true, 0.1)
	street.omni_attenuation = 0.6


## The light of the garage that comes through the gap: a bright line below the door,
## and its glow on the ground. The glow is weak light from the floor inside, so it has
## its own small lamps, and they light only the ground.
func _gap(world: GarageWorld) -> void:
	# The floor of the garage behind the door is bright. The player sees it through the gap.
	var lit: StandardMaterial3D = WorldMats.lamp(GAP_COLOR, 4.0).duplicate()
	lit.set_meta("energy", 4.0)
	_lit = lit
	# Things on the floor of the garage are in front of the light at some places.
	# The picture has the color of the light in it, so this material has the common settings.
	lit.emission = Color.BLACK
	lit.emission_texture = WorldMats.tinted(WorldMats.noise("grime", 46.0, 9), GAP_COLOR)
	lit.uv1_scale = Vector3(2.6, 1.0, 1.0)
	for is_flat: bool in [true, false]:
		var strip: MeshInstance3D = MeshInstance3D.new()
		var face: QuadMesh = QuadMesh.new()
		face.size = Vector2(WIDE - 0.16, 0.5 if is_flat else GAP + 0.03)
		strip.mesh = face
		strip.material_override = lit
		strip.position = Vector3(MIDDLE, 0.003, CREST_Z - 0.25) if is_flat else Vector3(MIDDLE, GAP / 2.0, CREST_Z - 0.2)
		strip.rotation_degrees = Vector3(-90.0 if is_flat else 0.0, 0.0, 0.0)
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(strip)
		_strips.append(strip)
	# A bulb hangs from the ceiling behind the door. It lights the floor there, and its light
	# goes out to the ground while the door opens. No normal view of the garage shows this floor.
	var bulb_at: Vector3 = Vector3(MIDDLE, 2.42, GarageLayout.ROOM.end.z - 0.32)
	var parts: WorldBatch = WorldBatch.new()
	parts.rod(0.004, GarageLayout.ROOM.size.y - bulb_at.y - 0.05, WorldProps.dark(), Vector3(bulb_at.x, (GarageLayout.ROOM.size.y + bulb_at.y + 0.05) / 2.0, bulb_at.z))
	parts.rod(0.016, 0.05, WorldProps.dark(), bulb_at + Vector3(0.0, 0.03, 0.0))
	parts.add(WorldKit.lathe(PackedVector2Array([Vector2(0.0, -0.05), Vector2(0.02, -0.044), Vector2(0.03, -0.02), Vector2(0.024, 0.0), Vector2(0.012, 0.012)]), 20), world._lamp(GAP_COLOR, 5.0), WorldBatch.place(bulb_at))
	parts.node(self, false)
	var bulb: SpotLight3D = world._spot("power", bulb_at + Vector3(0.0, -0.06, 0.0), Vector3(bulb_at.x, 0.0, bulb_at.z + 0.02), Color(1.0, 0.88, 0.72), 3.4, 50.0, 4.5)
	bulb.light_volumetric_fog_energy = 0.0
	# The glow on the ground is a decal: it is bright at the door, and it goes out in a soft way.
	_glow = Decal.new()
	_glow.texture_emission = glow_picture()
	# A decal with no picture for its color does not draw, so it gets an empty one.
	_glow.texture_albedo = ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8))
	_glow.size = Vector3(WIDE + 1.4, 0.3, 1.7)
	_glow.position = Vector3(MIDDLE, 0.0, WALL_Z - 0.12 + 0.85)
	_glow.cull_mask = ON_GROUND
	_glow.modulate = GAP_COLOR
	_glow.upper_fade = 0.0001
	_glow.lower_fade = 0.0001
	_glow.set_meta("energy", 13.0)
	add_child(_glow)
	# The lit ground gives a little light to the foot of the door and to the things near it.
	for x: float in [MIDDLE - 0.9, MIDDLE, MIDDLE + 0.9]:
		var light: OmniLight3D = world._omni("power", Vector3(x, 0.1, WALL_Z + 0.3), GAP_COLOR, 0.16, 1.5, false)
		light.omni_attenuation = 1.4
		light.light_cull_mask = 0xFFFFF & ~ON_GROUND
		light.light_specular = 0.1


## The picture of the glow on the ground: bright along one edge, and none at the other edges.
static func glow_picture() -> Texture2D:
	var side: int = 128
	var source: FastNoiseLite = FastNoiseLite.new()
	source.seed = 5
	source.frequency = 0.08
	var image: Image = Image.create(side, side, true, Image.FORMAT_RGBA8)
	for y: int in side:
		for x: int in side:
			var u: float = (float(x) + 0.5) / float(side)
			var v: float = (float(y) + 0.5) / float(side)
			var across: float = smoothstep(0.0, 0.26, minf(u, 1.0 - u))
			var level: float = (0.12 * exp(-v * 2.6) + 0.88 * exp(-v * 9.0)) * across * smoothstep(1.0, 0.7, v) * smoothstep(0.0, 0.03, v)
			level *= 0.9 + 0.1 * source.get_noise_2d(float(x), float(y))
			image.set_pixel(x, y, Color(level, level, level, 1.0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


# ------------------------------------------------------------------- the grit

func _things(world: GarageWorld) -> void:
	world._model("cardboard_box_01", Vector3(-1.02, 0.0, WALL_Z + 0.34), Vector3(0.0, 17.0, 0.0), "1k", self).scale = Vector3(0.9, 0.8, 0.9)
	world._model("plastic_bottle_gallon", Vector3(2.12, 0.0, WALL_Z + 0.2), Vector3(0.0, 140.0, 0.0), "1k", self)
	var batch: WorldBatch = WorldBatch.new()
	var steel: StandardMaterial3D = WorldMats.scan("rusty_metal_02", "1k", 0.9, Color(0.62, 0.64, 0.66))
	# A small box for a switch, and the pipe of its cable.
	batch.box(Vector3(0.09, 0.12, 0.05), WorldMats.paint(Color(0.3, 0.31, 0.3), 0.6, 0.4, 12.0, 0.5, 40.0, 0.6), Vector3(-1.0, 1.32, WALL_Z + 0.025), 0.006)
	batch.rod(0.009, 2.0, steel, Vector3(-1.0, 2.38, WALL_Z + 0.011))
	batch.node(self)


## The stains: dirt along the foot of the wall, streaks below the lamp and the guides,
## and oil on the ground.
func _stains() -> void:
	_stain("foot", Vector3(-1.1, 0.24, WALL_Z), Vector2(1.5, 0.5), ON_WALL, false, 0.75)
	_stain("foot", Vector3(2.5, 0.22, WALL_Z), Vector2(1.4, 0.46), ON_WALL, false, 0.7)
	_stain("streak", Vector3(LAMP_AT.x, LAMP_AT.y - 0.5, WALL_Z), Vector2(0.2, 0.8), ON_WALL, false, 0.55)
	_stain("streak", Vector3(-0.98, 0.7, WALL_Z), Vector2(0.3, 0.9), ON_WALL, false, 0.45)
	_stain("blot", Vector3(MIDDLE - 0.35, 0.0, WALL_Z + 0.5), Vector2(0.7, 0.5), ON_GROUND, true, 0.6)
	_stain("blot", Vector3(MIDDLE + 0.7, 0.0, WALL_Z + 1.35), Vector2(0.5, 0.36), ON_GROUND, true, 0.5)
	# The rust and the dirt on the door move with it.
	_stain("streak", Vector3(MIDDLE - 0.95, 1.5, CREST_Z), Vector2(0.24, 1.3), ON_DOOR, false, 0.6, curtain)
	_stain("streak", Vector3(MIDDLE + 0.42, 0.5, CREST_Z), Vector2(0.3, 0.8), ON_DOOR, false, 0.55, curtain)
	_stain("foot", Vector3(MIDDLE, 0.34, CREST_Z), Vector2(WIDE, 0.6), ON_DOOR, false, 0.6, curtain)


func _stain(kind: String, at: Vector3, size: Vector2, mask: int, is_flat: bool, strength: float, parent: Node3D = null) -> void:
	var decal: Decal = Decal.new()
	decal.texture_albedo = stain_picture(kind)
	decal.size = Vector3(size.x, 0.12, size.y)
	decal.position = at
	if not is_flat:
		decal.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	decal.cull_mask = mask
	decal.modulate = Color(1.0, 1.0, 1.0, strength)
	decal.upper_fade = 0.0001
	decal.lower_fade = 0.0001
	(parent if parent != null else self as Node3D).add_child(decal)


static var _stains_made: Dictionary[String, Texture2D] = {}


## The picture of a stain: `foot` (dirt that rain throws up from the ground), `streak`
## (rust or dirt that water took down a wall), or `blot` (oil on the ground).
static func stain_picture(kind: String) -> Texture2D:
	if _stains_made.has(kind):
		return _stains_made[kind]
	var side: int = 128
	var source: FastNoiseLite = FastNoiseLite.new()
	source.seed = kind.hash() % 1000
	source.frequency = 0.05
	source.fractal_octaves = 4
	var image: Image = Image.create(side, side, true, Image.FORMAT_RGBA8)
	for y: int in side:
		for x: int in side:
			var u: float = (float(x) + 0.5) / float(side)
			var v: float = (float(y) + 0.5) / float(side)
			var cover: float = 0.0
			var color: Color = Color(0.42, 0.37, 0.3)
			match kind:
				"foot":
					cover = pow(v, 2.2) * (0.7 + 0.5 * source.get_noise_2d(float(x) * 2.0, float(y) * 0.5))
					cover *= smoothstep(0.0, 0.08, minf(u, 1.0 - u))
				"streak":
					var line: float = source.get_noise_2d(float(x) * 4.0, float(y) * 0.12)
					cover = smoothstep(0.0, 0.5, line + 0.3) * (1.0 - v) * smoothstep(0.0, 0.3, minf(u, 1.0 - u)) * smoothstep(0.0, 0.05, v)
					color = Color(0.33, 0.16, 0.07)
				_:
					var from_middle: float = Vector2(u - 0.5, v - 0.5).length() * 2.0
					cover = smoothstep(0.0, 0.35, 1.0 - from_middle + 0.5 * source.get_noise_2d(float(x), float(y)) - 0.25)
					color = Color(0.03, 0.03, 0.035)
			image.set_pixel(x, y, Color(color.r, color.g, color.b, clampf(cover, 0.0, 1.0)))
	image.generate_mipmaps()
	_stains_made[kind] = ImageTexture.create_from_image(image)
	return _stains_made[kind]
