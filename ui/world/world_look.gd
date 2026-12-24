class_name WorldLook
extends RefCounted
## The light that the garage, the workbench, the part pictures, and the clipboard have in
## common. All functions are static.
##
## Each 3D world gives light values, and no color. The shader of `StillView` is the one place
## that changes a light value into a color, so the same light has the same color in each world.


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
