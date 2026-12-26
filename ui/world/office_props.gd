class_name OfficeProps
extends RefCounted
## The things of the office that the game builds itself: the walls, the floor, the ceiling, the
## racks, the desks, and the things that the dentist left. All functions are static. Each thing
## goes into a batch at a place, and it stands on Y = 0 there.
##
## All solid materials have the common settings of `WorldMats.share`, and all marks and stains have
## those of `WorldMats.paint_wear`. So the graphics card needs no new program for this room.

## The looks of a PC for the rack: black, dark gray with a sheet of holes, and old gray.
const PC_LOOKS: int = 3
## The states of the lights of a PC.
const LIGHTS: Array[String] = ["off", "idle", "busy", "fault"]
const BLOCK: float = 0.92

static var _mats: Dictionary[String, StandardMaterial3D] = {}
static var _meshes: Dictionary[String, ArrayMesh] = {}


# ------------------------------------------------------------------- the materials

static func steel_dark() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.085, 0.09, 0.098), 0.42, 0.3, 5.0, 0.1, 9.0)


static func zinc() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.42, 0.43, 0.44), 0.42, 0.75, 8.0, 0.12, 9.0)


static func chrome() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.6, 0.6, 0.6), 0.25, 0.9, 8.0, 0.06, 9.0)


static func black() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.022, 0.022, 0.025), 0.6, 0.0, 12.0, 0.15, 20.0)


static func white_plastic() -> StandardMaterial3D:
	return WorldMats.paint(Color(0.72, 0.71, 0.65), 0.42, 0.0, 4.0, 0.05, 8.0)


static func white_wood() -> StandardMaterial3D:
	return WorldMats.coat(Color(0.72, 0.71, 0.66), 0.42, 0.0, 9.0, 0.25, Vector3(1.5, 14.0, 1.0))


static func paper() -> StandardMaterial3D:
	return WorldMats.sheet_paper()


## The paint of a wall. The blocks below the paint are a scan, so the paint has their joints, their
## holes, and the marks of the brush.
static func wall(color: Color, rough: float = 1.0) -> StandardMaterial3D:
	var key: String = "wall %s" % color.to_html()
	if not _mats.has(key):
		var made: StandardMaterial3D = WorldMats.share(StandardMaterial3D.new())
		made.albedo_color = color
		made.albedo_texture = _old_paint()
		# The paint has the grain of a roller. The wall below it is flat.
		made.normal_texture = WorldMats.noise("normal", 5.0, 5)
		made.normal_scale = 0.22
		made.roughness = rough
		made.roughness_texture = WorldMats.noise("rough", 40.0, 7)
		made.uv1_scale = Vector3.ONE / BLOCK
		_mats[key] = made
	return _mats[key]


## Old paint: soft patches that are only a little darker than the rest, and some small specks.
static func _old_paint() -> Texture2D:
	var image: Image = WorldMats.noise("grime", 110.0, 33).get_image()
	image.clear_mipmaps()
	var white: Image = Image.create(256, 256, false, Image.FORMAT_RGBA8)
	white.fill(Color(1.0, 1.0, 1.0, 0.78))
	image.blend_rect(white, Rect2i(0, 0, 256, 256), Vector2i.ZERO)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for speck: int in 70:
		var tone: float = rng.randf_range(0.8, 0.92)
		image.fill_rect(Rect2i(rng.randi_range(0, 254), rng.randi_range(0, 254), 1 + speck % 2, 1), Color(tone, tone, tone * 0.97))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## A tile of vinyl: many short chips of color that all lie in one direction. `kind` is one of three pictures.
static func tile(color: Color, kind: int, rough: float) -> StandardMaterial3D:
	var key: String = "tile %s %d" % [color.to_html(), kind]
	if not _mats.has(key):
		var side: int = 256
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 70 + kind
		var image: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
		image.fill(Color(0.86, 0.86, 0.86))
		for chip: int in 1500:
			var tone: float = rng.randf_range(0.7, 1.0) if chip % 3 != 0 else rng.randf_range(0.5, 0.75)
			var warm: float = rng.randf_range(-0.03, 0.03)
			image.fill_rect(Rect2i(rng.randi_range(-8, side), rng.randi_range(-2, side), rng.randi_range(3, 22), rng.randi_range(1, 3)),
					Color(tone + warm, tone, tone - warm))
		var soft: Image = WorldMats.noise("grime", 120.0, 60 + kind).get_image()
		soft.clear_mipmaps()
		soft.convert(Image.FORMAT_RGBA8)
		_fade(soft, 0.45)
		image.blend_rect(soft, Rect2i(0, 0, side, side), Vector2i.ZERO)
		image.generate_mipmaps()
		var made: StandardMaterial3D = WorldMats.share(StandardMaterial3D.new())
		made.albedo_color = color
		made.albedo_texture = ImageTexture.create_from_image(image)
		made.roughness = rough
		made.roughness_texture = WorldMats.noise("rough", 40.0, 7)
		made.normal_texture = WorldMats.noise("normal", 40.0, 5)
		made.normal_scale = 0.1
		made.uv1_scale = Vector3(2.5, 2.5, 2.5)
		_mats[key] = made
	return _mats[key]


## Gives each point of a picture the same alpha.
static func _fade(image: Image, alpha: float) -> void:
	var data: PackedByteArray = image.get_data()
	for index: int in range(3, data.size(), 4):
		data[index] = int(alpha * 255.0)
	image.set_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, data)


## A ceiling panel of pressed fiber: pin holes and short cracks.
static func ceiling_panel(tone: float) -> StandardMaterial3D:
	var key: String = "panel %f" % tone
	if _mats.has(key):
		return _mats[key]
	if not _mats.has("panel"):
		var side: int = 256
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 12
		var image: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
		image.fill(Color(0.97, 0.97, 0.97))
		for hole: int in 900:
			var wide: int = 1 if hole % 3 != 0 else 2
			var dark: float = rng.randf_range(0.5, 0.8)
			image.fill_rect(Rect2i(rng.randi_range(0, side), rng.randi_range(0, side), wide, wide), Color(dark, dark, dark * 0.96))
		for crack: int in 190:
			var at: Vector2i = Vector2i(rng.randi_range(0, side), rng.randi_range(0, side))
			for step: int in rng.randi_range(3, 9):
				image.fill_rect(Rect2i(at, Vector2i(rng.randi_range(1, 3), 1)), Color(0.66, 0.66, 0.64))
				at += Vector2i(rng.randi_range(0, 2), rng.randi_range(-1, 1))
		var high: Image = image.duplicate()
		high.bump_map_to_normal_map(0.8)
		high.generate_mipmaps()
		image.generate_mipmaps()
		var base: StandardMaterial3D = WorldMats.share(StandardMaterial3D.new())
		base.albedo_texture = ImageTexture.create_from_image(image)
		base.normal_texture = ImageTexture.create_from_image(high)
		base.roughness = 0.95
		base.metallic_specular = 0.2
		base.uv1_scale = Vector3.ONE / OfficeLayout.PANEL
		_mats["panel"] = base
	var made: StandardMaterial3D = _mats["panel"].duplicate()
	made.albedo_color = Color(0.86 * tone, 0.855 * tone, 0.82 * tone)
	_mats[key] = made
	return made


## The picture of the light of a ceiling lamp: two tubes behind a sheet of plastic.
static func lamp_picture() -> Texture2D:
	var side: int = 64
	var image: Image = Image.create(side, side, false, Image.FORMAT_RGB8)
	for y: int in side:
		for x: int in side:
			var u: float = (float(x) + 0.5) / float(side)
			var v: float = (float(y) + 0.5) / float(side)
			var tubes: float = exp(-pow((u - 0.29) / 0.11, 2.0)) + exp(-pow((u - 0.71) / 0.11, 2.0))
			var ends: float = smoothstep(0.0, 0.14, minf(v, 1.0 - v)) * smoothstep(0.0, 0.05, minf(u, 1.0 - u))
			var value: float = (0.42 + 0.58 * tubes) * lerpf(0.45, 1.0, ends) * (0.96 + 0.04 * float((x + y) % 2))
			image.set_pixel(x, y, Color(value, value, value))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## Pressed card of a box: brown, with weak lines from the waves in it.
static func card() -> StandardMaterial3D:
	return WorldMats.coat(Color(0.5, 0.37, 0.235), 0.9, 0.0, 7.0, 0.22, Vector3(3.0, 26.0, 1.0), 0.25)


static func cloth(color: Color) -> StandardMaterial3D:
	return WorldMats.coat(color, 0.96, 0.0, 3.0, 0.9, Vector3(5.0, 5.0, 5.0), 0.2)


## A mark on a surface: a picture with clear parts. It has the settings of `WorldMats.paint_wear`.
static func mark(name: String) -> StandardMaterial3D:
	if _mats.has(name):
		return _mats[name]
	var made: StandardMaterial3D = StandardMaterial3D.new()
	var image: Image = _mark_picture(name)
	image.generate_mipmaps()
	made.albedo_texture = ImageTexture.create_from_image(image)
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.roughness = 0.9
	_mats[name] = made
	return made


static func _mark_picture(name: String) -> Image:
	var wear: FastNoiseLite = FastNoiseLite.new()
	wear.seed = name.length() * 7
	wear.fractal_octaves = 4
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 19 + name.length()
	match name:
		"scuffs":
			# The marks of shoes, of wheels, and of heavy things on the floor.
			var image: Image = Image.create(256, 256, false, Image.FORMAT_RGBA8)
			image.fill(Color(0.03, 0.03, 0.03, 0.0))
			for scuff: int in 54:
				var at: Vector2 = Vector2(rng.randf_range(30.0, 226.0), rng.randf_range(30.0, 226.0))
				var way: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU))
				var dark: float = rng.randf_range(0.12, 0.5)
				var bend: float = rng.randf_range(-0.05, 0.05)
				var steps: int = rng.randi_range(8, 34)
				for step: int in steps:
					var alpha: float = dark * sin(PI * float(step + 1) / float(steps + 1))
					image.fill_rect(Rect2i(Vector2i(at), Vector2i(1 + scuff % 2, 1)), Color(0.03, 0.03, 0.03, alpha))
					way = way.rotated(bend)
					at += way
			return image
		"floor dirt":
			# One picture for the full floor. The dirt is at the walls and in soft patches, and people wore the
			# middle of the room.
			var size: Vector2i = Vector2i(170, 155)
			var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
			wear.frequency = 0.03
			for y: int in size.y:
				for x: int in size.x:
					var edge: float = float(mini(mini(x, size.x - 1 - x), mini(y, size.y - 1 - y)))
					var at_wall: float = exp(-edge / 5.0) * 0.55
					var patch: float = maxf(wear.get_noise_2d(float(x), float(y)) + 0.12, 0.0) * 0.42
					image.set_pixel(x, y, Color(0.085, 0.075, 0.06, clampf(at_wall + patch, 0.0, 0.7)))
			return image
		"water":
			# Water from above: a brown rim, a pale middle, and a second, smaller ring.
			var image: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
			wear.frequency = 0.02
			for y: int in 128:
				for x: int in 128:
					var at: Vector2 = (Vector2(x, y) - Vector2(60.0, 68.0)) / 60.0
					var far: float = at.length() + 0.42 * wear.get_noise_2d(float(x), float(y))
					var rim: float = exp(-pow((far - 0.72) / 0.035, 2.0)) * 0.75 + exp(-pow((far - 0.42) / 0.03, 2.0)) * 0.5
					var inside: float = (1.0 - smoothstep(0.66, 0.76, far)) * 0.34
					image.set_pixel(x, y, Color(0.36, 0.22, 0.08, clampf(rim * 1.2 + inside * 1.7, 0.0, 0.9)))
			return image
		"drips":
			# Dirt that ran down a wall below an edge.
			var image: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
			image.fill(Color(0.16, 0.13, 0.09, 0.0))
			for drip: int in 26:
				var x: int = rng.randi_range(4, 122)
				var long: int = rng.randi_range(20, 118)
				var dark: float = rng.randf_range(0.08, 0.3)
				for y: int in long:
					image.fill_rect(Rect2i(x, y, 1 + drip % 3, 1), Color(0.16, 0.13, 0.09, dark * (1.0 - float(y) / float(long))))
			return image
		"wall low", "wall low 2", "wall low 03":
			# Dirt at the foot of a wall, and the marks of chairs and boxes above it.
			var image: Image = Image.create(256, 96, false, Image.FORMAT_RGBA8)
			wear.frequency = 0.035
			for y: int in 96:
				for x: int in 256:
					var low: float = pow(float(y) / 95.0, 3.0) * 0.4
					var side: float = smoothstep(0.0, 30.0, float(mini(x, 255 - x)))
					var patch: float = maxf(wear.get_noise_2d(float(x) * 0.6, float(y)), 0.0) * 0.3 * float(y) / 95.0
					image.set_pixel(x, y, Color(0.06, 0.055, 0.045, (low + patch) * side))
			for scuff: int in 14:
				image.fill_rect(Rect2i(rng.randi_range(20, 200), rng.randi_range(14, 78), rng.randi_range(6, 34), 1),
						Color(0.04, 0.04, 0.04, rng.randf_range(0.06, 0.24)))
			return image
		"pale":
			# The place of a picture that hung here for years: the paint below it is still clean.
			var image: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
			for y: int in 64:
				for x: int in 64:
					var edge: float = float(mini(mini(x, 63 - x), mini(y, 63 - y)))
					var rim: float = 1.0 - smoothstep(0.0, 2.6, absf(edge - 1.5))
					var tone: float = lerpf(0.92, 0.3, rim)
					image.set_pixel(x, y, Color(tone, tone * 0.99, tone * 0.93, 0.0 if edge < 1.0 else lerpf(0.2, 0.12, rim)))
			return image
		"crack":
			# A crack in the plaster, with two small arms.
			var image: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
			image.fill(Color(0.12, 0.11, 0.09, 0.0))
			for arm: int in 3:
				var at: Vector2 = [Vector2(2.0, 8.0), Vector2(48.0, 42.0), Vector2(80.0, 70.0)][arm]
				var way: Vector2 = Vector2.from_angle([0.75, 0.05, 1.45][arm])
				var steps: int = [125, 36, 30][arm]
				for step: int in steps:
					image.fill_rect(Rect2i(Vector2i(at), Vector2i.ONE), Color(0.12, 0.11, 0.09, (0.62 if arm == 0 else 0.45) * (1.0 - float(step) / float(steps))))
					way = way.rotated(rng.randf_range(-0.32, 0.32) + 0.05 * angle_difference(way.angle(), [0.75, 0.05, 1.45][arm]))
					at += way
			return image
		"filler":
			# Filler on an old hole. Nobody painted it.
			var image: Image = Image.create(64, 64, false, Image.FORMAT_RGBA8)
			wear.frequency = 0.05
			for y: int in 64:
				for x: int in 64:
					var at: Vector2 = (Vector2(x, y) - Vector2(31.5, 31.5)) / 30.0
					var far: float = at.length() + 0.5 * wear.get_noise_2d(float(x), float(y) * 0.5)
					image.set_pixel(x, y, Color(0.8, 0.79, 0.74, 0.6 * (1.0 - smoothstep(0.62, 0.86, far))))
			return image
		"foot ring":
			# The place where the foot of the chair stood: a clean disc with a dark rim, and the holes of its bolts.
			var image: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
			for y: int in 128:
				for x: int in 128:
					var at: Vector2 = Vector2(float(x) - 63.5, float(y) - 63.5)
					var far: float = at.length() / 60.0
					var rim: float = exp(-pow((far - 0.93) / 0.035, 2.0)) * 0.8
					var is_hole: bool = false
					for bolt: int in 4:
						is_hole = is_hole or at.distance_to(Vector2.from_angle(TAU * (float(bolt) + 0.4) / 4.0) * 40.0) < 2.6
					var inside: float = 0.26 * (1.0 - smoothstep(0.86, 0.92, far))
					image.set_pixel(x, y, Color(0.02, 0.02, 0.02, 0.95) if is_hole else (Color(0.5, 0.52, 0.5, inside) if rim < inside else Color(0.05, 0.045, 0.04, rim)))
			return image
	return Image.create(4, 4, false, Image.FORMAT_RGBA8)


# ------------------------------------------------------------------- small helpers

## A box whose places in a material are the places of the room, so that the blocks of one wall go on in the next box.
static func room_box(batch: WorldBatch, from: Vector3, to: Vector3, material: Material) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis: int in 3:
		for side: int in 2:
			var n: Vector3 = Vector3.ZERO
			n[axis] = 1.0 if side == 1 else -1.0
			var u: int = (axis + 1) % 3
			var v: int = (axis + 2) % 3
			var corners: Array[Vector3] = []
			for step: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var point: Vector3 = Vector3.ZERO
				point[axis] = to[axis] if side == 1 else from[axis]
				point[u] = to[u] if step.x == 1 else from[u]
				point[v] = to[v] if step.y == 1 else from[v]
				corners.append(point)
			WorldKit.quad(st, corners[0], corners[1], corners[2], corners[3], n, n, n, n)
	batch.add(WorldKit.finish(st), material)


## A flat sheet that looks to +Z of its place. The picture of its material covers it one time.
static func sheet(batch: WorldBatch, size: Vector2, material: Material, at: Transform3D) -> void:
	var face: QuadMesh = QuadMesh.new()
	face.size = size
	batch.add(face, material, at)


## The turns that make a sheet lie on the floor, look down from the ceiling, or hang on the two side walls.
static func lies(at: Vector3, turn: float = 0.0) -> Transform3D:
	return WorldBatch.place(at, Vector3(0.0, turn, 0.0)) * WorldBatch.place(Vector3.ZERO, Vector3(-90.0, 0.0, 0.0))


static func ring(radius: float, thick: float, steps: int = 28) -> ArrayMesh:
	var key: String = "ring %f %f" % [radius, thick]
	if not _meshes.has(key):
		var points: PackedVector3Array = PackedVector3Array()
		for step: int in steps + 1:
			var a: float = TAU * float(step) / float(steps)
			points.append(Vector3(cos(a) * radius, sin(a) * radius, 0.0))
		_meshes[key] = WorldKit.tube(points, thick, 5, 0.006)
	return _meshes[key]


# ------------------------------------------------------------------- the racks

## The frame of one rack, with its middle at the origin and its front at Z = 0. All racks share it.
static func rack_frame() -> ArrayMesh:
	if _meshes.has("rack"):
		return _meshes["rack"]
	var b: WorldBatch = WorldBatch.new()
	var size: Vector3 = OfficeLayout.RACK
	var back: float = -size.z
	var hole: StandardMaterial3D = WorldMats.ink(Color(0.012, 0.012, 0.012))
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.03, back + 0.03]:
			b.box(Vector3(0.045, size.y - 0.06, 0.05), steel_dark(), Vector3(side * 0.2745, size.y / 2.0 + 0.03, z), 0.004)
			# A wheel in its fork.
			b.rod(0.024, 0.02, black(), Vector3(side * 0.24, 0.024, z + 0.012), Vector3(0.0, 0.0, 90.0), 16)
			b.box(Vector3(0.036, 0.022, 0.03), zinc(), Vector3(side * 0.24, 0.05, z), 0.002)
			b.rod(0.004, 0.034, chrome(), Vector3(side * 0.24, 0.024, z + 0.012), Vector3(0.0, 0.0, 90.0), 8)
			# The strip with the square holes, and a line below each unit.
			var face: float = -0.004 if z > -0.1 else back + 0.004
			b.box(Vector3(0.016, size.y - 0.2, 0.003), zinc(), Vector3(side * 0.2413, size.y / 2.0 + 0.03, face), 0.0005)
			if z > -0.1:
				b.add(WorldKit.box_row(Vector3(0.0075, 0.0075, 0.002), 122, Vector3(0.0, OfficeLayout.UNIT / 3.0, 0.0)), hole,
						Transform3D(Basis.IDENTITY, Vector3(side * 0.2413, 0.127, -0.0033)))
		# The side is a thin sheet with a lock and two folds.
		b.box(Vector3(0.003, size.y - 0.14, size.z - 0.11), steel_dark(), Vector3(side * 0.2945, size.y / 2.0 + 0.02, back / 2.0), 0.001)
		for z: float in [back / 2.0 - 0.24, back / 2.0 + 0.24]:
			b.box(Vector3(0.004, size.y - 0.3, 0.02), steel_dark(), Vector3(side * 0.2955, size.y / 2.0 + 0.02, z), 0.0015)
		for y: float in [0.3, size.y - 0.3]:
			b.rod(0.009, 0.005, chrome(), Vector3(side * 0.297, y, back / 2.0), Vector3(0.0, 0.0, 90.0), 12)
	for y: float in [0.085, size.y - 0.03]:
		for z: float in [-0.03, back + 0.03]:
			b.box(Vector3(size.x, 0.05, 0.05), steel_dark(), Vector3(0.0, y, z), 0.004)
		for side: float in [-1.0, 1.0]:
			b.box(Vector3(0.05, 0.05, size.z - 0.1), steel_dark(), Vector3(side * 0.274, y, back / 2.0), 0.004)
	b.box(Vector3(size.x, 0.006, size.z), steel_dark(), Vector3(0.0, size.y - 0.003, back / 2.0), 0.002)
	b.box(Vector3(size.x - 0.2, 0.002, size.z - 0.34), WorldMats.holes(Color(0.09, 0.095, 0.1), 0.012, 0.5, 0.3), Vector3(0.0, size.y + 0.001, back / 2.0), 0.0)
	# The door at the back is a sheet of holes.
	b.box(Vector3(size.x - 0.1, size.y - 0.18, 0.003), WorldMats.holes(Color(0.1, 0.105, 0.11), 0.009, 0.5, 0.3), Vector3(0.0, size.y / 2.0 + 0.02, back + 0.004), 0.0)
	# The plate of the maker, and a sticker of the last test.
	b.box(Vector3(0.07, 0.014, 0.002), chrome(), Vector3(0.0, size.y - 0.028, -0.0045), 0.0008)
	_meshes["rack"] = b.commit()
	return _meshes["rack"]


## A plate that closes a free place of 4 units: two plates of 2 units with slits for the air.
static func blank_plate() -> ArrayMesh:
	if _meshes.has("blank"):
		return _meshes["blank"]
	var b: WorldBatch = WorldBatch.new()
	var high: float = OfficeLayout.UNIT * 2.0
	for part: int in 2:
		var y: float = high * (float(part) + 0.5)
		b.box(Vector3(OfficeLayout.PLATE, high - 0.0012, 0.002), steel_dark(), Vector3(0.0, y, 0.001), 0.0008)
		b.box(Vector3(OfficeLayout.PLATE - 0.06, 0.004, 0.0015), steel_dark(), Vector3(0.0, y + high / 2.0 - 0.008, 0.0025), 0.0006)
		b.box(Vector3(OfficeLayout.PLATE - 0.06, 0.004, 0.0015), steel_dark(), Vector3(0.0, y - high / 2.0 + 0.008, 0.0025), 0.0006)
		for bank: int in 3:
			b.add(WorldKit.box_row(Vector3(0.003, 0.04, 0.0006), 16, Vector3(0.0072, 0.0, 0.0)), WorldMats.ink(Color(0.008, 0.008, 0.008)),
					Transform3D(Basis.IDENTITY, Vector3(-0.182 + float(bank) * 0.128, y, 0.0021)))
		for side: float in [-1.0, 1.0]:
			_screw(b, Vector3(side * 0.2335, y, 0.002))
	_meshes["blank"] = b.commit()
	return _meshes["blank"]


static func _screw(b: WorldBatch, at: Vector3) -> void:
	b.rod(0.0045, 0.0028, chrome(), at + Vector3(0.0, 0.0, 0.001), Vector3(90.0, 0.0, 0.0), 10)
	b.box(Vector3(0.0055, 0.001, 0.0008), WorldMats.ink(Color(0.02, 0.02, 0.02)), at + Vector3(0.0, 0.0, 0.0024), 0.0, Vector3(0.0, 0.0, at.y * 900.0))
	b.box(Vector3(0.0055, 0.001, 0.0008), WorldMats.ink(Color(0.02, 0.02, 0.02)), at + Vector3(0.0, 0.0, 0.0024), 0.0, Vector3(0.0, 0.0, at.y * 900.0 + 90.0))


## A PC for the rack from its front. This is a simple one: the detailed case replaces this function. The middle
## of the low edge of the front plate is at the origin, and the front looks to +Z. The lights are in `pc_lights`.
static func pc_front(look: int) -> ArrayMesh:
	var key: String = "pc %d" % look
	if _meshes.has(key):
		return _meshes[key]
	var b: WorldBatch = WorldBatch.new()
	var tall: float = OfficeLayout.UNIT * float(OfficeLayout.PC_UNITS) - 0.0015
	var mid: float = OfficeLayout.UNIT * float(OfficeLayout.PC_UNITS) / 2.0
	var tones: Array[Color] = [Color(0.1, 0.105, 0.115), Color(0.17, 0.175, 0.185), Color(0.5, 0.49, 0.43)]
	var skin: StandardMaterial3D = WorldMats.paint(tones[look], 0.45, 0.0 if look == 2 else 0.3, 5.0, 0.08, 10.0)
	b.box(Vector3(0.43, tall, OfficeLayout.PC_DEEP - 0.01), WorldMats.paint(Color(0.3, 0.31, 0.32), 0.4, 0.7, 6.0, 0.08, 8.0) if look != 2 else skin, Vector3(0.0, mid, -OfficeLayout.PC_DEEP / 2.0), 0.0015)
	b.box(Vector3(OfficeLayout.PLATE, tall, 0.004), skin, Vector3(0.0, mid, 0.0), 0.001)
	for side: float in [-1.0, 1.0]:
		var points: PackedVector3Array = PackedVector3Array()
		for step: int in 9:
			var a: float = PI * float(step) / 8.0
			points.append(Vector3(side * 0.226, mid - cos(a) * 0.046, 0.002 + minf(sin(a) * 0.062, 0.031)))
		b.add(WorldKit.tube(points, 0.0046, 8, 0.005), chrome(), Transform3D.IDENTITY)
		for y: float in [-0.066, 0.066]:
			_screw(b, Vector3(side * 0.2345, mid + y, 0.002))
	# The dark part of the front, a little behind the plate, with two fans.
	var dark_wide: float = 0.302
	b.box(Vector3(dark_wide, tall - 0.022, 0.003), black(), Vector3(-0.056, mid, 0.0015), 0.001)
	for fan: int in 2:
		var middle: Vector3 = Vector3(-0.131 + float(fan) * 0.15, mid, 0.0045)
		var at: Transform3D = Transform3D(Basis.IDENTITY, middle)
		b.rod(0.0665, 0.002, WorldMats.ink(Color(0.006, 0.006, 0.007)), middle - Vector3(0.0, 0.0, 0.0008), Vector3(90.0, 0.0, 0.0), 32)
		b.add(WorldKit.fan_blades(7, 0.018, 0.062, 0.01), WorldMats.paint(Color(0.14, 0.145, 0.155), 0.45), at * WorldBatch.place(Vector3(0.0, 0.0, 0.001), Vector3(0.0, 0.0, 23.0 * float(fan + look))))
		b.rod(0.019, 0.008, WorldMats.paint(Color(0.12, 0.125, 0.13), 0.4), middle, Vector3(90.0, 0.0, 0.0), 20)
		if look == 1:
			continue
		for circle: int in 5:
			b.add(ring(0.016 + float(circle) * 0.0122, 0.0009), chrome(), at * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.008)))
		for spoke: int in 4:
			b.box(Vector3(0.134, 0.0018, 0.0018), chrome(), middle + Vector3(0.0, 0.0, 0.007), 0.0004, Vector3(0.0, 0.0, 45.0 * float(spoke) + 22.0))
	if look == 1:
		# This one has a frame with thin bars in front of its fans.
		b.add(WorldKit.box_row(Vector3(0.0022, tall - 0.03, 0.003), 33, Vector3(0.009, 0.0, 0.0), 0.0006), zinc(), Transform3D(Basis.IDENTITY, Vector3(-0.2, mid, 0.0115)))
		for y: float in [-1.0, 1.0]:
			b.box(Vector3(dark_wide, 0.007, 0.012), skin, Vector3(-0.056, mid + y * (tall / 2.0 - 0.013), 0.008), 0.0015)
		for x: float in [-0.056 - dark_wide / 2.0 + 0.003, -0.056, -0.056 + dark_wide / 2.0 - 0.003]:
			b.box(Vector3(0.006, tall - 0.03, 0.012), skin, Vector3(x, mid, 0.008), 0.0015)
	# The drives in their frames, the button, and two ports.
	for drive: int in 3:
		var y: float = mid - 0.055 + float(drive) * 0.0345
		b.box(Vector3(0.096, 0.031, 0.002), WorldMats.ink(Color(0.01, 0.01, 0.011)), Vector3(0.156, y, 0.002), 0.0)
		b.box(Vector3(0.092, 0.0275, 0.007), WorldMats.paint(Color(0.13, 0.135, 0.145), 0.45, 0.1, 5.0, 0.08, 10.0) if look != 2 else skin, Vector3(0.156, y, 0.004), 0.002)
		b.box(Vector3(0.034, 0.005, 0.003), black(), Vector3(0.136, y - 0.004, 0.0072), 0.001)
		b.box(Vector3(0.012, 0.018, 0.003), zinc(), Vector3(0.18, y, 0.0072), 0.001)
	b.rod(0.0085, 0.002, black(), Vector3(0.19, mid + 0.066, 0.002), Vector3(90.0, 0.0, 0.0), 18)
	b.rod(0.0068, 0.005, chrome(), Vector3(0.19, mid + 0.066, 0.003), Vector3(90.0, 0.0, 0.0), 18)
	# The port of the network cable, low between the fans and the drives.
	b.box(Vector3(0.0155, 0.0135, 0.003), zinc(), Vector3(0.12, mid - 0.077, 0.002), 0.0006)
	_meshes[key] = b.commit()
	return _meshes[key]


## The lights of a PC of the rack in one state of `LIGHTS`. `glow` gives the material of a color: green, blue,
## amber, red, or none.
static func pc_lights(light: String, glow: Callable) -> ArrayMesh:
	var key: String = "pc lights %s" % light
	if _meshes.has(key):
		return _meshes[key]
	var b: WorldBatch = WorldBatch.new()
	var state: Vector3 = OfficeLayout.pc_light()
	var colors: Dictionary[String, String] = {"off": "none", "idle": "green", "busy": "green", "fault": "red"}
	b.box(Vector3(0.0085, 0.0085, 0.003), glow.call(colors[light]), state, 0.001)
	b.box(Vector3(0.006, 0.0035, 0.003), glow.call("amber" if light == "busy" else "none"), state - Vector3(0.016, 0.0, 0.0), 0.0006)
	for drive: int in 3:
		b.box(Vector3(0.0036, 0.0036, 0.002), glow.call("blue" if light == "busy" or (light == "idle" and drive == 0) else "none"),
				Vector3(0.196, OfficeLayout.UNIT * 2.0 - 0.055 + float(drive) * 0.0345 + 0.007, 0.008), 0.0005)
	_meshes[key] = b.commit()
	return _meshes[key]


## The UPS at the foot of a rack: a heavy box of 3 units with a small display.
static func ups(b: WorldBatch, base: Transform3D, lit: Material) -> void:
	var tall: float = OfficeLayout.UNIT * float(OfficeLayout.UPS_UNITS) - 0.0015
	var mid: float = tall / 2.0
	b.box(Vector3(0.43, tall, 0.62), steel_dark(), Vector3(0.0, mid, -0.315), 0.002, Vector3.ZERO, base)
	b.box(Vector3(OfficeLayout.PLATE, tall, 0.012), black(), Vector3(0.0, mid, 0.004), 0.003, Vector3.ZERO, base)
	for side: float in [-1.0, 1.0]:
		b.add(WorldKit.box_row(Vector3(0.13, 0.0032, 0.004), 12, Vector3(0.0, 0.0086, 0.0), 0.001), steel_dark(), base * Transform3D(Basis.IDENTITY, Vector3(side * 0.145, mid - 0.047, 0.011)))
		_screw_at(b, base, Vector3(side * 0.2335, mid, 0.01))
	b.box(Vector3(0.13, 0.1, 0.004), steel_dark(), Vector3(0.0, mid, 0.0115), 0.002, Vector3.ZERO, base)
	b.box(Vector3(0.085, 0.04, 0.002), WorldMats.screen_glass(), Vector3(-0.008, mid + 0.018, 0.0138), 0.001, Vector3.ZERO, base)
	for bar: int in 5:
		b.box(Vector3(0.0095, 0.02, 0.001), lit, Vector3(-0.038 + float(bar) * 0.013, mid + 0.017, 0.0152), 0.0003, Vector3.ZERO, base)
	for button: int in 3:
		b.rod(0.006, 0.003, zinc(), Vector3(-0.03 + float(button) * 0.024, mid - 0.026, 0.0145), Vector3(90.0, 0.0, 0.0), 14, base)
	b.box(Vector3(0.012, 0.004, 0.002), lit, Vector3(0.048, mid - 0.026, 0.0142), 0.0006, Vector3.ZERO, base)


static func _screw_at(b: WorldBatch, base: Transform3D, at: Vector3) -> void:
	b.rod(0.0045, 0.0028, chrome(), at, Vector3(90.0, 0.0, 0.0), 10, base)


## The network switch. The old one is beige and slow, and the new one is dark. `lit` is the light of a
## port with a cable, and `none` that of a free port.
static func switch_box(b: WorldBatch, base: Transform3D, level: int, used: int, lit: Material, none: Material) -> void:
	var tall: float = OfficeLayout.UNIT - 0.0015
	var mid: float = tall / 2.0
	var skin: StandardMaterial3D = WorldProps.beige() if level == 0 else WorldMats.paint(Color(0.12, 0.17, 0.24) if level == 1 else Color(0.3, 0.31, 0.32), 0.4, 0.2, 5.0, 0.08, 10.0)
	var deep: float = 0.26 + 0.08 * float(level)
	b.box(Vector3(0.44, tall, deep), skin, Vector3(0.0, mid, -deep / 2.0), 0.002, Vector3.ZERO, base)
	b.box(Vector3(OfficeLayout.PLATE, tall, 0.004), skin, Vector3(0.0, mid, 0.001), 0.001, Vector3.ZERO, base)
	for side: float in [-1.0, 1.0]:
		_screw_at(b, base, Vector3(side * 0.2335, mid, 0.0035))
	for port: int in 16:
		var at: Vector3 = port_at(port)
		b.box(Vector3(0.0158, 0.0148, 0.002), zinc(), at + Vector3(0.0, 0.0, -0.001), 0.0005, Vector3.ZERO, base)
		b.box(Vector3(0.0128, 0.0118, 0.002), WorldMats.ink(Color(0.01, 0.01, 0.011)), at, 0.0004, Vector3.ZERO, base)
		b.box(Vector3(0.0038, 0.0026, 0.0015), lit if port < used else none, at + Vector3(-0.003, 0.0115, 0.0), 0.0002, Vector3.ZERO, base)
	b.box(Vector3(0.05, 0.02, 0.001), WorldMats.ink(Color(0.7, 0.7, 0.66)), Vector3(0.195, mid + 0.004, 0.0035), 0.0, Vector3.ZERO, base)
	b.box(Vector3(0.036, 0.004, 0.001), WorldMats.ink(Color(0.1, 0.12, 0.2)), Vector3(0.193, mid + 0.005, 0.004), 0.0, Vector3.ZERO, base)


## The middle of a port of the switch, from the middle of the low edge of its front.
static func port_at(port: int) -> Vector3:
	@warning_ignore("integer_division")
	return Vector3(-0.185 + float(port % 8) * 0.0175 + float(port / 8) * 0.158, OfficeLayout.UNIT / 2.0 - 0.003, 0.0035)


## The network cable of one PC: along its front to the side, up at the post, and to a port of the switch.
static func rack_cable(b: WorldBatch, rack: int, place: int) -> void:
	var colors: Array[Color] = [Color(0.04, 0.15, 0.42), Color(0.5, 0.37, 0.04), Color(0.4, 0.045, 0.04), Color(0.4, 0.4, 0.38), Color(0.05, 0.26, 0.11), Color(0.42, 0.16, 0.025)]
	var x: float = OfficeLayout.RACK_X[rack]
	var front: float = OfficeLayout.RACK_FRONT
	var y: float = OfficeLayout.unit_y(OfficeLayout.pc_unit(place)) + OfficeLayout.UNIT * 2.0 - 0.077
	var port: Vector3 = OfficeLayout.unit_place(rack, OfficeLayout.SWITCH_UNIT) * port_at(place)
	var side: float = x - 0.262 - float(place % 3) * 0.0066
	@warning_ignore("integer_division")
	var out: float = front + 0.02 + float(place / 3) * 0.0068
	var sag: float = 0.007 + 0.013 * GaragePlan.chance(place + 3, rack + 2)
	var top: float = port.y
	var curve: Curve3D = Curve3D.new()
	curve.add_point(Vector3(x + 0.12, y, front + 0.004), Vector3.ZERO, Vector3(0.0, 0.0, 0.032))
	curve.add_point(Vector3(x - 0.06, y - 0.004 - sag, front + 0.03), Vector3(0.08, 0.0, 0.0), Vector3(-0.09, 0.0, 0.0))
	curve.add_point(Vector3(side, y + 0.07, out), Vector3(0.0, -0.06, 0.0), Vector3(0.0, 0.05, 0.0))
	for tie: float in [0.62, 1.02, 1.42]:
		if tie > y + 0.14:
			curve.add_point(Vector3(side + 0.002, tie, out), Vector3(0.0, -0.06, 0.0), Vector3(0.0, 0.06, 0.0))
	curve.add_point(Vector3(side - sag * 0.3, top - 0.09, out + sag * 0.4), Vector3(0.0, -0.05, 0.0), Vector3(0.0, 0.05, 0.0))
	curve.add_point(port + Vector3(0.0, 0.0, 0.012), Vector3(-0.012, -0.03, 0.05), Vector3.ZERO)
	b.add(WorldKit.tube(curve.tessellate(4, 3.0), 0.0029, 7, 0.014), WorldMats.paint(colors[place], 0.5, 0.0, 5.0, 0.05, 9.0))
	for plug: Vector3 in [port + Vector3(0.0, 0.0, 0.007), Vector3(x + 0.12, y, front + 0.01)]:
		b.box(Vector3(0.0112, 0.009, 0.018), WorldMats.paint(Color(0.55, 0.57, 0.58), 0.25), plug, 0.0012)


## The ties that hold the cables at the post.
static func cable_ties(b: WorldBatch, rack: int, to: float) -> void:
	for tie: float in [0.62, 1.02, 1.42]:
		if tie < to:
			b.box(Vector3(0.027, 0.005, 0.024), black(), Vector3(OfficeLayout.RACK_X[rack] - 0.267, tie, OfficeLayout.RACK_FRONT + 0.0225), 0.002, Vector3(0.0, 0.0, 4.0 - tie * 5.0))
			b.box(Vector3(0.008, 0.007, 0.006), black(), Vector3(OfficeLayout.RACK_X[rack] - 0.258, tie, OfficeLayout.RACK_FRONT + 0.036), 0.001)


# ------------------------------------------------------------------- the desks

## An office desk: a worn top, a frame of steel, and a box with three drawers at one side.
static func desk(b: WorldBatch, base: Transform3D, drawers_at: float) -> void:
	var size: Vector3 = OfficeLayout.DESK
	var top: StandardMaterial3D = WorldMats.scan("plywood", "1k", 1.1, Color(0.7, 0.52, 0.36))
	b.box(Vector3(size.x, 0.026, size.z), top, Vector3(0.0, size.y - 0.013, 0.0), 0.003, Vector3.ZERO, base)
	b.box(Vector3(size.x + 0.002, 0.018, size.z + 0.002), WorldMats.paint(Color(0.07, 0.06, 0.055), 0.5), Vector3(0.0, size.y - 0.0135, 0.0), 0.002, Vector3.ZERO, base)
	for x: float in [-size.x / 2.0 + 0.06, size.x / 2.0 - 0.06]:
		b.box(Vector3(0.05, 0.035, size.z - 0.06), WorldProps.frame_steel(), Vector3(x, 0.03, 0.0), 0.005, Vector3.ZERO, base)
		b.box(Vector3(0.05, 0.03, size.z - 0.1), WorldProps.frame_steel(), Vector3(x, size.y - 0.043, 0.0), 0.004, Vector3.ZERO, base)
		for z: float in [-0.16, -0.08]:
			b.box(Vector3(0.028, size.y - 0.08, 0.045), WorldProps.frame_steel(), Vector3(x, size.y / 2.0 - 0.01, z), 0.004, Vector3.ZERO, base)
		for z: float in [-size.z / 2.0 + 0.05, size.z / 2.0 - 0.05]:
			b.rod(0.016, 0.014, black(), Vector3(x, 0.007, z), Vector3.ZERO, 12, base)
	b.box(Vector3(size.x - 0.18, 0.34, 0.016), WorldMats.paint(Color(0.3, 0.31, 0.32), 0.5, 0.2, 5.0, 0.08, 9.0), Vector3(0.0, 0.52, -0.2), 0.002, Vector3.ZERO, base)
	var gray: StandardMaterial3D = WorldMats.paint(Color(0.38, 0.39, 0.38), 0.45, 0.2, 5.0, 0.09, 9.0)
	var at: Transform3D = base * Transform3D(Basis.IDENTITY, Vector3(drawers_at, 0.0, 0.03))
	b.box(Vector3(0.4, 0.54, 0.5), gray, Vector3(0.0, 0.335, 0.0), 0.005, Vector3.ZERO, at)
	b.box(Vector3(0.36, 0.03, 0.46), black(), Vector3(0.0, 0.055, 0.0), 0.002, Vector3.ZERO, at)
	for x: float in [-0.16, 0.16]:
		for z: float in [-0.19, 0.19]:
			b.rod(0.02, 0.02, black(), Vector3(x, 0.02, z), Vector3(0.0, 0.0, 90.0), 12, at)
	for drawer: int in 3:
		var y: float = 0.165 + float(drawer) * 0.17
		b.box(Vector3(0.388, 0.003, 0.004), black(), Vector3(0.0, y - 0.084, 0.249), 0.0, Vector3.ZERO, at)
		# One drawer does not close.
		var out: float = 0.022 if drawer == 1 else 0.0
		b.box(Vector3(0.386, 0.162, 0.016), gray, Vector3(0.0, y, 0.254 + out), 0.004, Vector3.ZERO, at)
		b.box(Vector3(0.11, 0.022, 0.004), black(), Vector3(0.0, y + 0.03, 0.262 + out), 0.003, Vector3.ZERO, at)
		b.box(Vector3(0.115, 0.007, 0.012), chrome(), Vector3(0.0, y + 0.04, 0.265 + out), 0.002, Vector3.ZERO, at)
	b.rod(0.008, 0.004, chrome(), Vector3(0.15, 0.565, 0.263), Vector3(90.0, 0.0, 0.0), 12, at)
	# The top has the ring of a cup, and its paint is off at a corner.
	sheet(b, Vector2(0.4, 0.3), mark("scuffs"), base * lies(Vector3(-0.3, size.y + 0.0008, 0.16), 20.0))


## A stack of papers that nobody made straight.
static func papers(b: WorldBatch, base: Transform3D, count: int) -> void:
	for page: int in count:
		var turn: float = (GaragePlan.chance(page, 9) - 0.5) * 16.0
		sheet(b, Vector2(0.21, 0.297), paper(), base * lies(Vector3((GaragePlan.chance(page, 3) - 0.5) * 0.02, 0.0012 + float(page) * 0.0012, (GaragePlan.chance(page, 5) - 0.5) * 0.02), turn))


## A jacket that hangs on the back of a chair. `base` is the place of the chair of `WorldProps.chair`.
static func jacket(b: WorldBatch, base: Transform3D, color: Color) -> void:
	var fabric: StandardMaterial3D = cloth(color)
	var up: Transform3D = base * WorldBatch.place(Vector3(0.0, 1.075, -0.262), Vector3(-9.0, 0.0, 0.0))
	# The body goes around the back of the chair. Long folds start at the corners of the chair, where the cloth hangs.
	var body: Callable = func(u: float, v: float) -> Vector3:
		var a: float = TAU * u
		var fall: float = smoothstep(0.0, 0.05, v)
		var wide: float = lerpf(0.17, 0.222, fall) - 0.012 * sin(PI * v)
		var deep: float = lerpf(0.034, 0.062, fall) + 0.012 * v
		var deepness: float = 0.008 * smoothstep(0.08, 0.95, v)
		var fold: float = (1.0 - 2.0 * absf(sin(a * 3.5 + 0.8 + v * 0.9))) * deepness + (1.0 - 2.0 * absf(sin(a * 6.0 + 2.1 - v * 2.2))) * deepness * 0.6
		# Cloth that rests on the top of the chair makes short folds across it.
		fold += 0.004 * sin(v * 38.0 + a * 2.0) * smoothstep(0.02, 0.1, v) * (1.0 - smoothstep(0.2, 0.42, v))
		var shape: Vector2 = Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.55), signf(sin(a)) * pow(absf(sin(a)), 0.8))
		var hem: float = 0.014 * sin(a * 2.0 + 0.6) + 0.007 * sin(a * 7.0)
		return Vector3(shape.x * (wide + fold), -0.56 * v + hem * v * v - 0.012 * absf(cos(a)) * (1.0 - v), shape.y * (deep + fold))
	b.add(skin(body, 84, 30), fabric, up)
	for side: float in [-1.0, 1.0]:
		var sleeve: Callable = func(u: float, v: float) -> Vector3:
			var a: float = TAU * u
			# The folds at the elbow are close to each other. The end of the sleeve is flat.
			var bend: float = exp(-pow((v - 0.48) / 0.17, 2.0))
			var thick: float = lerpf(0.05, 0.037, v) * (1.0 + 0.055 * bend * sin(v * 47.0 + sin(a + 0.6) * 3.2 + sin(a * 2.0) * 1.4) + 0.05 * sin(a * 2.0 + v * 5.0) + 0.03 * sin(a * 5.0 - v * 11.0))
			if v < 0.12:
				thick *= smoothstep(-0.05, 0.12, v)
			var out: float = 0.182 + 0.044 * smoothstep(0.0, 0.25, v) - 0.012 * smoothstep(0.5, 1.0, v)
			return Vector3(side * out + cos(a) * thick * 0.7, -0.045 - 0.56 * v, -0.008 + 0.03 * sin(v * 2.6) + sin(a) * thick)
		b.add(skin(sleeve, 24, 44), fabric, up)
		# The band at the end of the sleeve, with its button.
		b.add(skin(func(u: float, v: float) -> Vector3:
			var a: float = TAU * u
			return Vector3(side * 0.214 + cos(a) * 0.03, -0.575 - 0.034 * v, 0.007 + sin(a) * 0.042), 20, 2), fabric, up)
		b.rod(0.007, 0.003, black(), Vector3(side * 0.245, -0.592, 0.007), Vector3(0.0, 0.0, 90.0), 10, up)
	# The collar stands, folds over, and lies on the back.
	var collar: Callable = func(u: float, v: float) -> Vector3:
		var a: float = TAU * u
		var over: float = smoothstep(0.35, 1.0, v)
		var high: float = 0.034 * sin(PI * minf(v / 0.7, 1.0) * 0.5) - 0.066 * over * over
		return Vector3(cos(a) * (0.1 + 0.036 * over), high + 0.007 * cos(a * 2.0), sin(a) * (0.03 + 0.032 * over))
	b.add(skin(collar, 40, 10), fabric, up)
	# The seam across the shoulders, the seam of the back, and the loop.
	var thread: StandardMaterial3D = cloth(color.darkened(0.45))
	b.box(Vector3(0.36, 0.0025, 0.002), thread, Vector3(0.0, -0.125, -0.0655), 0.0, Vector3.ZERO, up)
	b.box(Vector3(0.05, 0.018, 0.0015), OfficeProps.paper(), Vector3(0.0, -0.004, 0.026), 0.0, Vector3(-12.0, 0.0, 0.0), up)


## A sheet of paper that somebody made into a ball. It lies on the floor at `at`.
static func paper_ball(b: WorldBatch, at: Vector3, radius: float) -> void:
	var folds: FastNoiseLite = FastNoiseLite.new()
	folds.noise_type = FastNoiseLite.TYPE_CELLULAR
	folds.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	folds.frequency = 1.25
	folds.seed = int(absf(at.x) * 1000.0)
	var ball: Callable = func(u: float, v: float) -> Vector3:
		var way: Vector3 = Vector3(sin(PI * v) * cos(TAU * u), cos(PI * v), sin(PI * v) * sin(TAU * u))
		return way * radius * (1.12 + 0.62 * folds.get_noise_3dv(way * 1.4))
	b.add(skin(ball, 34, 20), paper(), WorldBatch.place(at + Vector3(0.0, radius * 0.82, 0.0), Vector3(20.0, at.z * 200.0, 35.0)))


## The emergency lamp: a box with a battery and two heads that turn. `base` is the middle of its back.
static func emergency_lamp(b: WorldBatch, base: Transform3D, lit: Material) -> void:
	b.box(Vector3(0.27, 0.11, 0.07), white_plastic(), Vector3(0.0, 0.0, 0.035), 0.008, Vector3.ZERO, base)
	b.box(Vector3(0.08, 0.03, 0.002), WorldMats.ink(Color(0.05, 0.28, 0.14)), Vector3(-0.06, -0.012, 0.0708), 0.0, Vector3.ZERO, base)
	b.rod(0.006, 0.004, black(), Vector3(0.08, -0.02, 0.071), Vector3(90.0, 0.0, 0.0), 12, base)
	for side: float in [-1.0, 1.0]:
		var head: Transform3D = base * WorldBatch.place(Vector3(side * 0.1, 0.085, 0.06), Vector3(38.0, side * 12.0 - 12.0, 0.0))
		b.rod(0.009, 0.04, black(), Vector3(side * 0.1, 0.066, 0.045), Vector3.ZERO, 10, base)
		b.rod(0.043, 0.05, white_plastic(), Vector3.ZERO, Vector3(90.0, 0.0, 0.0), 26, head)
		b.rod(0.046, 0.008, black(), Vector3(0.0, 0.0, 0.026), Vector3(90.0, 0.0, 0.0), 26, head)
		b.rod(0.037, 0.004, lit, Vector3(0.0, 0.0, 0.03), Vector3(90.0, 0.0, 0.0), 26, head)


## A smooth skin from a function of two values from 0 to 1. The first value goes around the body.
static func skin(shape: Callable, around: int, along: int) -> ArrayMesh:
	var points: PackedVector3Array = PackedVector3Array()
	for row: int in along + 1:
		for column: int in around:
			points.append(shape.call(float(column) / float(around), float(row) / float(along)))
	var normals: PackedVector3Array = PackedVector3Array()
	for row: int in along + 1:
		var middle: Vector3 = Vector3.ZERO
		for column: int in around:
			middle += points[row * around + column] / float(around)
		for column: int in around:
			var across: Vector3 = points[row * around + (column + 1) % around] - points[row * around + (column + around - 1) % around]
			var down: Vector3 = points[mini(row + 1, along) * around + column] - points[maxi(row - 1, 0) * around + column]
			var n: Vector3 = across.cross(down).normalized()
			normals.append(n if n.dot(points[row * around + column] - middle) >= 0.0 else -n)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row: int in along:
		for column: int in around:
			var a: int = row * around + column
			var c: int = row * around + (column + 1) % around
			WorldKit.quad(st, points[a], points[c], points[c + around], points[a + around], normals[a], normals[c], normals[c + around], normals[a + around])
	return WorldKit.finish(st)


# ------------------------------------------------------------------- the room

## A cooling unit on the back wall. Its pipes go into the wall behind it.
static func cooler(b: WorldBatch, base: Transform3D, lit: Material) -> void:
	var size: Vector3 = OfficeLayout.COOLER
	var shell: StandardMaterial3D = WorldMats.paint(Color(0.74, 0.73, 0.67), 0.38, 0.0, 4.0, 0.03, 6.0)
	# The body is round at its front. Its low edge goes back to the wall.
	var profile: Array[Vector2] = [Vector2(0.0, 0.145), Vector2(0.16, 0.145), Vector2(0.2, 0.128), Vector2(0.219, 0.09), Vector2(0.22, -0.05), Vector2(0.205, -0.098), Vector2(0.15, -0.14), Vector2(0.0, -0.145)]
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = size.x / 2.0
	var normals: Array[Vector3] = []
	for index: int in profile.size():
		var way: Vector2 = profile[mini(index + 1, profile.size() - 1)] - profile[maxi(index - 1, 0)]
		normals.append(Vector3(0.0, way.x, -way.y).normalized())
	for index: int in profile.size() - 1:
		var p: Vector2 = profile[index]
		var q: Vector2 = profile[index + 1]
		WorldKit.quad(st, Vector3(-half, p.y, p.x), Vector3(half, p.y, p.x), Vector3(half, q.y, q.x), Vector3(-half, q.y, q.x), normals[index], normals[index], normals[index + 1], normals[index + 1])
		for side: float in [-1.0, 1.0]:
			var n: Vector3 = Vector3(side, 0.0, 0.0)
			WorldKit.tri(st, Vector3(side * half, 0.0, 0.0), Vector3(side * half, p.y, p.x), Vector3(side * half, q.y, q.x), n, n, n)
	b.add(WorldKit.finish(st), shell, base)
	# The seams of the front cover and of the two ends.
	var seam: StandardMaterial3D = WorldMats.ink(Color(0.16, 0.15, 0.13))
	b.box(Vector3(size.x - 0.05, 0.0018, 0.002), seam, Vector3(0.0, -0.052, 0.2197), 0.0, Vector3.ZERO, base)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(0.0018, 0.14, 0.002), seam, Vector3(side * (half - 0.025), 0.02, 0.2192), 0.0, Vector3.ZERO, base)
	b.add(WorldKit.box_row(Vector3(0.006, 0.002, 0.12), 52, Vector3(0.016, 0.0, 0.0)), black(), base * Transform3D(Basis.IDENTITY, Vector3(-0.408, 0.1448, 0.09)))
	# The opening for the air: a dark hole, one long flap that is open, and small ones behind it.
	b.box(Vector3(size.x - 0.11, 0.052, 0.004), WorldMats.ink(Color(0.012, 0.012, 0.013)), Vector3(0.0, -0.107, 0.189), 0.0, Vector3(48.0, 0.0, 0.0), base)
	b.box(Vector3(size.x - 0.12, 0.004, 0.056), shell, Vector3(0.0, -0.138, 0.207), 0.0015, Vector3(32.0, 0.0, 0.0), base)
	b.add(WorldKit.box_row(Vector3(0.002, 0.036, 0.02), 18, Vector3(0.043, 0.0, 0.0)), white_plastic(), base * WorldBatch.place(Vector3(-0.366, -0.106, 0.188), Vector3(48.0, 0.0, 0.0)))
	b.box(Vector3(0.07, 0.012, 0.0015), WorldMats.ink(Color(0.2, 0.25, 0.36)), Vector3(-0.33, -0.022, 0.2205), 0.0, Vector3.ZERO, base)
	b.box(Vector3(0.05, 0.016, 0.001), WorldMats.screen_glass(), Vector3(0.33, -0.026, 0.2205), 0.0, Vector3.ZERO, base)
	b.box(Vector3(0.006, 0.004, 0.0015), lit, Vector3(0.342, -0.026, 0.2212), 0.0005, Vector3.ZERO, base)
	# The pipes with their cover: a short way to the side and into the wall.
	b.box(Vector3(0.05, 0.075, 0.075), white_plastic(), Vector3(half + 0.02, -0.06, 0.05), 0.006, Vector3.ZERO, base)
	b.rod(0.052, 0.016, white_plastic(), Vector3(half + 0.02, -0.06, 0.008), Vector3(90.0, 0.0, 0.0), 24, base)
	sheet(b, Vector2(0.42, 0.34), mark("drips"), base * Transform3D(Basis.IDENTITY, Vector3(half - 0.16, -0.31, 0.0015)))


## A radiator below the window: a row of bent plates, with the valve and the pipes.
static func radiator(b: WorldBatch, base: Transform3D, long: float) -> void:
	var enamel: StandardMaterial3D = WorldMats.paint(Color(0.68, 0.66, 0.58), 0.4, 0.0, 6.0, 0.12, 6.0)
	var count: int = int(long / 0.06)
	for rib: int in count:
		var x: float = (float(rib) - float(count - 1) / 2.0) * 0.06
		b.box(Vector3(0.044, 0.56, 0.028), enamel, Vector3(x, 0.4, 0.118), 0.012, Vector3.ZERO, base)
		b.box(Vector3(0.044, 0.56, 0.028), enamel, Vector3(x, 0.4, 0.062), 0.012, Vector3.ZERO, base)
		b.box(Vector3(0.03, 0.05, 0.08), enamel, Vector3(x, 0.65, 0.09), 0.012, Vector3.ZERO, base)
	for y: float in [0.16, 0.64]:
		b.rod(0.019, long, enamel, Vector3(0.0, y, 0.09), Vector3(0.0, 0.0, 90.0), 12, base)
	b.rod(0.011, 0.16, zinc(), Vector3(long / 2.0 + 0.03, 0.08, 0.09), Vector3.ZERO, 12, base)
	b.rod(0.021, 0.055, WorldProps.beige(), Vector3(long / 2.0 + 0.065, 0.16, 0.09), Vector3(0.0, 0.0, 90.0), 14, base)
	b.rod(0.015, 0.04, zinc(), Vector3(long / 2.0 + 0.03, 0.16, 0.09), Vector3(0.0, 0.0, 90.0), 12, base)


## A red bottle against fire, on its hook at a wall.
static func extinguisher(b: WorldBatch, base: Transform3D) -> void:
	var red: StandardMaterial3D = WorldMats.paint(Color(0.42, 0.025, 0.02), 0.3, 0.0, 6.0, 0.06, 6.0)
	b.add(WorldKit.lathe(PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.06, 0.0), Vector2(0.068, 0.008), Vector2(0.068, 0.36), Vector2(0.058, 0.4), Vector2(0.03, 0.425), Vector2(0.022, 0.44), Vector2(0.0, 0.44),
	]), 28), red, base * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.085)))
	b.box(Vector3(0.09, 0.13, 0.001), WorldMats.ink(Color(0.68, 0.66, 0.58)), Vector3(0.0, 0.21, 0.1535), 0.0, Vector3.ZERO, base)
	b.box(Vector3(0.07, 0.02, 0.001), WorldMats.ink(Color(0.42, 0.03, 0.02)), Vector3(0.0, 0.25, 0.1545), 0.0, Vector3.ZERO, base)
	b.rod(0.018, 0.05, chrome(), Vector3(0.0, 0.46, 0.085), Vector3.ZERO, 14, base)
	b.box(Vector3(0.022, 0.012, 0.13), black(), Vector3(0.0, 0.495, 0.12), 0.003, Vector3(14.0, 0.0, 0.0), base)
	b.box(Vector3(0.022, 0.01, 0.11), black(), Vector3(0.0, 0.472, 0.125), 0.003, Vector3(-8.0, 0.0, 0.0), base)
	b.add(WorldKit.tube(PackedVector3Array([
		Vector3(0.02, 0.465, 0.085), Vector3(0.075, 0.44, 0.1), Vector3(0.085, 0.3, 0.11), Vector3(0.078, 0.12, 0.11),
	]), 0.009, 8, 0.02), black(), base)
	b.rod(0.014, 0.05, black(), Vector3(0.078, 0.1, 0.11), Vector3.ZERO, 12, base)
	b.box(Vector3(0.05, 0.2, 0.012), zinc(), Vector3(0.0, 0.34, 0.008), 0.002, Vector3.ZERO, base)


## A double socket on a wall.
static func socket(b: WorldBatch, base: Transform3D) -> void:
	b.box(Vector3(0.15, 0.08, 0.014), white_plastic(), Vector3(0.0, 0.0, 0.007), 0.004, Vector3.ZERO, base)
	for side: float in [-0.036, 0.036]:
		b.rod(0.021, 0.002, WorldProps.beige_dark(), Vector3(side, 0.0, 0.0142), Vector3(90.0, 0.0, 0.0), 20, base)
		for hole: float in [-0.0085, 0.0085]:
			b.rod(0.0026, 0.002, WorldMats.ink(Color(0.01, 0.01, 0.01)), Vector3(side + hole, 0.0, 0.0148), Vector3(90.0, 0.0, 0.0), 8, base)


## A bin of thin steel with paper in it.
static func bin(b: WorldBatch, base: Transform3D) -> void:
	b.add(WorldKit.lathe(PackedVector2Array([
		Vector2(0.0, 0.006), Vector2(0.105, 0.0), Vector2(0.135, 0.29), Vector2(0.14, 0.295), Vector2(0.14, 0.3), Vector2(0.131, 0.3), Vector2(0.1, 0.012), Vector2(0.0, 0.012),
	]), 30), WorldMats.paint(Color(0.13, 0.135, 0.14), 0.45, 0.4, 5.0, 0.1, 9.0), base)
	for ball: int in 6:
		WorldProps.paper_ball(b, base * Vector3(sin(float(ball) * 2.4) * 0.065, 0.19 + float(ball % 3) * 0.03, cos(float(ball) * 2.4) * 0.065), 0.045)


## A box of card. `open` from 0 to 1 is how far its flaps stand up, and 0 is a closed box with tape.
static func carton(b: WorldBatch, base: Transform3D, size: Vector3, open: float = 0.0) -> void:
	var wall_thick: float = 0.005
	var brown: StandardMaterial3D = card()
	var tape: StandardMaterial3D = WorldMats.paint(Color(0.55, 0.43, 0.25), 0.3, 0.0, 6.0, 0.25, 9.0)
	if open <= 0.0:
		b.box(size, brown, Vector3(0.0, size.y / 2.0, 0.0), 0.004, Vector3.ZERO, base)
		b.box(Vector3(0.0022, 0.0008, size.z - 0.004), black(), Vector3(0.0, size.y, 0.0), 0.0, Vector3.ZERO, base)
		b.box(Vector3(0.05, 0.001, size.z + 0.001), tape, Vector3(0.0, size.y, 0.0), 0.0, Vector3.ZERO, base)
		for side: float in [-1.0, 1.0]:
			b.box(Vector3(0.05, 0.075, 0.001), tape, Vector3(0.0, size.y - 0.037, side * size.z / 2.0), 0.0, Vector3(0.0, 0.0, side * 1.5), base)
	else:
		b.box(Vector3(size.x, wall_thick, size.z), brown, Vector3(0.0, wall_thick / 2.0, 0.0), 0.0, Vector3.ZERO, base)
		for side: float in [-1.0, 1.0]:
			b.box(Vector3(wall_thick, size.y, size.z), brown, Vector3(side * (size.x - wall_thick) / 2.0, size.y / 2.0, 0.0), 0.001, Vector3.ZERO, base)
			b.box(Vector3(size.x, size.y, wall_thick), brown, Vector3(0.0, size.y / 2.0, side * (size.z - wall_thick) / 2.0), 0.001, Vector3.ZERO, base)
			# A flap turns around the top edge of its wall.
			var lean: float = lerpf(20.0, 118.0, open) + side * 14.0
			var edge: Transform3D = base * WorldBatch.place(Vector3(side * size.x / 2.0, size.y, 0.0), Vector3(0.0, 0.0, -side * lean))
			b.box(Vector3(wall_thick, size.x * 0.48, size.z - 0.008), brown, Vector3(0.0, size.x * 0.24, 0.0), 0.001, Vector3.ZERO, edge)
			var other: Transform3D = base * WorldBatch.place(Vector3(0.0, size.y, side * size.z / 2.0), Vector3(side * (lean - 26.0), 0.0, 0.0))
			b.box(Vector3(size.x - 0.008, size.x * 0.44, wall_thick), brown, Vector3(0.0, size.x * 0.22, 0.0), 0.001, Vector3.ZERO, other)
	# The print of the maker: two arrows and a line, and a label for the way.
	var ink: StandardMaterial3D = WorldMats.ink(Color(0.13, 0.09, 0.055))
	var face: float = size.z / 2.0 + 0.0006
	for arrow: int in 2:
		var at: Vector3 = Vector3(size.x * 0.36 - float(arrow) * 0.036, size.y * 0.72, face)
		b.box(Vector3(0.006, 0.034, 0.0004), ink, at, 0.0, Vector3.ZERO, base)
		for side: float in [-1.0, 1.0]:
			b.box(Vector3(0.006, 0.019, 0.0004), ink, at + Vector3(side * 0.006, 0.013, 0.0), 0.0, Vector3(0.0, 0.0, side * 42.0), base)
	b.box(Vector3(0.076, 0.004, 0.0004), ink, Vector3(size.x * 0.36 - 0.018, size.y * 0.72 - 0.026, face), 0.0, Vector3.ZERO, base)
	b.box(Vector3(0.1, 0.07, 0.0006), WorldMats.ink(Color(0.74, 0.73, 0.68)), Vector3(-size.x * 0.26, size.y * 0.42, face), 0.0, Vector3(0.0, 0.0, 2.0), base)
	b.add(WorldKit.box_row(Vector3(0.0022, 0.022, 0.0004), 16, Vector3(0.0048, 0.0, 0.0)), WorldMats.ink(Color(0.03, 0.03, 0.03)), base * WorldBatch.place(Vector3(-size.x * 0.26 - 0.036, size.y * 0.42 - 0.014, face + 0.0006), Vector3(0.0, 0.0, 2.0)))
	for line: int in 2:
		b.box(Vector3(0.06 - float(line) * 0.02, 0.004, 0.0004), WorldMats.ink(Color(0.08, 0.08, 0.09)), Vector3(-size.x * 0.26 - 0.01 - float(line) * 0.01, size.y * 0.42 + 0.02 - float(line) * 0.009, face + 0.0006), 0.0, Vector3(0.0, 0.0, 2.0), base)


# ------------------------------------------------------------------- the things of the dentist

## A cushion with a seam around it.
static func _cushion(b: WorldBatch, size: Vector3, at: Vector3, turn: Vector3, base: Transform3D, r: float) -> void:
	var hide: StandardMaterial3D = WorldMats.paint(Color(0.055, 0.2, 0.175), 0.4, 0.0, 5.0, 0.22, 11.0)
	var place: Transform3D = base * WorldBatch.place(at, turn)
	b.box(size, hide, Vector3.ZERO, r, Vector3.ZERO, place)
	var points: PackedVector3Array = PackedVector3Array()
	for point: Vector2 in WorldKit.round_rect(Vector2(size.x - r * 0.35, size.z - r * 0.35), r):
		points.append(Vector3(point.x, size.y / 2.0 - r * 0.55, point.y))
	points.append(points[0])
	b.add(WorldKit.tube(points, 0.0036, 6, 0.03), WorldMats.paint(Color(0.035, 0.14, 0.125), 0.45), place)


## The chair that the last tenant left, with its lamp, its tray, and its bowl.
static func dentist_chair(b: WorldBatch, base: Transform3D) -> void:
	var enamel: StandardMaterial3D = WorldMats.paint(Color(0.62, 0.6, 0.51), 0.32, 0.0, 6.0, 0.06, 6.0)
	b.add(WorldKit.lathe(PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.32, 0.0), Vector2(0.325, 0.012), Vector2(0.31, 0.03), Vector2(0.2, 0.05), Vector2(0.12, 0.07), Vector2(0.1, 0.095), Vector2(0.1, 0.2), Vector2(0.0, 0.2),
	]), 44), enamel, base)
	b.rod(0.065, 0.2, chrome(), Vector3(0.0, 0.26, 0.0), Vector3.ZERO, 28, base)
	for bolt: int in 4:
		b.rod(0.012, 0.012, zinc(), Vector3(cos(TAU * (float(bolt) + 0.4) / 4.0), 0.0, sin(TAU * (float(bolt) + 0.4) / 4.0)) * 0.21 + Vector3(0.0, 0.052, 0.0), Vector3.ZERO, 6, base)
	b.box(Vector3(0.36, 0.075, 0.52), enamel, Vector3(0.0, 0.385, 0.02), 0.028, Vector3.ZERO, base)
	b.box(Vector3(0.09, 0.05, 0.66), enamel, Vector3(0.0, 0.33, 0.44), 0.015, Vector3(16.0, 0.0, 0.0), base)
	b.box(Vector3(0.11, 0.56, 0.05), enamel, Vector3(0.0, 0.67, -0.46), 0.015, Vector3(-42.0, 0.0, 0.0), base)
	_cushion(b, Vector3(0.53, 0.11, 0.54), Vector3(0.0, 0.475, 0.02), Vector3(3.0, 0.0, 0.0), base, 0.045)
	_cushion(b, Vector3(0.5, 0.1, 0.44), Vector3(0.0, 0.415, 0.49), Vector3(17.0, 0.0, 0.0), base, 0.042)
	_cushion(b, Vector3(0.45, 0.085, 0.34), Vector3(0.0, 0.285, 0.85), Vector3(24.0, 0.0, 0.0), base, 0.036)
	_cushion(b, Vector3(0.52, 0.11, 0.7), Vector3(0.0, 0.755, -0.43), Vector3(48.0, 0.0, 0.0), base, 0.046)
	# The part for the head, on two rods.
	for side: float in [-0.05, 0.05]:
		b.rod(0.009, 0.24, chrome(), Vector3(side, 1.04, -0.7), Vector3(-42.0, 0.0, 0.0), 10, base)
	_cushion(b, Vector3(0.27, 0.085, 0.19), Vector3(0.0, 1.14, -0.77), Vector3(52.0, 0.0, 0.0), base, 0.036)
	b.box(Vector3(0.46, 0.006, 0.1), chrome(), Vector3(0.0, 0.2, 1.0), 0.002, Vector3(24.0, 0.0, 0.0), base)
	for side: float in [-1.0, 1.0]:
		b.add(WorldKit.tube(PackedVector3Array([
			Vector3(side * 0.19, 0.4, -0.12), Vector3(side * 0.32, 0.43, -0.15), Vector3(side * 0.33, 0.6, -0.15), Vector3(side * 0.33, 0.675, -0.12),
		]), 0.014, 10, 0.03), chrome(), base)
		_cushion(b, Vector3(0.075, 0.04, 0.38), Vector3(side * 0.33, 0.7, -0.02), Vector3.ZERO, base, 0.018)
	# Tape covers a cut in the seat.
	b.box(Vector3(0.05, 0.001, 0.17), WorldMats.paint(Color(0.3, 0.31, 0.32), 0.4, 0.4, 6.0, 0.4, 9.0), Vector3(0.13, 0.5305, 0.06), 0.0, Vector3(3.0, 24.0, 0.0), base)
	# The column with the lamp, the tray, and the bowl.
	var foot: Vector3 = Vector3(0.56, 0.0, -0.42)
	b.add(WorldKit.lathe(PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.17, 0.012), Vector2(0.06, 0.03), Vector2(0.034, 0.05), Vector2(0.034, 1.72), Vector2(0.028, 1.74), Vector2(0.0, 1.74)]), 28), enamel, base * Transform3D(Basis.IDENTITY, foot))
	b.box(Vector3(0.16, 0.34, 0.15), enamel, foot + Vector3(0.0, 0.62, 0.0), 0.024, Vector3.ZERO, base)
	b.add(WorldKit.lathe(PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(0.03, 0.0), Vector2(0.05, 0.02), Vector2(0.115, 0.055), Vector2(0.12, 0.062), Vector2(0.112, 0.06), Vector2(0.05, 0.028), Vector2(0.0, 0.02),
	]), 30), WorldProps.white_enamel(), base * Transform3D(Basis.IDENTITY, foot + Vector3(-0.16, 0.79, 0.03)))
	b.add(WorldKit.tube(PackedVector3Array([foot + Vector3(-0.06, 0.78, 0.0), foot + Vector3(-0.08, 0.93, 0.0), foot + Vector3(-0.13, 0.95, 0.02), foot + Vector3(-0.15, 0.9, 0.03)]), 0.006, 8, 0.01), chrome(), base)
	for hose: int in 3:
		var x: float = -0.045 + float(hose) * 0.045
		b.add(WorldKit.tube(PackedVector3Array([
			foot + Vector3(x, 0.66, 0.08), foot + Vector3(x, 0.55, 0.16), foot + Vector3(x * 1.2, 0.36, 0.14), foot + Vector3(x, 0.46, 0.08),
		]), 0.006, 7, 0.012, 0.14), WorldMats.paint(Color(0.32, 0.33, 0.33), 0.5), base)
		b.rod(0.009, 0.1, chrome(), foot + Vector3(x, 0.72, 0.09), Vector3(-12.0, 0.0, 0.0), 12, base)
	# The arm with the lamp hangs a little low.
	b.add(WorldKit.tube(PackedVector3Array([
		foot + Vector3(0.0, 1.7, 0.0), foot + Vector3(-0.02, 1.84, 0.03), foot + Vector3(-0.16, 1.9, 0.18), foot + Vector3(-0.36, 1.84, 0.4), foot + Vector3(-0.45, 1.72, 0.49),
	]), 0.014, 10, 0.02), enamel, base)
	var head: Transform3D = base * WorldBatch.place(foot + Vector3(-0.47, 1.66, 0.51), Vector3(24.0, 38.0, 8.0))
	b.add(WorldKit.lathe(PackedVector2Array([
		Vector2(0.0, 0.07), Vector2(0.04, 0.068), Vector2(0.1, 0.045), Vector2(0.142, 0.006), Vector2(0.145, -0.004), Vector2(0.138, -0.004), Vector2(0.095, 0.034), Vector2(0.0, 0.05),
	]), 38), enamel, head)
	b.add(WorldKit.lathe(PackedVector2Array([Vector2(0.0, 0.002), Vector2(0.132, 0.002), Vector2(0.132, 0.006), Vector2(0.0, 0.006)]), 34), WorldMats.paint(Color(0.5, 0.52, 0.52), 0.12, 0.0, 6.0, 0.1, 9.0), head)
	b.add(WorldKit.tube(PackedVector3Array([Vector3(-0.15, 0.03, 0.02), Vector3(-0.19, 0.02, 0.06), Vector3(-0.17, 0.0, 0.12)]), 0.007, 8, 0.02), chrome(), head)
	# The tray for the tools, with two of them still on it.
	b.add(WorldKit.tube(PackedVector3Array([foot + Vector3(0.0, 1.0, 0.03), foot + Vector3(-0.03, 1.0, 0.3), foot + Vector3(-0.2, 0.99, 0.5)]), 0.01, 8, 0.03), enamel, base)
	var tray: Transform3D = base * WorldBatch.place(foot + Vector3(-0.22, 1.005, 0.56), Vector3(0.0, 20.0, 0.0))
	b.box(Vector3(0.34, 0.005, 0.24), chrome(), Vector3.ZERO, 0.002, Vector3.ZERO, tray)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(0.34, 0.016, 0.004), chrome(), Vector3(0.0, 0.006, side * 0.119), 0.001, Vector3.ZERO, tray)
		b.box(Vector3(0.004, 0.016, 0.24), chrome(), Vector3(side * 0.169, 0.006, 0.0), 0.001, Vector3.ZERO, tray)
	for tool: int in 2:
		b.rod(0.003, 0.16, chrome(), Vector3(-0.02 + float(tool) * 0.05, 0.006, 0.0), Vector3(90.0, 20.0 + float(tool) * 14.0, 0.0), 8, tray)
	# The pedal and its cable.
	b.box(Vector3(0.15, 0.03, 0.11), black(), Vector3(-0.44, 0.015, 0.2), 0.008, Vector3(0.0, 30.0, 0.0), base)
	b.box(Vector3(0.12, 0.012, 0.06), zinc(), Vector3(-0.44, 0.035, 0.2), 0.004, Vector3(6.0, 30.0, 0.0), base)
	b.add(WorldKit.tube(PackedVector3Array([Vector3(-0.4, 0.01, 0.14), Vector3(-0.3, 0.006, 0.02), Vector3(-0.35, 0.006, -0.1), Vector3(-0.24, 0.02, -0.12)]), 0.005, 6, 0.03), black(), base)
