class_name WorldMats
extends RefCounted
## The materials of the 3D scenes. A scanned material comes from `assets/3d/`. A material
## of our own has small marks in its surface, in its gloss, and in its color, so that no
## object looks new. All functions are static, and each material is made one time.

const ROOT: String = "res://assets/3d/"

static var _made: Dictionary[String, Material] = {}
static var _maps: Dictionary[String, Texture2D] = {}
## The light that the paper of the sticky note gives itself, so that its text is easy to
## read in a dark room.
const NOTE_GLOW: float = 0.37
## The fold of the corner at the bottom right of the note: its two ends on the paper,
## from 0 to 1.
const NOTE_FOLD: Array[Vector2] = [Vector2(0.77, 1.0), Vector2(1.0, 0.79)]


## Gives a solid material the common settings. The graphics card compiles one program for each set of
## settings, and at the first start this takes most of the time. With the same settings, all solid
## materials share one program. A map that a material does not have changes nothing.
static func share(made: StandardMaterial3D) -> StandardMaterial3D:
	made.normal_enabled = true
	made.emission_enabled = true
	made.ao_enabled = true
	made.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	return made


## Gives the solid materials of a scanned model the common settings.
static func share_all(model: Node) -> void:
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for index: int in (mesh.get_surface_count() if mesh != null else 0):
			var made: StandardMaterial3D = mesh.surface_get_material(index) as StandardMaterial3D
			if made != null and made.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				share(made)


## A scanned material of `assets/3d/<id>/`. `meters` is the real size of the picture.
static func scan(id: String, res: String, meters: float, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key: String = "scan %s %s %f %s" % [id, res, meters, tint.to_html()]
	if not _made.has(key):
		var made: StandardMaterial3D = share(StandardMaterial3D.new())
		made.albedo_texture = load("%s%s/%s_diff_%s.jpg" % [ROOT, id, id, res])
		made.albedo_color = tint
		made.normal_texture = load("%s%s/%s_nor_gl_%s.jpg" % [ROOT, id, id, res])
		# One picture has the shadow in red, the roughness in green, and the metal in blue.
		var maps: Texture2D = load("%s%s/%s_arm_%s.jpg" % [ROOT, id, id, res])
		made.ao_texture = maps
		made.roughness_texture = maps
		made.metallic = 1.0
		made.metallic_texture = maps
		made.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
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


## A copy of a picture in the color of a light.
static func tinted(map: Texture2D, color: Color) -> Texture2D:
	var image: Image = map.get_image()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGB8)
	var light: Color = color.srgb_to_linear()
	for y: int in image.get_height():
		for x: int in image.get_width():
			image.set_pixel(x, y, (image.get_pixel(x, y).srgb_to_linear() * light).linear_to_srgb())
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


## A material of our own. `grain` is the size of the marks, and `uv` the repeats in a meter.
## `dirt` from 0 to 1 gives patches in the color.
static func paint(color: Color, rough: float, metal: float = 0.0, grain: float = 24.0, bump: float = 0.25,
		uv: float = 30.0, dirt: float = 0.0) -> StandardMaterial3D:
	var key: String = "paint %s %f %f %f %f %f %f" % [color.to_html(), rough, metal, grain, bump, uv, dirt]
	if not _made.has(key):
		var made: StandardMaterial3D = share(StandardMaterial3D.new())
		made.albedo_color = color
		made.roughness = rough
		made.metallic = metal
		made.normal_texture = noise("normal", grain)
		made.normal_scale = bump
		made.roughness_texture = noise("rough", grain * 2.0, 7)
		if dirt > 0.0:
			made.albedo_texture = noise("grime", 150.0 / maxf(dirt, 0.2), 4)
		made.uv1_scale = Vector3(uv, uv, uv)
		_made[key] = made
	return _made[key]


## A paint whose grain can have a direction: `uv` has the repeats in a meter for each axis
## of the grain, so brushed metal has few repeats along its lines. `gloss` is the light
## that a surface that is no metal gives back, from 0 to 1.
static func coat(color: Color, rough: float, metal: float, grain: float, bump: float, uv: Vector3,
		gloss: float = 0.5) -> StandardMaterial3D:
	var key: String = "coat %s %f %f %f %f %s %f" % [color.to_html(), rough, metal, grain, bump, uv, gloss]
	if not _made.has(key):
		var made: StandardMaterial3D = paint(color, rough, metal, grain, bump).duplicate()
		made.uv1_scale = uv
		made.metallic_specular = gloss
		_made[key] = made
	return _made[key]


## The ink of a print on a part: flat color with no gloss.
static func ink(color: Color) -> StandardMaterial3D:
	var key: String = "ink %s" % color.to_html()
	if not _made.has(key):
		var made: StandardMaterial3D = share(StandardMaterial3D.new())
		made.albedo_color = color
		made.roughness = 1.0
		# From a low angle, a gloss makes dark ink as light as the metal below it.
		made.metallic_specular = 0.0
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
		var made: StandardMaterial3D = share(StandardMaterial3D.new())
		made.albedo_color = Color(0.012, 0.014, 0.014)
		made.roughness = 0.5
		made.metallic_specular = 0.08
		_made["screen glass"] = made
	return _made["screen glass"]


## A surface that gives light. A scene sets the energy to 0 for a picture with no power.
static func lamp(color: Color, energy: float) -> StandardMaterial3D:
	var made: StandardMaterial3D = share(StandardMaterial3D.new())
	made.albedo_color = Color(0.05, 0.05, 0.05)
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
		var made: StandardMaterial3D = share(StandardMaterial3D.new())
		made.albedo_texture = ImageTexture.create_from_image(image)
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
	var made: StandardMaterial3D = share(StandardMaterial3D.new())
	made.albedo_texture = _maps["board"]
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


## The paper of a sticky note that was on a monitor for a long time: paper fibers, two
## soft creases, a worn edge, a light finger mark, and a part of a coffee ring. The marks
## are at the right and at the bottom, away from the text. The paper gives a little light
## of its own, so that a person can read it in a dark room.
static func note_paper() -> StandardMaterial3D:
	if _made.has("note paper"):
		return _made["note paper"]
	var side: int = 384
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2004
	# The soft marks come from a small picture: the patches, the finger mark, and the dirt at the edges.
	var small: int = 96
	var patches: FastNoiseLite = FastNoiseLite.new()
	patches.seed = 5
	patches.frequency = 0.035
	var soft: Image = Image.create(small, small, false, Image.FORMAT_RGBA8)
	for y: int in small:
		for x: int in small:
			var u: float = (float(x) + 0.5) / float(small)
			var v: float = (float(y) + 0.5) / float(small)
			var tone: float = 1.0 + 0.035 * patches.get_noise_2d(float(x), float(y))
			# The paper is a little darker at its edges, where hands held it.
			var edge: float = minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
			tone -= 0.07 * (1.0 - smoothstep(0.0, 0.09, edge))
			# The corner at the bottom right has a fold: the corner turns up and gets more
			# light, and it makes a soft shadow on the paper at the other side of the fold.
			var past: float = (Vector2(u, v) - NOTE_FOLD[0]).dot(_fold_normal())
			if past > 0.0:
				tone += 0.06
			else:
				tone -= 0.1 * (1.0 - smoothstep(0.0, 0.07, -past))
			# The finger mark: an oval at the right edge, with weak lines.
			var finger: Vector2 = (Vector2(u, v) - Vector2(0.88, 0.42)) / Vector2(0.09, 0.13)
			if finger.length() < 1.0:
				tone -= (0.045 + 0.02 * sin(finger.length() * 26.0)) * (1.0 - finger.length())
			# The lower part lifts and gets more light. The paper is a little darker where the bend starts.
			tone += 0.035 * smoothstep(0.55, 1.0, v) - 0.03 * (1.0 - smoothstep(0.0, 0.14, absf(v - 0.36)))
			# The tape makes a thin shadow on the paper below it.
			if u > 0.04 and u < 0.64:
				tone -= 0.08 * (1.0 - smoothstep(0.0, 0.035, absf(v - 0.13)))
			soft.set_pixel(x, y, Color(0.93 * tone, 0.85 * tone, 0.45 * tone * tone))
	soft.resize(side, side, Image.INTERPOLATE_CUBIC)
	var image: Image = soft
	var grain: FastNoiseLite = FastNoiseLite.new()
	grain.seed = 8
	grain.frequency = 0.22
	grain.fractal_octaves = 3
	var height: Image = grain.get_image(side, side)
	height.convert(Image.FORMAT_RGBA8)
	var flat: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
	flat.fill(Color(0.5, 0.5, 0.5, 0.72))
	height.blend_rect(flat, Rect2i(0, 0, side, side), Vector2i.ZERO)
	# The fibers of the paper: many short lines, a little lighter or darker.
	for fiber: int in 520:
		var at: Vector2 = Vector2(rng.randf_range(0.0, float(side)), rng.randf_range(0.0, float(side)))
		var way: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU))
		var tone: float = rng.randf_range(0.88, 0.96) if fiber % 3 != 0 else rng.randf_range(1.03, 1.09)
		for step: int in rng.randi_range(5, 20):
			_tint(image, at, tone)
			_tint(height, at, 1.12 if tone > 1.0 else 0.9)
			way = way.rotated(rng.randf_range(-0.18, 0.18))
			at += way
	# Two soft creases: one across the paper below its middle, and one at the corner at the bottom left.
	for crease: PackedVector2Array in [PackedVector2Array([Vector2(0.0, 0.6), Vector2(1.0, 0.66)]), PackedVector2Array([Vector2(0.0, 0.8), Vector2(0.24, 1.0)])]:
		var from: Vector2 = crease[0] * float(side)
		var to: Vector2 = crease[1] * float(side)
		var across: Vector2 = (to - from).normalized().orthogonal()
		for step: int in int(from.distance_to(to)):
			var at: Vector2 = from.lerp(to, float(step) / from.distance_to(to)) + across * sin(float(step) * 0.05) * 1.5
			_tint(image, at - across, 1.04)
			_tint(image, at, 1.07)
			_tint(image, at + across, 0.9)
			_tint(image, at + across * 2.0, 0.94)
			_tint(image, at + across * 3.0, 0.975)
			_tint(height, at, 1.6)
			_tint(height, at + across, 0.5)
			_tint(height, at + across * 2.0, 0.75)
	# The line of the fold: light on the side of the corner, and dark on the other side.
	var fold_from: Vector2 = NOTE_FOLD[0] * float(side)
	var fold_to: Vector2 = NOTE_FOLD[1] * float(side)
	var fold_across: Vector2 = _fold_normal()
	for step: int in int(fold_from.distance_to(fold_to)):
		var at: Vector2 = fold_from.lerp(fold_to, float(step) / fold_from.distance_to(fold_to))
		_tint(image, at + fold_across, 1.06)
		_tint(image, at, 1.03)
		_tint(image, at - fold_across, 0.86)
		_tint(image, at - fold_across * 2.0, 0.9)
		_tint(height, at + fold_across, 1.6)
		_tint(height, at - fold_across, 0.5)
	# The stain of a cup at the left edge: a pale area with a thin darker rim that has gaps.
	var cup: Vector2 = Vector2(-0.2, 0.62) * float(side)
	var rim: float = 0.36 * float(side)
	for y: int in range(int(0.3 * float(side)), int(0.94 * float(side))):
		for x: int in int(0.18 * float(side)):
			var far: float = Vector2(float(x), float(y)).distance_to(cup)
			if far < rim:
				var near_rim: float = 1.0 - smoothstep(0.0, 5.0, rim - far)
				var gap: float = 0.5 + 0.5 * sin(atan2(float(y) - cup.y, float(x) - cup.x) * 17.0)
				_tint(image, Vector2(float(x), float(y)), 1.0 - 0.02 - 0.07 * near_rim * gap, Color(1.0, 0.99, 0.95))
	# The edge is worn: it is paler, and small pieces are away. The corners are a little round.
	var wear: FastNoiseLite = FastNoiseLite.new()
	wear.seed = 3
	wear.frequency = 0.05
	var band: int = 7
	for y: int in side:
		var is_low_or_high: bool = y < band or y >= side - band
		for step: int in (side if is_low_or_high else band * 2):
			var x: int = step if is_low_or_high or step < band else side - band * 2 + step
			var edge: int = mini(mini(x, side - 1 - x), mini(y, side - 1 - y))
			var corner: Vector2 = Vector2(float(mini(x, side - 1 - x)), float(mini(y, side - 1 - y)))
			var far: float = float(edge)
			if corner.x < 6.0 and corner.y < 6.0:
				far = 6.0 - corner.distance_to(Vector2(6.0, 6.0))
			var away: float = far - 1.0 - 0.9 * wear.get_noise_2d(float(x), float(y))
			var old: Color = image.get_pixel(x, y)
			var pale: float = 1.0 - smoothstep(0.0, float(band), far)
			image.set_pixel(x, y, Color(lerpf(old.r, 0.97, pale * 0.35), lerpf(old.g, 0.92, pale * 0.35), lerpf(old.b, 0.66, pale * 0.35), 1.0 if away > 0.0 else 0.0))
	height.bump_map_to_normal_map(2.2)
	image.generate_mipmaps()
	height.generate_mipmaps()
	var made: StandardMaterial3D = StandardMaterial3D.new()
	made.albedo_texture = ImageTexture.create_from_image(image)
	made.normal_enabled = true
	made.normal_texture = ImageTexture.create_from_image(height)
	made.normal_scale = 0.6
	made.roughness = 0.93
	made.metallic_specular = 0.2
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	made.alpha_scissor_threshold = 0.5
	made.emission_enabled = true
	made.emission_texture = made.albedo_texture
	made.emission_energy_multiplier = 0.0
	_made["note paper"] = made
	return made


## The direction across the fold of the note, to the corner.
static func _fold_normal() -> Vector2:
	var along: Vector2 = (NOTE_FOLD[1] - NOTE_FOLD[0]).normalized()
	var across: Vector2 = along.orthogonal()
	return across if across.dot(Vector2.ONE) > 0.0 else -across


## Makes one point of a picture lighter or darker, with the tone of a color.
static func _tint(image: Image, at: Vector2, tone: float, color: Color = Color.WHITE) -> void:
	var cell: Vector2i = Vector2i(at.round())
	if cell.x < 0 or cell.y < 0 or cell.x >= image.get_width() or cell.y >= image.get_height():
		return
	var old: Color = image.get_pixelv(cell)
	image.set_pixelv(cell, Color(clampf(old.r * tone * color.r, 0.0, 1.0), clampf(old.g * tone * color.g, 0.0, 1.0), clampf(old.b * tone * color.b, 0.0, 1.0), old.a))


## Old masking tape: cream paper with fine folds across it, darker at its edges, and torn
## at its two ends.
static func masking_tape() -> StandardMaterial3D:
	if _made.has("masking tape"):
		return _made["masking tape"]
	var wide: int = 176
	var high: int = 64
	var torn: FastNoiseLite = FastNoiseLite.new()
	torn.seed = 14
	torn.frequency = 0.16
	var folds: FastNoiseLite = FastNoiseLite.new()
	folds.seed = 21
	folds.frequency = 0.5
	var image: Image = Image.create(wide, high, true, Image.FORMAT_RGBA8)
	var height: Image = Image.create(wide, high, true, Image.FORMAT_RGBA8)
	for y: int in high:
		for x: int in wide:
			# The folds go across the tape, so they change fast along it.
			var fold: float = folds.get_noise_2d(float(x), float(y) * 0.12)
			var tone: float = 1.0 + 0.05 * fold
			var edge: float = float(mini(y, high - 1 - y)) / float(high)
			tone -= 0.1 * (1.0 - smoothstep(0.0, 0.16, edge))
			# The glue became brown in patches.
			tone -= 0.05 * maxf(torn.get_noise_2d(float(x) * 0.4, float(y) * 0.4 + 90.0), 0.0)
			var end: float = float(mini(x, wide - 1 - x))
			var is_there: bool = end > 5.0 + 4.5 * torn.get_noise_2d(float(y) * 1.7, 4.0 if x < wide / 2 else 40.0) + 2.0 * torn.get_noise_2d(float(y) * 6.0, 11.0)
			image.set_pixel(x, y, Color(0.84 * tone, 0.76 * tone, 0.55 * tone * tone, 1.0 if is_there else 0.0))
			height.set_pixel(x, y, Color(0.5 + 0.4 * fold, 0.5 + 0.4 * fold, 0.5 + 0.4 * fold))
	height.bump_map_to_normal_map(2.0)
	image.generate_mipmaps()
	height.generate_mipmaps()
	var made: StandardMaterial3D = StandardMaterial3D.new()
	made.albedo_texture = ImageTexture.create_from_image(image)
	made.normal_enabled = true
	made.normal_texture = ImageTexture.create_from_image(height)
	made.normal_scale = 0.8
	made.roughness = 0.8
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	made.alpha_scissor_threshold = 0.5
	made.emission_enabled = true
	made.emission_texture = made.albedo_texture
	made.emission_energy_multiplier = 0.0
	_made["masking tape"] = made
	return made


## The pale mat of the bench: rubber with large soft patches, scuffs, thin cuts, and the
## rings of two cups. One picture covers the mat, so no pattern repeats on it.
static func bench_mat() -> StandardMaterial3D:
	if _made.has("bench mat"):
		return _made["bench mat"]
	var side: int = 512
	var patches: FastNoiseLite = FastNoiseLite.new()
	patches.seed = 61
	patches.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	patches.frequency = 1.0 / 150.0
	patches.fractal_octaves = 4
	var image: Image = patches.get_seamless_image(side, side)
	image.convert(Image.FORMAT_RGBA8)
	var white: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
	white.fill(Color(1.0, 1.0, 1.0, 0.8))
	image.blend_rect(white, Rect2i(0, 0, side, side), Vector2i.ZERO)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 905
	# Scuffs are short and dark. Cuts of a knife are long, thin, and pale.
	for mark: int in 90:
		var at: Vector2 = Vector2(rng.randf_range(0.0, float(side)), rng.randf_range(0.0, float(side)))
		var way: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU))
		var is_cut: bool = mark % 4 == 0
		var tone: float = rng.randf_range(1.04, 1.1) if is_cut else rng.randf_range(0.86, 0.95)
		for step: int in (rng.randi_range(40, 130) if is_cut else rng.randi_range(6, 22)):
			_tint(image, at, tone)
			if not is_cut:
				_tint(image, at + way.orthogonal(), lerpf(tone, 1.0, 0.5))
				way = way.rotated(rng.randf_range(-0.2, 0.2))
			at += way
	for cup: Vector2 in [Vector2(0.71, 0.18), Vector2(0.2, 0.8)]:
		# One step for each point of the ring, so that no point gets dark from many steps.
		for step: int in 120:
			var angle: float = TAU * float(step) / 120.0
			if sin(angle * 3.0 + cup.x * 9.0) < -0.35:
				continue
			for ring: int in 3:
				_tint(image, cup * float(side) + Vector2.from_angle(angle) * (19.0 - float(ring)), [0.92, 0.94, 0.97][ring], Color(1.0, 0.98, 0.94))
	image.generate_mipmaps()
	var made: StandardMaterial3D = StandardMaterial3D.new()
	made.albedo_color = Color(0.76, 0.74, 0.64)
	made.albedo_texture = ImageTexture.create_from_image(image)
	made.roughness = 0.82
	made.roughness_texture = noise("rough", 40.0, 5)
	made.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	made.normal_enabled = true
	made.normal_texture = noise("normal", 3.0, 9)
	made.normal_scale = 0.12
	made.uv1_triplanar = true
	made.uv1_scale = Vector3(0.83, 0.83, 0.83)
	_made["bench mat"] = made
	return made


## A sheet of office paper that people used: the picture of the paper style, with its
## fibers and its soft creases.
static func sheet_paper() -> StandardMaterial3D:
	if _made.has("sheet paper"):
		return _made["sheet paper"]
	var made: StandardMaterial3D = share(StandardMaterial3D.new())
	made.albedo_color = PaperArt.sheet_tone(Color(0.9, 0.89, 0.83))
	made.albedo_texture = PaperArt.sheet_picture()
	made.roughness = 0.9
	made.normal_texture = noise("normal", 4.0, 6)
	made.normal_scale = 0.12
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	_made["sheet paper"] = made
	return made


## A place where old paint came off a wall of concrete blocks: the color of the wall,
## with an edge that is not regular.
static func paint_wear() -> StandardMaterial3D:
	if _made.has("paint wear"):
		return _made["paint wear"]
	var edge: FastNoiseLite = FastNoiseLite.new()
	edge.seed = 23
	edge.frequency = 0.09
	edge.fractal_octaves = 3
	var side: int = 64
	var image: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
	for y: int in side:
		for x: int in side:
			var from_middle: float = Vector2(float(x) / float(side) - 0.5, float(y) / float(side) - 0.5).length() * 2.0
			var there: float = 1.0 - from_middle + 0.55 * edge.get_noise_2d(float(x), float(y))
			image.set_pixel(x, y, Color(0.52, 0.51, 0.46, clampf(there * 4.0 - 0.6, 0.0, 0.92)))
	var made: StandardMaterial3D = StandardMaterial3D.new()
	made.albedo_texture = ImageTexture.create_from_image(image)
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.roughness = 0.95
	_made["paint wear"] = made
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


## The shadow of a thing that is near to a surface: a dark sheet with soft edges. It is
## dark and thin at the top, and wide and soft at the bottom, as below a paper whose lower
## edge lifts.
static func contact_shadow() -> StandardMaterial3D:
	if _made.has("contact shadow"):
		return _made["contact shadow"]
	var side: int = 64
	var image: Image = Image.create(side, side, false, Image.FORMAT_RGBA8)
	for y: int in side:
		for x: int in side:
			var u: float = (float(x) + 0.5) / float(side)
			var v: float = (float(y) + 0.5) / float(side)
			# The soft edge is narrow at the top and wide at the bottom.
			var soft: float = lerpf(0.06, 0.26, v)
			var edge: float = minf(minf(u * 1.3, 1.0), minf(v * 1.6, 1.0 - v)) / soft
			var dark: float = smoothstep(0.0, 1.0, edge) * lerpf(0.75, 0.6, v)
			image.set_pixel(x, y, Color(0.0, 0.0, 0.0, dark))
	var made: StandardMaterial3D = StandardMaterial3D.new()
	made.albedo_texture = ImageTexture.create_from_image(image)
	made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	made.cull_mode = BaseMaterial3D.CULL_DISABLED
	_made["contact shadow"] = made
	return made
