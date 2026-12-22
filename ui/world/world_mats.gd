class_name WorldMats
extends RefCounted
## The materials of the 3D scenes. A scanned material comes from `assets/3d/`. A material
## of our own has small marks in its surface, in its gloss, and in its color, so that no
## object looks new. All functions are static, and each material is made one time.

const ROOT: String = "res://assets/3d/"

static var _made: Dictionary[String, Material] = {}
static var _maps: Dictionary[String, Texture2D] = {}


## A scanned material of `assets/3d/<id>/`. `meters` is the real size of the picture.
static func scan(id: String, res: String, meters: float, tint: Color = Color.WHITE) -> ORMMaterial3D:
	var key: String = "scan %s %s %f %s" % [id, res, meters, tint.to_html()]
	if not _made.has(key):
		var made: ORMMaterial3D = ORMMaterial3D.new()
		made.albedo_texture = load("%s%s/%s_diff_%s.jpg" % [ROOT, id, id, res])
		made.albedo_color = tint
		made.normal_enabled = true
		made.normal_texture = load("%s%s/%s_nor_gl_%s.jpg" % [ROOT, id, id, res])
		made.orm_texture = load("%s%s/%s_arm_%s.jpg" % [ROOT, id, id, res])
		made.uv1_scale = Vector3(1.0 / meters, 1.0 / meters, 1.0 / meters)
		_made[key] = made
	return _made[key]


## A map of noise that repeats: "normal", "rough" (light, with small changes), or "grime"
## (patches for the color).
static func noise(kind: String, cell: float, seed_value: int = 1) -> Texture2D:
	var key: String = "%s %f %d" % [kind, cell, seed_value]
	if _maps.has(key):
		return _maps[key]
	var source: FastNoiseLite = FastNoiseLite.new()
	source.seed = seed_value
	source.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	source.frequency = 1.0 / cell
	source.fractal_octaves = 4
	var image: Image = source.get_seamless_image(256, 256)
	if kind == "normal":
		image.bump_map_to_normal_map(1.2)
	else:
		# The map goes to the light end, so that it changes a value only a little.
		image.convert(Image.FORMAT_RGBA8)
		var white: Image = Image.create(256, 256, false, Image.FORMAT_RGBA8)
		white.fill(Color(1.0, 1.0, 1.0, 0.76 if kind == "rough" else 0.72))
		image.blend_rect(white, Rect2i(0, 0, 256, 256), Vector2i.ZERO)
	image.generate_mipmaps()
	_maps[key] = ImageTexture.create_from_image(image)
	return _maps[key]


## A material of our own. `grain` is the size of the marks, and `uv` the repeats in a meter.
## `dirt` from 0 to 1 gives patches in the color.
static func paint(color: Color, rough: float, metal: float = 0.0, grain: float = 24.0, bump: float = 0.25,
		uv: float = 30.0, dirt: float = 0.0) -> StandardMaterial3D:
	var key: String = "paint %s %f %f %f %f %f %f" % [color.to_html(), rough, metal, grain, bump, uv, dirt]
	if not _made.has(key):
		var made: StandardMaterial3D = StandardMaterial3D.new()
		made.albedo_color = color
		made.roughness = rough
		made.metallic = metal
		made.normal_enabled = true
		made.normal_texture = noise("normal", grain)
		made.normal_scale = bump
		made.roughness_texture = noise("rough", grain * 2.0, 7)
		made.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		if dirt > 0.0:
			made.albedo_texture = noise("grime", 150.0 / maxf(dirt, 0.2), 4)
		made.uv1_scale = Vector3(uv, uv, uv)
		_made[key] = made
	return _made[key]


## Glass. `alpha` is how much it hides.
static func glass(color: Color, alpha: float, rough: float = 0.08) -> StandardMaterial3D:
	var key: String = "glass %s %f %f" % [color.to_html(), alpha, rough]
	if not _made.has(key):
		var made: StandardMaterial3D = StandardMaterial3D.new()
		made.albedo_color = Color(color.r, color.g, color.b, alpha)
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.roughness = rough
		made.roughness_texture = noise("rough", 60.0, 3)
		_made[key] = made
	return _made[key]


## The glass of a screen that is off: almost black, with a weak and wide reflection, so
## that a lamp makes no bright disc on it.
static func screen_glass() -> StandardMaterial3D:
	if not _made.has("screen glass"):
		var made: StandardMaterial3D = StandardMaterial3D.new()
		made.albedo_color = Color(0.012, 0.014, 0.014)
		made.roughness = 0.5
		made.metallic_specular = 0.08
		_made["screen glass"] = made
	return _made["screen glass"]


## A surface that gives light. A scene sets the energy to 0 for a picture with no power.
static func lamp(color: Color, energy: float) -> StandardMaterial3D:
	var made: StandardMaterial3D = StandardMaterial3D.new()
	made.albedo_color = Color(0.05, 0.05, 0.05)
	made.emission_enabled = true
	made.emission = color
	made.emission_energy_multiplier = energy
	made.set_meta("energy", energy)
	return made


## A sheet with round holes: the mesh of a case, or a board for tools. `gap` is the
## distance between two holes in meters.
static func holes(color: Color, gap: float, rough: float, metal: float) -> StandardMaterial3D:
	var key: String = "holes %s %f %f %f" % [color.to_html(), gap, rough, metal]
	if not _made.has(key):
		var image: Image = Image.create(32, 32, true, Image.FORMAT_RGBA8)
		var high: Image = Image.create(32, 32, true, Image.FORMAT_RGBA8)
		image.fill(color)
		high.fill(Color.WHITE)
		for y: int in 32:
			for x: int in 32:
				if Vector2(float(x) - 15.5, float(y) - 15.5).length() < 9.0:
					image.set_pixel(x, y, color.darkened(0.92))
					high.set_pixel(x, y, Color.BLACK)
		high.bump_map_to_normal_map(2.5)
		image.generate_mipmaps()
		high.generate_mipmaps()
		var made: StandardMaterial3D = StandardMaterial3D.new()
		made.albedo_texture = ImageTexture.create_from_image(image)
		made.normal_enabled = true
		made.normal_texture = ImageTexture.create_from_image(high)
		made.roughness = rough
		made.metallic = metal
		made.uv1_scale = Vector3(1.0 / gap, 1.0 / gap, 1.0 / gap)
		_made[key] = made
	return _made[key]


## The sheet of a board: dark, with lines of copper below the paint and a white print.
## The picture covers the full sheet one time.
static func board(size: Vector2) -> StandardMaterial3D:
	var key: String = "board %s" % size
	if _made.has(key):
		return _made[key]
	if not _maps.has("board"):
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 450
		var wide: int = 488
		var high: int = 610
		var image: Image = Image.create(wide, high, true, Image.FORMAT_RGBA8)
		var bump: Image = Image.create(wide, high, true, Image.FORMAT_RGBA8)
		image.fill(Color(0.03, 0.075, 0.07))
		bump.fill(Color(0.4, 0.4, 0.4))
		for line: int in 420:
			var at: Vector2i = Vector2i(rng.randi_range(6, wide - 6), rng.randi_range(6, high - 6))
			for part: int in 3:
				var length: int = rng.randi_range(12, 90)
				var is_flat: bool = (part + line) % 2 == 0
				var way: int = 1 if rng.randf() < 0.5 else -1
				var area: Rect2i = Rect2i(at, Vector2i(length, 1) if is_flat else Vector2i(1, length))
				if way < 0:
					area.position -= Vector2i(length, 0) if is_flat else Vector2i(0, length)
				area = area.intersection(Rect2i(2, 2, wide - 4, high - 4))
				image.fill_rect(area, Color(0.07, 0.15, 0.13))
				bump.fill_rect(area, Color(0.62, 0.62, 0.62))
				at += (Vector2i(length, 0) if is_flat else Vector2i(0, length)) * way
				at = at.clamp(Vector2i(4, 4), Vector2i(wide - 4, high - 4))
			image.fill_rect(Rect2i(at - Vector2i(1, 1), Vector2i(3, 3)), Color(0.5, 0.5, 0.47))
			bump.fill_rect(Rect2i(at - Vector2i(1, 1), Vector2i(3, 3)), Color.WHITE)
		for mark: int in 70:
			var at: Vector2i = Vector2i(rng.randi_range(10, wide - 50), rng.randi_range(10, high - 24))
			var ink: Color = Color(0.5, 0.51, 0.5)
			if rng.randf() < 0.45:
				var size_px: Vector2i = Vector2i(rng.randi_range(8, 34), rng.randi_range(6, 18))
				image.fill_rect(Rect2i(at, Vector2i(size_px.x, 1)), ink)
				image.fill_rect(Rect2i(at + Vector2i(0, size_px.y), Vector2i(size_px.x, 1)), ink)
				image.fill_rect(Rect2i(at, Vector2i(1, size_px.y)), ink)
				image.fill_rect(Rect2i(at + Vector2i(size_px.x, 0), Vector2i(1, size_px.y + 1)), ink)
			else:
				for letter: int in rng.randi_range(3, 8):
					image.fill_rect(Rect2i(at + Vector2i(letter * 3, 0), Vector2i(2, 3)), ink)
		bump.bump_map_to_normal_map(3.0)
		image.generate_mipmaps()
		bump.generate_mipmaps()
		_maps["board"] = ImageTexture.create_from_image(image)
		_maps["board normal"] = ImageTexture.create_from_image(bump)
	var made: StandardMaterial3D = StandardMaterial3D.new()
	made.albedo_texture = _maps["board"]
	made.normal_enabled = true
	made.normal_texture = _maps["board normal"]
	made.roughness = 0.36
	made.metallic = 0.12
	made.uv1_scale = Vector3(1.0 / size.x, 1.0 / size.y, 1.0)
	made.uv1_offset = Vector3(0.5, 0.5, 0.0)
	_made[key] = made
	return made


## A thin layer of dust. It is thick in some places, and a hand wiped it in other places.
static func dust() -> StandardMaterial3D:
	if not _made.has("dust"):
		var source: FastNoiseLite = FastNoiseLite.new()
		source.seed = 9
		source.frequency = 0.012
		source.fractal_octaves = 5
		var mask: Image = source.get_seamless_image(128, 128)
		mask.convert(Image.FORMAT_RGBA8)
		var data: PackedByteArray = mask.get_data()
		for index: int in range(0, data.size(), 4):
			var value: int = clampi((data[index] - 76) * 1, 0, 140)
			data[index] = 140
			data[index + 1] = 133
			data[index + 2] = 118
			data[index + 3] = value
		var image: Image = Image.create_from_data(128, 128, false, Image.FORMAT_RGBA8, data)
		image.generate_mipmaps()
		var made: StandardMaterial3D = StandardMaterial3D.new()
		made.albedo_texture = ImageTexture.create_from_image(image)
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.roughness = 1.0
		made.uv1_scale = Vector3(4.0, 4.0, 4.0)
		_made["dust"] = made
	return _made["dust"]


## Old plastic of a monitor: beige that became yellow, with fine grain, patches, and
## thin scratches. `shade` makes it darker, for the inner frame.
static func old_plastic(shade: float = 1.0) -> StandardMaterial3D:
	var key: String = "old plastic %f" % shade
	if _made.has(key):
		return _made[key]
	if not _maps.has("old plastic"):
		var source: FastNoiseLite = FastNoiseLite.new()
		source.seed = 31
		source.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		source.frequency = 1.0 / 90.0
		source.fractal_octaves = 4
		var image: Image = source.get_seamless_image(256, 256)
		image.convert(Image.FORMAT_RGBA8)
		# The patches are weak: the map stays near to white.
		var white: Image = Image.create(256, 256, false, Image.FORMAT_RGBA8)
		white.fill(Color(1.0, 0.99, 0.95, 0.8))
		image.blend_rect(white, Rect2i(0, 0, 256, 256), Vector2i.ZERO)
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 77
		for scratch: int in 46:
			var at: Vector2 = Vector2(rng.randf_range(0.0, 256.0), rng.randf_range(0.0, 256.0))
			var way: Vector2 = Vector2.from_angle(rng.randf_range(-0.5, 0.5) + (PI / 2.0 if scratch % 3 == 0 else 0.0))
			var tone: float = rng.randf_range(0.72, 0.9) if scratch % 4 == 0 else rng.randf_range(1.0, 1.08)
			for step: int in rng.randi_range(8, 46):
				var cell: Vector2i = Vector2i(posmod(int(at.x), 256), posmod(int(at.y), 256))
				var old: Color = image.get_pixelv(cell)
				image.set_pixelv(cell, Color(minf(old.r * tone, 1.0), minf(old.g * tone, 1.0), minf(old.b * tone, 1.0)))
				at += way + Vector2(0.0, rng.randf_range(-0.15, 0.15))
		image.generate_mipmaps()
		_maps["old plastic"] = ImageTexture.create_from_image(image)
	var made: StandardMaterial3D = StandardMaterial3D.new()
	made.albedo_color = Color(0.79 * shade, 0.75 * shade, 0.62 * shade)
	made.albedo_texture = _maps["old plastic"]
	made.roughness = 0.5
	made.roughness_texture = noise("rough", 30.0, 12)
	made.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	made.normal_enabled = true
	made.normal_texture = noise("normal", 3.0, 3)
	made.normal_scale = 0.07
	made.uv1_triplanar = true
	made.uv1_scale = Vector3(6.0, 6.0, 6.0)
	_made[key] = made
	return made


## Dust in a corner: thick in the corner at the top left of the sheet, and none at the
## other edges. Turn the sheet for the other corners.
static func corner_dust() -> StandardMaterial3D:
	if _made.has("corner dust"):
		return _made["corner dust"]
	var side: int = 48
	var specks: FastNoiseLite = FastNoiseLite.new()
	specks.seed = 17
	specks.frequency = 0.35
	var image: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
	for y: int in side:
		for x: int in side:
			var u: float = float(x) / float(side)
			var v: float = float(y) / float(side)
			# The dust lies along the two edges of the corner, and most in the corner itself.
			var near: float = maxf(1.0 - u * 2.2, 0.0) * maxf(1.0 - v * 5.0, 0.0) + maxf(1.0 - v * 2.2, 0.0) * maxf(1.0 - u * 5.0, 0.0)
			var thick: float = clampf(near, 0.0, 1.0) * (0.55 + 0.45 * specks.get_noise_2d(float(x), float(y)))
			image.set_pixel(x, y, Color(0.5, 0.47, 0.4, clampf(thick, 0.0, 1.0) * 0.75))
	var made: StandardMaterial3D = StandardMaterial3D.new()
	made.albedo_texture = ImageTexture.create_from_image(image)
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.roughness = 1.0
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	_made["corner dust"] = made
	return made
