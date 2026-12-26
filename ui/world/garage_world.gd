class_name GarageWorld
extends Node3D
## The 3D garage: the room, the desk with the monitor, the rack with the PCs, the
## workbench, the breaker box, the window, the door, and the equipment. `GarageLayout` has
## the places. The world draws one light at a time: each layer of `LAYERS` is a picture of
## the room in the light of the day, of the evening, of the night, or of the lamps. A
## still view keeps the pictures and mixes them.

const LAYERS: Array[String] = ["day", "dusk", "night", "power"]
const WARM: Color = Color(1.0, 0.8, 0.6)
## The places that have their own still pictures. Each other place uses the picture of the garage.
const STILLS: Array[String] = ["garage", "computer", "rack", "workshop", "near", "door"]
## The light of the sky in each layer: the sky, its energy, and the color and the energy
## of the light from all sides.
const SKY_LIGHT: Dictionary[String, Array] = {
	"day": ["day", 3.0, Color(0.62, 0.72, 0.88), 0.3],
	"dusk": ["day", 0.6, Color(0.7, 0.5, 0.5), 0.07],
	"night": ["night", 0.25, Color(0.25, 0.35, 0.7), 0.035],
}
## The light layers whose reflection the metal of the room shows, and its strength. The other two
## layers are too dark for a reflection.
const MIRRORS: Array[String] = ["day", "power"]
const MIRROR_LEVEL: Dictionary[String, float] = {"day": 0.6, "power": 6.0}
## The engine gives no reflection to a place with no light from all sides. So the lamps have a
## very weak one, and `MIRROR_LEVEL` makes the reflection strong again.
const LAMP_AMBIENT: Color = Color(1.0, 0.93, 0.82)
const LAMP_AMBIENT_ENERGY: float = 0.004
## The place from which the reflection sees the room, and the drawn frames that it needs: one to
## ask, one for the room, and one for each step of its soft versions.
const MIRROR_AT: Vector3 = Vector3(0.5, 1.35, 1.7)
const MIRROR_FRAMES: int = 10

## True for the low light quality: no fog, no soft contact shadow, simple shadows.
var is_low: bool = false
var camera: Camera3D
## The PCs by their place in the rack.
var pcs: Array[PcModel] = []

## The place in the rack of the PC that the view `near` shows, or -1.
var near_index: int = -1
## The outside of the garage with the roll-up door.
var door: WorldDoor
## The shapes of the PCs have this layer too. A light that reaches only this layer shows their inner parts.
const PC_LAYER: int = 32
## The energy of this light and its way: from the front of the rack, a little from above.
const PC_LIGHT: float = 6.0
const PC_LIGHT_WAY: Vector3 = Vector3(0.0, -0.35, -1.0)
## The width of the view divided by its height. The camera of the workshop needs it.
var view_aspect: float = 16.0 / 9.0
## The name of the shop on the wall above the rack, the height of its middle, and the
## height of its letters.
const TITLE: String = "WATTS & WEIGHTS"
const TITLE_HEIGHT: float = 2.43
const TITLE_LETTER: float = 0.19
var _has_note: bool = false
var _note_node: MeshInstance3D

var _is_built: bool = false
var _env: Environment
var _skies: Dictionary[String, Sky] = {}
var _lights: Dictionary[String, Array] = {}
var _lamps: Array[StandardMaterial3D] = []
## Some lamps by their name, for `lamp_energy`.
var _named: Dictionary[String, Light3D] = {}
var _pc_holder: Node3D
var _gear_holder: Node3D
var _builds: Array[PcBuild] = []
var _items: Array[String] = []
## The desk items of the player, and the things that the room shows now.
var _desk_items: Array[String] = []
var _shown: Array[String] = []
var _led: StandardMaterial3D
var _pc_key: String = ""
var _hand: Font
var _gear_waits: bool = false
## The blooms of the lamps of each light layer.
var _blooms: Dictionary[String, Array] = {}
## The reflection of each light of `MIRRORS`, the number of complete ones, and the frames of the next one.
var _mirrors: Dictionary[String, ReflectionProbe] = {}
var _mirrors_done: int = 0
var _mirror_frames: int = 0
var _gear_todo: Array[String] = []


func is_built() -> bool:
	return _is_built


## The text of all that changes the shapes of the room. A new text needs new pictures.
func key() -> String:
	return "%s | %s | %s | %s | %s" % [_pc_key, ",".join(_items), ",".join(_desk_items), is_low, _has_note]


## Shows the paper of the sticky note on the frame of the monitor, or takes it away. The
## paper is a part of the room, so this gives new pictures of the room. The text of the
## note is not a part of the room.
func set_note(is_on: bool) -> void:
	_has_note = is_on
	if _note_node != null:
		_note_node.visible = is_on


func has_note() -> bool:
	return _has_note


## Gives the PCs of the rack, in the order of their places.
func set_machines(builds: Array[PcBuild]) -> void:
	var text: String = ""
	for build: PcBuild in builds:
		var ids: PackedStringArray = PackedStringArray()
		for part: Part in build.all_parts():
			ids.append(part.id)
		text += "/".join(ids) + ";"
	if text == _pc_key:
		return
	_pc_key = text
	_builds = builds.duplicate()
	if _is_built:
		_make_pcs()


## Gives the items of the player. The garage equipment and the desk items show here.
func set_items(items: Array[String]) -> void:
	var owned: Array[String] = []
	for id: String in GarageLayout.EQUIPMENT:
		if items.has(id):
			owned.append(id)
	var desk: Array[String] = []
	for id: String in GarageLayout.DESK_ITEMS:
		if items.has(id):
			desk.append(id)
	if owned == _items and desk == _desk_items:
		return
	_items = owned
	_desk_items = desk
	_gear_waits = true


## The things that the room shows because of the items: each piece of equipment, each desk
## item, and `stool` and `keyboard` if no better thing replaces them. It is complete when
## `has_work` is false.
func shown_things() -> Array[String]:
	return _shown.duplicate()


## True while a PC or the equipment still needs its shapes. `do_work` makes the shapes of
## one thing, so that no frame is long.
func has_work() -> bool:
	if not _is_built:
		return false
	if _gear_waits or not _gear_todo.is_empty():
		return true
	for pc: PcModel in pcs:
		if not pc.has_meshes():
			return true
	return false


func do_work() -> void:
	# The PCs whose shapes exist cost nothing, so all of them go first in one frame.
	var is_done: bool = false
	for pc: PcModel in pcs:
		if not pc.has_meshes() and pc.is_cheap():
			pc.make_meshes()
			_light_pc(pc)
			is_done = true
	if is_done:
		return
	for pc: PcModel in pcs:
		if not pc.has_meshes():
			pc.work_step()
			_light_pc(pc)
			return
	if _gear_waits:
		_gear_waits = false
		_clear_gear()
	elif not _gear_todo.is_empty():
		_make_gear(_gear_todo.pop_front())


## Lets the light of the PCs reach the shapes of one PC.
func _light_pc(pc: PcModel) -> void:
	for mesh: Node in pc.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).layers |= PC_LAYER


## Builds all shapes and lights. A scene calls this only before it draws.
func build() -> void:
	if _is_built:
		return
	_is_built = true
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	_hand = ArtFonts.hand()
	# The first print is a long step. Here, the loading of the room hides it.
	PartModel.make_letters()
	_pc_holder = Node3D.new()
	add_child(_pc_holder)
	_gear_holder = Node3D.new()
	add_child(_gear_holder)
	for layer: String in LAYERS:
		_lights[layer] = []
	_room()
	_desk()
	_rack_and_bench()
	_sides()
	_clutter()
	_make_lights()
	_make_mirrors()
	_make_blooms()
	door = WorldDoor.new()
	add_child(door)
	door.build(self)
	_make_pcs()
	_gear_waits = true
	camera = Camera3D.new()
	camera.near = 0.1
	camera.far = 30.0
	add_child(camera)
	camera.current = true
	use_view("garage")
	apply_quality()
	show_layer("power")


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
	if is_low:
		for name: String in _blooms:
			_show_blooms(name, 0.0)


## Gives a lamp of one light layer its bloom. `color` is the light in its middle.
func add_bloom(layer: String, at: Transform3D, color: Color, size: Vector2, picture: Texture2D = null) -> void:
	var made: MeshInstance3D = WorldLook.bloom(color, picture if picture != null else WorldLook.spot_picture(), size)
	made.transform = at
	made.visible = false
	made.set_meta("color", color)
	add_child(made)
	if not _blooms.has(layer):
		_blooms[layer] = []
	_blooms[layer].append(made)


## The number of blooms of one light layer that show now. A test reads it.
func blooms(layer: String) -> int:
	return _blooms[layer].filter(func(made: MeshInstance3D) -> bool: return made.visible).size() if _blooms.has(layer) else 0


func _show_blooms(layer: String, level: float) -> void:
	for made: MeshInstance3D in _blooms[layer]:
		made.visible = level > 0.0 and not is_low
		(made.material_override as StandardMaterial3D).albedo_color = (made.get_meta("color") as Color) * level


func _make_blooms() -> void:
	for name: String in ["desk", "bench"]:
		add_bloom("power", Transform3D(Basis.IDENTITY, _named[name].position - Vector3(0.0, 0.05, 0.0)), WARM * 1.3, Vector2(0.8, 0.8))
	var rack: AABB = GarageLayout.RACK
	add_bloom("power", Transform3D(Basis.IDENTITY, Vector3(rack.get_center().x, 2.27, 1.76)), Color(1.0, 0.94, 0.82) * 1.1, Vector2(1.9, 0.6))
	for level: float in [GarageLayout.TOP_SHELF, GarageLayout.SHELVES[0]]:
		add_bloom("power", Transform3D(Basis.IDENTITY, Vector3(rack.get_center().x, level - 0.07, rack.end.z)), Color(0.85, 0.92, 1.0) * 0.85, Vector2(rack.size.x + 0.3, 0.3))
	# The light of the monitor is behind the glass and behind the paper of the note.
	var size: Vector2 = GarageLayout.GLASS + Vector2(0.2, 0.2)
	add_bloom("power", GarageLayout.monitor_place() * Transform3D(Basis.IDENTITY, GarageLayout.GLASS_AT - Vector3(0.0, 0.0, 0.0005)),
			Color(0.62, 0.85, 0.88) * 0.35, size, ImageTexture.create_from_image(WorldLook.frame_picture(size, GarageLayout.GLASS)))


## True while the room has no complete reflection. The reflection shows the walls, the lamps, and the window. A
## PC in it is smaller than a pixel, so the room makes the reflection one time and not again.
func has_mirror_work() -> bool:
	return _is_built and not is_low and _mirrors_done < MIRRORS.size()


## One drawn frame of the reflection. The owner draws the room from the inside after each step.
func mirror_step() -> void:
	if not has_mirror_work():
		return
	if _mirror_frames == 0:
		show_layer(MIRRORS[_mirrors_done])
		# The engine draws a reflection after a camera sees it for the first time, and after a new size.
		_mirrors[MIRRORS[_mirrors_done]].layers = 1
		_mirrors[MIRRORS[_mirrors_done]].size += Vector3(0.001, 0.001, 0.001)
	_mirror_frames += 1
	if _mirror_frames >= MIRROR_FRAMES:
		_mirror_frames = 0
		_mirrors_done += 1


## How strong the reflection of one light shows now. A test reads it.
func mirror_level(name: String) -> float:
	return _mirrors[name].intensity if _mirrors.has(name) and _mirrors[name].visible else 0.0


## Shows the reflection of one light, or of none. The engine shows only one at a place.
func _show_mirror(name: String, level: float) -> void:
	for other: String in _mirrors:
		_mirrors[other].intensity = level * MIRROR_LEVEL[other] if other == name else 0.0


func _make_mirrors() -> void:
	for name: String in MIRRORS:
		var probe: ReflectionProbe = ReflectionProbe.new()
		probe.position = GarageLayout.ROOM.get_center()
		probe.origin_offset = MIRROR_AT - probe.position
		# The walls are inside of the box, or the engine cuts them off.
		probe.size = GarageLayout.ROOM.size + Vector3(0.1, 0.1, 0.1)
		probe.box_projection = true
		probe.interior = true
		probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		probe.enable_shadows = true
		probe.cull_mask = 0xFFFFF & ~WorldLook.BLOOM_LAYER
		probe.blend_distance = 0.0
		probe.layers = 0
		add_child(probe)
		_mirrors[name] = probe


## True if a view of `STILLS` has something to show. The view `near` needs a PC.
func has_view(view: String) -> bool:
	return STILLS.has(view) and (view != "near" or (near_index >= 0 and near_index < _builds.size()))


## What a view shows in addition to the shapes of the room: the PC of the view `near`.
func view_key(view: String) -> String:
	return str(near_index) if view == "near" else ""


## The camera of one view of `STILLS`. `near` is the place of the PC of the view `near`. With no such
## PC, that view is the full rack.
func view_eye(view: String, near: int = near_index) -> Transform3D:
	if view == "near" and near >= 0 and near < _builds.size():
		var model: PcModel = PcModel.new()
		model.set_build(_builds[near])
		var body: Vector3 = model.size_m()
		model.free()
		return GarageLayout.near_eye(near, body)
	if view == "workshop":
		return BenchLayout.eye(view_aspect)
	if view == "door":
		return WorldDoor.eye()
	return GarageLayout.view("rack" if view == "near" else view)


func view_fov(view: String, near: int = near_index) -> float:
	if view == "near" and near >= 0 and near < _builds.size():
		return WorldShelf.NEAR_FOV
	if view == "workshop":
		return BenchLayout.fov(view_aspect)
	if view == "door":
		return WorldDoor.FOV
	return GarageLayout.view_fov("rack" if view == "near" else view)


## Puts the camera at the place of one still picture.
func use_view(view: String) -> void:
	if not _is_built:
		return
	camera.transform = view_eye(view)
	camera.fov = view_fov(view)


## Shows the room in one light only.
func show_layer(layer: String) -> void:
	if not _is_built:
		return
	for name: String in _lights:
		for light: Light3D in _lights[name]:
			light.visible = name == layer
			light.light_energy = float(light.get_meta("energy"))
			light.light_color = light.get_meta("color")
	for lamp: StandardMaterial3D in _lamps:
		lamp.emission_energy_multiplier = float(lamp.get_meta("energy")) if layer == "power" else 0.0
	# The paper of the note gives its own light only in the layer of the night. So it is
	# easy to read in a dark room, and it does not shine in the light of the day or of a lamp.
	WorldMats.note_paper().emission_energy_multiplier = WorldMats.NOTE_GLOW if layer == "night" else 0.0
	door.show_layer(layer)
	WorldMats.masking_tape().emission_energy_multiplier = WorldMats.NOTE_GLOW * 0.5 if layer == "night" else 0.0
	_env.background_mode = Environment.BG_COLOR if layer == "power" else Environment.BG_SKY
	_env.background_color = Color.BLACK
	if SKY_LIGHT.has(layer):
		_env.sky = _skies[SKY_LIGHT[layer][0]]
		_env.background_energy_multiplier = SKY_LIGHT[layer][1]
		_env.ambient_light_color = SKY_LIGHT[layer][2]
		_env.ambient_light_energy = SKY_LIGHT[layer][3]
	else:
		_env.ambient_light_color = LAMP_AMBIENT
		_env.ambient_light_energy = LAMP_AMBIENT_ENERGY
	_show_mirror(layer, 1.0)
	for name: String in _blooms:
		_show_blooms(name, 1.0 if name == layer else 0.0)


## Shows the room in all lights at one time, each with its weight. A camera that moves
## uses this light. The picture is near the mix of the still layers, and not equal to it.
func show_live(weights: Dictionary[String, Color]) -> void:
	if not _is_built:
		return
	if _mirror_frames > 0:
		# The light changes now. The reflection that is not complete goes away, and it starts again later.
		_mirror_frames = 0
		_mirrors[MIRRORS[_mirrors_done]].layers = 0
	for name: String in _lights:
		var weight: Color = weights.get(name, Color.BLACK)
		var level: float = maxf(weight.r, maxf(weight.g, weight.b))
		for light: Light3D in _lights[name]:
			light.visible = true
			light.light_energy = float(light.get_meta("energy")) * level
			var color: Color = light.get_meta("color")
			light.light_color = color * (weight / level) if level > 0.0 else color
	var power: float = (weights.get("power", Color.BLACK) as Color).r
	for lamp: StandardMaterial3D in _lamps:
		lamp.emission_energy_multiplier = float(lamp.get_meta("energy")) * power
	var day: float = (weights.get("day", Color.BLACK) as Color).r
	var dusk: float = (weights.get("dusk", Color.BLACK) as Color).r
	var night: float = (weights.get("night", Color.BLACK) as Color).r
	WorldMats.note_paper().emission_energy_multiplier = WorldMats.NOTE_GLOW * night
	door.show_live(weights)
	WorldMats.masking_tape().emission_energy_multiplier = WorldMats.NOTE_GLOW * 0.5 * night
	_env.background_mode = Environment.BG_SKY
	_env.sky = _skies["day"] if day + dusk > 0.05 else _skies["night"]
	_env.background_energy_multiplier = 3.0 * day + 0.6 * dusk if day + dusk > 0.05 else 0.25 * night
	for name: String in _blooms:
		_show_blooms(name, (weights.get(name, Color.BLACK) as Color).r)
	var sum: Color = LAMP_AMBIENT * (LAMP_AMBIENT_ENERGY * power)
	for name: String in SKY_LIGHT:
		var part: Color = weights.get(name, Color.BLACK)
		var from: Color = SKY_LIGHT[name][2]
		sum += Color(from.r * part.r, from.g * part.g, from.b * part.b) * float(SKY_LIGHT[name][3])
	# One reflection stands for the lamps and the window, because the engine cannot add two. The engine makes a
	# reflection as strong as the light from all sides, so each one gets its part of that light.
	var all: float = maxf(sum.get_luminance(), 0.0001)
	var lamps: float = MIRROR_LEVEL["power"] * power * minf(LAMP_AMBIENT.get_luminance() * LAMP_AMBIENT_ENERGY * power / all, 1.0)
	var window: float = MIRROR_LEVEL["day"] * day * minf((SKY_LIGHT["day"][2] as Color).get_luminance() * float(SKY_LIGHT["day"][3]) * day / all, 1.0)
	var shown: String = "power" if power > 0.0 else "day"
	_show_mirror(shown, (lamps + window) / MIRROR_LEVEL[shown])
	var bright: float = maxf(sum.r, maxf(sum.g, maxf(sum.b, 0.0001)))
	_env.ambient_light_color = Color(sum.r / bright, sum.g / bright, sum.b / bright)
	_env.ambient_light_energy = bright


## The full energy of one lamp: `rack` (above the rack), `desk`, `bench`, `strip_top`, or
## `strip_low` (one lamp of the strip below a shelf). A test reads it.
func lamp_energy(name: String) -> float:
	return float(_named[name].get_meta("energy")) if _named.has(name) else 0.0


## The energy of the lights of one layer now, as a part of their full energy. A test reads it.
func light_part(layer: String) -> float:
	if not _lights.has(layer) or _lights[layer].is_empty():
		return 0.0
	var light: Light3D = _lights[layer][0]
	return light.light_energy / maxf(float(light.get_meta("energy")), 0.0001) if light.visible else 0.0


# ------------------------------------------------------------------- the helpers

func _model(id: String, at: Vector3, turn: Vector3 = Vector3.ZERO, res: String = "1k", parent: Node3D = null) -> Node3D:
	var made: Node3D = (load("%s%s/%s_%s.gltf" % [WorldMats.ROOT, id, id, res]) as PackedScene).instantiate()
	made.position = at
	made.rotation_degrees = turn
	WorldMats.share_all(made)
	(parent if parent != null else self as Node3D).add_child(made)
	return made


## The area of the name of the shop on the wall at the back, above the rack.
static func title_box() -> AABB:
	var rack: AABB = GarageLayout.RACK
	var size: Vector2 = ArtFonts.head().get_string_size(TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 128) * _title_pixel()
	return AABB(Vector3(rack.get_center().x - 0.06 - size.x / 2.0, TITLE_HEIGHT - TITLE_LETTER / 2.0, 0.0), Vector3(size.x, TITLE_LETTER, 0.006))


## The size of one point of the letters of the title, for letters of 128 points.
static func _title_pixel() -> float:
	return TITLE_LETTER / 128.0 / 0.7


## The name of the shop, in old paint on the wall above the rack. Somebody painted it
## with a brush and a stencil a long time ago: the paint is thin, and parts of it are off.
func _title() -> void:
	var at: Vector3 = title_box().get_center() + Vector3(0.0, 0.0, 0.001)
	var label: Label3D = Label3D.new()
	label.name = "Title"
	label.text = TITLE
	label.font = ArtFonts.head()
	label.font_size = 128
	label.outline_size = 0
	label.pixel_size = _title_pixel()
	label.modulate = Color(0.86, 0.8, 0.62, 0.8)
	label.shaded = true
	label.double_sided = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.position = at
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(label)
	# The places where the paint came off: the wall shows there.
	var batch: WorldBatch = WorldBatch.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 418
	var chip: QuadMesh = QuadMesh.new()
	chip.size = Vector2.ONE
	for index: int in 26:
		var size: Vector2 = Vector2(rng.randf_range(0.07, 0.22), rng.randf_range(0.03, 0.09))
		var place: Vector3 = at + Vector3(rng.randf_range(-0.5, 0.5) * title_box().size.x, rng.randf_range(-0.1, 0.1), 0.0015)
		batch.add(chip, WorldMats.paint_wear(), Transform3D(Basis.from_euler(Vector3(0.0, 0.0, rng.randf_range(-0.5, 0.5))).scaled(Vector3(size.x, size.y, 1.0)), place))
	batch.node(self, false)


func _text(parent: Node3D, value: String, at: Vector3, turn: Vector3, pixel: float, color: Color = Color(0.08, 0.08, 0.12)) -> Label3D:
	var label: Label3D = Label3D.new()
	label.text = value
	label.font = _hand
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = pixel
	label.modulate = color
	label.shaded = true
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	label.position = at
	label.rotation_degrees = turn
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)
	return label


func _light(layer: String, light: Light3D, at: Vector3, color: Color, energy: float, has_shadow: bool, parent: Node3D = null) -> Light3D:
	light.light_color = color
	light.light_energy = energy
	light.set_meta("energy", energy)
	light.set_meta("color", color)
	light.shadow_enabled = has_shadow
	light.position = at
	light.visible = false
	(parent if parent != null else self as Node3D).add_child(light)
	_lights[layer].append(light)
	return light


func _omni(layer: String, at: Vector3, color: Color, energy: float, reach: float, has_shadow: bool, soft: float = 0.1) -> OmniLight3D:
	var light: OmniLight3D = OmniLight3D.new()
	light.omni_range = reach
	light.omni_attenuation = 1.2
	light.set_meta("soft", soft)
	light.shadow_blur = 2.0
	light.light_specular = 0.3
	return _light(layer, light, at, color, energy, has_shadow) as OmniLight3D


func _spot(layer: String, at: Vector3, to: Vector3, color: Color, energy: float, angle: float, reach: float, soft: float = 0.05) -> SpotLight3D:
	var light: SpotLight3D = SpotLight3D.new()
	light.spot_range = reach
	light.spot_angle = angle
	light.spot_angle_attenuation = 0.7
	light.spot_attenuation = 1.3
	light.set_meta("soft", soft)
	light.shadow_blur = 1.5
	light.light_volumetric_fog_energy = 1.4
	_light(layer, light, at, color, energy, true)
	light.look_at_from_position(at, to, Vector3.UP if absf((to - at).normalized().y) < 0.99 else Vector3.BACK)
	return light


func _sun(layer: String, way: Vector3, color: Color, energy: float, soft: float) -> void:
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.set_meta("soft", soft)
	light.shadow_blur = 1.5
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = 14.0
	light.light_volumetric_fog_energy = 2.0
	_light(layer, light, Vector3.ZERO, color, energy, true)
	light.look_at_from_position(Vector3.ZERO, way, Vector3.UP)


func _lamp(color: Color, energy: float) -> StandardMaterial3D:
	var made: StandardMaterial3D = WorldMats.lamp(color, energy)
	_lamps.append(made)
	return made


# ------------------------------------------------------------------- the room

func _room() -> void:
	var room: AABB = GarageLayout.ROOM
	# The paint of the wall is a cold white, so that a warm lamp does not make the room yellow.
	var brick: StandardMaterial3D = WorldMats.scan("painted_worn_brick", "2k", 1.8, Color(0.84, 0.88, 0.95))
	var concrete: StandardMaterial3D = WorldMats.scan("concrete_wall_004", "1k", 2.0)
	var batch: WorldBatch = WorldBatch.new()
	var mid: Vector3 = room.get_center()
	batch.box(Vector3(room.size.x + 0.4, 0.2, room.size.z + 0.4), WorldMats.scan("garage_floor", "2k", 1.9), Vector3(mid.x, -0.1, mid.z), 0.0)
	batch.box(Vector3(room.size.x + 0.4, 0.2, room.size.z + 0.4), concrete, Vector3(mid.x, room.size.y + 0.1, mid.z), 0.0)
	batch.box(Vector3(0.2, room.size.y, room.size.z), brick, Vector3(room.position.x - 0.1, mid.y, mid.z), 0.0)
	batch.box(Vector3(0.2, room.size.y, room.size.z), concrete, Vector3(room.end.x + 0.1, mid.y, mid.z), 0.0)
	# The front wall has the hole of the roll-up door: `WorldDoor` builds it.
	# The back wall has a hole for the window.
	var w: Rect2 = GarageLayout.WINDOW
	batch.box(Vector3(room.size.x, w.position.y, 0.2), brick, Vector3(mid.x, w.position.y / 2.0, -0.1), 0.0)
	batch.box(Vector3(room.size.x, room.size.y - w.end.y, 0.2), brick, Vector3(mid.x, (room.size.y + w.end.y) / 2.0, -0.1), 0.0)
	batch.box(Vector3(w.position.x - room.position.x, w.size.y, 0.2), brick, Vector3((w.position.x + room.position.x) / 2.0, w.get_center().y, -0.1), 0.0)
	batch.box(Vector3(room.end.x - w.end.x, w.size.y, 0.2), brick, Vector3((room.end.x + w.end.x) / 2.0, w.get_center().y, -0.1), 0.0)
	# The frame of the window, its cross, and its sill.
	var wood: StandardMaterial3D = WorldMats.scan("plywood", "1k", 0.5, Color(0.62, 0.64, 0.6))
	for y: float in [w.position.y + 0.015, w.end.y - 0.015]:
		batch.box(Vector3(w.size.x, 0.04, 0.1), wood, Vector3(w.get_center().x, y, -0.05), 0.004)
	for x: float in [w.position.x + 0.015, w.end.x - 0.015]:
		batch.box(Vector3(0.04, w.size.y, 0.1), wood, Vector3(x, w.get_center().y, -0.05), 0.004)
	batch.box(Vector3(0.03, w.size.y, 0.04), wood, Vector3(w.get_center().x, w.get_center().y, -0.04), 0.003)
	batch.box(Vector3(w.size.x, 0.03, 0.04), wood, Vector3(w.get_center().x, w.get_center().y, -0.04), 0.003)
	batch.box(Vector3(w.size.x + 0.1, 0.03, 0.14), wood, Vector3(w.get_center().x, w.position.y - 0.015, 0.05), 0.006)
	# A pipe for the cables goes from the breaker box to the ceiling.
	var pipe: StandardMaterial3D = WorldMats.scan("rusty_metal_02", "1k", 0.5)
	var box: AABB = GarageLayout.BREAKER
	batch.rod(0.011, room.size.y - box.end.y, pipe, Vector3(box.get_center().x, (room.size.y + box.end.y) / 2.0, 0.02))
	batch.rod(0.011, 3.6, pipe, Vector3(box.get_center().x + 1.8, room.size.y - 0.12, 0.02), Vector3(0.0, 0.0, 90.0))
	batch.node(self)
	var pane: MeshInstance3D = MeshInstance3D.new()
	pane.mesh = WorldKit.bevel_box(Vector3(w.size.x, w.size.y, 0.004), 0.0)
	pane.material_override = WorldMats.glass(Color(0.6, 0.63, 0.62), 0.4, 0.5)
	pane.position = Vector3(w.get_center().x, w.get_center().y, -0.06)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pane)
	_env = Environment.new()
	for name: String in ["day", "night"]:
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
	_env.volumetric_fog_density = 0.016
	_env.volumetric_fog_albedo = Color(0.85, 0.9, 1.0)
	_env.volumetric_fog_anisotropy = 0.5
	_env.volumetric_fog_length = 12.0
	_env.volumetric_fog_temporal_reprojection_enabled = false
	_env.volumetric_fog_ambient_inject = 0.0
	var holder: WorldEnvironment = WorldEnvironment.new()
	holder.environment = _env
	add_child(holder)


func _desk() -> void:
	var top: float = GarageLayout.DESK.end.y
	var desk: Vector3 = GarageLayout.DESK.get_center()
	_model("WoodenTable_03", Vector3(desk.x, 0.0, desk.z), Vector3(0.0, 91.0, 0.0), "2k")
	# The monitor is a mesh of its own, so that its own light does not fall on it.
	var screen: WorldBatch = WorldBatch.new()
	_led = _lamp(Color(0.3, 1.0, 0.4), 4.0)
	WorldProps.monitor(screen, GarageLayout.monitor_place(), _led)
	screen.node(self).layers = 2
	# The paper of the sticky note. The light of the screen does not come to it, as to the monitor.
	var paper: WorldBatch = WorldBatch.new()
	WorldProps.sticky_note(paper, GarageLayout.monitor_place())
	_note_node = paper.node(self)
	_note_node.layers = 2
	_note_node.visible = _has_note
	var batch: WorldBatch = WorldBatch.new()
	# The keyboard, the mouse, and the mug are where a person in front of the monitor has them.
	var seat: Transform3D = GarageLayout.monitor_place()
	seat.origin.y = top
	WorldProps.mouse(batch, seat * WorldBatch.place(Vector3(0.27, 0.0, 0.2), Vector3(0.0, -12.0, 0.0)))
	WorldProps.mug(batch, seat * WorldBatch.place(Vector3(-0.3, 0.0, 0.12), Vector3(0.0, 200.0, 0.0)))
	# The cord of the PCs goes along the wall to the breaker box.
	var cord: StandardMaterial3D = WorldMats.paint(Color(0.75, 0.25, 0.03), 0.5, 0.0, 10.0, 0.3, 60.0, 0.8)
	var box: Vector3 = GarageLayout.BREAKER.get_center()
	batch.add(WorldKit.tube(PackedVector3Array([
		Vector3(GarageLayout.RACK.position.x + 0.3, 0.01, 0.62), Vector3(GarageLayout.RACK.position.x - 0.12, 0.008, 0.5),
		Vector3(-1.2, 0.008, 0.52), Vector3(-1.48, 0.008, 0.3), Vector3(-1.52, 0.008, 0.06), Vector3(box.x + 0.06, 0.3, 0.035),
		Vector3(box.x + 0.03, 1.0, 0.03), Vector3(box.x + 0.03, GarageLayout.BREAKER.position.y + 0.02, 0.035),
	]), 0.0045, 6, 0.03), cord)
	batch.node(self)
	_model("power_box_01", Vector3(box.x + 0.035, box.y, 0.05))
	var tape: StandardMaterial3D = WorldMats.paint(Color(0.74, 0.7, 0.52), 0.55, 0.0, 6.0, 0.5, 60.0)
	var strip: MeshInstance3D = MeshInstance3D.new()
	strip.mesh = WorldKit.bevel_box(Vector3(0.07, 0.024, 0.0005), 0.0)
	strip.material_override = tape
	strip.position = Vector3(box.x, GarageLayout.BREAKER.position.y - 0.04, 0.004)
	strip.rotation_degrees.z = -3.0
	add_child(strip)
	_text(self, "16 A", strip.position + Vector3(0.0, -0.002, 0.0008), Vector3(0.0, 0.0, -3.0), 0.00024)
	# The lamp of the desk.
	# The clamp of the lamp holds the near end of the desk.
	var lamp: Node3D = _model("desk_lamp_arm_01", Vector3(-1.98, top, GarageLayout.DESK.end.z - 0.012), Vector3(0.0, -12.0, 0.0))
	_use_bulb(lamp)
	var head: Vector3 = lamp.transform * Vector3(0.0, 0.72, -0.22)
	_named["desk"] = _spot("power", head, head + Vector3(0.14, -1.0, -0.12), WARM, 7.0, 56.0, 3.2)
	_omni("power", lamp.transform * Vector3(0.0, 0.66, -0.24), WARM, 0.45, 3.4, true, 0.08)
	_omni("power", Vector3(desk.x + 0.4, 1.25, desk.z), Color(1.0, 0.78, 0.55), 0.22, 2.4, false).light_specular = 0.0
	# The glass of the monitor gives a little cold light.
	var glow: OmniLight3D = _omni("power", GarageLayout.monitor_place() * (GarageLayout.GLASS_AT + Vector3(0.0, 0.0, 0.07)),
			Color(0.62, 0.78, 0.88), 0.26, 2.6, true, 0.18)
	glow.light_cull_mask = 1
	glow.light_specular = 0.0


## The bulb of a lamp model gives light only with power.
func _use_bulb(lamp: Node3D) -> void:
	for node: Node in lamp.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node
		for surface: int in mesh.mesh.get_surface_count():
			if mesh.mesh.surface_get_material(surface).resource_name.ends_with("_light"):
				mesh.set_surface_override_material(surface, _lamp(WARM, 5.0))


func _rack_and_bench() -> void:
	var batch: WorldBatch = WorldBatch.new()
	WorldProps.rack(batch)
	WorldProps.bench(batch)
	WorldProps.clock(batch)
	NetProps.router(batch)
	var bench: AABB = GarageLayout.BENCH
	var board: Vector3 = Vector3(bench.get_center().x - 0.04, 1.72, 0.007)
	WorldProps.pegboard(batch, board, Vector2(0.64, 0.52))
	var paper: StandardMaterial3D = WorldMats.paint(Color(0.8, 0.76, 0.62), 0.8, 0.0, 8.0, 0.4, 30.0)
	batch.box(Vector3(0.085, 0.085, 0.0004), paper, board + Vector3(0.22, -0.12, 0.009), 0.0, Vector3(0.0, 0.0, -6.0))
	var rack: AABB = GarageLayout.RACK
	WorldProps.shop_light(batch, Vector3(rack.get_center().x, 2.3, 1.75), _lamp(Color(1.0, 0.94, 0.82), 7.0))
	batch.node(self)
	_title()
	_text(self, "IOU\none screwdriver", board + Vector3(0.22, -0.125, 0.0102), Vector3(0.0, 0.0, -6.0), 0.00022)
	_model("cross_pein_hammer", board + Vector3(-0.22, 0.0, 0.023), Vector3(0.0, 0.0, 3.0))
	_model("pipe_wrench", board + Vector3(-0.07, 0.03, 0.025), Vector3(0.0, 0.0, -2.0))
	_model("combination_wrench", board + Vector3(0.07, 0.0, 0.023), Vector3(90.0, 0.0, 4.0))
	var x: float = bench.get_center().x
	# The tools lie at the wall, so that the middle of the bench is free for a PC and its parts.
	_model("bench_vice_01", Vector3.ZERO).transform = BenchLayout.vise_place()
	_model("flathead_screwdriver", Vector3(bench.end.x - 0.12, bench.size.y + 0.018, bench.end.z - 0.2), Vector3(90.0, 60.0, 0.0))
	_model("ratchet_wrench", Vector3(bench.end.x - 0.3, bench.size.y + 0.012, bench.end.z - 0.22), Vector3(90.0, 120.0, 0.0))
	# A work lamp above the bench lights the mat and the paper, where the player builds.
	_omni("power", Vector3(bench.position.x + 0.1, bench.size.y + 0.95, BenchLayout.case_z() - 0.2), Color(1.0, 0.95, 0.86), 1.5, 2.0, false).light_specular = 0.2
	var box: Node3D = _model("cardboard_box_01", Vector3(x + 0.02, 0.273, bench.get_center().z - 0.1), Vector3(0.0, 184.0, 0.0))
	_text(box, "parts?", Vector3(0.196, 0.2, 0.0), Vector3(0.0, 90.0, 4.0), 0.0005, Color(0.06, 0.06, 0.07))
	var lamp: Node3D = _model("desk_lamp_arm_01", Vector3(bench.end.x - 0.14, bench.size.y, bench.end.z - 0.012), Vector3(0.0, 190.0, 0.0))
	lamp.scale = Vector3(0.85, 0.85, 0.85)
	_use_bulb(lamp)
	var head: Vector3 = lamp.transform * Vector3(0.0, 0.72, -0.22)
	_named["bench"] = _spot("power", head, head + Vector3(-0.12, -1.0, -0.12), WARM, 4.0, 60.0, 2.6)
	# The things on the top of the rack.
	var top: float = GarageLayout.TOP_SHELF
	_model("cardboard_box_01", Vector3(rack.position.x + 0.4, top, rack.get_center().z), Vector3(0.0, 96.0, 0.0)).scale = Vector3(0.8, 0.7, 0.8)
	_model("cardboard_box_01", Vector3(rack.end.x - 0.8, top, rack.get_center().z), Vector3(0.0, 84.0, 0.0)).scale = Vector3(0.7, 0.6, 0.7)
	_model("plastic_bottle_gallon", Vector3(rack.end.x - 0.4, top, rack.get_center().z + 0.05), Vector3(0.0, 30.0, 0.0))
	_model("small_oil_can_01", Vector3(rack.end.x - 0.18, top, rack.get_center().z), Vector3(0.0, 200.0, 0.0))
	# The lamp above the rack is weak. At night the small lamps, the monitor, and the PCs
	# carry the picture, and by day the light of the window is stronger than this lamp.
	var middle: Vector3 = rack.get_center()
	var strong: SpotLight3D = _spot("power", Vector3(middle.x, 2.24, 1.75), Vector3(middle.x, 0.85, 0.3), Color(0.96, 0.95, 0.92), 2.2, 52.0, 6.5, 0.3)
	_named["rack"] = strong
	strong.spot_angle_attenuation = 1.1
	strong.light_specular = 0.5
	# A strip of small lamps below each shelf lights the PCs from the front.
	var strip: StandardMaterial3D = _lamp(Color(0.85, 0.92, 1.0), 3.0)
	var bars: WorldBatch = WorldBatch.new()
	for level: float in [GarageLayout.TOP_SHELF, GarageLayout.SHELVES[0]]:
		bars.box(Vector3(rack.size.x - 0.2, 0.008, 0.014), strip, Vector3(middle.x, level - 0.07, rack.end.z - 0.03), 0.002)
		# The strip of the low shelf is stronger, because no other lamp reaches the low PCs.
		var is_low_row: bool = level < GarageLayout.TOP_SHELF
		for side: float in [-0.75, -0.25, 0.25, 0.75]:
			var small: OmniLight3D = _omni("power", Vector3(middle.x + side, level - 0.14, rack.end.z + 0.12), Color(0.85, 0.92, 1.0), 1.0 if is_low_row else 0.4, 1.5, false)
			small.light_specular = 0.5
			_named["strip_low" if is_low_row else "strip_top"] = small
	bars.node(self, false)
	# The labels of the parts are dark, so the PCs have a light of their own. The room does not change. The light
	# has no distance, so each PC gets the same. A lamp near the rack burns out the PC in front of it.
	var inner: DirectionalLight3D = DirectionalLight3D.new()
	_light("power", inner, Vector3.ZERO, Color(1.0, 0.98, 0.95), PC_LIGHT, false)
	inner.look_at_from_position(Vector3.ZERO, PC_LIGHT_WAY, Vector3.UP)
	inner.light_specular = 0.1
	inner.light_cull_mask = PC_LAYER
	# The fog of the room must not show a light that is not there.
	inner.light_volumetric_fog_energy = 0.0
	# The floor gives light back into the low PCs.
	_omni("power", Vector3(middle.x, 0.3, 1.3), Color(0.95, 0.92, 0.88), 0.7, 2.6, false).light_specular = 0.0


## The things at the two sides, nearer to the camera. A wide window shows them.
func _sides() -> void:
	var batch: WorldBatch = WorldBatch.new()
	WorldProps.door(batch)
	batch.node(self)
	var left: float = GarageLayout.ROOM.position.x
	_model("ladder_sectioned_01", Vector3(left + 0.2, 0.0, 2.2), Vector3(0.0, 94.0, 0.0)).rotate_object_local(Vector3.RIGHT, deg_to_rad(-7.0))
	_model("cardboard_box_01", Vector3(left + 0.4, 0.0, 3.0), Vector3(0.0, 7.0, 0.0))
	_model("cardboard_box_01", Vector3(left + 0.42, 0.345, 2.98), Vector3(0.0, -14.0, 0.0)).scale = Vector3(0.82, 0.8, 0.82)
	_model("handsaw_wood", Vector3(left + 0.42, 0.64, 2.98), Vector3(0.0, 110.0, 90.0))


## The things that show that somebody works here: cables on the floor, an open package,
## paper, and a cup too many.
func _clutter() -> void:
	var batch: WorldBatch = WorldBatch.new()
	var rack: AABB = GarageLayout.RACK
	var bench: AABB = GarageLayout.BENCH
	var desk: float = GarageLayout.DESK.end.y
	# A power strip in front of the rack, and the cords that go to it.
	var strip_at: Vector3 = Vector3(rack.position.x + 0.55, 0.0, rack.end.z + 0.34)
	WorldProps.power_strip(batch, WorldBatch.place(strip_at, Vector3(0.0, 14.0, 0.0)), _lamp(Color(1.0, 0.25, 0.1), 3.0))
	var black: StandardMaterial3D = WorldMats.paint(Color(0.03, 0.03, 0.035), 0.5, 0.0, 10.0, 0.2, 60.0, 0.5)
	var gray: StandardMaterial3D = WorldMats.paint(Color(0.42, 0.42, 0.4), 0.55, 0.0, 10.0, 0.2, 60.0, 0.6)
	for cord: int in 4:
		var from: Vector3 = strip_at + Vector3(-0.1 + float(cord) * 0.07, 0.03, -0.01)
		var to: Vector3 = Vector3(rack.position.x + 0.3 + float(cord) * 0.5, GarageLayout.SHELVES[1] + 0.03, rack.position.z + 0.1)
		batch.add(WorldKit.tube(PackedVector3Array([
			from, from + Vector3(0.0, 0.02, -0.08), Vector3(lerpf(from.x, to.x, 0.5), 0.008, rack.end.z + 0.08 - float(cord % 2) * 0.1),
			Vector3(to.x, 0.01, rack.end.z - 0.1), Vector3(to.x + 0.03, 0.2, rack.position.z + 0.08), to,
		]), 0.004, 6, 0.03), black if cord % 2 == 0 else gray)
	# A long cord goes from the bench across the floor.
	batch.add(WorldKit.tube(PackedVector3Array([
		Vector3(bench.position.x + 0.1, 0.4, bench.end.z - 0.1), Vector3(bench.position.x - 0.05, 0.008, bench.end.z + 0.1),
		Vector3(bench.position.x - 0.5, 0.008, bench.end.z + 0.5), Vector3(rack.end.x - 0.3, 0.008, rack.end.z + 0.75),
		Vector3(rack.end.x - 0.9, 0.008, rack.end.z + 0.55), strip_at + Vector3(0.2, 0.02, 0.02),
	]), 0.005, 6, 0.03), WorldMats.paint(Color(0.75, 0.62, 0.1), 0.5, 0.0, 10.0, 0.3, 60.0, 0.7))
	# An open package with its paper, in front of the bench.
	var package: Transform3D = WorldBatch.place(Vector3(bench.position.x - 0.42, 0.0, bench.end.z + 0.28), Vector3(0.0, 24.0, 0.0))
	WorldProps.open_box(batch, package, Vector3(0.42, 0.26, 0.32))
	for ball: int in 5:
		WorldProps.paper_ball(batch, package * Vector3(-0.38 + float(ball) * 0.11, 0.0, 0.3 + sin(float(ball) * 2.3) * 0.12), 0.035 + float(ball % 3) * 0.008)
	WorldProps.paper_ball(batch, Vector3(GarageLayout.DESK.end.x + 0.22, 0.0, 1.62), 0.04)
	WorldProps.paper_ball(batch, Vector3(GarageLayout.DESK.end.x + 0.4, 0.0, 1.9), 0.033)
	# A flat box leans at the wall, and a small box lies on the top of the rack.
	WorldProps.flat_box(batch, WorldBatch.place(Vector3(rack.end.x + 0.16, 0.0, 0.07), Vector3(-9.0, 4.0, 0.0)), Vector3(0.5, 0.62, 0.035))
	# The cups: one too many on the desk, one on the bench, and one on a shelf.
	var seat: Transform3D = GarageLayout.monitor_place()
	seat.origin.y = desk
	WorldProps.mug(batch, seat * WorldBatch.place(Vector3(0.36, 0.0, -0.02), Vector3(0.0, 70.0, 0.0)))
	WorldProps.mug(batch, WorldBatch.place(Vector3(bench.get_center().x + 0.12, bench.size.y, bench.position.z + 0.09), Vector3(0.0, 130.0, 0.0)))
	WorldProps.mug(batch, WorldBatch.place(Vector3(rack.position.x + 0.14, GarageLayout.TOP_SHELF, rack.get_center().z + 0.1), Vector3(0.0, 20.0, 0.0)))
	# Notes: on the wall above the desk, on a post of the rack, and on the bench.
	var paper: StandardMaterial3D = WorldMats.paint(Color(0.86, 0.84, 0.74), 0.85, 0.0, 8.0, 0.3, 30.0)
	var yellow: StandardMaterial3D = WorldMats.paint(Color(0.9, 0.8, 0.3), 0.85, 0.0, 8.0, 0.3, 30.0)
	var left: float = GarageLayout.ROOM.position.x
	batch.box(Vector3(0.0006, 0.28, 0.2), paper, Vector3(left + 0.004, 1.5, 0.52), 0.0, Vector3(3.0, 0.0, 0.0))
	batch.box(Vector3(0.0006, 0.075, 0.075), yellow, Vector3(left + 0.005, 1.33, 0.76), 0.0, Vector3(-5.0, 0.0, 0.0))
	batch.box(Vector3(0.075, 0.075, 0.0006), yellow, Vector3(rack.position.x + 0.02, 1.5, rack.end.z + 0.001), 0.0, Vector3(0.0, 0.0, 4.0))
	batch.node(self)
	_text(self, "to do:\nless heat\nmore money", Vector3(left + 0.005, 1.56, 0.6), Vector3(3.0, 90.0, 0.0), 0.00028)
	_text(self, "do not\nunplug", Vector3(rack.position.x + 0.02, 1.501, rack.end.z + 0.002), Vector3(0.0, 0.0, 4.0), 0.0002)


func _make_lights() -> void:
	var w: Rect2 = GarageLayout.WINDOW
	var inside: Vector3 = Vector3(w.get_center().x, w.get_center().y, 0.55)
	_sun("day", Vector3(0.24, -0.62, 0.75), Color(1.0, 0.95, 0.86), 7.0, 0.8)
	_omni("day", inside, Color(0.75, 0.85, 1.0), 1.6, 7.0, true, 0.4)
	_omni("day", Vector3(0.6, 2.3, 3.4), Color(0.8, 0.86, 0.95), 0.9, 9.0, false).light_specular = 0.1
	_sun("dusk", Vector3(0.6, -0.3, 0.6), Color(1.0, 0.55, 0.25), 4.5, 1.0)
	_omni("dusk", inside, Color(1.0, 0.7, 0.55), 0.6, 6.0, true, 0.4)
	_omni("dusk", Vector3(0.6, 2.3, 3.4), Color(0.7, 0.55, 0.6), 0.22, 9.0, false).light_specular = 0.1
	# The light of the night is weak and soft.
	_sun("night", Vector3(0.16, -0.55, 0.82), Color(0.4, 0.52, 1.0), 0.55, 4.0)
	_omni("night", inside, Color(0.4, 0.5, 0.9), 0.14, 6.0, true, 0.5)


func _make_pcs() -> void:
	for child: Node in _pc_holder.get_children():
		_pc_holder.remove_child(child)
		child.free()
	pcs.clear()
	for index: int in mini(_builds.size(), GarageLayout.place_count()):
		var pc: PcModel = PcModel.new()
		pc.set_build(_builds[index])
		pc.transform = GarageLayout.pc_place(index)
		_pc_holder.add_child(pc)
		pcs.append(pc)
	# Each place of the rack has its own marks: tape, a note, dust, or a cable that hangs out.
	var wear: WorldBatch = WorldBatch.new()
	for index: int in pcs.size():
		WorldProps.pc_wear(wear, GarageLayout.pc_place(index), pcs[index].size_m(), index)
	if not wear.is_empty():
		wear.node(_pc_holder)
	# A paper or a note on a PC has words on it.
	for index: int in pcs.size():
		var words: Array = WorldProps.pc_wear_words(pcs[index].size_m(), index)
		if not words.is_empty():
			var label: Label3D = _text(_pc_holder, words[0], Vector3.ZERO, Vector3.ZERO, words[3])
			var turn: Vector3 = words[2]
			label.transform = GarageLayout.pc_place(index) * Transform3D(Basis.from_euler(Vector3(deg_to_rad(turn.x), deg_to_rad(turn.y), deg_to_rad(turn.z))), words[1])


## Removes the equipment of the room, and lists the pieces that need shapes.
func _clear_gear() -> void:
	for child: Node in _gear_holder.get_children():
		_gear_holder.remove_child(child)
		child.free()
	_shown.clear()
	_gear_todo = _items.duplicate()
	# A good chair replaces the stool, and a loud keyboard replaces the old one.
	_gear_todo.append("desk_chair" if _desk_items.has("desk_chair") else "stool")
	_gear_todo.append("desk_keyboard" if _desk_items.has("desk_keyboard") else "keyboard")
	for id: String in ["desk_plant", "desk_coffee", "desk_monitor"]:
		if _desk_items.has(id):
			_gear_todo.append(id)


## Builds one piece of equipment or one thing of the desk.
func _make_gear(id: String) -> void:
	var batch: WorldBatch = WorldBatch.new()
	_shown.append(id)
	match id:
		"stool":
			var seat: Vector3 = GarageLayout.seat_place().origin
			_model("wooden_stool_01", seat, Vector3(0.0, 24.0, 0.0), "1k", _gear_holder)
		"desk_chair":
			WorldProps.chair(batch, GarageLayout.seat_place() * WorldBatch.place(Vector3.ZERO, Vector3(0.0, -28.0, 0.0)))
		"keyboard":
			WorldProps.keyboard(batch, GarageLayout.desk_place(0.0, 0.29, 3.0))
		"desk_keyboard":
			WorldProps.keyboard(batch, GarageLayout.desk_place(0.0, 0.29, 3.0), true)
		"desk_plant":
			WorldProps.plant(batch, GarageLayout.desk_spot(0.36, -0.17))
		"desk_coffee":
			WorldProps.coffee_machine(batch, GarageLayout.desk_spot(0.58, 0.05, 72.0), _led)
		"desk_monitor":
			# The second monitor is a mesh of its own, as the first one.
			var screen: WorldBatch = WorldBatch.new()
			WorldProps.monitor(screen, GarageLayout.desk_spot(-0.44, -0.03, 38.0) * Transform3D(Basis.IDENTITY.scaled(Vector3(0.84, 0.84, 0.84)), Vector3.ZERO), _led)
			screen.node(_gear_holder).layers = 2
		"garage_fan":
			var box: AABB = GarageLayout.BOX_FAN
			WorldProps.box_fan(batch, WorldBatch.place(box.position + Vector3(box.size.x / 2.0, 0.0, box.size.z / 2.0),
					Vector3(0.0, GarageLayout.BOX_FAN_TURN, 0.0)))
		"garage_vent":
			WorldProps.vent(batch)
		"garage_rackfans":
			WorldProps.rack_fans(batch)
		"garage_ac":
			WorldProps.air_conditioner(batch)
		"garage_switch":
			NetProps.switch_box(batch)
		NetLayout.SECOND_ID:
			NetProps.second_line(batch)
		"garage_circuit":
			var box: AABB = GarageLayout.SECOND_BREAKER
			var second: Node3D = _model("power_box_01", Vector3(box.get_center().x + 0.03, box.get_center().y, 0.045), Vector3.ZERO, "1k", _gear_holder)
			second.scale = Vector3(0.82, 0.82, 0.82)
	if not batch.is_empty():
		batch.node(_gear_holder)
