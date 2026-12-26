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
