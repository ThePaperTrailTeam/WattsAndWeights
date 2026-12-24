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

static var _sky: Sky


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
