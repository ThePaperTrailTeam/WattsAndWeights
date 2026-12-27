class_name HallWorld
extends RoomWorld
## The 3D hall: the old cold store with its row of racks, and the control room behind its back wall.
## `HallLayout` has the places, and `HallProps` has the shapes. The hall has no window to the outside. So the
## layers `day` and `dusk` are the tubes of the ceiling, which follow the hour of the work, and the layer
## `night` is one lamp at the old door and the light of the racks.
##
## The room does not read the state of the game. Its owner gives it a `State`.

const STILLS: Array[String] = HallLayout.STILLS
const NAMES: String = "ABCDEFGH"
## The things of the control room are on their own layers of the lights: its monitor, its bare walls, and all
## the others.
const CONTROL_LAYER: int = 1 << 12
const MONITOR_LAYER: int = 1 << 13
const WALL_LAYER: int = 1 << 14
const CONTROL_LAYERS: int = CONTROL_LAYER | MONITOR_LAYER | WALL_LAYER
## The light from all sides in each layer. There is no sky.
const ROOM_LIGHT: Dictionary[String, Array] = {
	"day": ["", 0.0, Color(0.8, 0.88, 0.97), 0.11],
	"dusk": ["", 0.0, Color(0.72, 0.8, 0.96), 0.03],
	"night": ["", 0.0, Color(0.3, 0.42, 0.85), 0.1],
}
## What a server shows: no power, a server that waits, the three jobs, a dead part, and the first start.
enum Show {OFF, IDLE, SERVE, TRAIN, RENT, BAD, START}
const COLORS: Dictionary[Show, Color] = {
	Show.SERVE: Color(0.45, 0.72, 1.0), Show.TRAIN: Color(1.0, 0.5, 0.1), Show.RENT: Color(0.68, 0.22, 1.0), Show.BAD: Color(1.0, 0.07, 0.03),
	Show.START: Color(0.6, 1.0, 0.75),
}
## The small lights of the servers: the color, and the energy.
const LEDS: Dictionary[String, Array] = {
	"bar 1": [Color(0.4, 0.6, 0.85), 0.22], "bar 2": [Color(0.5, 0.78, 1.0), 1.9], "bar 3": [Color(1.0, 0.5, 0.08), 1.9], "bar 4": [Color(0.62, 0.17, 1.0), 2.1],
	"bar 5": [Color(1.0, 0.05, 0.02), 2.6], "bar 6": [Color(0.55, 1.0, 0.72), 2.4], "rim 6": [Color(0.5, 1.0, 0.7), 0.5],
	"rim 1": [Color(0.4, 0.6, 0.85), 0.05], "rim 2": [Color(0.4, 0.7, 1.0), 0.4], "rim 3": [Color(1.0, 0.45, 0.07), 0.4], "rim 4": [Color(0.62, 0.17, 1.0), 0.5], "rim 5": [Color(1.0, 0.05, 0.02), 0.6], "status": [Color(0.2, 1.0, 0.4), 3.5], "fault": [Color(1.0, 0.07, 0.03), 5.0],
}

## How bright the bars of a server that serves are, for each step of the load.
const LOADS: Array[float] = [0.3, 0.65, 1.0]


## One server in a rack: the number of its machine, its name, its case, and what it shows with power.
class Server:
	var id: int = -1
	var name: String = ""
	var box: Part
	var show: Show = Show.IDLE

	func _init(its_id: int, its_name: String, its_box: Part, its_show: Show = Show.SERVE) -> void:
		id = its_id
		name = its_name
		box = its_box
		show = its_show


## One rack. `servers` has one entry for each place, and null is a free place. The place 0 is the lowest one.
class RackState:
	var servers: Array[Server] = []
	var breaker_on: bool = true
	var has_cooling: bool = false
	var has_ups: bool = false
	## The charge of the UPS, from 0 to 1. With 0, the UPS gives no power.
	var ups_charge: float = 1.0
	var switch_level: int = 0

	func _init() -> void:
		servers.resize(HallLayout.PLACES)

	func ups_bars() -> int:
		return clampi(ceili(ups_charge * 5.0), 0, 5) if has_ups else 0


## All that the room needs to know.
class State:
	## True while the hall has no server. The boxes are closed.
	var is_first_day: bool = false
	## The main breaker.
	var breaker_on: bool = true
	## True while the street gives no power.
	var is_power_cut: bool = false
	var has_generator: bool = false
	var generator_runs: bool = false
	var has_water: bool = false
	## True while a pipe of the water cooling leaks.
	var is_leaking: bool = false
	var racks: Array[RackState] = []
	## How much work the customers give to the servers now: a step of `LOADS`.
	var load_step: int = LOADS.size() - 1

	## True if the cables of the room have power.
	func has_power() -> bool:
		return breaker_on and not is_power_cut


var _state: State = State.new()
## How much of each row of tubes is on, from 0 to 1, while the lamps go on for the first time. The row 0 is at
## the back wall. It is empty when all rows follow their layer.
var _rows: Array[float] = []


func _init() -> void:
	_sky_light = ROOM_LIGHT
	_has_window = false
	_mirror_box = HallLayout.ROOM
	_mirror_at = Vector3(0.3, 1.7, 5.0)
	_mirror_level = {"day": 2.2, "power": 6.0}


func views() -> Array[String]:
	return STILLS


## Gives the room its state. The room keeps the object, so give a new one for each change.
func set_state(state: State) -> void:
	_state = state
	if _is_built:
		_find_work()


func has_power() -> bool:
	return _state.has_power()


## True if the servers of a rack have power now: from the room, or from the UPS of the rack.
func rack_runs(rack: int) -> bool:
	if rack >= _state.racks.size():
		return false
	var it: RackState = _state.racks[rack]
	return it.breaker_on and (_state.has_power() or it.ups_bars() > 0)


## What a server shows now. With no power, it is dark.
func shown(rack: int, place: int) -> Show:
	if rack >= _state.racks.size() or _state.racks[rack].servers[place] == null or not rack_runs(rack):
		return Show.OFF
	return _state.racks[rack].servers[place].show


## The load needs new pictures only while a server serves, and it builds no part again.
func key() -> String:
	for rack: int in mini(_state.racks.size(), HallLayout.RACKS):
		for place: int in HallLayout.PLACES:
			if shown(rack, place) == Show.SERVE:
				return "%s | load %d" % [super(), _state.load_step]
	return super()


func _show_lamps(part: Dictionary[String, float]) -> void:
	super(part)
	for name: String in ["bar %d" % Show.SERVE, "rim %d" % Show.SERVE]:
		if _leds.has(name):
			_leds[name].emission_energy_multiplier *= LOADS[_state.load_step]


## The parts of the room that the state asks for, and a text for the state of each part.
func _wanted() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	out["boxes" if _state.is_first_day else "work"] = "/generator" if _state.has_generator else ""
	if _state.has_generator:
		out["generator"] = "runs" if _state.generator_runs else ("waits" if has_power() else "starts")
	if _state.has_water:
		out["pump"] = "leaks" if _state.is_leaking else str(has_power())
		out["pipes"] = str(mini(_state.racks.size(), HallLayout.RACKS))
		if _state.is_leaking:
			out["leak"] = ""
	out["tubes"] = ""
	for rack: int in mini(_state.racks.size(), HallLayout.RACKS):
		var it: RackState = _state.racks[rack]
		for place: int in HallLayout.PLACES:
			var server: Server = it.servers[place]
			if server != null:
				out["pc %d %d" % [rack, place]] = "%s/%s/%d" % [server.name, server.box.id, shown(rack, place)]
		out["rack %d" % rack] = "%s/%d/%d/%s/%s" % [it.has_ups, it.ups_bars(), it.switch_level, rack_runs(rack), _taken(rack)]
		if it.has_cooling:
			out["cooling %d" % rack] = str(rack_runs(rack))
		if _glow_of(rack) != Color.BLACK:
			out["glow %d" % rack] = _glow_of(rack).to_html(false) + ("" if has_power() else "/cut")
	if not has_power():
		out["dark"] = ""
	return out


func _taken(rack: int) -> String:
	var out: String = ""
	for server: Server in _state.racks[rack].servers:
		out += "-" if server == null else "x"
	return out


## The color of the light that a rack gives to the floor: the mean of its servers.
func _glow_of(rack: int) -> Color:
	var sum: Color = Color.BLACK
	for place: int in HallLayout.PLACES:
		sum += color_of(shown(rack, place)) * (0.25 if shown(rack, place) != Show.BAD else 0.06)
	return Color(sum.r, sum.g, sum.b)


# ------------------------------------------------------------------- the build

func _first_steps() -> Array[Callable]:
	return [
		_make_shell, _make_floor, _make_marks, _make_coolers, _make_store_things, _make_words, _make_window, _in_control.bind(_make_control_walls), _make_control_sides,
		_in_control.bind(_make_counter), _in_control.bind(_make_control_computer), _in_control.bind(_make_control_things), _in_control.bind(_make_control_notes), _make_bench, _make_bench_things, _make_bench_tools, _make_wall_things, _make_emergency, _make_lights,
	]


func _make_piece(piece: Node3D, words: PackedStringArray) -> void:
	match words[0]:
		"boxes":
			_make_boxes(piece)
		"work":
			_make_work(piece)
		"tubes":
			_make_tubes(piece)
		"rack":
			_make_rack(piece, words[1].to_int())
		"pc":
			_make_server(piece, words[1].to_int(), words[2].to_int())
		"generator":
			_make_generator(piece)
		"pump":
			_make_pump(piece)
		"pipes":
			_make_pipes(piece)
		"leak":
			var b: WorldBatch = WorldBatch.new()
			PowerProps.leak(b)
			b.node(piece, false)
		"cooling":
			_make_cooling(piece, words[1].to_int())
		"dark":
			# The eye sees a little in the dark. Without this, a power cut shows only the small lights.
			for at: Vector3 in [Vector3(-1.4, 2.4, 5.5), Vector3(1.4, 2.2, 7.5)]:
				_fill("power", at, Color(0.36, 0.5, 1.0), 0.55, 10.0, piece).set_meta("is_led", true)
		"glow":
			_make_glow(piece, words[1].to_int())


func _make_shell() -> void:
	var room: AABB = HallLayout.ROOM
	var b: WorldBatch = WorldBatch.new()
	var window: Rect2 = Rect2(HallLayout.WINDOW.position - Vector2(room.position.x, 0.0), HallLayout.WINDOW.size)
	var back: Transform3D = Transform3D(Basis.IDENTITY, Vector3(room.position.x, 0.0, 0.0))
	var left: Transform3D = WorldBatch.place(Vector3(room.position.x, 0.0, room.end.z), Vector3(0.0, 90.0, 0.0))
	var right: Transform3D = WorldBatch.place(Vector3(room.end.x, 0.0, 0.0), Vector3(0.0, -90.0, 0.0))
	var front: Transform3D = WorldBatch.place(Vector3(room.end.x, 0.0, room.end.z), Vector3(0.0, 180.0, 0.0))
	HallProps.panel_wall(b, back, room.size.x, room.size.y, window)
	HallProps.panel_wall(b, left, room.size.z, room.size.y)
	HallProps.panel_wall(b, right, room.size.z, room.size.y)
	HallProps.panel_wall(b, front, room.size.x, room.size.y)
	HallProps.wall_foot(b, back, room.size.x, room.size.x)
	HallProps.wall_foot(b, left, room.size.z, 0.0)
	# A rail behind the bench covers the paper of the workshop, so it begins after the bench.
	HallProps.wall_foot(b, right, room.size.z, HallLayout.bench_box().end.z + 0.04)
	HallProps.wall_foot(b, front, room.size.x, room.size.x)
	# The ceiling has the same panels, and a strip covers each corner.
	var top: float = room.end.y
	b.box(Vector3(room.size.x + 0.3, 0.02, room.size.z + 0.3), HallProps.dark(), Vector3(0.0, top + 0.08, room.get_center().z), 0.0)
	for index: int in ceili(room.size.z / HallProps.PANEL):
		var from: float = float(index) * HallProps.PANEL
		var to: float = minf(from + HallProps.PANEL, room.size.z + 0.1)
		b.box(Vector3(room.size.x, 0.06, to - from - HallProps.JOINT), OfficeProps.wall(Color(0.6, 0.63, 0.63), 0.6), Vector3(0.0, top + 0.03, (from + to) / 2.0), 0.003)
	var strip: StandardMaterial3D = HallProps.kick_steel()
	b.box(Vector3(room.size.x, 0.07, 0.07), strip, Vector3(0.0, top - 0.02, 0.02), 0.012)
	for side: float in [-1.0, 1.0]:
		b.box(Vector3(0.07, 0.07, room.size.z), strip, Vector3(side * (room.end.x - 0.02), top - 0.02, room.get_center().z), 0.012)
		b.box(Vector3(0.05, top - HallLayout.BAND, 0.05), strip, Vector3(side * (room.end.x - 0.012), (top + HallLayout.BAND) / 2.0, 0.012), 0.01)
	b.node(self)


func _make_floor() -> void:
	var room: AABB = HallLayout.ROOM
	var b: WorldBatch = WorldBatch.new()
	OfficeProps.room_box(b, Vector3(room.position.x - 0.1, -0.1, -0.12), Vector3(room.end.x + 0.1, 0.0, room.end.z + 0.1), WorldMats.scan("garage_floor", "2k", 2.4, Color(0.8, 0.83, 0.84)))
	HallProps.drain(b)
	b.node(self)
	# The worn yellow lines of the old lanes. Wheels went over them for years, so parts are not there.
	var lines: WorldBatch = WorldBatch.new()
	var yellow: StandardMaterial3D = WorldMats.glass(Color(0.62, 0.44, 0.05), 0.62, 0.7)
	for x: float in [-3.95, 3.45]:
		var z: float = 2.36 if x > 0.0 else 2.1
		var piece: int = 0
		while z < room.end.z - 0.6:
			var long: float = 0.5 + 0.9 * GaragePlan.chance(piece, 3)
			if absf(z + long / 2.0 - HallLayout.DRAIN_Z) > long / 2.0 + 0.16:
				lines.box(Vector3(0.08, 0.0008, long), yellow, Vector3(x, 0.0012, z + long / 2.0), 0.0)
			z += long + 0.02 + 0.07 * GaragePlan.chance(piece, 5)
			piece += 1
	lines.node(self, false)


## The dirt and the marks of the wheels on the floor, and the water that ran down the walls.
func _make_marks() -> void:
	var room: AABB = HallLayout.ROOM
	var marks: WorldBatch = WorldBatch.new()
	OfficeProps.sheet(marks, Vector2(room.size.x, room.size.z), OfficeProps.mark("floor dirt"), OfficeProps.lies(Vector3(0.0, 0.0018, room.get_center().z)))
	var index: int = 0
	for z: float in [2.5, 4.2, 6.4, 8.8]:
		for x: float in [-3.0, -0.9, 1.2, 3.1]:
			OfficeProps.sheet(marks, Vector2(2.2, 2.2), OfficeProps.mark("scuffs"), OfficeProps.lies(Vector3(x + z * 0.05, 0.0022 + 0.0002 * float(index % 4), z), z * 47.0 + x * 20.0))
			index += 1
	# Water stood at the drain and below the pipes of the coolers.
	for place: Array in [[Vector3(4.0, 0.0, 0.35), 0.7, 10.0], [Vector3(-4.0, 0.0, 0.4), 0.7, 200.0]]:
		OfficeProps.sheet(marks, Vector2(place[1], place[1]), OfficeProps.mark("water"), OfficeProps.lies((place[0] as Vector3) + Vector3(0.0, 0.003, 0.0), place[2]))
	for x: float in [-2.75, 2.75]:
		OfficeProps.sheet(marks, Vector2(2.3, 0.75), OfficeProps.mark("drips"), Transform3D(Basis.IDENTITY, Vector3(x, 2.66, 0.0012)))
	OfficeProps.sheet(marks, Vector2(0.9, 0.5), OfficeProps.mark("drips"), Transform3D(Basis.IDENTITY, Vector3(0.2, room.end.y - 0.3, 0.0012)))
	for x: float in [-3.2, -0.7, 1.8, 3.3]:
		OfficeProps.sheet(marks, Vector2(2.4, 0.6), OfficeProps.mark("wall low" if x < 0.0 else "wall low 2"), Transform3D(Basis.IDENTITY, Vector3(x, 0.38, 0.0048)))
	for z: float in [1.3, 3.8, 6.3]:
		for side: float in [-1.0, 1.0]:
			OfficeProps.sheet(marks, Vector2(2.4, 0.6), OfficeProps.mark("wall low 03"), WorldBatch.place(Vector3(side * (room.end.x - 0.0048), 0.38, z), Vector3(0.0, -90.0 * side, 0.0)))
			OfficeProps.sheet(marks, Vector2(1.6, 0.9), OfficeProps.mark("drips"), WorldBatch.place(Vector3(side * (room.end.x - 0.0014), 3.2, z + 0.4), Vector3(0.0, -90.0 * side, 0.0)))
	# Trolleys hit the panels, and somebody closed the holes of old signs.
	for at: Vector3 in [Vector3(-0.9, 2.35, 20.0), Vector3(1.36, 1.72, 110.0), Vector3(1.6, 2.5, 70.0), Vector3(0.95, 3.3, 10.0)]:
		OfficeProps.sheet(marks, Vector2(0.12, 0.09), OfficeProps.mark("filler"), WorldBatch.place(Vector3(at.x, at.y, 0.0014), Vector3(0.0, 0.0, at.z)))
	marks.node(self, false)


func _make_coolers() -> void:
	var b: WorldBatch = WorldBatch.new()
	for index: int in HallLayout.COOLERS:
		HallProps.cooler(b, Transform3D(Basis.IDENTITY, HallLayout.cooler_box(index).get_center()), index + 1)
		HallProps.cooler_pipes(b, index)
	b.node(self)


func _make_store_things() -> void:
	var b: WorldBatch = WorldBatch.new()
	HallProps.fish_rail(b, -3.7, [2.3, 2.62, 4.9, 6.7])
	var door: Transform3D = WorldBatch.place(HallLayout.DOOR_AT, Vector3(0.0, 180.0, 0.0))
	HallProps.cold_door(b, door)
	var bulb: StandardMaterial3D = _lamp("door", WARM, 6.0)
	bulb.set_meta("layer", "night")
	HallProps.door_lamp(b, door * Transform3D(Basis.IDENTITY, Vector3(0.0, 3.25, 0.0)), bulb)
	b.node(self)
	_print(self, "KEEP DOOR SHUT", door * Transform3D(Basis.IDENTITY, Vector3(-0.05, 1.9, 0.1372)), 0.0021, Color(0.4, 0.05, 0.03))
	_print(self, "-24 C", door * Transform3D(Basis.IDENTITY, Vector3(-0.05, 1.62, 0.1372)), 0.0026, Color(0.05, 0.1, 0.25))


## The old name on the back wall. The letters are gone, and the clean paint below them shows.
func _make_words() -> void:
	_print(self, "NORTH SEA", Transform3D(Basis.IDENTITY, Vector3(0.0, 3.12, 0.0016)), 0.0042, Color(0.47, 0.565, 0.59))
	_print(self, "FROZEN FISH", Transform3D(Basis.IDENTITY, Vector3(0.0, 2.72, 0.0016)), 0.0034, Color(0.47, 0.565, 0.59))


## A printed or painted word. `_text` writes by hand.
func _print(parent: Node3D, value: String, at: Transform3D, pixel: float, color: Color) -> void:
	_text(parent, value, at, pixel, color)
	(parent.get_child(parent.get_child_count() - 1) as Label3D).font = ArtFonts.head_tight()


# ------------------------------------------------------------------- the control room

func _make_window() -> void:
	var w: Rect2 = HallLayout.WINDOW
	var mid: Vector2 = w.get_center()
	var b: WorldBatch = WorldBatch.new()
	var frame: StandardMaterial3D = WorldMats.paint(Color(0.2, 0.22, 0.23), 0.45, 0.3)
	for x: float in [w.position.x, mid.x, w.end.x]:
		b.box(Vector3(0.05, w.size.y + 0.05, 0.18), frame, Vector3(x, mid.y, -0.06), 0.004)
	for y: float in [w.position.y, w.end.y]:
		b.box(Vector3(w.size.x + 0.05, 0.05, 0.2), frame, Vector3(mid.x, y, -0.06), 0.004)
	for x: float in [w.position.x + 0.35, w.end.x - 0.35]:
		for y: float in [w.position.y, w.end.y]:
			b.rod(0.006, 0.003, OfficeProps.chrome(), Vector3(x, y, 0.0415), Vector3(90.0, 0.0, 0.0), 8)
	b.node(self)
	var pane: WorldBatch = WorldBatch.new()
	pane.box(Vector3(w.size.x - 0.05, w.size.y - 0.05, 0.008), WorldMats.glass(Color(0.6, 0.75, 0.75), 0.05, 0.12), Vector3(mid.x, mid.y, -0.06), 0.0)
	pane.node(self, false)
	var dirt: WorldBatch = WorldBatch.new()
	OfficeProps.sheet(dirt, Vector2(w.size.x - 0.1, 0.22), OfficeProps.mark("drips"), Transform3D(Basis.IDENTITY, Vector3(mid.x, w.position.y - 0.14, 0.0016)))
	dirt.node(self, false)


## Makes a part of the control room. A light of the hall with no shadow goes through walls, so it does not reach
## the things of the control room.
func _in_control(step: Callable) -> void:
	var before: int = get_child_count()
	step.call()
	for index: int in range(before, get_child_count()):
		var made: Array[Node] = get_child(index).find_children("*", "VisualInstance3D", true, false)
		made.append(get_child(index))
		for node: Node in made:
			if node is GeometryInstance3D:
				(node as GeometryInstance3D).layers = MONITOR_LAYER if (node as GeometryInstance3D).layers == 2 else CONTROL_LAYER
			elif node is OmniLight3D:
				# The glow of the monitor does not reach its own case.
				(node as OmniLight3D).light_cull_mask = CONTROL_LAYER | WALL_LAYER


## A light of the hall with no shadow.
func _fill(layer: String, at: Vector3, color: Color, energy: float, reach: float, parent: Node3D) -> OmniLight3D:
	var light: OmniLight3D = _omni(layer, at, color, energy, reach, false, 0.0, parent)
	light.light_cull_mask &= ~CONTROL_LAYERS
	light.light_specular = 0.0
	return light


func _make_control_walls() -> void:
	var room: AABB = HallLayout.CONTROL
	var w: Rect2 = HallLayout.WINDOW
	var b: WorldBatch = WorldBatch.new()
	var high: StandardMaterial3D = OfficeProps.wall(Color(0.7, 0.69, 0.62))
	var x0: float = room.position.x
	var x1: float = room.end.x
	var z0: float = room.position.z
	var z1: float = room.end.z
	var top: float = room.end.y
	OfficeProps.room_box(b, Vector3(x0 - 0.1, 0.0, z0 - 0.1), Vector3(x1 + 0.1, top, z0), high)
	# The wall with the window is a thin board on the panels of the cold store.
	OfficeProps.room_box(b, Vector3(x0, 0.0, z1 - 0.02), Vector3(x1, w.position.y, z1), high)
	OfficeProps.room_box(b, Vector3(x0, w.end.y, z1 - 0.02), Vector3(x1, top, z1), high)
	OfficeProps.room_box(b, Vector3(x0, w.position.y, z1 - 0.02), Vector3(w.position.x, w.end.y, z1), high)
	OfficeProps.room_box(b, Vector3(w.end.x, w.position.y, z1 - 0.02), Vector3(x1, w.end.y, z1), high)
	b.box(Vector3(room.size.x + 0.2, 0.08, room.size.z + 0.1), OfficeProps.wall(Color(0.75, 0.74, 0.7)), Vector3(room.get_center().x, top + 0.04, room.get_center().z), 0.0)
	b.box(Vector3(room.size.x + 0.2, 0.08, room.size.z + 0.02), OfficeProps.cloth(Color(0.1, 0.125, 0.16)), Vector3(room.get_center().x, -0.036, room.get_center().z - 0.02), 0.0)
	# The board at the floor.
	var wood: StandardMaterial3D = OfficeProps.white_wood()
	b.box(Vector3(room.size.x, 0.09, 0.016), wood, Vector3(room.get_center().x, 0.05, z1 - 0.028), 0.004)
	b.box(Vector3(room.size.x, 0.09, 0.016), wood, Vector3(room.get_center().x, 0.05, z0 + 0.008), 0.004)
	for side: float in [x0 + 0.008, x1 - 0.008]:
		b.box(Vector3(room.size.z, 0.09, 0.016), wood, Vector3(side, 0.05, room.get_center().z), 0.004, Vector3(0.0, 90.0, 0.0))
	# The wood around the window.
	for x: float in [w.position.x - 0.03, w.end.x + 0.03]:
		b.box(Vector3(w.size.y + 0.12, 0.06, 0.018), wood, Vector3(x, w.get_center().y, z1 - 0.026), 0.004, Vector3(0.0, 0.0, 90.0))
	b.box(Vector3(w.size.x + 0.12, 0.06, 0.018), wood, Vector3(w.get_center().x, w.end.y + 0.03, z1 - 0.026), 0.004)
	b.box(Vector3(w.size.x + 0.16, 0.026, 0.11), wood, Vector3(w.get_center().x, w.position.y - 0.012, z1 - 0.06), 0.005)
	b.node(self)
	var marks: WorldBatch = WorldBatch.new()
	OfficeProps.sheet(marks, Vector2(1.2, 0.7), OfficeProps.mark("wall low"), WorldBatch.place(Vector3(x1 - 0.0016, 0.4, -1.5), Vector3(0.0, -90.0, 0.0)))
	OfficeProps.sheet(marks, Vector2(0.4, 0.5), OfficeProps.mark("pale"), WorldBatch.place(Vector3(x0 + 0.0016, 1.6, -1.0), Vector3(0.0, 90.0, 0.0)))
	OfficeProps.sheet(marks, Vector2(0.7, 0.6), OfficeProps.mark("crack"), WorldBatch.place(Vector3(1.0, 2.24, z1 - 0.0216), Vector3(0.0, 180.0, 0.0)))
	marks.node(self, false)


## The two walls at the sides. The tubes of the hall are so near to their corners that light goes past the wall
## with the window. No light of the hall comes to these walls through the glass, so the tubes leave them out.
func _make_control_sides() -> void:
	var room: AABB = HallLayout.CONTROL
	var b: WorldBatch = WorldBatch.new()
	for x: float in [room.position.x - 0.1, room.end.x]:
		OfficeProps.room_box(b, Vector3(x, 0.0, room.position.z), Vector3(x + 0.1, room.end.y, room.end.z), OfficeProps.wall(Color(0.7, 0.69, 0.62)))
	b.node(self).layers = WALL_LAYER


func _make_counter() -> void:
	var b: WorldBatch = WorldBatch.new()
	HallProps.counter(b)
	b.node(self)


func _make_control_computer() -> void:
	_computer(self, HallLayout.monitor_place())
	# The hall sees the back of the monitor through the window. It has slits for the air.
	var up: Transform3D = HallLayout.monitor_place() * WorldBatch.place(Vector3(0.0, 0.45, 0.0), Vector3(-16.0, 0.0, 0.0))
	var b: WorldBatch = WorldBatch.new()
	for slit: int in 6:
		b.box(Vector3(0.2 - 0.008 * float(slit), 0.012, 0.0075), OfficeProps.black(), Vector3(0.0, 0.0, -0.022 - 0.017 * float(slit)), 0.001, Vector3.ZERO, up)
	# Its label, and the plug of its cable.
	var rear: Transform3D = HallLayout.monitor_place() * WorldBatch.place(Vector3(0.0, 0.262, -0.2105), Vector3(0.0, 180.0, 0.0))
	b.box(Vector3(0.07, 0.036, 0.001), WorldMats.paint(Color(0.72, 0.72, 0.68), 0.5), Vector3(-0.04, 0.06, 0.0), 0.0, Vector3.ZERO, rear)
	for line: int in 3:
		b.box(Vector3(0.056 - 0.012 * float(line), 0.003, 0.0004), OfficeProps.black(), Vector3(-0.04, 0.07 - 0.009 * float(line), 0.0007), 0.0, Vector3.ZERO, rear)
	b.box(Vector3(0.036, 0.026, 0.014), OfficeProps.black(), Vector3(0.05, 0.055, 0.005), 0.003, Vector3.ZERO, rear)
	b.node(self, false)


func _make_control_things() -> void:
	var b: WorldBatch = WorldBatch.new()
	var top: float = HallLayout.DESK.y
	var seat: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(HallLayout.SEAT_TURN)), HallLayout.SEAT_AT)
	WorldProps.chair(b, seat)
	OfficeProps.jacket(b, seat, Color(0.42, 0.26, 0.05))
	WorldProps.mug(b, WorldBatch.place(Vector3(2.98, top, -0.66), Vector3(0.0, 100.0, 0.0)))
	OfficeProps.papers(b, WorldBatch.place(Vector3(3.3, top, -0.62), Vector3(0.0, 170.0, 0.0)), 7)
	b.rod(0.004, 0.14, WorldMats.paint(Color(0.05, 0.09, 0.3), 0.3), Vector3(3.34, top + 0.014, -0.6), Vector3(90.0, 40.0, 0.0), 8)
	WorldProps.plant(b, WorldBatch.place(Vector3(4.12, top, -0.36), Vector3(0.0, 40.0, 0.0)))
	OfficeProps.bin(b, Transform3D(Basis.IDENTITY, Vector3(4.55, 0.0, -0.5)))
	OfficeProps.paper_ball(b, Vector3(4.34, 0.0, -0.86), 0.05)
	OfficeProps.cooler(b, WorldBatch.place(Vector3(2.85, 2.44, HallLayout.CONTROL.end.z - 0.02), Vector3(0.0, 180.0, 0.0)), _lamp("cooler", Color(0.35, 1.0, 0.5), 3.0))
	OfficeProps.socket(b, WorldBatch.place(Vector3(1.1, 0.3, HallLayout.CONTROL.end.z - 0.02), Vector3(0.0, 180.0, 0.0)))
	# The radio, for a night with no other voice.
	var radio: Transform3D = WorldBatch.place(Vector3(3.72, top, -0.36), Vector3(0.0, 168.0, 0.0))
	b.box(Vector3(0.26, 0.15, 0.08), WorldMats.paint(Color(0.16, 0.05, 0.04), 0.45, 0.0, 5.0, 0.08, 8.0), Vector3(0.0, 0.078, 0.0), 0.012, Vector3.ZERO, radio)
	b.box(Vector3(0.1, 0.1, 0.004), WorldMats.holes(Color(0.4, 0.39, 0.35), 0.006, 0.5, 0.4), Vector3(-0.06, 0.075, 0.0405), 0.002, Vector3.ZERO, radio)
	b.box(Vector3(0.09, 0.026, 0.004), WorldMats.ink(Color(0.6, 0.56, 0.42)), Vector3(0.062, 0.11, 0.0405), 0.001, Vector3.ZERO, radio)
	for knob: float in [0.035, 0.085]:
		b.rod(0.014, 0.014, OfficeProps.chrome(), Vector3(knob, 0.055, 0.046), Vector3(90.0, 0.0, 0.0), 16, radio)
	b.rod(0.002, 0.34, OfficeProps.chrome(), Vector3(0.1, 0.31, -0.02), Vector3(0.0, 0.0, -14.0), 6, radio)
	# A box for fish holds the spare cables now.
	var box: Transform3D = WorldBatch.place(Vector3(4.72, 0.0, -1.2), Vector3(0.0, 250.0, 0.0))
	HallProps.fish_box(b, box, true)
	for loop: int in 5:
		b.add(OfficeProps.ring(0.085, 0.0042, 26), WorldMats.paint([Color(0.04, 0.17, 0.44), Color(0.5, 0.37, 0.04)][loop % 2], 0.5), box * WorldBatch.place(Vector3(-0.1 + 0.05 * float(loop), 0.17 + 0.012 * float(loop % 3), 0.0), Vector3(78.0 - 9.0 * float(loop), 24.0 * float(loop), 0.0)))
	b.node(self)
	_print(self, "COD  20 KG", box * Transform3D(Basis.IDENTITY, Vector3(-0.06, 0.15, 0.1812)), 0.0007, Color(0.05, 0.16, 0.36))
	_text(self, "cables", box * WorldBatch.place(Vector3(0.1, 0.07, 0.1812), Vector3(0.0, 0.0, 5.0)), 0.0008, Color(0.05, 0.05, 0.06))
	# One warm lamp in the middle of the ceiling.
	var lamp: WorldBatch = WorldBatch.new()
	var at: Vector3 = Vector3(HallLayout.CONTROL.get_center().x, HallLayout.CONTROL.end.y, -1.8)
	lamp.rod(0.17, 0.03, OfficeProps.white_plastic(), at - Vector3(0.0, 0.015, 0.0), Vector3.ZERO, 32)
	lamp.rod(0.15, 0.03, _lamp("control", Color(1.0, 0.8, 0.55), 2.2), at - Vector3(0.0, 0.04, 0.0), Vector3.ZERO, 32)
	lamp.node(self, false)


## The papers on the walls of the control room. Each one has its tape above its text.
func _make_control_notes() -> void:
	var b: WorldBatch = WorldBatch.new()
	var wall: float = HallLayout.CONTROL.end.z - 0.0225
	var side: float = HallLayout.CONTROL.end.x - 0.003
	var fish: Transform3D = WorldBatch.place(Vector3(4.42, 1.72, wall), Vector3(0.0, 180.0, -1.0))
	var smell: Transform3D = WorldBatch.place(Vector3(1.5, 1.6, wall), Vector3(0.0, 180.0, 1.5))
	var wave: Transform3D = WorldBatch.place(Vector3(1.24, 1.32, wall), Vector3(0.0, 180.0, -2.0))
	var rules: Transform3D = WorldBatch.place(Vector3(side, 1.55, -1.2), Vector3(0.0, -90.0, 1.0))
	HallProps.note(b, fish, Vector2(0.42, 0.56))
	HallProps.note(b, smell, Vector2(0.21, 0.297))
	HallProps.note(b, wave, Vector2(0.15, 0.15))
	HallProps.note(b, rules, Vector2(0.3, 0.42))
	b.node(self)
	var fish_ink: WorldBatch = WorldBatch.new()
	for row: int in 3:
		_fish(fish_ink, fish * Transform3D(Basis.IDENTITY, Vector3(-0.06, 0.1 - 0.13 * float(row), 0.0012)), 0.2 - 0.03 * float(row), [Color(0.2, 0.3, 0.36), Color(0.3, 0.28, 0.2), Color(0.16, 0.24, 0.22)][row])
	fish_ink.node(self, false)
	_print(self, "KNOW YOUR FISH", fish * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.205, 0.0014)), 0.0005, Color(0.05, 0.14, 0.26))
	for row: int in 3:
		_print(self, ["cod", "not cod", "also cod"][row], fish * Transform3D(Basis.IDENTITY, Vector3(0.13, 0.1 - 0.13 * float(row), 0.0014)), 0.00032, Color(0.1, 0.1, 0.12))
	_text(self, "smell of fish:\nstill here.\n\nasked again:\nstill here.", smell * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.01, 0.0014)), 0.00029)
	_text(self, "please\nwave back", wave * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.012, 0.0014)), 0.00028, Color(0.4, 0.05, 0.04))
	_text(self, "night shift\n\n1. do not nap\n2. do not nap\n   in rack C\n3. it is warm,\n   we know", rules * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.01, 0.0014)), 0.0004)


## A small print of a fish: a body, a tail, and an eye.
func _fish(b: WorldBatch, at: Transform3D, long: float, color: Color) -> void:
	var ink: StandardMaterial3D = WorldMats.ink(color)
	b.add(WorldKit.rod(0.5, 0.001, 24), ink, at * Transform3D(Basis.IDENTITY.scaled(Vector3(long, long * 0.34, 1.0)), Vector3.ZERO) * WorldBatch.place(Vector3.ZERO, Vector3(90.0, 0.0, 0.0)))
	for end: float in [-1.0, 1.0]:
		b.box(Vector3(long * 0.22, long * 0.07, 0.001), ink, Vector3(-long * 0.52, end * long * 0.07, 0.0), 0.0, Vector3(0.0, 0.0, -38.0 * end), at)
	b.rod(long * 0.02, 0.001, WorldMats.ink(Color(0.8, 0.79, 0.74)), Vector3(long * 0.36, long * 0.04, 0.0006), Vector3(90.0, 0.0, 0.0), 10, at)


# ------------------------------------------------------------------- the work place

func _make_bench() -> void:
	var b: WorldBatch = WorldBatch.new()
	HallProps.bench(b)
	HallProps.cart(b)
	b.node(self)


func _make_bench_things() -> void:
	# The papers, the mat, and the switch box are those of the workshop in the garage.
	var things: WorldBatch = WorldBatch.new()
	WorldProps.bench_things(things)
	things.node(self).position = HallLayout.BENCH_WAY


func _make_bench_tools() -> void:
	var bench: AABB = HallLayout.bench_box()
	var top: float = bench.end.y
	_model("flathead_screwdriver", Vector3(bench.end.x - 0.17, top + 0.018, bench.end.z - 0.2), Vector3(90.0, 60.0, 0.0))
	_model("bench_vice_01", Vector3.ZERO).transform = BenchLayout.vise_place().translated(HallLayout.BENCH_WAY)
	_model("wooden_stool_01", Vector3(3.3, 0.0, 1.9), Vector3(0.0, 24.0, 0.0))
	var lamp: Node3D = _desk_lamp(self, Vector3(bench.end.x - 0.16, top, bench.end.z - 0.012), 190.0, 0.85)
	var head: Vector3 = lamp.transform * Vector3(0.0, 0.72, -0.22)
	_spot("power", head, head + Vector3(-0.12, -1.0, -0.12), WARM, 2.2, 60.0, 2.6, 0.05, self)
	_omni("power", Vector3(bench.position.x + 0.1, top + 0.7, bench.get_center().z), Color(1.0, 0.93, 0.8), 0.4, 1.4, false, 0.0, self).light_specular = 0.2


## The things at the walls of the hall that are always there.
func _make_wall_things() -> void:
	var room: AABB = HallLayout.ROOM
	var b: WorldBatch = WorldBatch.new()
	OfficeProps.extinguisher(b, Transform3D(Basis.IDENTITY, Vector3(1.6, 1.12, 0.0)))
	OfficeProps.socket(b, Transform3D(Basis.IDENTITY, Vector3(1.6, 0.86, 0.0)))
	OfficeProps.socket(b, WorldBatch.place(Vector3(room.end.x, 1.14, 2.7), Vector3(0.0, -90.0, 0.0)))
	OfficeProps.door_mat(b, HallLayout.mat_place())
	# Steel pipes hold the cables of the breaker box: one from the ceiling, and one to the racks.
	var box: AABB = HallLayout.BREAKER
	for index: int in 3:
		var x: float = box.get_center().x - 0.12 + 0.1 * float(index)
		b.rod(0.014, room.end.y - box.end.y, OfficeProps.zinc(), Vector3(x, (room.end.y + box.end.y) / 2.0, 0.03), Vector3.ZERO, 12)
	b.rod(0.02, 2.6, OfficeProps.zinc(), Vector3(2.6, 0.76, 0.034), Vector3(0.0, 0.0, 90.0), 14)
	b.rod(0.02, box.position.y - 0.76, OfficeProps.zinc(), Vector3(3.9 + 0.14, (box.position.y + 0.76) / 2.0, 0.034), Vector3.ZERO, 14)
	b.box(Vector3(0.09, 0.09, 0.06), OfficeProps.zinc(), Vector3(4.04, 0.76, 0.034), 0.004)
	b.box(Vector3(0.09, 0.09, 0.06), OfficeProps.zinc(), Vector3(1.3, 0.76, 0.034), 0.004)
	for x: float in [1.7, 2.5, 3.3]:
		b.box(Vector3(0.03, 0.07, 0.012), OfficeProps.chrome(), Vector3(x, 0.76, 0.05), 0.002)
	# The sign above the bottle against fire, and the one of the breaker box.
	b.box(Vector3(0.16, 0.16, 0.003), WorldMats.ink(Color(0.5, 0.03, 0.025)), Vector3(1.6, 1.84, 0.003), 0.001)
	b.box(Vector3(0.2, 0.1, 0.003), WorldMats.ink(Color(0.72, 0.52, 0.04)), Vector3(4.21, 2.05, 0.003), 0.001)
	b.node(self)
	_print(self, "FIRE", Transform3D(Basis.IDENTITY, Vector3(1.6, 1.84, 0.0052)), 0.0009, Color(0.85, 0.83, 0.78))
	_print(self, "MAIN BREAKER", Transform3D(Basis.IDENTITY, Vector3(4.21, 2.05, 0.0052)), 0.00036, Color(0.04, 0.04, 0.04))
	_model("power_box_01", HallLayout.BREAKER.get_center())


## The emergency lamp has a battery. It shows the way to the breaker box when the power fails.
func _make_emergency() -> void:
	var b: WorldBatch = WorldBatch.new()
	OfficeProps.emergency_lamp(b, Transform3D(Basis.IDENTITY, HallLayout.EMERGENCY_AT), _emergency)
	b.node(self)
	for part: Array in [[-1.0, Vector3(2.4, 0.4, 2.4)], [1.0, Vector3(4.0, 0.8, 1.6)]]:
		var from: Vector3 = HallLayout.EMERGENCY_AT + Vector3(float(part[0]) * 0.1, 0.085, 0.4)
		var light: SpotLight3D = _spot("power", from, part[1], Color(1.0, 0.88, 0.68), 1.3, 66.0, 7.0, 0.04, self)
		light.spot_angle_attenuation = 1.6
		light.set_meta("is_emergency", true)
		light.light_volumetric_fog_energy = 0.3


# ------------------------------------------------------------------- the parts of the state

## The first day: closed boxes on the floor and on the cart.
func _make_boxes(piece: Node3D) -> void:
	var b: WorldBatch = WorldBatch.new()
	var cart: AABB = HallLayout.CART
	OfficeProps.carton(b, WorldBatch.place(Vector3(cart.get_center().x + 0.14, cart.end.y, cart.get_center().z), Vector3(0.0, 6.0, 0.0)), Vector3(0.5, 0.3, 0.42))
	OfficeProps.carton(b, WorldBatch.place(Vector3(-1.55, 0.0, 1.35), Vector3(0.0, 18.0, 0.0)), Vector3(0.62, 0.42, 0.5))
	OfficeProps.carton(b, WorldBatch.place(Vector3(-1.5, 0.42, 1.33), Vector3(0.0, 4.0, 0.0)), Vector3(0.44, 0.3, 0.36), 0.7)
	OfficeProps.carton(b, WorldBatch.place(Vector3(-0.75, 0.0, 1.2), Vector3(0.0, -12.0, 0.0)), Vector3(0.5, 0.36, 0.42))
	HallProps.fish_box(b, WorldBatch.place(Vector3(0.55, 0.0, 0.75), Vector3(0.0, 9.0, 0.0)), false)
	HallProps.fish_box(b, WorldBatch.place(Vector3(0.58, 0.275, 0.73), Vector3(0.0, -4.0, 0.0)), false)
	b.node(piece)
	_text(piece, "hall stuff", WorldBatch.place(Vector3(-1.55, 0.0, 1.35), Vector3(0.0, 18.0, 0.0)) * WorldBatch.place(Vector3(0.04, 0.24, 0.2512), Vector3(0.0, 0.0, 3.0)), 0.0008, Color(0.03, 0.03, 0.04))
	_print(piece, "HERRING  12 KG", WorldBatch.place(Vector3(0.58, 0.275, 0.73), Vector3(0.0, -4.0, 0.0)) * Transform3D(Basis.IDENTITY, Vector3(-0.04, 0.13, 0.1812)), 0.0008, Color(0.05, 0.16, 0.36))


## The things of a hall where people work: the open server on the cart, the tools, the spare parts.
func _make_work(piece: Node3D) -> void:
	var b: WorldBatch = WorldBatch.new()
	var cart: AABB = HallLayout.CART
	var deck: float = cart.end.y - 0.008
	b.box(Vector3(0.98, 0.004, 0.6), WorldMats.bench_mat(), Vector3(cart.get_center().x + 0.04, deck + 0.002, cart.get_center().z), 0.001)
	HallProps.open_server(b, WorldBatch.place(Vector3(cart.get_center().x + 0.16, deck + 0.004, cart.get_center().z), Vector3(0.0, 90.0, 0.0)))
	# The card that is out, the bag for its screws, and the lid of the server below.
	var gold: StandardMaterial3D = WorldMats.coat(Color(0.62, 0.5, 0.26), 0.36, 0.75, 8.0, 0.08, Vector3(3.0, 26.0, 1.0))
	b.box(Vector3(0.112, 0.037, 0.267), gold, Vector3(cart.position.x + 0.13, deck + 0.023, cart.get_center().z + 0.1), 0.003, Vector3(0.0, 12.0, 0.0))
	b.box(Vector3(0.7, 0.004, 0.44), WorldMats.paint(HallProps.INSIDE, 0.45, 0.6, 6.0, 0.08, 8.0), Vector3(cart.get_center().x, 0.25, cart.get_center().z), 0.001, Vector3(0.0, 3.0, 0.0))
	OfficeProps.carton(b, WorldBatch.place(Vector3(cart.get_center().x - 0.2, 0.255, cart.get_center().z), Vector3(0.0, 8.0, 0.0)), Vector3(0.4, 0.2, 0.32), 0.8)
	var tape: Transform3D = WorldBatch.place(Vector3(cart.get_center().x - 0.1, cart.end.y - 0.012, cart.end.z + 0.0012), Vector3(0.0, 0.0, -1.0))
	OfficeProps.sheet(b, Vector2(0.22, 0.032), WorldMats.masking_tape(), tape)
	# The spare parts below the bench, and the coffee on it.
	var bench: AABB = HallLayout.bench_box()
	OfficeProps.carton(b, WorldBatch.place(Vector3(bench.get_center().x + 0.04, 0.262, bench.position.z + 0.45), Vector3(0.0, -86.0, 0.0)), Vector3(0.46, 0.3, 0.42))
	OfficeProps.carton(b, WorldBatch.place(Vector3(bench.get_center().x + 0.02, 0.262, bench.end.z - 0.55), Vector3(0.0, -93.0, 0.0)), Vector3(0.4, 0.24, 0.36), 0.9)
	# The generator takes the place of the last fish box.
	if not _state.has_generator:
		HallProps.fish_box(b, WorldBatch.place(Vector3(3.24, 0.0, 0.32), Vector3(0.0, 4.0, 0.0)), false)
	WorldProps.mug(b, WorldBatch.place(Vector3(bench.end.x - 0.12, bench.end.y, bench.position.z + 0.1), Vector3(0.0, 130.0, 0.0)))
	# A paper on the glass of the window.
	var note: Transform3D = WorldBatch.place(Vector3(3.6, 2.02, -0.0552), Vector3(0.0, 0.0, 1.5))
	HallProps.note(b, note, Vector2(0.21, 0.297))
	b.node(piece)
	_text(piece, "fish cart no. 3. no fish.", tape * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0009)), 0.0002)
	_text(piece, "this is\na window.\n\nthe door is\nbehind you.", note * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.01, 0.0014)), 0.00036)
	_text(piece, "still\na window.", note * WorldBatch.place(Vector3(0.0, 0.0, -0.0014), Vector3(0.0, 180.0, 0.0)), 0.00036)
	if not _state.has_generator:
		_print(piece, "MACKEREL", WorldBatch.place(Vector3(3.24, 0.0, 0.32), Vector3(0.0, 4.0, 0.0)) * Transform3D(Basis.IDENTITY, Vector3(-0.08, 0.13, 0.1812)), 0.0008, Color(0.05, 0.16, 0.36))
	var tools: Vector3 = Vector3(HallLayout.ROOM.end.x - 0.05, 1.54, bench.get_center().z)
	_model("cross_pein_hammer", tools + Vector3(0.0, 0.03, -0.78), Vector3(0.0, -90.0, 3.0), piece)
	_model("pipe_wrench", tools + Vector3(0.0, 0.03, -0.56), Vector3(0.0, -90.0, -2.0), piece)
	_model("ratchet_wrench", tools + Vector3(0.0, 0.0, -0.36), Vector3(0.0, -90.0, 0.0), piece)
	_model("flathead_screwdriver", tools + Vector3(0.0, -0.04, -0.2), Vector3(180.0, -90.0, 0.0), piece)
	_model("handsaw_wood", tools + Vector3(0.0, 0.05, 0.55), Vector3.ZERO, piece)


## The tubes of the ceiling. Each row has its own switch.
func _make_tubes(piece: Node3D) -> void:
	var b: WorldBatch = WorldBatch.new()
	for row: int in HallLayout.TUBE_Z.size():
		var lit: StandardMaterial3D = _lamp("tube %d" % row, Color(0.88, 0.95, 1.0), 4.5)
		lit.set_meta("layer", "day")
		for column: int in HallLayout.TUBE_X.size():
			var at: Vector3 = Vector3(HallLayout.TUBE_X[column], HallLayout.ROOM.end.y - 0.2, HallLayout.TUBE_Z[row])
			HallProps.tube_lamp(b, at, lit)
			_tube_light("day", at, 5.0, piece).set_meta("row", row)
			if column == 1:
				_tube_light("dusk", at, 3.0, piece)
	b.node(piece, false)
	# The light that the floor and the walls give back.
	for at: Vector3 in [Vector3(-2.0, 0.9, 4.2), Vector3(2.2, 0.9, 4.2)]:
		_fill("day", at, Color(0.9, 0.95, 0.97), 1.5, 9.0, piece)


func _tube_light(layer: String, at: Vector3, energy: float, parent: Node3D) -> Light3D:
	var light: AreaLight3D = AreaLight3D.new()
	light.area_size = Vector2(0.14, HallLayout.TUBE_LONG)
	light.area_range = 10.0
	light.set_meta("soft", 0.0)
	light.shadow_blur = 0.8
	light.light_specular = 0.6
	light.light_volumetric_fog_energy = 0.3
	light.shadow_normal_bias = 2.5
	var from: Vector3 = at - Vector3(0.0, 0.03, 0.0)
	_light(layer, light, from, Color(0.88, 0.95, 1.0), energy, true, parent)
	light.light_cull_mask &= ~WALL_LAYER
	light.look_at_from_position(from, from + Vector3.DOWN, Vector3.BACK)
	return light


func _make_rack(piece: Node3D, rack: int) -> void:
	var it: RackState = _state.racks[rack]
	var place: Transform3D = Transform3D(Basis.IDENTITY, Vector3(HallLayout.rack_x(rack), 0.0, HallLayout.RACK_FRONT))
	_shape(piece, OfficeProps.rack_frame(), place)
	var used: int = 0
	var b: WorldBatch = WorldBatch.new()
	for index: int in HallLayout.PLACES:
		if it.servers[index] != null:
			used = index + 1
			HallProps.rack_cable(b, rack, index)
	OfficeProps.switch_box(b, HallLayout.unit_place(rack, HallLayout.SWITCH_UNIT), it.switch_level, used, _led("green" if rack_runs(rack) else "none"), _led("none"))
	if used > 0:
		HallProps.cable_ties(b, rack)
	if it.has_ups:
		OfficeProps.ups(b, HallLayout.unit_place(rack, OfficeLayout.UPS_UNIT), _led("display"), _led("none"), it.ups_bars() if it.breaker_on else 0)
	OfficeProps.sheet(b, Vector2(0.56, 0.8), WorldMats.dust(), OfficeProps.lies(place.origin + Vector3(0.0, OfficeLayout.RACK.y + 0.0025, -OfficeLayout.RACK.z / 2.0)))
	# The letter of the rack on a piece of tape.
	var tape: Transform3D = place * WorldBatch.place(Vector3(-0.19, OfficeLayout.RACK.y - 0.029, -0.0036), Vector3(0.0, 0.0, 1.6 - 1.3 * float((rack * 5) % 4)))
	OfficeProps.sheet(b, Vector2(0.1, 0.036), WorldMats.masking_tape(), tape)
	HallProps.lighten(b.node(piece))
	_text(piece, "rack %s" % NAMES[rack], tape * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0009)), 0.00026)
	# The space between two servers is closed, so that the cool air goes through them. An empty rack is open.
	for index: int in (HallLayout.PLACES if used > 0 else 0):
		for unit: int in range(OfficeLayout.PC_UNITS, HallLayout.PLACE_STEP):
			_shape(piece, HallProps.filler(), HallLayout.unit_place(rack, HallLayout.server_unit(index) + unit))
		if it.servers[index] == null:
			_shape(piece, OfficeProps.blank_plate(), HallLayout.server_place(rack, index))


## Puts a common mesh into the room, with the light paint of the racks of the hall.
func _shape(piece: Node3D, mesh: Mesh, at: Transform3D) -> MeshInstance3D:
	var made: MeshInstance3D = MeshInstance3D.new()
	made.mesh = mesh
	made.transform = at
	piece.add_child(made)
	HallProps.lighten(made)
	return made


## The small lights of the hall. A server has a light bar in the color of its job.
func _led(name: String) -> StandardMaterial3D:
	if not _leds.has(name) and LEDS.has(name):
		_leds[name] = WorldMats.lamp(_led_color(name), LEDS[name][1])
	return super(name)


## The color of a light of `LEDS`, or its safe color. The number at the end of a name is a `Show`.
func _led_color(name: String) -> Color:
	var usual: Color = LEDS[name][0]
	match name.right(1):
		"3":
			return LampLook.of(usual, LampLook.TRAIN)
		"4":
			return LampLook.of(usual, LampLook.RENT)
		"5", "t":
			return LampLook.of(usual, LampLook.BAD)
		"6":
			return LampLook.of(usual, LampLook.START)
		"s":
			return LampLook.of(usual, LampLook.GOOD)
	return usual


func use_lamps() -> void:
	super()
	for name: String in _leds:
		if LEDS.has(name):
			_leds[name].emission = _led_color(name)


## The color of the glow of a server on its surroundings.
static func color_of(show: Show) -> Color:
	var usual: Color = COLORS.get(show, Color.BLACK)
	match show:
		Show.TRAIN:
			return LampLook.of(usual, LampLook.TRAIN)
		Show.RENT:
			return LampLook.of(usual, LampLook.RENT)
		Show.BAD:
			return LampLook.of(usual, LampLook.BAD)
		Show.START:
			return LampLook.of(usual, LampLook.START)
	return usual


func _bar(show: Show, part: String = "bar") -> StandardMaterial3D:
	return _led("none" if show == Show.OFF or show == Show.BAD else "%s %d" % [part, show])


## One server in its rack: a server case has its own front, and a rack case has the front of the office.
func _make_server(piece: Node3D, rack: int, place: int) -> void:
	var server: Server = _state.racks[rack].servers[place]
	var show: Show = shown(rack, place)
	piece.transform = HallLayout.server_front(rack, place)
	if server.box.is_server():
		var front: MeshInstance3D = MeshInstance3D.new()
		front.mesh = HallProps.server_front()
		piece.add_child(front)
		for surface: int in front.mesh.get_surface_count():
			var material: Material = front.mesh.surface_get_material(surface)
			if material == HallProps.slot("first"):
				# A server with a dead part has one red bar, and the others are dark.
				front.set_surface_override_material(surface, _led("bar 5") if show == Show.BAD else _bar(show))
			elif material == HallProps.slot("rim"):
				# The glow at the two sides of a bar.
				front.set_surface_override_material(surface, _bar(show, "rim"))
			elif material == HallProps.slot("bar"):
				front.set_surface_override_material(surface, _bar(show))
			elif material == HallProps.slot("status"):
				front.set_surface_override_material(surface, _led("none" if show == Show.OFF else ("fault" if show == Show.BAD else "status")))
	else:
		_make_case(piece, server, show)
	if COLORS.has(show):
		var is_bad: bool = show == Show.BAD
		_bloom("power", Transform3D(Basis.IDENTITY, Vector3(-0.115 if is_bad else -0.02, 0.0, 0.028)), color_of(show) * (0.3 if is_bad else 0.13), Vector2(0.3, 0.34) if is_bad else Vector2(0.62, 0.4), null, piece)
	# The small light at the back of the rack shows in the window of the control room.
	var back: WorldBatch = WorldBatch.new()
	back.box(Vector3(0.05, 0.007, 0.004), _bar(show) if show != Show.BAD else _led("fault"), Vector3(0.16, 0.0, -OfficeLayout.RACK.z - 0.002), 0.001)
	back.node(piece, false)
	if server.name.is_empty():
		return
	# The name is on a tape on the plate above the server.
	var tape: Transform3D = WorldBatch.place(Vector3(-0.15, OfficeLayout.pc_size().y / 2.0 + 0.022, 0.0052), Vector3(0.0, 0.0, (GaragePlan.chance(rack * 4 + place, 4) - 0.5) * 3.0))
	var b: WorldBatch = WorldBatch.new()
	OfficeProps.sheet(b, Vector2(0.12, 0.03), WorldMats.masking_tape(), tape)
	b.node(piece, false)
	var wide: float = ArtFonts.hand().get_string_size(server.name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 96).x
	_text(piece, server.name, tape * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0009)), minf(0.0003, 0.105 / maxf(wide, 1.0)))


## A PC in a rack case. A light bar at its left side has the color of its job.
func _make_case(piece: Node3D, server: Server, show: Show) -> void:
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = OfficeProps.pc_body(server.box.num("depth_mm") / 1000.0, RackModel.high(server.box))
	piece.add_child(body)
	var light: RackModel.Light = RackModel.Light.OFF if show == Show.OFF else (RackModel.Light.BAD if show == Show.BAD else RackModel.Light.GOOD)
	var front: MeshInstance3D = MeshInstance3D.new()
	front.mesh = RackModel.front_mesh(server.box, light, server.name)
	piece.add_child(front)
	for surface: int in front.mesh.get_surface_count():
		var lamp: StandardMaterial3D = front.mesh.surface_get_material(surface) as StandardMaterial3D
		if lamp != null and lamp.has_meta("energy") and float(lamp.get_meta("energy")) > 0.0:
			front.set_surface_override_material(surface, _led_of(lamp))
	var bar: WorldBatch = WorldBatch.new()
	bar.box(Vector3(0.0042, 0.13, 0.003), _led("bar 5") if show == Show.BAD else _bar(show), Vector3(-0.2055, 0.0, 0.0045), 0.001)
	bar.node(piece, false)


func _make_cooling(piece: Node3D, rack: int) -> void:
	var b: WorldBatch = WorldBatch.new()
	HallProps.rack_cooling(b, Transform3D(Basis.IDENTITY, Vector3(HallLayout.rack_x(rack), OfficeLayout.RACK.y, HallLayout.RACK_FRONT)), _led("display" if rack_runs(rack) else "none"))
	b.node(piece)


## The generator with its plate and a paper about the test run.
func _make_generator(piece: Node3D) -> void:
	var b: WorldBatch = WorldBatch.new()
	var lamp: String = "green" if _state.generator_runs else ("display" if has_power() else "bar 3")
	PowerProps.generator(b, _led(lamp), _led("display"))
	var box: AABB = HallLayout.GENERATOR
	var front: Transform3D = Transform3D(Basis.IDENTITY, Vector3(box.get_center().x, 0.0, box.end.z - 0.0148))
	var side: Transform3D = WorldBatch.place(Vector3(box.position.x + 0.0075, 0.62, box.get_center().z + 0.27), Vector3(0.0, -90.0, 1.5))
	HallProps.note(b, side, Vector2(0.24, 0.17))
	b.node(piece)
	_print(piece, "DRUMLIN 100", front * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.835, 0.0012)), 0.00052, Color(0.05, 0.045, 0.04))
	_text(piece, "test run: day 1.\near plugs: in\nthe fuel tank.", side * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.008, 0.0014)), 0.00036)


func _make_pump(piece: Node3D) -> void:
	var b: WorldBatch = WorldBatch.new()
	PowerProps.pump(b, _led("fault" if _state.is_leaking else ("green" if has_power() else "none")))
	var box: AABB = HallLayout.PUMP
	var tape: Transform3D = WorldBatch.place(Vector3(box.get_center().x, box.end.y - 0.022, box.end.z + 0.0012), Vector3(0.0, 0.0, 1.0))
	OfficeProps.sheet(b, Vector2(0.15, 0.03), WorldMats.masking_tape(), tape)
	b.node(piece)
	_text(piece, "not for tea", tape * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0009)), 0.00028)


func _make_pipes(piece: Node3D) -> void:
	var b: WorldBatch = WorldBatch.new()
	PowerProps.floor_pipes(b, mini(_state.racks.size(), HallLayout.RACKS))
	b.node(piece)


## The light of one rack on the floor at night. It starts at the front of the rack and goes away from it, so it
## makes no circle on the rack.
func _make_glow(piece: Node3D, rack: int) -> void:
	var color: Color = _glow_of(rack)
	var level: float = maxf(color.r, maxf(color.g, color.b))
	var light: AreaLight3D = AreaLight3D.new()
	light.area_size = Vector2(0.45, 1.2)
	light.area_range = 6.0
	light.light_specular = 0.25
	light.light_volumetric_fog_energy = 0.6
	light.set_meta("soft", 0.0)
	light.set_meta("is_led", true)
	var at: Vector3 = Vector3(HallLayout.rack_x(rack), 0.95, HallLayout.RACK_FRONT + 0.05)
	# In a power cut by day, the layer of the night does not show.
	_light("night" if has_power() else "power", light, at, color / level, 1.1 * level, false, piece)
	light.look_at_from_position(at, at + Vector3.BACK, Vector3.UP)


# ------------------------------------------------------------------- the lights

func _make_lights() -> void:
	# The lamp at the old door is behind the camera. It shows the forms of the racks at night.
	var door: Vector3 = HallLayout.DOOR_AT + Vector3(0.0, 3.1, -0.45)
	for part: Array in [[Vector3(-1.7, 0.0, 10.4), 3.5, 62.0], [Vector3(-1.2, 1.3, 1.95), 7.0, 44.0]]:
		var spot: SpotLight3D = _spot("night", door, part[0], Color(1.0, 0.72, 0.42), part[1], part[2], 14.0, 0.12, self)
		spot.set_meta("is_cable", true)
		# The light goes along the wall there, and the edge of a shadow has teeth.
		spot.shadow_enabled = part[2] < 50.0
	for at: Vector3 in [Vector3(0.0, 3.0, 5.0), Vector3(0.5, 2.8, 9.0)]:
		_fill("night", at, Color(0.34, 0.5, 1.0), 1.5, 10.0, self)
	# The lamp of the control room is always on. A part of its light goes through the window.
	var control: Vector3 = Vector3(HallLayout.CONTROL.get_center().x, 2.44, -1.8)
	var lamp: OmniLight3D = _omni("power", control, Color(1.0, 0.86, 0.68), 1.5, 6.0, true, 0.0, self)
	lamp.light_volumetric_fog_energy = 0.3
	lamp.light_specular = 0.25
	# The light that the walls of the control room give back.
	var back: OmniLight3D = _omni("power", Vector3(2.85, 1.1, -1.9), Color(1.0, 0.85, 0.66), 0.45, 4.0, false, 0.0, self)
	back.light_cull_mask = CONTROL_LAYERS
	back.light_specular = 0.0
	_bloom("power", Transform3D(Basis.IDENTITY, control), Color(1.0, 0.76, 0.48) * 0.2, Vector2(0.7, 0.7), null, self)


## The tubes and all other lamps need the cables of the room. The weak light of the night does not.
func _has_light(layer: String) -> bool:
	return layer == "night" or has_power()


func _burns(light: Light3D, layer: String) -> bool:
	return super(light, layer) and (has_power() or not light.has_meta("is_cable"))


## Gives each row of tubes its own part of the light of a camera that moves. The still pictures do not use it.
func set_rows(rows: Array[float]) -> void:
	_rows = rows


func show_live(weights: Dictionary[String, Color]) -> void:
	super(weights)
	if not _is_built or _rows.is_empty():
		return
	for light: Light3D in _lights["day"]:
		if light.has_meta("row"):
			var part: float = _rows[int(light.get_meta("row"))]
			light.visible = part > 0.0 and _burns(light, "day")
			light.light_energy = float(light.get_meta("energy")) * part
			light.light_color = light.get_meta("color")
	for row: int in _rows.size():
		if _lamps.has("tube %d" % row):
			var lamp: StandardMaterial3D = _lamps["tube %d" % row]
			lamp.emission_energy_multiplier = float(lamp.get_meta("energy")) * _rows[row] if has_power() else 0.0


## By day the reflection of the tubes shows, and at night that of the small lights.
func _live_mirror(day: float, _power: float) -> String:
	return "day" if day > 0.3 else "power"


# ------------------------------------------------------------------- the views

func has_view(view: String) -> bool:
	return STILLS.has(view) and HallLayout.rack_of(view) < _state.racks.size()


func view_key(_view: String) -> String:
	return ""


func view_eye(view: String, _near: int = -1) -> Transform3D:
	return HallLayout.view(view, view_aspect)


func view_fov(view: String, _near: int = -1) -> float:
	return HallLayout.view_fov(view, view_aspect)


## The areas that the player clicks in a view with this size, in pixels, by the name of the place to go to. The
## view of a rack has `hall/<machine id>` for each of its servers.
func areas(view: String, size: Vector2) -> Dictionary[String, Rect2]:
	var out: Dictionary[String, Rect2] = {}
	if view == "hall" or view == "control":
		for name: String in (HallLayout.SPOTS if view == "hall" else HallLayout.CONTROL_SPOTS):
			if HallLayout.rack_of(name) < _state.racks.size():
				out[name] = HallLayout.spot_rect(name, size)
	var rack: int = HallLayout.rack_of(view)
	if rack >= 0 and has_view(view):
		for place: int in HallLayout.PLACES:
			var server: Server = _state.racks[rack].servers[place]
			if server != null:
				out["hall/%d" % server.id] = HallLayout.cell_rect(rack, place, size)
	return out


## The name of the area at a point, or an empty text.
func area_at(view: String, point: Vector2, size: Vector2) -> String:
	var found: Dictionary[String, Rect2] = areas(view, size)
	for name: String in found:
		if found[name].has_point(point):
			return name
	return ""


## The view of the rack that has the server with this machine id, or an empty text.
func view_of(machine_id: int) -> String:
	for rack: int in _state.racks.size():
		for server: Server in _state.racks[rack].servers:
			if server != null and server.id == machine_id:
				return "hall_%d" % (rack + 1)
	return ""
