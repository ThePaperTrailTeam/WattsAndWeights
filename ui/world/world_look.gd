class_name WorldLook
extends RefCounted
## The light that the garage, the workbench, the part pictures, and the clipboard have in
## common. All functions are static.
##
## Each 3D world gives light values, and no color. The shader of `StillView` is the one place
## that changes a light value into a color, so the same light has the same color in each world.

## The size of the small picture of the garage. It is soft, so it needs few pixels.
const PICTURE: Vector2i = Vector2i(64, 32)
## The light things of the picture: the middle and the half size as parts of the picture, and the
## light. They are the lamp of the bench, the window, and the strip of lamps at the rack.
const LIGHTS: Array[Array] = [
	[Vector2(0.18, 0.24), Vector2(0.09, 0.1), Color(2.6, 2.4, 2.1)],
	[Vector2(0.64, 0.33), Vector2(0.066, 0.13), Color(1.1, 1.35, 1.7)],
	[Vector2(0.84, 0.17), Vector2(0.06, 0.07), Color(2.0, 1.95, 1.85)],
]
## The light of the ceiling, of the walls, and of the floor in the picture.
const CEILING: Color = Color(0.42, 0.42, 0.41)
const WALLS: Color = Color(0.16, 0.17, 0.19)
const FLOOR: Color = Color(0.05, 0.045, 0.04)

## The reflection of the room does not show the bloom: things in it have this layer only.
const BLOOM_LAYER: int = 4

static var _sky: Sky
static var _spot: Texture2D


## The environment of a small world with a clear background.
static func environment(ambient: Color) -> Environment:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	return env


## Makes a viewport give light values, and gives the material that shows them with the curve of the room.
static func show_light(view: SubViewport, exposure: float = 1.0) -> ShaderMaterial:
	view.use_hdr_2d = true
	var made: ShaderMaterial = ShaderMaterial.new()
	made.shader = StillView.SHADER
	made.set_shader_parameter("layer_a", view.get_texture())
	made.set_shader_parameter("weight_a", Vector3.ONE)
	made.set_shader_parameter("exposure", exposure)
	made.set_shader_parameter("packed", 0.0)
	made.set_shader_parameter("cut", 1.0)
	return made


## A small, soft picture of the garage for the reflections of a small world. It has light values.
static func garage_picture() -> Image:
	var image: Image = Image.create(PICTURE.x, PICTURE.y, false, Image.FORMAT_RGBF)
	for y: int in PICTURE.y:
		for x: int in PICTURE.x:
			var at: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(PICTURE)
			var color: Color = CEILING.lerp(WALLS, smoothstep(0.1, 0.35, at.y)).lerp(FLOOR, smoothstep(0.4, 0.62, at.y))
			for light: Array in LIGHTS:
				var way: Vector2 = ((at - (light[0] as Vector2)) / (light[1] as Vector2)).abs()
				color = color.lerp(light[2], 1.0 - smoothstep(0.8, 1.15, maxf(way.x, way.y)))
			image.set_pixel(x, y, color)
	return image


static func garage_sky() -> Sky:
	if _sky == null:
		var panorama: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
		panorama.panorama = ImageTexture.create_from_image(garage_picture())
		_sky = Sky.new()
		_sky.sky_material = panorama
		_sky.radiance_size = Sky.RADIANCE_SIZE_128
	return _sky


## Makes the metal of a small world reflect the garage, or stops this. `strength` is the light of the
## garage: a change of it needs no new picture of the garage.
static func reflect(env: Environment, is_on: bool, strength: float) -> void:
	env.sky = garage_sky() if is_on else null
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if is_on else Environment.REFLECTION_SOURCE_DISABLED
	env.background_energy_multiplier = strength


## How strong the garage shows in metal for the weights of the light layers.
static func reflection(power: float, day: float, dusk: float, night: float) -> float:
	return 0.9 * power + 0.6 * day + 0.25 * dusk + 0.015 * night


# ------------------------------------------------------------------- the bloom

## The soft light around a thing that gives light. A camera sees it around a lamp, and not around
## white paper in the sun. So each lamp has its own, and no filter goes over the picture: the text on
## the monitor and on the papers stays sharp. It looks to the front of the room, where each camera is,
## so all of them have one shader.
static func bloom(color: Color, picture: Texture2D, size: Vector2) -> MeshInstance3D:
	var face: QuadMesh = QuadMesh.new()
	face.size = size
	var light: StandardMaterial3D = StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	light.albedo_texture = picture
	light.albedo_color = color
	light.disable_fog = true
	var made: MeshInstance3D = MeshInstance3D.new()
	made.mesh = face
	made.material_override = light
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.layers = BLOOM_LAYER
	return made


## A round, soft spot: strong in the middle, with a wide and weak edge.
static func spot_picture() -> Texture2D:
	if _spot == null:
		_spot = ImageTexture.create_from_image(_light_picture(Vector2i(64, 64), func(at: Vector2) -> float:
			var far: float = minf(at.length() * 2.0, 1.0)
			return pow(1.0 - far, 2.0) * (0.35 + 0.65 * exp(-far * far * 14.0))))
	return _spot


## The light around a screen: none on the glass, strong at its edge, and none at the ends of the picture.
static func frame_picture(size: Vector2, glass: Vector2) -> Image:
	var margin: float = minf(size.x - glass.x, size.y - glass.y) / 2.0
	return _light_picture(Vector2i(128, 96), func(at: Vector2) -> float:
		var out: Vector2 = ((at * size).abs() - glass / 2.0).max(Vector2.ZERO)
		return pow(maxf(1.0 - out.length() / margin, 0.0), 2.5) if out != Vector2.ZERO else 0.0)


## A picture with the same value in each color. `level` gets a point from -0.5 to 0.5 in each direction.
static func _light_picture(size: Vector2i, level: Callable) -> Image:
	var image: Image = Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	for y: int in size.y:
		for x: int in size.x:
			var value: float = level.call(Vector2(x, y) / Vector2(size - Vector2i.ONE) - Vector2(0.5, 0.5))
			image.set_pixel(x, y, Color(value, value, value))
	return image
