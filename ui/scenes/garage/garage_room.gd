class_name GarageRoom
extends Control
## The garage as a 3D room. A still view shows the room in pictures that it makes only
## after a change of the shapes. The light of the day, the lamps, and a breaker trip only
## mix these pictures. The fans, the small lights, and the screen draw in 2D in each frame.
## The click areas are 2D, and their places come from `GarageLayout`.
##
## The room shows the state as a person in it sees it: tape with the name of each PC on
## the shelf, small lights on each PC, moving air above a hot PC, a clock on the wall, and
## two lights on the breaker box. No plate, tag, or arrow is in the picture. One small
## label tells the name and the state of the thing below the pointer.

signal machine_selected(machine_id: int)
signal bench_selected
signal breaker_selected
signal computer_selected
signal rack_selected
## The player clicked the paper of the sticky note, or its small cross.
signal note_pressed
signal note_hidden

## The time in which the fans stop after the breaker trips. Then the machines are dark.
const TRIP_SECONDS: float = 2.7
## The sizes of the letters of a sign while the camera moves. See `sign_px`.
const MOVE_SIZES: Array[int] = [6, 8, 10, 12, 15, 18, 22, 27, 33, 40, 48, 58, 70, 84, 100]
## After a reset, the first machine starts after this time, and the next ones follow.
const RESET_FIRST: float = 0.7
const RESET_STEP: float = 0.4
## A machine that is new comes to speed in this time.
const START_SECONDS: float = 1.2
## The load of a machine for each job: idle, train, serve, rent.
const LOADS: Array[float] = [0.06, 0.8, 0.5, 0.7]
const SPOT_NAMES: Array[String] = ["computer", "rack", "workshop", "breaker"]
## The small lights of a PC. Each job has its own place in the row and its own rhythm, so
## that the color is never the only sign.
const LIGHTS: Array[String] = ["power", "train", "serve", "rent", "hot"]
const LIGHT_COLORS: Dictionary[String, Color] = {
	"power": Color(0.35, 1.0, 0.5), "train": Color(1.0, 0.72, 0.2), "serve": Color(0.3, 0.95, 1.0),
	"rent": Color(0.75, 0.8, 1.0), "hot": Color(1.0, 0.22, 0.16),
}
## The light of a job for each value of `Machine.Job`.
const JOB_LIGHTS: Array[String] = ["", "train", "serve", "rent"]
## The breaker box warns above this part of the limit.
const NEAR_LIMIT: float = 0.9
## The colors of the small lights of the parts. A part with a clear color has no light.
const PART_GLOWS: Array[Color] = [
	Color(0.0, 0.0, 0.0, 0.0), Color(1.0, 0.15, 0.2), Color(0.2, 0.5, 1.0), Color(0.0, 0.0, 0.0, 0.0), Color(0.7, 0.3, 1.0),
	Color(0.2, 1.0, 0.5), Color(0.0, 0.0, 0.0, 0.0), Color(1.0, 1.0, 1.0),
]
const TAPE_PAPER: Color = Color(0.86, 0.8, 0.62)
const TAPE_INK: Color = Color(0.1, 0.1, 0.16)
const DESK_ITEMS: Array[String] = GarageLayout.DESK_ITEMS
## The turns in one second of the fans of the equipment, and of a PC at full load.
const GEAR_TURNS: Dictionary[String, float] = {"garage_fan": 1.1, "garage_vent": 0.7, "garage_rackfans": 1.7}
const PC_TURNS: float = 1.6
## The lights of the router. `line` and `out` are never on at the same time, and they have their own places.
const ROUTER_COLORS: Dictionary[String, Color] = {
	"power": Color(0.35, 1.0, 0.5), "line": Color(0.3, 0.95, 1.0), "out": Color(1.0, 0.22, 0.16),
	"second": Color(1.0, 0.72, 0.2),
}
const PORT_COLOR: Color = Color(0.35, 1.0, 0.5)
const CABLE_COLOR: Color = Color(0.17, 0.29, 0.47)

## False with the setting for less motion: the view does not walk, and no blade turns.
var motion: bool = true:
	set(value):
		motion = value
		_redraw_live()

## True while a message waits on the computer: a light on the monitor pulses slowly, and
## a letter shows on its screen. The owner sets it.
var is_waiting: bool = false:
	set(value):
		is_waiting = value
		_redraw_live()

## True while the system itself fills the glass of the monitor. The stage sets it.
var has_system: bool = false:
	set(value):
		has_system = value
		_redraw_live()

var _state: GameState
var _still: StillView
var _world: GarageWorld
var _live: Live
var _pen: Pen
## The part of the view that shows the 2D things of the room. From the outside, it is the
## opening of the door.
var _window: Control
var _is_window_full: bool = true
## How much of the light of the door shows, from 0 to 1, and the level of the lamps there.
var _door_part: float = 0.0
var _door_level: float = 0.0
var _over: Over
var _spots: Dictionary[String, GarageSpot] = {}
var _units: Dictionary[int, Unit] = {}
var _machine_spots: Dictionary[int, GarageSpot] = {}
## The machines that the room showed before. A machine that is new plays its start.
var _known: Dictionary[int, bool] = {}
## The seconds until each machine comes on again after a reset.
var _waiting: Dictionary[int, float] = {}
var _has_power: bool = true
var _trip_left: float = 0.0
var _clock: LightClock = LightClock.new()
var _speed: float = 1.0
## The light and the tags that the room showed last. The room draws again only after a change.
var _light_key: String = ""
var _tags_key: String = ""
var _light_changes: int = 0
var _shown_power: bool = true
var _laid_size: Vector2 = Vector2(-1.0, -1.0)
var _desk_items: Array[String] = []
var _desk_changes: int = 0
var _equipment: Array[String] = []
## The port of each PC that serves, by the id of the PC.
var _cables: Dictionary[int, int] = {}
## The lines of the cables in the picture, and the view and the PCs for which they are correct.
var _cable_lines: Array[PackedVector2Array] = []
var _cable_key: Array = []
var _equipment_changes: int = 0
## The part of their full speed that the fans of the equipment have, and their angle.
var _gear_level: float = 0.0
var _gear_angle: float = 0.0
var _blades: ArrayMesh
## The seconds of the room, for the rhythm of the small lights and for the air.
var _seconds: float = 0.0
## The part of the hour that is over, for the long hand of the clock.
var _minute: float = 0.0
var _clock_hour: int = -1
var _is_near_limit: bool = false
var _label_rect: Rect2 = Rect2()
const INK: Shader = preload("res://ui/scenes/garage/note_ink.gdshader")
## The color of the paper of the sticky note in full light, and the color of the pen.
const NOTE_FACE: Color = Color(0.95, 0.86, 0.42)
const NOTE_INK: Color = Color(0.03, 0.03, 0.1)
## The color of the pen of the action line.
const NOTE_ACTION: Color = Color(0.04, 0.1, 0.42)

var _note_text: String = ""
var _note_action: String = ""
var _note_can_hide: bool = false
var _note_is_active: bool = false
var _note_spot: GarageSpot
var _hide_spot: GarageSpot


## What the room knows about one machine: its place, its fans, and its state.
class Unit:
	extends RefCounted
	var build: PcBuild
	var index: int = 0
	## The size of the body, the fans, and the small light, in the space of the PC.
	var body: Vector3 = Vector3(0.41, 0.46, 0.21)
	var fans: Array[Transform3D] = []
	var lamp: Vector3 = Vector3.ZERO
	## The small colored lights of the parts: a place in the space of the PC, and a color.
	var glows: Array[Array] = []
	var powered: bool = false
	## True when the room is dark and the fans do not turn.
	var dark: bool = false
	var load: float = 0.0
	## The job of the machine, as `Machine.Job`.
	var job: int = 0
	## A hot machine has a red light that blinks, and moving air above it.
	var hot: bool = false
	## The part of the full speed that the fans have now, and their angle.
	var turns: float = 0.0
	var angle: float = 0.0
	var _start_left: float = 0.0

	func set_build(new_build: PcBuild) -> void:
		build = new_build
		var model: PcModel = PcModel.new()
		model.set_build(new_build)
		body = model.size_m()
		fans = model.fan_discs()
		lamp = model.lamp_point()
		# Some parts have a small light of their own. The id of the part gives its color,
		# so the same part always has the same light.
		glows.clear()
		for slot: String in ["memory", "gpu"]:
			var parts: Array[Part] = new_build.parts_in(slot)
			for index: int in parts.size():
				var pick: int = absi(hash(parts[index].id)) % GarageRoom.PART_GLOWS.size()
				if GarageRoom.PART_GLOWS[pick].a > 0.0:
					glows.append([model.slot_center(slot, index), GarageRoom.PART_GLOWS[pick]])
		model.free()

	## A machine that is new comes on with a short wait.
	func start() -> void:
		powered = true
		_start_left = GarageRoom.START_SECONDS

	func is_starting() -> bool:
		return _start_left > 0.0

	func settle() -> void:
		_start_left = 0.0
		turns = 1.0 if powered else 0.0

	func advance(delta: float, stop_seconds: float) -> void:
		_start_left = maxf(_start_left - delta, 0.0)
		var goal: float = 1.0 if powered else 0.0
		turns = move_toward(turns, goal, delta / (GarageRoom.START_SECONDS if goal > turns else stop_seconds))
		angle = fposmod(angle + turns * (0.5 + load * 0.5) * GarageRoom.PC_TURNS * TAU * delta, TAU)


## The fans, the small lights, and the screen. They move with the picture of the room.
class Live:
	extends Control
	var room: GarageRoom

	func _draw() -> void:
		room.paint_live(self)


## The text of the sticky note. The ink makes the paper below it darker.
class Pen:
	extends Control
	var room: GarageRoom

	func _draw() -> void:
		room.paint_ink(self)


## The tags, the keys, and the strips of tape. They lie above the room, and they do not move.
class Over:
	extends Control
	var room: GarageRoom

	func _draw() -> void:
		room.paint_over(Ink.new(self))


func _init() -> void:
	_still = StillView.new()
	add_child(_still)
	_world = GarageWorld.new()
	_still.set_world(_world)
	_window = Control.new()
	_window.clip_contents = true
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still.live.add_child(_window)
	_live = Live.new()
	_live.room = self
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.add_child(_live)
	_pen = Pen.new()
	_pen.room = self
	_pen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink: ShaderMaterial = ShaderMaterial.new()
	ink.shader = INK
	_pen.material = ink
	_window.add_child(_pen)
	_over = Over.new()
	_over.room = self
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_over)
	for name: String in SPOT_NAMES:
		var area: GarageSpot = GarageSpot.new()
		area.pointed.connect(func(_is_on: bool) -> void: _over.queue_redraw())
		add_child(area)
		_spots[name] = area
	_spots["computer"].pressed.connect(func() -> void: computer_selected.emit())
	_spots["rack"].pressed.connect(func() -> void: rack_selected.emit())
	_spots["workshop"].pressed.connect(func() -> void: bench_selected.emit())
	_spots["breaker"].pressed.connect(func() -> void: breaker_selected.emit())
	var shape: PackedVector2Array = WorldKit.blade_shape(7, 0.36, 0.96)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = shape
	_blades = ArrayMesh.new()
	_blades.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_show_light()


func _notification(what: int) -> void:
	# The engine tells nothing about a size that came before the room is in the tree.
	if what == NOTIFICATION_RESIZED or what == NOTIFICATION_READY:
		_layout()
	elif what == NOTIFICATION_PREDELETE:
		# The world is not in the tree before the first picture.
		if is_instance_valid(_world) and not _world.is_inside_tree():
			_world.free()


func _process(delta: float) -> void:
	advance(delta)
	if not pointed_thing().is_empty():
		_over.queue_redraw()


# ------------------------------------------------------------------- what the scene calls

## Shows a game. Each machine of this game is on at once, with no start.
func bind(state: GameState) -> void:
	_state = state
	for id: int in _units.keys():
		_remove(id)
	_known.clear()
	_waiting.clear()
	_trip_left = 0.0
	_has_power = state.breaker_on
	for machine: Machine in _pcs():
		_known[machine.id] = true
	refresh()
	settle()


## Shows the state again: the machines, their jobs, the equipment, and the power.
func refresh() -> void:
	if _state == null:
		return
	# The engine tells nothing about a size that came before the room is in the tree.
	if size != _laid_size:
		_layout()
	var ids: Dictionary[int, bool] = {}
	var builds: Array[PcBuild] = []
	var pcs: Array[Machine] = _pcs()
	for index: int in pcs.size():
		var machine: Machine = pcs[index]
		ids[machine.id] = true
		builds.append(machine.build)
		if not _units.has(machine.id):
			_add(machine)
		elif _units[machine.id].build != machine.build:
			_units[machine.id].set_build(machine.build)
		_units[machine.id].index = index
	for id: int in _units.keys():
		if not ids.has(id):
			_remove(id)
	if _state.breaker_on != _has_power:
		_has_power = _state.breaker_on
		if _has_power:
			_reset()
		else:
			_trip()
	for machine: Machine in _pcs():
		_show_machine(machine)
	_clock.advance(0.0, _state.hour, _speed)
	if _state.hour != _clock_hour:
		_clock_hour = _state.hour
		_minute = 0.0
	_is_near_limit = _has_power and _state.power_watts() > _state.power_limit() * NEAR_LIMIT
	_show_things()
	_world.set_machines(builds)
	_world.set_items(_equipment + _desk_items)
	_still.refresh()
	_show_light()
	_show_tags()
	_place_machines()


## The PCs that stand here. The office has its own room.
func _pcs() -> Array[Machine]:
	return _state.machines_in(Site.GARAGE)


## Ends each move at once: a trip is over, and each machine has its last state.
func settle() -> void:
	_trip_left = 0.0
	_waiting.clear()
	if _state == null:
		return
	for machine: Machine in _pcs():
		var unit: Unit = _units[machine.id]
		unit.powered = _is_on(machine)
		unit.dark = not _has_power
		unit.settle()
	_gear_level = 1.0 if _has_power and motion and not _equipment.is_empty() else 0.0
	_clock.advance(LightClock.HOLD, _state.hour, 0.0)
	_show_light(true)
	_redraw_live()


func set_clock_speed(speed: float) -> void:
	_speed = speed


## Uses the low or the high light quality.
func set_low_quality(is_low: bool) -> void:
	if _still.is_low != is_low:
		_still.is_low = is_low
		_still.refresh()


## Moves the trip, the reset, the fans, and the light by some seconds.
func advance(delta: float) -> void:
	if _state == null:
		return
	if _trip_left > 0.0:
		_trip_left = maxf(_trip_left - delta, 0.0)
		if _trip_left == 0.0 and not _has_power:
			for unit: Unit in _units.values():
				unit.dark = true
	for id: int in _waiting.keys():
		_waiting[id] -= delta
		if _waiting[id] <= 0.0:
			_waiting.erase(id)
			var machine: Machine = _state.find_machine(id)
			if machine != null and _units.has(id):
				_units[id].powered = _is_on(machine)
				_show_light()
	_seconds += delta
	_minute = minf(_minute + delta * _speed * SimClock.HOURS_PER_SECOND, 0.98)
	var is_moving: bool = false
	for unit: Unit in _units.values():
		unit.advance(delta, TRIP_SECONDS)
		is_moving = is_moving or unit.turns > 0.0 or unit.powered
	var goal: float = 1.0 if _has_power and motion and not _equipment.is_empty() else 0.0
	_gear_level = move_toward(_gear_level, goal, delta / (START_SECONDS if goal > _gear_level else TRIP_SECONDS)) if motion else 0.0
	_gear_angle = fposmod(_gear_angle + _gear_level * TAU * delta, TAU * 1000.0)
	if ((is_moving or _gear_level > 0.0 or _is_near_limit or is_waiting) and motion) or _still.is_live():
		_redraw_live()
	if _clock.advance(delta, _state.hour, _speed):
		_show_light()


## Shows the light of the door: `part` is 1 outside the closed door and 0 in the room, and
## `level` is the strength of the lamps of the garage as the door shows them.
func set_door_light(part: float, level: float) -> void:
	_door_part = clampf(part, 0.0, 1.0)
	_door_level = level
	_show_light(true)


## The part of the door light that shows now.
func door_part() -> float:
	return _door_part


## Shows the 2D things of the room only in a part of the view. From the outside, the wall
## hides the room, and only the opening of the door shows it.
func set_window(rect: Rect2) -> void:
	_is_window_full = false
	_use_window(rect)


## Shows the 2D things of the room in the full view again.
func show_all() -> void:
	_is_window_full = true
	_use_window(Rect2(Vector2.ZERO, size))


func _use_window(rect: Rect2) -> void:
	var part: Rect2 = rect.intersection(Rect2(Vector2.ZERO, size))
	_window.visible = part.size.x > 0.5 and part.size.y > 0.5
	_window.position = part.position
	_window.size = part.size
	_live.position = -part.position
	_pen.position = -part.position


## The part of the view that shows the 2D things of the room.
func window() -> Rect2:
	return Rect2(_window.position, _window.size) if _window.visible else Rect2()


## Turns the click areas and the labels on or off. They are on only in the full garage.
func set_active(is_on: bool) -> void:
	_over.visible = is_on
	for area: GarageSpot in _spots.values():
		area.visible = is_on
	for area: GarageSpot in _machine_spots.values():
		area.visible = is_on


func is_active() -> bool:
	return _over.visible


## Draws the 2D things of the room again, after the view changed.
func repaint() -> void:
	_redraw_live()
	_over.queue_redraw()


## What the room knows about one machine, or null.
func unit(machine_id: int) -> Unit:
	return _units.get(machine_id)


func spot(name: String) -> GarageSpot:
	return _spots[name]


func machine_spot(machine_id: int) -> GarageSpot:
	return _machine_spots.get(machine_id)


func still() -> StillView:
	return _still


## The 3D world of the room.
func world() -> GarageWorld:
	return _world


## The name and the state of a machine, as the label below the pointer tells them.
func state_text(machine_id: int) -> PackedStringArray:
	var machine: Machine = _state.find_machine(machine_id)
	var job: String = "No job"
	var run: TrainingRun = _state.find_run(machine_id)
	if not _is_on(machine):
		job = "Off"
	elif _is_hot(machine):
		job = "Hot  %d °C" % roundi(machine.temperature(_state.temperature()))
	elif run != null:
		job = "Training %d %%" % floori(run.progress() * 100.0)
	elif machine.job == Machine.Job.SERVE:
		job = "Serving"
	elif machine.job == Machine.Job.TRAIN:
		job = "Training"
	elif machine.job != Machine.Job.IDLE:
		job = "Rented out"
	return PackedStringArray([machine.name, job])


## True if a machine is on and hot.
func is_hot(machine_id: int) -> bool:
	var machine: Machine = _state.find_machine(machine_id)
	return machine != null and _is_on(machine) and _is_hot(machine)


## The small lights of a machine that are on: names of `LIGHTS`. A machine that is off has none.
func lights(machine_id: int) -> Array[String]:
	var out: Array[String] = []
	var unit_now: Unit = _units.get(machine_id)
	if unit_now == null or not unit_now.powered:
		return out
	out.append("power")
	var job: String = JOB_LIGHTS[clampi(unit_now.job, 0, JOB_LIGHTS.size() - 1)]
	if not job.is_empty():
		out.append(job)
	if unit_now.hot:
		out.append("hot")
	return out


## How bright one light is at a time, from 0 to 1. Each light has its own rhythm. With
## `is_still`, for the setting for less motion, each light is steady.
static func rhythm(light: String, seconds: float, is_still: bool = false) -> float:
	if is_still:
		return 1.0
	match light:
		"train":
			# Slow, as a breath.
			return 0.3 + 0.7 * (0.5 + 0.5 * sin(seconds * TAU / 1.8))
		"serve":
			# Quick and not even, as the traffic of a network.
			var step: int = floori(seconds * 9.0)
			return 1.0 if fposmod(sin(float(step) * 12.9898) * 43758.5453, 1.0) > 0.38 else 0.15
		"rent":
			# Steady, with one short gap.
			return 0.1 if fposmod(seconds, 2.4) < 0.14 else 1.0
		"hot":
			# On and off, two times each second.
			return 1.0 if fposmod(seconds, 0.5) < 0.25 else 0.0
		"out":
			# Two short flashes, and then a long gap.
			var part: float = fposmod(seconds, 1.6)
			return 1.0 if part < 0.14 or (part > 0.3 and part < 0.44) else 0.08
		"wait":
			# The light of a message that waits: a long and soft pulse.
			return 0.12 + 0.88 * (0.5 + 0.5 * sin(seconds * TAU / 2.6))
	return 1.0


## The place of one light of a machine in the room.
func light_point(machine_id: int, light: String) -> Vector3:
	var unit_now: Unit = _units[machine_id]
	var place: Transform3D = GarageLayout.pc_place(unit_now.index)
	if light == "power":
		return place * unit_now.lamp
	return place * GarageLayout.pc_light(unit_now.body, LIGHTS.find(light) - 1)


## True if air moves above a machine: it is on and hot.
func has_air(machine_id: int) -> bool:
	var unit_now: Unit = _units.get(machine_id)
	return unit_now != null and unit_now.powered and unit_now.hot


## The place of one machine in the picture.
func machine_rect(machine_id: int) -> Rect2:
	var unit_now: Unit = _units[machine_id]
	return GarageLayout.pc_rect(unit_now.index, unit_now.body, size)


## The tape with the name of the machine at one place of the rack, in the picture. It is
## on the front of the shelf below the machine.
func tape_rect(index: int) -> Rect2:
	var middle: Vector3 = GarageLayout.tape_place(index)
	var half: Vector3 = Vector3(GarageLayout.TAPE.x / 2.0, GarageLayout.TAPE.y / 2.0, 0.0)
	var top_left: Vector2 = GarageLayout.project(middle + Vector3(-half.x, half.y, 0.0), size)
	var low_right: Vector2 = GarageLayout.project(middle + Vector3(half.x, -half.y, 0.0), size)
	return Rect2(top_left, low_right - top_left)


## The lights of the breaker box that are on: `warn` near the limit, and `trip` after a trip.
func breaker_lights() -> Array[String]:
	var out: Array[String] = []
	if not _has_power:
		out.append("trip")
	elif _is_near_limit:
		out.append("warn")
	return out


## The lights of the network that are on: `power`, `line` or `out`, `second`, and `port_` with a
## number for each cable that has traffic.
func router_lights() -> Array[String]:
	var out: Array[String] = []
	if _state == null or not _has_power:
		return out
	var net: Internet = _state.internet
	out.append("power")
	out.append("out" if net.is_out() else "line")
	if net.has_second and net.is_out():
		out.append("second")
	if net.active() != null:
		for port: int in _cables.values():
			out.append("port_%d" % port)
	return out


## The port of each PC that serves, by the id of the PC.
func cables() -> Dictionary[int, int]:
	return _cables.duplicate()


## The turn of the short hand and of the long hand of the clock, from 0 to 1.
func clock_hands() -> Vector2:
	var hour: float = float(_clock_hour if _clock_hour >= 0 else 0) + _minute
	return Vector2(fposmod(hour / 12.0, 1.0), fposmod(_minute, 1.0))


## The thing below the pointer or with the focus: a name of `SPOT_NAMES`, `machine/12`, or nothing.
func pointed_thing() -> String:
	if not _over.visible:
		return ""
	for id: int in _machine_spots:
		if _machine_spots[id].is_pointed:
			return "machine/%d" % id
	for name: String in ["breaker", "computer", "workshop", "rack"]:
		if _spots[name].is_pointed:
			return name
	return ""


## The name and the state of a thing, for the small label below the pointer.
func label_text(thing: String) -> PackedStringArray:
	if _state == null:
		return PackedStringArray()
	if thing.begins_with("machine/"):
		return state_text(thing.get_slice("/", 1).to_int())
	match thing:
		"computer":
			# The paper is too far away to read, so the label tells its text.
			var state_now: String = "On" if _has_power else "No power"
			return PackedStringArray(["Work computer", state_now if _note_text.is_empty() else _note_text])
		"rack":
			return PackedStringArray(["Rack", "%d of %d places in use" % [_pcs().size(), GarageLayout.place_count()]])
		"workshop":
			return PackedStringArray(["Workbench", ""])
		"breaker":
			if not _has_power:
				return PackedStringArray(["Breaker box", "Tripped. Click to reset it."])
			return PackedStringArray(["Breaker box", "%s of %s W" % [Money.count(roundi(_state.power_watts())), Money.count(roundi(_state.power_limit()))]])
	return PackedStringArray()


## The number of machines that work, and so show a second light.
func lit_machines() -> int:
	var count: int = 0
	for machine: Machine in _pcs():
		if _gives_light(machine):
			count += 1
	return count


## True while the screen of the work computer has power.
func screen_on() -> bool:
	return _has_power


## True if the room draws the screen of the monitor: it has power, and the system does not fill it.
func draws_screen() -> bool:
	return _has_power and not has_system


## True after a trip: the lamps are off.
func is_dark() -> bool:
	return not _has_power


## The number of times that the light of the room changed. A test reads it.
func light_changes() -> int:
	return _light_changes


## The desk items of the player, in the order of the purchases.
func desk_items() -> Array[String]:
	return _desk_items.duplicate()


func desk_changes() -> int:
	return _desk_changes


## The garage equipment that the room shows.
func equipment() -> Array[String]:
	return _equipment.duplicate()


func equipment_changes() -> int:
	return _equipment_changes


## The part of their full speed that the fans of the equipment have now.
func gear_level() -> float:
	return _gear_level


# ------------------------------------------------------------------- the machines

func _is_on(machine: Machine) -> bool:
	return _has_power and machine.is_on


func _is_hot(machine: Machine) -> bool:
	return machine.temperature(_state.temperature()) >= RoomPower.HOT_C


func _gives_light(machine: Machine) -> bool:
	return _is_on(machine) and machine.job != Machine.Job.IDLE and _units.has(machine.id) and _units[machine.id].powered


func _add(machine: Machine) -> void:
	var made: Unit = Unit.new()
	made.set_build(machine.build)
	made.dark = not _has_power
	_units[machine.id] = made
	var area: GarageSpot = GarageSpot.new()
	area.pressed.connect(func() -> void: machine_selected.emit(machine.id))
	area.pointed.connect(func(_is_on_now: bool) -> void: _over.queue_redraw())
	area.visible = _over.visible
	add_child(area)
	_machine_spots[machine.id] = area
	# A machine that the room did not show before plays its start.
	if not _known.has(machine.id):
		_known[machine.id] = true
		if _is_on(machine):
			made.start()
	else:
		made.powered = _is_on(machine)
		made.settle()


func _remove(id: int) -> void:
	_units.erase(id)
	remove_child(_machine_spots[id])
	_machine_spots[id].free()
	_machine_spots.erase(id)
	_waiting.erase(id)


## Puts the click area of each machine on its PC and its tag.
func _place_machines() -> void:
	for id: int in _units:
		var area: Rect2 = GarageLayout.cell_rect(_units[id].index, size)
		_machine_spots[id].position = area.position
		_machine_spots[id].size = area.size


func _show_machine(machine: Machine) -> void:
	var unit_now: Unit = _units[machine.id]
	var is_on: bool = _is_on(machine)
	unit_now.load = LOADS[mini(machine.job, LOADS.size() - 1)] if is_on else 0.0
	unit_now.job = machine.job
	unit_now.hot = is_on and _is_hot(machine)
	# A machine that waits for its turn after a reset, or that plays its start, stays as it is.
	if not _waiting.has(machine.id) and unit_now.powered != is_on:
		unit_now.powered = is_on
		_redraw_live()


## The breaker tripped: all lights go out at once, and the fans turn down.
func _trip() -> void:
	_waiting.clear()
	_trip_left = TRIP_SECONDS
	for unit_now: Unit in _units.values():
		unit_now.powered = false


## The breaker is on again: the machines come on one after the other.
func _reset() -> void:
	_trip_left = 0.0
	var turn: int = 0
	for machine: Machine in _pcs():
		_units[machine.id].dark = false
		if machine.is_on:
			_waiting[machine.id] = RESET_FIRST + float(turn) * RESET_STEP
			turn += 1


# ------------------------------------------------------------------- the light and the layout

func _layout() -> void:
	_laid_size = size
	if _note_spot != null:
		_place_note()
	_still.position = Vector2.ZERO
	_still.size = size
	_live.size = size
	_pen.size = size
	if _is_window_full:
		show_all()
	(_pen.material as ShaderMaterial).set_shader_parameter("grain", maxf(get_viewport().get_stretch_transform().get_scale().y, 0.5) if is_inside_tree() else 1.0)
	_over.size = size
	for name: String in SPOT_NAMES:
		var area: Rect2 = GarageLayout.spot_rect(name, size)
		_spots[name].position = area.position
		_spots[name].size = area.size
	if _state != null:
		_place_machines()
		_still.refresh()
	_over.queue_redraw()
	_redraw_live()


## Gives the light of the hour and of the power to the picture. A trip shows at once.
func _show_light(at_once: bool = false) -> void:
	var hour: int = _clock.hour
	var key: String = "%d %s" % [hour, _has_power]
	if _state != null:
		var pcs: Array[Machine] = _pcs()
		for index: int in pcs.size():
			key += " %d" % index if _gives_light(pcs[index]) else ""
	if key == _light_key and not at_once:
		return
	# A trip or a reset shows at once. The light of the day changes in a soft way.
	var is_switch: bool = _shown_power != _has_power
	_shown_power = _has_power
	if key != _light_key:
		_light_changes += 1
	_light_key = key
	var mix: Dictionary[String, Color] = GarageLight.mix(float(hour), _has_power)
	var exposure: float = GarageLight.exposure(float(hour))
	if _door_part > 0.0:
		# Outside the door, it is always night.
		var night: Dictionary[String, Color] = WorldDoor.mix(_door_level)
		for layer: String in mix:
			mix[layer] = mix[layer].lerp(night[layer], _door_part)
		exposure = lerpf(exposure, 1.0, _door_part)
	_still.set_mix(mix, exposure, at_once or is_switch)
	_over.queue_redraw()
	_redraw_live()


## Keeps the desk items and the equipment of the player.
func _show_things() -> void:
	var desk: Array[String] = []
	var gear: Array[String] = []
	for id: String in _state.items:
		if DESK_ITEMS.has(id) and not desk.has(id):
			desk.append(id)
		if GarageLayout.EQUIPMENT.has(id) and not gear.has(id):
			gear.append(id)
	if _state.internet.has_second:
		gear.append(NetLayout.SECOND_ID)
	_cables.clear()
	for machine: Machine in _pcs():
		if machine.job == Machine.Job.SERVE:
			_cables[machine.id] = _cables.size()
	if desk != _desk_items:
		_desk_items = desk
		_desk_changes += 1
	if gear != _equipment:
		_equipment = gear
		_equipment_changes += 1
		_redraw_live()


# ------------------------------------------------------------------- the moving things

## How much light the 2D things get now, from 0 to 1.
func _light_level() -> float:
	return clampf(_still.weight("power").r * 0.85 + _still.weight("day").r * 0.6 + _still.weight("dusk").r * 0.25 + 0.06, 0.0, 1.0)


## The place of a point of the room in the picture that shows now. With the still picture
## of the garage, the still view moves the 2D things itself for a push.
func _see(point: Vector3) -> Vector2:
	if _still.is_flat():
		return GarageLayout.project(point, size)
	return GarageLayout.project_from(_still.eye(), _still.fov(), point, size)


## False for a point behind the camera or very near to it. Such a thing does not draw.
func _shows(point: Vector3) -> bool:
	if _still.is_flat():
		return true
	return GarageLayout.in_view(_still.eye(), _still.fov(), size.x / maxf(size.y, 1.0), point)


## The place of a round fan in the picture: a 2D matrix for a circle of the radius 1.
func _disc(disc: Transform3D) -> Transform2D:
	var middle: Vector2 = _see(disc.origin)
	return Transform2D(_see(disc.origin + disc.basis.x) - middle, _see(disc.origin + disc.basis.y) - middle, middle)


func paint_live(item: CanvasItem) -> void:
	var level: float = _light_level()
	var blade: Color = Color(0.1, 0.1, 0.11).lerp(Color(0.012, 0.012, 0.014), 1.0 - level)
	blade.a = 0.9
	for unit_now: Unit in _units.values():
		var place: Transform3D = GarageLayout.pc_place(unit_now.index)
		if not _shows(place.origin):
			continue
		for fan: Transform3D in unit_now.fans:
			item.draw_mesh(_blades, null, _disc(place * fan) * Transform2D(unit_now.angle, Vector2.ZERO), blade)
	if _state != null:
		for machine: Machine in _pcs():
			if _units.has(machine.id) and _shows(GarageLayout.pc_place(_units[machine.id].index).origin):
				_paint_tape(item, machine, level)
				_paint_lights(item, machine.id)
				if has_air(machine.id):
					_paint_air(item, _units[machine.id])
	_paint_clock(item, level)
	_paint_breaker(item)
	_paint_router(item)
	for id: String in _equipment:
		var fans: Array[Transform3D] = GarageLayout.equipment_fans(id)
		for index: int in fans.size():
			if not _shows(fans[index].origin):
				continue
			var angle: float = _gear_angle * GEAR_TURNS.get(id, 1.0) + float(index) * 0.9
			item.draw_mesh(_blades, null, _disc(fans[index]) * Transform2D(angle, Vector2.ZERO), blade)
	_paint_cables(item, level)
	if draws_screen() and screen_shows():
		_paint_screen(item)
	if _has_power and _shows(GarageLayout.monitor_lamp()):
		_lamp(item, GarageLayout.monitor_lamp(), Tone.SPOT, rhythm("wait", _seconds, not motion) if is_waiting else 0.0, 0.009)


## The pixels of one meter at a point of the room.
func _pixels(point: Vector3) -> float:
	return maxf(_see(point + Vector3(0.0, 0.5, 0.0)).distance_to(_see(point - Vector3(0.0, 0.5, 0.0))), 1.0)


## A small light: a dark socket, and a core with a glow if it is on.
func _lamp(item: CanvasItem, point: Vector3, color: Color, level: float, wide: float = 0.008) -> void:
	var at: Vector2 = _see(point)
	var radius: float = maxf(_pixels(point) * wide, 1.7)
	item.draw_circle(at, radius, Color(0.03, 0.03, 0.035, 0.9))
	if level <= 0.01:
		return
	item.draw_circle(at, radius * 3.2, Color(color.r, color.g, color.b, 0.16 * level))
	item.draw_circle(at, radius * 1.9, Color(color.r, color.g, color.b, 0.3 * level))
	item.draw_circle(at, radius, Color(color.r, color.g, color.b, 0.35 + 0.65 * level))


## The small lights of one machine. Each socket shows also while its light is off.
func _paint_lights(item: CanvasItem, machine_id: int) -> void:
	var on: Array[String] = lights(machine_id)
	var unit_now: Unit = _units[machine_id]
	if unit_now.powered:
		# The lights of the parts are soft and steady.
		var place: Transform3D = GarageLayout.pc_place(unit_now.index)
		for glow: Array in unit_now.glows:
			var point: Vector3 = place * (glow[0] as Vector3)
			var color: Color = glow[1]
			var radius: float = clampf(_pixels(point) * 0.03, 3.0, 11.0)
			item.draw_circle(_see(point), radius, Color(color.r, color.g, color.b, 0.13))
			item.draw_circle(_see(point), radius * 0.45, Color(color.r, color.g, color.b, 0.3))
	for light: String in LIGHTS:
		var level: float = rhythm(light, _seconds + float(unit_now.index) * 0.37, not motion) if on.has(light) else 0.0
		if light == "power":
			if level > 0.0:
				_lamp(item, light_point(machine_id, light), LIGHT_COLORS[light], level * 0.8, 0.005)
			continue
		_lamp(item, light_point(machine_id, light), LIGHT_COLORS[light], level, 0.011 if light == "hot" else 0.008)


## Warm air above a hot machine: soft puffs that go up, grow, and fade. Their places and
## their sizes are not regular. Each puff is a pale spot with a dark spot at its side, as
## air that bends the light, so that it shows on a light wall and on a dark wall.
func _paint_air(item: CanvasItem, unit_now: Unit) -> void:
	var place: Transform3D = GarageLayout.pc_place(unit_now.index)
	var time: float = _seconds if motion else 0.0
	var scale: float = _pixels(place.origin)
	for puff: int in 9:
		# Each puff has its own speed, its own side, and its own size.
		var chance: float = fposmod(sin(float(puff * 7 + unit_now.index * 13) * 12.9898) * 43758.5453, 1.0)
		var rise: float = fposmod(time * (0.22 + chance * 0.16) + chance * 3.7 + float(puff) * 0.31, 1.0)
		var x: float = (chance - 0.5) * unit_now.body.x * 0.7 + sin(rise * 5.0 + chance * 6.0) * 0.018
		var at: Vector2 = _see(place * Vector3(x, unit_now.body.y + 0.02 + rise * 0.2, unit_now.body.z * 0.25))
		var level: float = sin(rise * PI) * (0.5 + chance * 0.5)
		var radius: float = maxf(scale * (0.012 + rise * 0.02 + chance * 0.008), 2.0)
		item.draw_circle(at + Vector2(radius * 0.35, radius * 0.2), radius, Color(0.1, 0.05, 0.02, 0.05 * level))
		item.draw_circle(at, radius, Color(1.0, 0.93, 0.84, 0.07 * level))
		item.draw_circle(at, radius * 0.6, Color(1.0, 0.93, 0.84, 0.07 * level))


## The size of the letters of a sign of the room. A font keeps a picture of its letters
## in the video memory for each size that it draws. A camera that moves gives a new size
## in each frame, so while it moves a sign takes its size from the short list
## `MOVE_SIZES`. A camera at rest gives the same few sizes each time.
static func sign_px(px: int, is_moving: bool) -> int:
	if not is_moving:
		return px
	var out: int = MOVE_SIZES[0]
	for step: int in MOVE_SIZES:
		if step <= px:
			out = step
	return out


## Draws the live things and the ink of the note again.
func _redraw_live() -> void:
	_live.queue_redraw()
	_pen.queue_redraw()


## The tape with the name of one machine, on the front of its shelf.
func _paint_tape(item: CanvasItem, machine: Machine, level: float) -> void:
	var index: int = _units[machine.id].index
	var middle: Vector3 = GarageLayout.tape_place(index)
	var half: float = GarageLayout.TAPE.x / 2.0
	var left: Vector2 = _see(middle - Vector3(half, 0.0, 0.0))
	var right: Vector2 = _see(middle + Vector3(half, 0.0, 0.0))
	var high: float = _pixels(middle) * GarageLayout.TAPE.y
	var wide: float = left.distance_to(right)
	var tilt: float = (right - left).angle() + deg_to_rad([-1.5, 0.9, -0.7, 1.2, -1.0, 0.6, -1.3, 0.8][index % 8])
	item.draw_set_transform((left + right) / 2.0, tilt, Vector2.ONE)
	var light: float = 0.12 + 0.88 * level
	item.draw_rect(Rect2(-wide / 2.0, -high / 2.0, wide, high), Color(TAPE_PAPER.r * light, TAPE_PAPER.g * light, TAPE_PAPER.b * light))
	var font: Font = ArtFonts.hand()
	var px: int = sign_px(maxi(roundi(high * 0.78), 6), _still.is_live())
	var text: String = machine.name
	while text.length() > 3 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x > wide - high * 0.5:
		text = text.substr(0, text.length() - 1)
	var text_wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
	item.draw_string(font, Vector2(-text_wide / 2.0, float(px) * 0.34), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px,
			Color(TAPE_INK.r * light, TAPE_INK.g * light, TAPE_INK.b * light))
	item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## The two hands of the clock on the wall.
func _paint_clock(item: CanvasItem, level: float) -> void:
	var middle: Vector3 = GarageLayout.CLOCK_AT
	if not _shows(middle):
		return
	var at: Vector2 = _see(middle)
	var radius: float = _pixels(middle) * GarageLayout.CLOCK_RADIUS
	var hands: Vector2 = clock_hands()
	var ink: Color = Color(0.05, 0.05, 0.06).lerp(Color(0.0, 0.0, 0.0), 1.0 - level)
	ink.a = 0.95
	item.draw_line(at, at + Vector2.UP.rotated(hands.x * TAU) * radius * 0.5, ink, maxf(radius * 0.11, 1.6), true)
	item.draw_line(at, at + Vector2.UP.rotated(hands.y * TAU) * radius * 0.78, ink, maxf(radius * 0.07, 1.1), true)
	item.draw_circle(at, maxf(radius * 0.07, 1.2), ink)


## The two lights of the breaker box: a yellow one that blinks near the limit, and a red
## one after a trip. They are at different places.
func _paint_breaker(item: CanvasItem) -> void:
	var on: Array[String] = breaker_lights()
	if not _shows(GarageLayout.BREAKER.get_center()):
		return
	var warn: float = (1.0 if not motion or fposmod(_seconds, 1.0) < 0.5 else 0.12) if on.has("warn") else 0.0
	_lamp(item, GarageLayout.breaker_lamp("warn"), Tone.SPOT, warn, 0.011)
	_lamp(item, GarageLayout.breaker_lamp("trip"), Tone.RED, 1.0 if on.has("trip") else 0.0, 0.013)


## The small lights of the router, of the switch, and of the second line.
func _paint_router(item: CanvasItem) -> void:
	if _state == null or not _shows(NetLayout.BOARD.get_center()):
		return
	var on: Array[String] = router_lights()
	for kind: String in ROUTER_COLORS:
		if kind != "second" or _equipment.has(NetLayout.SECOND_ID):
			_lamp(item, NetLayout.lamp(kind), ROUTER_COLORS[kind], rhythm(kind, _seconds, not motion) if on.has(kind) else 0.0,
					0.012 if kind == "out" else 0.008)
	for port: int in Internet.ROUTER_PORTS + (NetLayout.SWITCH_PORTS if _equipment.has("garage_switch") else 0):
		var level: float = rhythm("serve", _seconds + float(port) * 0.37, not motion) if on.has("port_%d" % port) else 0.0
		_lamp(item, NetLayout.port_lamp(port), PORT_COLOR, level, 0.006)


## The cables from the ports to the PCs that serve. They are not in the still pictures, because a
## job starts and stops many times. A view that stays keeps its lines.
func _paint_cables(item: CanvasItem, level: float) -> void:
	if _cables.is_empty() or _state == null:
		return
	var key: Array = [size, _still.is_flat(), _still.eye(), _still.fov(), _cables.duplicate(), _pcs().size()]
	if key != _cable_key:
		_cable_key = key
		_cable_lines.clear()
		for id: int in _cables:
			if not _units.has(id):
				continue
			var unit_now: Unit = _units[id]
			var points: PackedVector3Array = NetLayout.cable(_cables[id], unit_now.index, unit_now.body)
			if not Array(points).all(_shows):
				continue
			var line: PackedVector2Array = PackedVector2Array()
			for point: Vector3 in NetLayout.smooth(points):
				line.append(_see(point))
			_cable_lines.append(line)
	# In a near view, the end at the PC gives the width.
	var wide: float = maxf(_pixels(GarageLayout.RACK.get_center()) * 0.0055, 1.4)
	var color: Color = CABLE_COLOR * (0.12 + 0.88 * level)
	color.a = 1.0
	for line: PackedVector2Array in _cable_lines:
		item.draw_polyline(line, Color(0.02, 0.02, 0.025, 0.5), wide * 1.7, true)
		item.draw_polyline(line, color, wide, true)


## True if the glass of the monitor is in front of the camera. At the bench, the monitor
## is behind the person. A point behind the camera has no place in the picture, so the
## room must not draw the screen then.
func screen_shows() -> bool:
	for corner: Vector3 in GarageLayout.glass_corners():
		if not _shows(corner):
			return false
	return true


## The desktop of Shutters 99 on the glass of the monitor, in the colors that the player uses.
func _paint_screen(item: CanvasItem) -> void:
	var scheme: OsScheme = OsScheme.standard()
	if _state != null and _state.active.has("scheme") and OsScheme.find(_state.active["scheme"]) != null:
		scheme = OsScheme.find(_state.active["scheme"])
	var glass: PackedVector3Array = GarageLayout.glass_corners()
	var corners: PackedVector2Array = PackedVector2Array()
	for corner: Vector3 in glass:
		corners.append(_see(corner))
	_on_glass(item, corners, Rect2(0.0, 0.0, 1.0, 1.0), scheme.wall)
	_on_glass(item, corners, Rect2(0.0, 0.9, 1.0, 0.1), scheme.face)
	_on_glass(item, corners, Rect2(0.02, 0.92, 0.14, 0.06), scheme.light)
	_on_glass(item, corners, Rect2(0.22, 0.14, 0.56, 0.62), scheme.face)
	_on_glass(item, corners, Rect2(0.22, 0.14, 0.56, 0.08), scheme.title)
	_on_glass(item, corners, Rect2(0.26, 0.28, 0.48, 0.42), scheme.field)
	_on_glass(item, corners, Rect2(0.56, 0.4, 0.36, 0.4), scheme.face)
	_on_glass(item, corners, Rect2(0.56, 0.4, 0.36, 0.07), scheme.title)
	for icon: int in 4:
		_on_glass(item, corners, Rect2(0.05, 0.08 + float(icon) * 0.19, 0.08, 0.1), scheme.wall_text)
	if is_waiting:
		# A letter that is closed, at the top right: a message waits. It pulses with the light.
		var level: float = 0.45 + 0.55 * rhythm("wait", _seconds, not motion)
		_on_glass(item, corners, Rect2(0.7, 0.05, 0.25, 0.22), Color(Tone.SPOT.r, Tone.SPOT.g, Tone.SPOT.b, level))
		_on_glass(item, corners, Rect2(0.72, 0.075, 0.21, 0.17), Color(Tone.BONE.r, Tone.BONE.g, Tone.BONE.b, level))
		var flap: PackedVector2Array = PackedVector2Array()
		for uv: Vector2 in [Vector2(0.72, 0.075), Vector2(0.93, 0.075), Vector2(0.825, 0.175)]:
			flap.append(corners[0].lerp(corners[1], uv.x).lerp(corners[3].lerp(corners[2], uv.x), uv.y))
		item.draw_colored_polygon(flap, Color(Tone.SPOT_LOW.r, Tone.SPOT_LOW.g, Tone.SPOT_LOW.b, level))


## Draws a rectangle of the screen, from 0 to 1, on the four corners of the glass.
func _on_glass(item: CanvasItem, corners: PackedVector2Array, part: Rect2, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for uv: Vector2 in [part.position, Vector2(part.end.x, part.position.y), part.end, Vector2(part.position.x, part.end.y)]:
		var top: Vector2 = corners[0].lerp(corners[1], uv.x)
		var low: Vector2 = corners[3].lerp(corners[2], uv.x)
		points.append(top.lerp(low, uv.y))
	if can_fill(points):
		item.draw_colored_polygon(points, color)


## False for a shape that the engine cannot fill. During a turn, the camera can pass the glass,
## and then two sides of its shape cross.
static func can_fill(points: PackedVector2Array) -> bool:
	return not Geometry2D.triangulate_polygon(points).is_empty()


# ------------------------------------------------------------------- the label below the pointer

## Draws the 2D things again only if a name, a state, or the power changed.
func _show_tags() -> void:
	var key: String = "%s %s" % [_has_power, _is_near_limit]
	for machine: Machine in _pcs():
		key += "|" + "/".join(state_text(machine.id))
	if key != _tags_key:
		_tags_key = key
		_over.queue_redraw()
		_redraw_live()


## The place of the label that the room drew last. A test reads it.
func label_rect() -> Rect2:
	return _label_rect


## The small label with the name and the state of the thing below the pointer.
func paint_over(ink: Ink) -> void:
	var thing: String = pointed_thing()
	var texts: PackedStringArray = label_text(thing)
	if texts.is_empty():
		return
	var name_wide: float = Ink.width_of(ArtFonts.typed_bold(), texts[0], 12)
	var state_wide: float = Ink.width_of(ArtFonts.typed(), texts[1], 12) if not texts[1].is_empty() else 0.0
	var wide: float = 10.0 + name_wide + (10.0 + state_wide if state_wide > 0.0 else 0.0) + 10.0
	var area: GarageSpot = _machine_spots[thing.get_slice("/", 1).to_int()] if thing.begins_with("machine/") else _spots[thing]
	# With the keyboard, the label is above the thing, so that it covers no light of it.
	var at: Vector2 = area.position + Vector2(0.0, -26.0)
	if is_inside_tree() and not area.has_focus() and Rect2(Vector2.ZERO, size).has_point(_over.get_local_mouse_position()):
		at = _over.get_local_mouse_position() + Vector2(14.0, 18.0)
	at.x = clampf(at.x, 4.0, maxf(size.x - wide - 4.0, 4.0))
	at.y = clampf(at.y, 4.0, maxf(size.y - 26.0, 4.0))
	var plate: Rect2 = Rect2(at.round(), Vector2(wide, 22.0))
	_label_rect = plate
	ink.box(plate, Color(Tone.NIGHT_0.r, Tone.NIGHT_0.g, Tone.NIGHT_0.b, 0.9))
	ink.text(ArtFonts.typed_bold(), plate.position + Vector2(10.0, 15.5), texts[0], 12, Tone.BONE)
	if state_wide > 0.0:
		ink.text(ArtFonts.typed(), plate.position + Vector2(20.0 + name_wide, 15.5), texts[1], 12, Tone.BONE)


# ------------------------------------------------------------------- the sticky note

## Puts a sticky note on the frame of the monitor, or takes it away with an empty text.
## `action` is one line below the text. With `can_hide`, the note has a small cross. The
## paper is a shape of the room, and the text is ink that draws in 2D above it. So a new
## text makes no new picture of the room. Only a paper that comes or goes makes one.
func set_note(text: String, action: String = "", can_hide: bool = false) -> void:
	_note_text = text
	_note_action = action
	_note_can_hide = can_hide
	_place_note()
	if _world.has_note() == text.is_empty():
		_world.set_note(not text.is_empty())
		_still.refresh()
	_redraw_live()
	_redraw_live()


func note_text() -> String:
	return _note_text


## Turns the click area of the note on or off. It is on only at the computer.
func set_note_active(is_on: bool) -> void:
	_note_is_active = is_on
	_place_note()


## The area of the paper at the computer, and of its cross. A click on the paper is `note_pressed`.
func note_area() -> Rect2:
	return GarageLayout.note_rect("computer", size)


func hide_area() -> Rect2:
	var paper: Rect2 = note_area()
	var side: float = maxf(paper.size.x * 0.16, 20.0)
	return Rect2(paper.end.x - side, paper.position.y, side, side)


## The size of the letters of the note for a paper of this width, in pixels.
static func note_letter(wide: float) -> int:
	return maxi(roundi(wide * 0.098), 6)


## The lines of a text on a paper of this width, with letters of this size. A word that
## is longer than a line gets a line of its own. The first line is shorter by
## `first_less`, so that it does not touch the small cross.
static func note_lines(text: String, wide: float, px: int, first_less: float = 0.0) -> PackedStringArray:
	var font: Font = ArtFonts.hand()
	var room: float = wide - float(px) * 0.9 - first_less
	var lines: PackedStringArray = PackedStringArray()
	var line: String = ""
	for word: String in text.split(" ", false):
		var longer: String = word if line.is_empty() else line + " " + word
		if line.is_empty() or font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x <= room:
			line = longer
		else:
			lines.append(line)
			line = word
			room = wide - float(px) * 0.9
	if not line.is_empty():
		lines.append(line)
	return lines


## The text of the note, line by line. The action is not here.
func _note_text_lines(wide: float, px: int) -> PackedStringArray:
	return note_lines(_note_text, wide, px, hide_area().size.x if _note_can_hide else 0.0)


## The height of the base line of one line of the text, on a paper of this height. The first line is
## below the strip of tape.
static func note_line(index: int, high: float, px: int) -> float:
	return GarageLayout.note_tape_part() * high + float(px) * (0.12 + ArtFonts.HAND_INK.x + 1.16 * float(index))


## The height of the base line of the action, on a paper of this height.
static func note_action_line(high: float, px: int) -> float:
	return high - float(px) * 0.75


## The areas of the ink on a paper of this size: each line of the text, and then the action.
func note_ink(paper: Vector2, px: int) -> Array[Rect2]:
	var ink: Vector2 = ArtFonts.HAND_INK * float(px)
	var out: Array[Rect2] = []
	var lines: PackedStringArray = _note_text_lines(paper.x, px)
	if not _note_action.is_empty():
		lines.append(_note_action)
	for index: int in lines.size():
		var is_action: bool = index == lines.size() - 1 and not _note_action.is_empty()
		var y: float = note_action_line(paper.y, px) if is_action else note_line(index, paper.y, px)
		var wide: float = ArtFonts.hand().get_string_size(lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
		out.append(Rect2(float(px) * 0.45, y - ink.x, wide, ink.x + ink.y))
	return out


func _place_note() -> void:
	if _note_spot == null:
		_note_spot = GarageSpot.new()
		_note_spot.pressed.connect(func() -> void: note_pressed.emit())
		add_child(_note_spot)
		_hide_spot = GarageSpot.new()
		_hide_spot.pressed.connect(func() -> void: note_hidden.emit())
		add_child(_hide_spot)
	var is_on: bool = _note_is_active and not _note_text.is_empty()
	_note_spot.visible = is_on
	_note_spot.position = note_area().position
	_note_spot.size = note_area().size
	_hide_spot.visible = is_on and _note_can_hide
	_hide_spot.position = hide_area().position
	_hide_spot.size = hide_area().size


## The light on the paper. In the dark room the player must still read it, because it is the
## only thing at the computer that says what to do.
static func note_light(level: float, is_near: bool) -> float:
	var light: float = 0.2 + 0.8 * level
	return maxf(light, 0.7) if is_near else light


## The ink of the note: its text, the line below the action, and the small cross. The
## paper itself is a shape of the room. The ink follows the bend of the paper: each line
## starts at the point of the paper where it is. From far, the text is some thin lines.
func paint_ink(item: CanvasItem) -> void:
	if _note_text.is_empty() or not _still.has_note_paper():
		return
	var corners: PackedVector3Array = GarageLayout.note_corners()
	if not _shows(corners[0]):
		return
	var top_left: Vector2 = _see(corners[0])
	var top_right: Vector2 = _see(corners[1])
	var wide: float = top_left.distance_to(top_right)
	var high: float = top_left.distance_to(_see(corners[3]))
	var is_near: bool = wide >= 110.0 and absf(top_left.y - top_right.y) < 1.0
	if not is_near:
		if wide >= 9.0:
			for line: int in 3:
				var v: float = 0.25 + float(line) * 0.2
				item.draw_line(_see(GarageLayout.note_point(0.15, v)), _see(GarageLayout.note_point(0.85 - float(line) * 0.15, v)),
						Color(NOTE_INK.r, NOTE_INK.g, NOTE_INK.b, 0.7), maxf(wide * 0.04, 1.0))
		return
	var font: Font = ArtFonts.hand()
	var px: int = sign_px(note_letter(wide), _still.is_live())
	var pad: float = float(px) * 0.45
	var is_still: bool = not _still.is_live()
	var lines: PackedStringArray = _note_text_lines(wide, px)
	for index: int in lines.size():
		# The line starts on the paper at its height, so it moves with the bend.
		var line: String = lines[index]
		var start: Vector2 = _see(GarageLayout.note_point(pad / wide, note_line(index, high, px) / high))
		item.draw_string(font, start.round() if is_still else start, line, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, NOTE_INK)
	if not _note_action.is_empty():
		# The action is the last line. A hand drew the line below it: it is not straight.
		var base: Vector2 = _see(GarageLayout.note_point(pad / wide, note_action_line(high, px) / high))
		base = base.round() if is_still else base
		var action_wide: float = font.get_string_size(_note_action, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x
		item.draw_string(font, base, _note_action, HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, NOTE_ACTION)
		var stroke: PackedVector2Array = PackedVector2Array()
		for step: int in 13:
			var part: float = float(step) / 12.0
			stroke.append(base + Vector2(-float(px) * 0.1 + (action_wide + float(px) * 0.25) * part,
					float(px) * (0.24 + 0.05 * sin(part * 7.0) - 0.06 * part)))
		item.draw_polyline(stroke, NOTE_ACTION, maxf(float(px) * 0.09, 1.2), true)
	if _note_can_hide:
		# The cross is two fast lines of the pen. They are not equal.
		var side: float = hide_area().size.x
		var cross: Rect2 = Rect2(hide_area().position + Vector2(side * 0.18, side * 0.35), Vector2(side * 0.4, side * 0.4))
		var bend: Vector2 = Vector2(cross.size.x * 0.08, -cross.size.y * 0.06)
		item.draw_polyline(PackedVector2Array([cross.position, cross.get_center() + bend, cross.end + Vector2(cross.size.x * 0.06, 0.0)]),
				Color(NOTE_INK.r, NOTE_INK.g, NOTE_INK.b, 0.85), maxf(float(px) * 0.1, 1.4), true)
		item.draw_polyline(PackedVector2Array([Vector2(cross.end.x, cross.position.y - cross.size.y * 0.05), cross.get_center() - bend, Vector2(cross.position.x, cross.end.y)]),
				Color(NOTE_INK.r, NOTE_INK.g, NOTE_INK.b, 0.85), maxf(float(px) * 0.1, 1.4), true)
