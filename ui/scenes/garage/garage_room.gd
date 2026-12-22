class_name GarageRoom
extends Control
## The garage as a 3D room. A still view shows the room in pictures that it makes only
## after a change of the shapes. The light of the day, the lamps, and a breaker trip only
## mix these pictures. The fans, the small lights, and the screen draw in 2D in each frame.
## The labels and the click areas are 2D, and their places come from `GarageLayout`.

signal machine_selected(machine_id: int)
signal bench_selected
signal breaker_selected
signal computer_selected
signal rack_selected

## The time in which the fans stop after the breaker trips. Then the machines are dark.
const TRIP_SECONDS: float = 2.7
## After a reset, the first machine starts after this time, and the next ones follow.
const RESET_FIRST: float = 0.7
const RESET_STEP: float = 0.4
## A machine that is new comes to speed in this time.
const START_SECONDS: float = 1.2
## The load of a machine for each job: idle, train, serve, rent.
const LOADS: Array[float] = [0.06, 0.8, 0.5, 0.7]
## The size of the heat mark above a hot machine, and of the tag below a machine.
const HEAT_MARK: Vector2 = Vector2(20.0, 8.0)
const TAG: Vector2 = Vector2(104.0, 36.0)
const SPOT_NAMES: Array[String] = ["computer", "rack", "workshop", "breaker"]
const HINTS: Dictionary[String, String] = {
	"computer": "Open the work computer (Q)", "rack": "Open the rack (E)",
	"workshop": "Open the workshop (W)", "breaker": "The breaker panel",
}
## The things of the desk that the player can buy.
const DESK_ITEMS: Array[String] = ["desk_plant", "desk_keyboard", "desk_coffee", "desk_chair", "desk_monitor"]
## The turns in one second of the fans of the equipment, and of a PC at full load.
const GEAR_TURNS: Dictionary[String, float] = {"garage_fan": 1.1, "garage_vent": 0.7, "garage_rackfans": 1.7}
const PC_TURNS: float = 1.6

## False with the setting for less motion: the camera has no sway, and no blade turns.
var motion: bool = true:
	set(value):
		motion = value
		_still.motion = value
		_live.queue_redraw()

var _state: GameState
var _still: StillView
var _world: GarageWorld
var _live: Live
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
var _equipment_changes: int = 0
## The part of their full speed that the fans of the equipment have, and their angle.
var _gear_level: float = 0.0
var _gear_angle: float = 0.0
var _blades: ArrayMesh


## What the room knows about one machine: its place, its fans, and its state.
class Unit:
	extends RefCounted
	var build: PcBuild
	var index: int = 0
	## The size of the body, the fans, and the small light, in the space of the PC.
	var body: Vector3 = Vector3(0.41, 0.46, 0.21)
	var fans: Array[Transform3D] = []
	var lamp: Vector3 = Vector3.ZERO
	var powered: bool = false
	## True when the room is dark and the fans do not turn.
	var dark: bool = false
	var load: float = 0.0
	## The garage shows heat with a red tag and a small mark, and never on the machine.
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
	_live = Live.new()
	_live.room = self
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still.live.add_child(_live)
	_over = Over.new()
	_over.room = self
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_over)
	for name: String in SPOT_NAMES:
		var area: GarageSpot = GarageSpot.new()
		area.tooltip_text = HINTS[name]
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
	for machine: Machine in state.machines:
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
	for index: int in _state.machines.size():
		var machine: Machine = _state.machines[index]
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
	for machine: Machine in _state.machines:
		_show_machine(machine)
	_clock.advance(0.0, _state.hour, _speed)
	_show_things()
	_world.set_machines(builds)
	_world.set_items(_equipment)
	_still.refresh()
	_show_light()
	_show_tags()
	_place_machines()


## Ends each move at once: a trip is over, and each machine has its last state.
func settle() -> void:
	_trip_left = 0.0
	_waiting.clear()
	if _state == null:
		return
	for machine: Machine in _state.machines:
		var unit: Unit = _units[machine.id]
		unit.powered = _is_on(machine)
		unit.dark = not _has_power
		unit.settle()
	_gear_level = 1.0 if _has_power and motion and not _equipment.is_empty() else 0.0
	_clock.advance(LightClock.HOLD, _state.hour, 0.0)
	_show_light(true)
	_live.queue_redraw()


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
	var is_moving: bool = false
	for unit: Unit in _units.values():
		unit.advance(delta, TRIP_SECONDS)
		is_moving = is_moving or unit.turns > 0.0
	var goal: float = 1.0 if _has_power and motion and not _equipment.is_empty() else 0.0
	_gear_level = move_toward(_gear_level, goal, delta / (START_SECONDS if goal > _gear_level else TRIP_SECONDS)) if motion else 0.0
	_gear_angle = fposmod(_gear_angle + _gear_level * TAU * delta, TAU * 1000.0)
	if ((is_moving or _gear_level > 0.0) and motion) or _still.is_live():
		_live.queue_redraw()
	if _clock.advance(delta, _state.hour, _speed):
		_show_light()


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
	_live.queue_redraw()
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


## The name and the job of a machine, as its tag shows them.
func tag_text(machine_id: int) -> PackedStringArray:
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


## True if the tag of a machine is red: the machine is hot.
func tag_is_red(machine_id: int) -> bool:
	var machine: Machine = _state.find_machine(machine_id)
	return machine != null and _is_on(machine) and _is_hot(machine)


## The place of one machine in the picture.
func machine_rect(machine_id: int) -> Rect2:
	var unit_now: Unit = _units[machine_id]
	return GarageLayout.pc_rect(unit_now.index, unit_now.body, size)


## The place of the tag of the machine at one place of the rack. It hangs below the shelf.
func tag_rect(index: int) -> Rect2:
	var place: Transform3D = GarageLayout.pc_place(index)
	var hook: Vector2 = GarageLayout.project(place.origin + Vector3(0.0, -0.07, GarageLayout.RACK.end.z - place.origin.z), size)
	var cell: float = (GarageLayout.project(place.origin + Vector3(0.25, 0.0, 0.0), size) - GarageLayout.project(place.origin - Vector3(0.25, 0.0, 0.0), size)).x
	var wide: float = maxf(minf(TAG.x, cell - 6.0), 8.0)
	return Rect2(roundf(hook.x - wide / 2.0), roundf(hook.y), wide, TAG.y)


## The place of the small heat mark above each hot machine.
func heat_marks() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for machine: Machine in _state.machines:
		if tag_is_red(machine.id) and _units.has(machine.id):
			var body: Rect2 = machine_rect(machine.id)
			var wide: float = minf(HEAT_MARK.x, body.size.x / 3.0)
			out.append(Rect2(body.position.x + body.size.x * 0.6 - wide / 2.0, body.position.y - HEAT_MARK.y, wide, HEAT_MARK.y))
	return out


## The number of machines that work, and so show a second light.
func lit_machines() -> int:
	var count: int = 0
	for machine: Machine in _state.machines:
		if _gives_light(machine):
			count += 1
	return count


## True while the screen of the work computer has power.
func screen_on() -> bool:
	return _has_power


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


## The places of the labels that tell the keys, in the room. No label covers a machine.
func label_areas() -> Dictionary[String, Rect2]:
	var out: Dictionary[String, Rect2] = {}
	var texts: Dictionary[String, String] = {"computer": "COMPUTER", "rack": "RACK", "workshop": "WORKSHOP"}
	for name: String in texts:
		var wide: float = 24.0 + Ink.width_of(ArtFonts.head(), texts[name], 13) + 14.0
		var area: Rect2 = GarageLayout.spot_rect(name, size)
		var at: Vector2 = Vector2(area.get_center().x - wide / 2.0, area.position.y - 24.0)
		if name == "rack":
			at = area.position + Vector2(10.0, 8.0)
		elif name == "computer":
			# The label is on the front of the desk, so that it is far from the breaker box.
			at.y = area.position.y + area.size.y * 0.62
		at.x = clampf(at.x, 6.0, maxf(size.x - wide - 6.0, 6.0))
		at.y = maxf(at.y, 6.0)
		out[name] = Rect2(at.round(), Vector2(wide, 20.0))
	var box: Rect2 = GarageLayout.spot_rect("breaker", size)
	var long: float = 130.0 if not _has_power else 62.0
	out["breaker"] = Rect2(Vector2(clampf(box.get_center().x - long / 2.0, 6.0, maxf(size.x - long - 6.0, 6.0)), box.end.y + 18.0).round(),
			Vector2(long, 22.0 if not _has_power else 18.0))
	return out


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
	area.tooltip_text = "Open %s in the rack" % machine.name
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
	# A machine that waits for its turn after a reset, or that plays its start, stays as it is.
	if not _waiting.has(machine.id) and unit_now.powered != is_on:
		unit_now.powered = is_on
		_live.queue_redraw()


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
	for machine: Machine in _state.machines:
		_units[machine.id].dark = false
		if machine.is_on:
			_waiting[machine.id] = RESET_FIRST + float(turn) * RESET_STEP
			turn += 1


# ------------------------------------------------------------------- the light and the layout

func _layout() -> void:
	_laid_size = size
	_still.position = Vector2.ZERO
	_still.size = size
	_live.size = size
	_over.size = size
	for name: String in SPOT_NAMES:
		var area: Rect2 = GarageLayout.spot_rect(name, size)
		_spots[name].position = area.position
		_spots[name].size = area.size
	if _state != null:
		_place_machines()
		_still.refresh()
	_over.queue_redraw()
	_live.queue_redraw()


## Gives the light of the hour and of the power to the picture. A trip shows at once.
func _show_light(at_once: bool = false) -> void:
	var hour: int = _clock.hour
	var key: String = "%d %s" % [hour, _has_power]
	if _state != null:
		for index: int in _state.machines.size():
			key += " %d" % index if _gives_light(_state.machines[index]) else ""
	if key == _light_key and not at_once:
		return
	# A trip or a reset shows at once. The light of the day changes in a soft way.
	var is_switch: bool = _shown_power != _has_power
	_shown_power = _has_power
	if key != _light_key:
		_light_changes += 1
	_light_key = key
	_still.set_mix(GarageLight.mix(float(hour), _has_power), GarageLight.exposure(float(hour)), at_once or is_switch)
	_over.queue_redraw()
	_live.queue_redraw()


## Keeps the desk items and the equipment of the player.
func _show_things() -> void:
	var desk: Array[String] = []
	var gear: Array[String] = []
	for id: String in _state.items:
		if DESK_ITEMS.has(id) and not desk.has(id):
			desk.append(id)
		if GarageLayout.EQUIPMENT.has(id) and not gear.has(id):
			gear.append(id)
	if desk != _desk_items:
		_desk_items = desk
		_desk_changes += 1
	if gear != _equipment:
		_equipment = gear
		_equipment_changes += 1
		_live.queue_redraw()


# ------------------------------------------------------------------- the moving things

## How much light the 2D things get now, from 0 to 1.
func _light_level() -> float:
	return clampf(_still.weight("power").r * 0.85 + _still.weight("day").r * 0.6 + _still.weight("dusk").r * 0.25 + 0.06, 0.0, 1.0)


## The place of a point of the room in the picture that shows now. With the still picture
## of the garage, the still view moves the 2D things itself for the sway and for a push.
func _see(point: Vector3) -> Vector2:
	if _still.is_flat():
		return GarageLayout.project(point, size)
	return GarageLayout.project_from(_still.eye(), _still.fov(), point, size)


## False for a point behind the camera or very near to it. Such a thing does not draw.
func _shows(point: Vector3) -> bool:
	if _still.is_flat():
		return true
	return -(_still.eye().affine_inverse() * point).z > 0.35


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
		if unit_now.powered:
			var at: Vector2 = _see(place * unit_now.lamp)
			var color: Color = Tone.SPOT if unit_now.load >= 0.4 else Color(0.3, 1.0, 0.45)
			item.draw_circle(at, 3.2, Color(color.r, color.g, color.b, 0.25))
			item.draw_circle(at, 1.3, color)
	for id: String in _equipment:
		var fans: Array[Transform3D] = GarageLayout.equipment_fans(id)
		for index: int in fans.size():
			if not _shows(fans[index].origin):
				continue
			var angle: float = _gear_angle * GEAR_TURNS.get(id, 1.0) + float(index) * 0.9
			item.draw_mesh(_blades, null, _disc(fans[index]) * Transform2D(angle, Vector2.ZERO), blade)
	if _has_power:
		# At the computer, the glass is empty: the system itself shows there.
		if _still.shown_place() != "computer" or _still.live_alpha() > 0.0:
			_paint_screen(item)
	else:
		# After a trip, one small red light shows the way to the breaker.
		var box: AABB = GarageLayout.BREAKER
		var lamp: Vector2 = _see(box.position + box.size * Vector3(0.8, 0.86, 1.0))
		item.draw_circle(lamp, 5.0, Color(Tone.RED.r, Tone.RED.g, Tone.RED.b, 0.3))
		item.draw_circle(lamp, 2.4, Tone.RED)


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


## Draws a rectangle of the screen, from 0 to 1, on the four corners of the glass.
func _on_glass(item: CanvasItem, corners: PackedVector2Array, part: Rect2, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	for uv: Vector2 in [part.position, Vector2(part.end.x, part.position.y), part.end, Vector2(part.position.x, part.end.y)]:
		var top: Vector2 = corners[0].lerp(corners[1], uv.x)
		var low: Vector2 = corners[3].lerp(corners[2], uv.x)
		points.append(top.lerp(low, uv.y))
	item.draw_colored_polygon(points, color)


# ------------------------------------------------------------------- the tags and the keys

## Draws the tags again only if a name, a job, or the power changed.
func _show_tags() -> void:
	var key: String = str(_has_power)
	for machine: Machine in _state.machines:
		key += "|" + "/".join(tag_text(machine.id)) + str(tag_is_red(machine.id))
	if key != _tags_key:
		_tags_key = key
		_over.queue_redraw()


func paint_over(ink: Ink) -> void:
	if _state != null:
		for index: int in _state.machines.size():
			_paint_tag(ink, index)
		# Hot air above a hot machine: three short red lines.
		for mark: Rect2 in heat_marks():
			for line: int in 3:
				var x: float = mark.position.x + mark.size.x * (0.2 + 0.3 * float(line))
				ink.edge(PackedVector2Array([
					Vector2(x - 1.5, mark.end.y - 1.0), Vector2(x + 1.5, mark.end.y - mark.size.y * 0.5),
					Vector2(x - 1.5, mark.position.y),
				]), Tone.RED, 1.6, false)
	var labels: Dictionary[String, Rect2] = label_areas()
	if _has_power:
		_invite(ink, labels["computer"].position, "Q", "COMPUTER", _spots["computer"].is_pointed)
		_invite(ink, labels["rack"].position, "E", "RACK", _spots["rack"].is_pointed)
		_invite(ink, labels["workshop"].position, "W", "WORKSHOP", _spots["workshop"].is_pointed)
		_tape(ink, labels["breaker"], "BREAKER", 12, _spots["breaker"].is_pointed)
	else:
		# The one thing to do now has the spot color.
		_tape(ink, labels["breaker"], "RESET THE BREAKER", 14, true)
	for name: String in SPOT_NAMES:
		if _spots[name].is_pointed:
			_brackets(ink, Rect2(_spots[name].position, _spots[name].size))
	for id: int in _machine_spots:
		if _machine_spots[id].is_pointed:
			_brackets(ink, Rect2(_machine_spots[id].position, _machine_spots[id].size).grow(1.0))


## The tag of one machine on the front of the shelf: its name on tape, and its job on a slip.
func _paint_tag(ink: Ink, index: int) -> void:
	var machine: Machine = _state.machines[index]
	var tag: Rect2 = tag_rect(index)
	var texts: PackedStringArray = tag_text(machine.id)
	var title: String = texts[0].to_upper()
	var wide: float = minf(Ink.width_of(ArtFonts.head(), title, 12) + 14.0, tag.size.x - 4.0)
	var tape: Rect2 = Rect2(tag.position + Vector2(2.0, 1.0), Vector2(wide, 15.0))
	ink.tilt(tape.get_center(), [-1.5, 0.8, -0.6, 1.0, -0.9, 0.5, -1.1, 0.7][index % 8])
	Metal.label_tape(ink, tape, title, 12, Tone.NIGHT_2)
	ink.upright()
	var slip: Rect2 = Rect2(tag.position + Vector2(2.0, 19.0), Vector2(tag.size.x - 6.0, 17.0))
	var paper: Color = Tone.BONE
	if tag_is_red(machine.id):
		# Red is a warning: this machine is hot.
		paper = Tone.RED
	elif not _is_on(machine):
		paper = Metal.KEY_SIDE
	ink.box(slip, paper)
	ink.text(ArtFonts.typed_bold(), slip.position + Vector2(5.0, 12.5), texts[1].to_upper(), 11, Tone.NIGHT_0)


## A key and a strip of tape: this thing opens with this key.
func _invite(ink: Ink, at: Vector2, key: String, text: String, is_pointed: bool) -> void:
	var face: Rect2 = Metal.key(ink, Rect2(at, Vector2(20.0, 19.0)), false, is_pointed)
	ink.text_center(ArtFonts.typed_bold(), Vector2(face.get_center().x, face.position.y + 14.5), key, 13, Tone.NIGHT_0)
	_tape(ink, Rect2(at + Vector2(24.0, 1.0), Vector2(Ink.width_of(ArtFonts.head(), text, 13) + 14.0, 19.0)), text, 13,
			is_pointed)


## A strip of label tape. It has the spot color while the pointer is on its thing.
func _tape(ink: Ink, rect: Rect2, text: String, size_px: int, is_strong: bool) -> void:
	ink.tilt(rect.position, -1.5)
	Metal.label_tape(ink, rect, text, size_px, Tone.SPOT if is_strong else Tone.NIGHT_0)
	ink.upright()


func _brackets(ink: Ink, area: Rect2) -> void:
	var arm: float = 12.0
	for corner: Vector2 in [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0)]:
		var at: Vector2 = area.position + area.size * corner
		var way: Vector2 = Vector2(1.0, 1.0) - corner * 2.0
		ink.box(Rect2(minf(at.x, at.x + way.x * arm), at.y - 1.5, arm, 3.0), Tone.SPOT)
		ink.box(Rect2(at.x - 1.5, minf(at.y, at.y + way.y * arm), 3.0, arm), Tone.SPOT)
