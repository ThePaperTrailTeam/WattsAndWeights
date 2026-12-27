@abstract
class_name RoomWorld
extends StillWorld
## The parts that the office and the hall have in common: the light layers, the lamps, the small lights of the
## racks, the reflection, and the work that makes the room in short steps. A room gives its sizes in `_init`,
## its first shapes in `_first_steps`, and the parts of its state in `_wanted` and `_make_piece`.

## The layer `power` has each light that needs a cable and that does not follow the hour. It always shows.
const LAYERS: Array[String] = ["day", "dusk", "night", "power"]
const COLD: Color = Color(0.9, 0.96, 1.0)
const WARM: Color = Color(1.0, 0.8, 0.6)
const MIRRORS: Array[String] = ["day", "power"]
const LAMP_AMBIENT: Color = Color(0.93, 0.97, 1.0)
const MIRROR_FRAMES: int = 10
## A thing out of the window has this layer only, and a light of its own.
const STREET_LAYER: int = 64
## The filter of the soft shadows, for the still pictures and for a camera that moves.
const STILL_FILTER: RenderingServer.ShadowQuality = RenderingServer.SHADOW_QUALITY_SOFT_ULTRA
const LIVE_FILTER: RenderingServer.ShadowQuality = RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM

var camera: Camera3D
## The filter that the engine uses now.
var shadow_filter: RenderingServer.ShadowQuality = STILL_FILTER

## False for a room that does not show the sky.
var _has_window: bool = true
## The light from all sides in each layer: the sky, its energy, and the color and the energy of the light.
var _sky_light: Dictionary[String, Array] = {}
var _lamp_ambient_energy: float = 0.004
var _mirror_level: Dictionary[String, float] = {"day": 0.6, "power": 6.0}
var _mirror_box: AABB
var _mirror_at: Vector3

var _is_built: bool = false
var _env: Environment
var _skies: Dictionary[String, Sky] = {}
var _lights: Dictionary[String, Array] = {}
## The surfaces that give light, by their name. The meta `layer` is the layer of the light, and a surface with
## the meta `is_free` does not need the power of the room.
var _lamps: Dictionary[String, StandardMaterial3D] = {}
## The small lights of the racks. A rack with a UPS has them with no power in the room.
var _leds: Dictionary[String, StandardMaterial3D] = {}
## The two heads of the emergency lamp.
var _emergency: StandardMaterial3D
var _blooms: Dictionary[String, Array] = {}
var _mirrors: Dictionary[String, ReflectionProbe] = {}
var _mirrors_done: int = 0
var _mirror_frames: int = 0
var _layer: String = "power"
## The weights of all layers while the camera moves. Empty while only `_layer` shows.
var _live: Dictionary[String, Color] = {}
## The parts of the room that come from the state: the text of what each one shows, and its node.
var _shown: Dictionary[String, String] = {}
var _pieces: Dictionary[String, Node3D] = {}
var _todo: Array[String] = []
## The steps that make the empty room. Each one is short enough for one frame.
var _steps: Array[Callable] = []


## True if the cables of the room have power.
@abstract func has_power() -> bool


## The parts of the room that the state asks for, and a text for the state of each part.
@abstract func _wanted() -> Dictionary[String, String]


## Makes the shapes and the lights of one part of `_wanted`. `words` has the words of its name.
@abstract func _make_piece(piece: Node3D, words: PackedStringArray) -> void


## The steps that make the empty room.
@abstract func _first_steps() -> Array[Callable]


## The ceiling lamps are wide, and their soft shadows show a grid of dots at the usual quality. The office
## draws still pictures, so the best quality costs little. A camera that moves uses a faster one. The usual quality
## comes back when the room goes.
func _enter_tree() -> void:
	_use_filter(STILL_FILTER)


func _exit_tree() -> void:
	var usual: RenderingServer.ShadowQuality = ProjectSettings.get_setting("rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality")
	RenderingServer.positional_soft_shadow_filter_set_quality(usual)


func _use_filter(quality: RenderingServer.ShadowQuality) -> void:
	shadow_filter = quality
	RenderingServer.positional_soft_shadow_filter_set_quality(quality)


func layers() -> Array[String]:
	return LAYERS


func is_built() -> bool:
	return _is_built


## The text of all that changes the picture of the room. A new text needs new pictures.
func key() -> String:
	var wanted: Dictionary[String, String] = _wanted()
	var parts: PackedStringArray = PackedStringArray()
	for name: String in wanted:
		parts.append("%s=%s" % [name, wanted[name]])
	return "%s | %s | %s%s" % [",".join(parts), has_power(), is_low, " | safe" if LampLook.is_safe else ""]


## Lists the parts that are new or that changed. A part that goes away goes now.
func _find_work() -> void:
	var wanted: Dictionary[String, String] = _wanted()
	for name: String in _pieces.keys():
		if not wanted.has(name):
			_drop(name)
	_todo.clear()
	for name: String in wanted:
		if _shown.get(name, "?") != wanted[name] or not _pieces.has(name):
			_todo.append(name)
	_show_again()


func _drop(name: String) -> void:
	var piece: Node3D = _pieces[name]
	for light: Node in piece.find_children("*", "Light3D", true, false):
		for layer: String in _lights:
			_lights[layer].erase(light)
	for bloom: Node in piece.find_children("*", "MeshInstance3D", true, false):
		for layer: String in _blooms:
			_blooms[layer].erase(bloom)
	remove_child(piece)
	piece.free()
	_pieces.erase(name)
	_shown.erase(name)


## True while a part of the room still needs its shapes. `do_work` makes one part, so that no frame is long.
func has_work() -> bool:
	return _is_built and not (_steps.is_empty() and _todo.is_empty())


func do_work() -> void:
	if not _steps.is_empty():
		(_steps.pop_front() as Callable).call()
		_show_again()
		return
	if _todo.is_empty():
		return
	var name: String = _todo.pop_front()
	if _pieces.has(name):
		_drop(name)
	var piece: Node3D = Node3D.new()
	piece.name = name.replace(" ", "_")
	add_child(piece)
	_pieces[name] = piece
	_shown[name] = _wanted()[name]
	_make_piece(piece, name.split(" "))
	_show_again()


## The names of the parts that show now. A test reads them.
func pieces() -> Array[String]:
	return _pieces.keys()


# ------------------------------------------------------------------- the build

## Starts the room. `do_work` makes its shapes and its lights, and then the parts of the state.
func build() -> void:
	if _is_built:
		return
	_is_built = true
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	for layer: String in LAYERS:
		_lights[layer] = []
		_blooms[layer] = []
	_emergency = WorldMats.lamp(Color(1.0, 0.9, 0.72), 6.0)
	_make_environment()
	_steps = _first_steps()
	_make_mirrors()
	camera = Camera3D.new()
	camera.near = 0.1
	camera.far = 40.0
	add_child(camera)
	camera.current = true
	use_view(main_view())
	apply_quality()
	_find_work()
	show_layer("power")


func _make_environment() -> void:
	_env = Environment.new()
	for name: String in (["day", "night"] if _has_window else []):
		var sky: Sky = Sky.new()
		var picture: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
		var id: String = "urban_courtyard_02" if name == "day" else "preller_drive"
		picture.panorama = load("%s%s/%s_1k.hdr" % [WorldMats.ROOT, id, id])
		sky.sky_material = picture
		_skies[name] = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_env.ssao_radius = 0.4
	_env.ssao_intensity = 2.0
	_env.ssao_light_affect = 0.4
	_env.volumetric_fog_density = 0.008
	_env.volumetric_fog_albedo = Color(0.85, 0.9, 1.0)
	_env.volumetric_fog_anisotropy = 0.5
	_env.volumetric_fog_length = 12.0
	_env.volumetric_fog_temporal_reprojection_enabled = false
	_env.volumetric_fog_ambient_inject = 0.0
	var holder: WorldEnvironment = WorldEnvironment.new()
	holder.environment = _env
	add_child(holder)


# ------------------------------------------------------------------- the shapes that more than one room has

## The things on a desk with a computer. The monitor is a mesh of its own, so that its own light does not fall on it.
func _computer(parent: Node3D, place: Transform3D) -> void:
	var screen: WorldBatch = WorldBatch.new()
	WorldProps.monitor(screen, place, _lamp("monitor led", Color(0.3, 1.0, 0.4), 4.0))
	screen.node(parent).layers = 2
	var glass: WorldBatch = WorldBatch.new()
	var picture: StandardMaterial3D = _lamp("screen", Color.BLACK, 0.62)
	if picture.emission_texture == null:
		picture.emission_texture = _screen_picture()
		picture.metallic_specular = 0.08
		picture.albedo_color = Color(0.012, 0.014, 0.014)
	OfficeProps.sheet(glass, GarageLayout.GLASS, picture, place * Transform3D(Basis.IDENTITY, GarageLayout.GLASS_AT + Vector3(0.0, 0.0, 0.0008)))
	glass.node(parent, false).layers = 2
	var things: WorldBatch = WorldBatch.new()
	WorldProps.keyboard(things, place * WorldBatch.place(Vector3(0.0, 0.0, 0.33), Vector3(0.0, 4.0, 0.0)))
	WorldProps.mouse(things, place * WorldBatch.place(Vector3(0.31, 0.0, 0.31), Vector3(0.0, -8.0, 0.0)))
	things.node(parent)
	var glow: OmniLight3D = _omni("power", place * (GarageLayout.GLASS_AT + Vector3(0.0, 0.0, 0.07)), Color(0.55, 0.78, 0.86), 0.24, 2.4, true, 0.18, parent)
	glow.light_cull_mask = 1
	glow.light_specular = 0.0
	var size: Vector2 = GarageLayout.GLASS + Vector2(0.2, 0.2)
	_bloom("power", place * Transform3D(Basis.IDENTITY, GarageLayout.GLASS_AT - Vector3(0.0, 0.0, 0.0005)), Color(0.55, 0.82, 0.88) * 0.25, size,
			ImageTexture.create_from_image(WorldLook.frame_picture(size, GarageLayout.GLASS)), parent)


## The picture of a system on a monitor. It is small and has no words: the owner of the room draws the real one.
func _screen_picture() -> Texture2D:
	var image: Image = Image.create(320, 240, false, Image.FORMAT_RGB8)
	image.fill(Color(0.0, 0.34, 0.36))
	image.fill_rect(Rect2i(0, 224, 320, 16), Color(0.7, 0.7, 0.68))
	image.fill_rect(Rect2i(3, 226, 38, 12), Color(0.8, 0.8, 0.78))
	var icons: Array[Color] = [Color(0.9, 0.8, 0.3), Color(0.8, 0.8, 0.85), Color(0.3, 0.5, 0.9), Color(0.8, 0.35, 0.3)]
	for index: int in icons.size():
		image.fill_rect(Rect2i(12, 12 + index * 34, 16, 16), icons[index])
		image.fill_rect(Rect2i(9, 31 + index * 34, 22, 3), Color(0.8, 0.86, 0.86))
	image.fill_rect(Rect2i(66, 24, 226, 168), Color(0.72, 0.72, 0.7))
	image.fill_rect(Rect2i(69, 27, 220, 13), Color(0.05, 0.1, 0.42))
	image.fill_rect(Rect2i(74, 48, 210, 136), Color(0.9, 0.9, 0.88))
	for row: int in 9:
		image.fill_rect(Rect2i(80, 55 + row * 14, 60 + (row * 37) % 90, 4), Color(0.25, 0.25, 0.28))
		image.fill_rect(Rect2i(250, 55 + row * 14, 26, 4), Color(0.1, 0.4, 0.2))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _desk_lamp(parent: Node3D, at: Vector3, turn: float, size: float) -> Node3D:
	var lamp: Node3D = _model("desk_lamp_arm_01", at, Vector3(0.0, turn, 0.0), parent)
	lamp.scale = Vector3(size, size, size)
	for node: Node in lamp.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node
		for surface: int in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_material(surface).resource_name.ends_with("_light"):
				mesh.set_surface_override_material(surface, _lamp("desk lamp", WARM, 5.0))
	return lamp


func _model(id: String, at: Vector3, turn: Vector3 = Vector3.ZERO, parent: Node3D = null) -> Node3D:
	var made: Node3D = (load("%s%s/%s_1k.gltf" % [WorldMats.ROOT, id, id]) as PackedScene).instantiate()
	made.position = at
	made.rotation_degrees = turn
	WorldMats.share_all(made)
	(parent if parent != null else self as Node3D).add_child(made)
	return made


func _text(parent: Node3D, value: String, at: Transform3D, pixel: float, color: Color = Color(0.06, 0.06, 0.1)) -> void:
	var label: Label3D = Label3D.new()
	label.text = value
	label.font = ArtFonts.hand()
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = pixel
	label.modulate = color
	label.shaded = true
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.transform = at
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)


# ------------------------------------------------------------------- the lights

func _light(layer: String, light: Light3D, at: Vector3, color: Color, energy: float, has_shadow: bool, parent: Node3D) -> Light3D:
	light.light_color = color
	light.light_energy = energy
	light.set_meta("energy", energy)
	light.set_meta("color", color)
	light.shadow_enabled = has_shadow
	light.position = at
	light.visible = false
	if light.light_cull_mask == 0xFFFFFFFF:
		light.light_cull_mask = 0xFFFFF & ~STREET_LAYER
	parent.add_child(light)
	_lights[layer].append(light)
	return light


func _omni(layer: String, at: Vector3, color: Color, energy: float, reach: float, has_shadow: bool, soft: float, parent: Node3D) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.omni_range = reach
	light.omni_attenuation = 1.2
	light.set_meta("soft", soft)
	light.light_size = 0.0 if is_low else soft
	light.shadow_blur = 2.0
	light.light_specular = 0.3
	return _light(layer, light, at, color, energy, has_shadow, parent) as OmniLight3D


func _spot(layer: String, at: Vector3, to: Vector3, color: Color, energy: float, angle: float, reach: float, soft: float, parent: Node3D) -> SpotLight3D:
	var light: SpotLight3D = SpotLight3D.new()
	light.spot_range = reach
	light.spot_angle = angle
	light.spot_angle_attenuation = 0.7
	light.spot_attenuation = 1.3
	light.set_meta("soft", soft)
	light.light_size = 0.0 if is_low else soft
	light.shadow_blur = 1.5
	_light(layer, light, at, color, energy, true, parent)
	light.look_at_from_position(at, to, Vector3.UP if absf((to - at).normalized().y) < 0.99 else Vector3.BACK)
	return light


func _sun(layer: String, way: Vector3, color: Color, energy: float, soft: float) -> void:
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.set_meta("soft", soft)
	light.shadow_blur = 1.0
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 12.0
	light.light_volumetric_fog_energy = 2.0
	_light(layer, light, Vector3.ZERO, color, energy, true, self)
	light.look_at_from_position(Vector3.ZERO, way, Vector3.UP)


## A surface that gives light by the power of the room. Each name has one material.
func _lamp(name: String, color: Color, energy: float) -> StandardMaterial3D:
	if not _lamps.has(name):
		_lamps[name] = WorldMats.lamp(color, energy)
	return _lamps[name]


## The material of a small light of the racks: green, display, or none.
func _led(name: String) -> StandardMaterial3D:
	if not _leds.has(name):
		var looks: Dictionary[String, Array] = {
			"green": [Color(0.2, 1.0, 0.4), 4.5], "display": [Color(0.4, 0.8, 1.0), 1.8], "none": [Color.BLACK, 0.0],
		}
		_leds[name] = WorldMats.lamp(LampLook.of(looks[name][0], LampLook.GOOD) if name == "green" else looks[name][0], looks[name][1])
	return _leds[name]


## Gives each small light its color again, after the setting for the colors changed.
func use_lamps() -> void:
	if _leds.has("green"):
		_leds["green"].emission = LampLook.of(Color(0.2, 1.0, 0.4), LampLook.GOOD)
	for name: String in _leds:
		if _leds[name].has_meta("lamp"):
			_leds[name].emission = (_leds[name].get_meta("lamp") as StandardMaterial3D).emission


## The light of a case, as a light of the racks.
func _led_of(lamp: StandardMaterial3D) -> StandardMaterial3D:
	var name: String = "case %d" % lamp.get_instance_id()
	if not _leds.has(name):
		_leds[name] = WorldMats.lamp(lamp.emission, float(lamp.get_meta("energy")) * 2.0)
		_leds[name].set_meta("lamp", lamp)
	return _leds[name]


func _bloom(layer: String, at: Transform3D, color: Color, size: Vector2, picture: Texture2D, parent: Node3D) -> void:
	var made: MeshInstance3D = WorldLook.bloom(color, picture if picture != null else WorldLook.spot_picture(), size)
	made.transform = at
	made.visible = false
	made.set_meta("color", color)
	# The lights of a rack do not need the power of the room.
	made.set_meta("is_led", parent.name.begins_with("pc"))
	parent.add_child(made)
	_blooms[layer].append(made)


# ------------------------------------------------------------------- the views and the layers

## Uses the light quality of `is_low`: the low one has no fog, no contact shadow, and hard shadows.
func apply_quality() -> void:
	if not _is_built:
		return
	_env.ssao_enabled = not is_low
	_env.volumetric_fog_enabled = not is_low
	for name: String in _lights:
		for light: Light3D in _lights[name]:
			var soft: float = 0.0 if is_low else float(light.get_meta("soft", 0.0))
			if light is DirectionalLight3D:
				light.light_angular_distance = soft
			else:
				light.light_size = soft
	for name: String in _mirrors:
		_mirrors[name].visible = not is_low
	_show_again()


func use_view(view: String) -> void:
	if not _is_built:
		return
	camera.transform = view_eye(view)
	camera.fov = view_fov(view)


## The color and the strength of each layer at an hour. The lights of the racks can have power when the room
## has none, so the layer `power` always shows.
static func mix(hour: float) -> Dictionary[String, Color]:
	return GarageLight.mix(hour, true)


## True if a light of the layer has power now. The emergency lamp has a battery, and it starts when the power fails.
func _burns(light: Light3D, layer: String) -> bool:
	if light.has_meta("is_emergency"):
		return not has_power()
	return light.has_meta("is_led") or _has_light(layer)


## True if the light of a layer does not need the power of the room, or if the room has power.
func _has_light(layer: String) -> bool:
	return layer != "power" or has_power()


func _show_blooms(layer: String, level: float) -> void:
	for made: MeshInstance3D in _blooms[layer]:
		made.visible = level > 0.0 and not is_low and (has_power() or bool(made.get_meta("is_led")))
		(made.material_override as StandardMaterial3D).albedo_color = (made.get_meta("color") as Color) * level


## Gives each surface that has its own light the part of its layer.
func _show_lamps(part: Dictionary[String, float]) -> void:
	for name: String in _lamps:
		var lamp: StandardMaterial3D = _lamps[name]
		var level: float = part.get(lamp.get_meta("layer", "power"), 0.0)
		lamp.emission_energy_multiplier = float(lamp.get_meta("energy")) * (level if has_power() or lamp.has_meta("is_free") else 0.0)
	var power: float = part.get("power", 0.0)
	for name: String in _leds:
		_leds[name].emission_energy_multiplier = float(_leds[name].get_meta("energy")) * power
	_emergency.emission_energy_multiplier = 0.0 if has_power() else float(_emergency.get_meta("energy")) * power
	WorldMats.masking_tape().emission_energy_multiplier = WorldMats.NOTE_GLOW * 0.25 * float(part.get("night", 0.0))


## Gives the lights of a new part or of a new state what the room shows now. A change of the game can come while
## the camera moves, and then all layers must stay.
func _show_again() -> void:
	if _live.is_empty():
		show_layer(_layer)
	else:
		show_live(_live)


## Shows the room in one light only.
func show_layer(layer: String) -> void:
	if not _is_built:
		return
	_layer = layer
	_live = {}
	_use_filter(STILL_FILTER)
	for name: String in _lights:
		for light: Light3D in _lights[name]:
			light.visible = name == layer and _burns(light, name)
			light.light_energy = float(light.get_meta("energy"))
			light.light_color = light.get_meta("color")
	_show_lamps({layer: 1.0} as Dictionary[String, float])
	_env.background_mode = Environment.BG_COLOR if layer == "power" or _skies.is_empty() else Environment.BG_SKY
	_env.background_color = Color.BLACK
	if _sky_light.has(layer):
		if not _skies.is_empty():
			_env.sky = _skies[_sky_light[layer][0]]
		_env.background_energy_multiplier = _sky_light[layer][1]
		_env.ambient_light_color = _sky_light[layer][2]
		_env.ambient_light_energy = float(_sky_light[layer][3]) if _has_light(layer) else 0.0
	else:
		_env.ambient_light_color = LAMP_AMBIENT
		_env.ambient_light_energy = _lamp_ambient_energy if has_power() else 0.0
	_show_mirror(layer, 1.0 if _has_light(layer) else 0.0)
	for name: String in _blooms:
		_show_blooms(name, 1.0 if name == layer else 0.0)


## Shows the room in all lights at one time, each with its weight. A camera that moves uses this light.
func show_live(weights: Dictionary[String, Color]) -> void:
	if not _is_built:
		return
	_live = weights
	_use_filter(LIVE_FILTER)
	if _mirror_frames > 0:
		_mirror_frames = 0
		_mirrors[MIRRORS[_mirrors_done]].layers = 0
	for name: String in _lights:
		var weight: Color = weights.get(name, Color.BLACK)
		var level: float = maxf(weight.r, maxf(weight.g, weight.b))
		for light: Light3D in _lights[name]:
			light.visible = level > 0.0 and _burns(light, name)
			light.light_energy = float(light.get_meta("energy")) * level
			var color: Color = light.get_meta("color")
			light.light_color = color * (weight / level) if level > 0.0 else color
	var part: Dictionary[String, float] = {}
	for name: String in LAYERS:
		part[name] = (weights.get(name, Color.BLACK) as Color).r
	_show_lamps(part)
	var is_day: bool = part["day"] + part["dusk"] > 0.05
	if not _skies.is_empty():
		_env.background_mode = Environment.BG_SKY
		_env.sky = _skies["day" if is_day else "night"]
	_env.background_energy_multiplier = 3.0 * part["day"] + 0.6 * part["dusk"] if is_day else 0.25 * part["night"]
	for name: String in _blooms:
		_show_blooms(name, part[name])
	var room_power: float = part["power"] if has_power() else 0.0
	var sum: Color = LAMP_AMBIENT * (_lamp_ambient_energy * room_power)
	for name: String in _sky_light:
		var weight: Color = weights.get(name, Color.BLACK) if _has_light(name) else Color.BLACK
		var from: Color = _sky_light[name][2]
		sum += Color(from.r * weight.r, from.g * weight.g, from.b * weight.b) * float(_sky_light[name][3])
	# The engine makes a reflection as strong as the light from all sides, so each one gets its part of that light.
	var all: float = maxf(sum.get_luminance(), 0.0001)
	var lamps: float = _mirror_level["power"] * room_power * minf(LAMP_AMBIENT.get_luminance() * _lamp_ambient_energy * room_power / all, 1.0)
	var day: float = part["day"] if _has_light("day") else 0.0
	var window: float = _mirror_level["day"] * day * minf((_sky_light["day"][2] as Color).get_luminance() * float(_sky_light["day"][3]) * day / all, 1.0)
	var shown: String = _live_mirror(day, room_power)
	_show_mirror(shown, (lamps + window) / _mirror_level[shown])
	var bright: float = maxf(sum.r, maxf(sum.g, maxf(sum.b, 0.0001)))
	_env.ambient_light_color = Color(sum.r / bright, sum.g / bright, sum.b / bright)
	_env.ambient_light_energy = bright


# ------------------------------------------------------------------- the reflection

## The reflection that shows while the camera moves. The engine shows one of them at a time.
func _live_mirror(_day: float, power: float) -> String:
	return "power" if power > 0.0 else "day"


func _make_mirrors() -> void:
	for name: String in MIRRORS:
		var probe: ReflectionProbe = ReflectionProbe.new()
		probe.position = _mirror_box.get_center()
		probe.origin_offset = _mirror_at - probe.position
		probe.size = _mirror_box.size + Vector3(0.1, 0.1, 0.1)
		probe.box_projection = true
		probe.interior = true
		probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		probe.enable_shadows = true
		probe.cull_mask = 0xFFFFF & ~WorldLook.BLOOM_LAYER
		probe.blend_distance = 0.0
		probe.layers = 0
		add_child(probe)
		_mirrors[name] = probe


func _show_mirror(name: String, level: float) -> void:
	for other: String in _mirrors:
		_mirrors[other].intensity = level * _mirror_level[other] if other == name else 0.0


## True while the room has no complete reflection. The one of the lamps needs power in the room.
func has_mirror_work() -> bool:
	return _is_built and not is_low and _mirrors_done < MIRRORS.size() and _has_light(MIRRORS[_mirrors_done])


## One drawn frame of the reflection. The owner draws the room from the inside after each step.
func mirror_step() -> void:
	if not has_mirror_work():
		return
	var name: String = MIRRORS[_mirrors_done]
	if _mirror_frames == 0:
		show_layer(name)
		# The engine draws a reflection after a camera sees it for the first time, and after a new size.
		_mirrors[name].layers = 1
		_mirrors[name].size += Vector3(0.001, 0.001, 0.001)
	_mirror_frames += 1
	if _mirror_frames >= MIRROR_FRAMES:
		_mirror_frames = 0
		_mirrors_done += 1


func drop_mirrors() -> void:
	_mirrors_done = 0
	_mirror_frames = 0
