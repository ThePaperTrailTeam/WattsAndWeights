class_name GarageRoom
extends Control
## The garage in the art style of version 0.2: a dark room in flat inks. The light is a
## set of hard shapes, and it changes with the hour. The machines are `MachineArt` with
## their real states. The computer, the rack, each machine, the workshop bench, and the
## breaker panel react to the pointer.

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
## The load of a machine for each job: idle, train, serve.
const LOADS: Array[float] = [0.06, 0.8, 0.5]
## The largest scale of a machine in the garage, in pixels for each millimeter.
const SCALE: float = 0.25
## The size of the heat mark above a hot machine.
const HEAT_MARK: Vector2 = Vector2(20.0, 8.0)
const SPOT_NAMES: Array[String] = ["computer", "rack", "workshop", "breaker"]
const HINTS: Dictionary[String, String] = {
	"computer": "Open the work computer (Q)", "rack": "Open the rack (E)",
	"workshop": "Open the workshop (W)", "breaker": "The breaker panel",
}

var _state: GameState
var _base: GarageArt
var _mask: GarageMask
var _lit: GarageArt
var _holder: Control
var _over: Over
var _spots: Dictionary[String, GarageSpot] = {}
var _arts: Dictionary[int, MachineArt] = {}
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
## The desk items that the room shows, and the number of times that they changed.
var _desk_items: Array[String] = []
var _desk_changes: int = 0


## The tags, the keys, and the strips of tape. They lie above the light.
class Over:
	extends Control
	var room: GarageRoom

	func _draw() -> void:
		room.paint_over(Ink.new(self))


func _init() -> void:
	_base = GarageArt.new()
	add_child(_base)
	_mask = GarageMask.new()
	add_child(_mask)
	_lit = GarageArt.new()
	_mask.add_child(_lit)
	_holder = Control.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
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
	_show_light()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _process(delta: float) -> void:
	advance(delta)


# ------------------------------------------------------------------- what the scene calls

## Shows a game. Each machine of this game is on at once, with no start.
func bind(state: GameState) -> void:
	_state = state
	for id: int in _arts.keys():
		_remove(id)
	_known.clear()
	_waiting.clear()
	_trip_left = 0.0
	_has_power = state.breaker_on
	for machine: Machine in state.machines:
		_known[machine.id] = true
	refresh()
	settle()


## Shows the state again: the machines, their jobs, and the power.
func refresh() -> void:
	if _state == null:
		return
	var ids: Dictionary[int, bool] = {}
	for index: int in _state.machines.size():
		var machine: Machine = _state.machines[index]
		ids[machine.id] = true
		if not _arts.has(machine.id):
			_add(machine)
		elif _arts[machine.id].build != machine.build:
			_arts[machine.id].build = machine.build
		_place(machine.id, index)
	for id: int in _arts.keys():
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
	_show_light()
	_show_tags()
	_show_desk()


## Ends each move at once: a trip is over, and each machine has its last state.
func settle() -> void:
	_trip_left = 0.0
	_waiting.clear()
	if _state == null:
		return
	for machine: Machine in _state.machines:
		var art: MachineArt = _arts[machine.id]
		art.powered = _is_on(machine)
		art.dark = not _has_power
		for part: PartArt in art.arts():
			part.settle()
	_clock.advance(LightClock.HOLD, _state.hour, 0.0)
	_show_light()


func set_clock_speed(speed: float) -> void:
	_speed = speed


## Moves the trip, the reset, and the light by some seconds.
func advance(delta: float) -> void:
	if _state == null:
		return
	if _trip_left > 0.0:
		_trip_left = maxf(_trip_left - delta, 0.0)
		if _trip_left == 0.0 and not _has_power:
			for art: MachineArt in _arts.values():
				art.dark = true
	for id: int in _waiting.keys():
		_waiting[id] -= delta
		if _waiting[id] <= 0.0:
			_waiting.erase(id)
			var machine: Machine = _state.find_machine(id)
			if machine != null and _arts.has(id):
				_arts[id].powered = _is_on(machine)
				_show_light()
	if _clock.advance(delta, _state.hour, _speed):
		_show_light()


func machine_art(machine_id: int) -> MachineArt:
	return _arts.get(machine_id)


func spot(name: String) -> GarageSpot:
	return _spots[name]


func machine_spot(machine_id: int) -> GarageSpot:
	return _machine_spots.get(machine_id)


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
	return PackedStringArray([machine.name, job])


## True if the tag of a machine is red: the machine is hot.
func tag_is_red(machine_id: int) -> bool:
	var machine: Machine = _state.find_machine(machine_id)
	return machine != null and _is_on(machine) and _is_hot(machine)


## The place of the small heat mark above each hot machine.
func heat_marks() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for machine: Machine in _state.machines:
		if tag_is_red(machine.id) and _arts.has(machine.id):
			var art: MachineArt = _arts[machine.id]
			var wide: float = minf(HEAT_MARK.x, art.size.x / 3.0)
			out.append(Rect2(art.position.x + art.size.x * 0.72 - wide / 2.0, art.position.y - HEAT_MARK.y, wide, HEAT_MARK.y))
	return out


## The number of machines that put light on the wall.
func lit_machines() -> int:
	var count: int = 0
	for machine: Machine in _state.machines:
		if _gives_light(machine):
			count += 1
	return count


## True while the screen of the work computer has power.
func screen_on() -> bool:
	return _has_power


## True after a trip: the lamp is off.
func is_dark() -> bool:
	return not _has_power


## The number of times that the light of the room changed. A test reads it.
func light_changes() -> int:
	return _light_changes


## The desk items that the room shows, in the order of the purchases.
func desk_items() -> Array[String]:
	return _desk_items.duplicate()


## The number of times that the room drew the desk again for a change of its items.
func desk_changes() -> int:
	return _desk_changes


## The hour that the light shows now.
func shown_hour() -> int:
	return _clock.hour


## The guide says how to build a PC, so the room has no sign for it.
func shows_bench_hint() -> bool:
	return false


# ------------------------------------------------------------------- the machines

func _is_on(machine: Machine) -> bool:
	return _has_power and machine.is_on


func _is_hot(machine: Machine) -> bool:
	return machine.temperature(_state.temperature()) >= RoomPower.HOT_C


func _gives_light(machine: Machine) -> bool:
	return _is_on(machine) and machine.job != Machine.Job.IDLE and _arts.has(machine.id) \
			and _arts[machine.id].powered


func _add(machine: Machine) -> void:
	var art: MachineArt = MachineArt.new()
	var cases: Array[Part] = machine.build.parts_in("case")
	var room: Vector2 = GaragePlan.CELL - Vector2(10.0, 4.0)
	var scale: float = SCALE
	if not cases.is_empty():
		var real: Vector2 = PartSizes.size_mm(cases[0], PartArt.View.FREE)
		scale = minf(SCALE, minf(room.x / real.x, room.y / real.y))
	art.px_per_mm = scale
	art.build = machine.build
	art.dark = not _has_power
	_holder.add_child(art)
	_arts[machine.id] = art
	var area: GarageSpot = GarageSpot.new()
	area.tooltip_text = "Open %s in the rack" % machine.name
	area.pressed.connect(func() -> void: machine_selected.emit(machine.id))
	area.pointed.connect(func(_is_on_now: bool) -> void: _over.queue_redraw())
	add_child(area)
	_machine_spots[machine.id] = area
	# A machine that the room did not show before plays its start.
	if not _known.has(machine.id):
		_known[machine.id] = true
		if _is_on(machine):
			art.start()
	else:
		art.powered = _is_on(machine)


func _remove(id: int) -> void:
	_holder.remove_child(_arts[id])
	_arts[id].free()
	_arts.erase(id)
	remove_child(_machine_spots[id])
	_machine_spots[id].free()
	_machine_spots.erase(id)
	_waiting.erase(id)


## Puts the picture and the click area of a machine on its place in the rack.
func _place(id: int, index: int) -> void:
	var origin: Vector2 = GaragePlan.origin(size)
	var cell: Rect2 = GaragePlan.place(index)
	var art: MachineArt = _arts[id]
	art.position = (origin + Vector2(cell.get_center().x - art.size.x / 2.0, cell.end.y - art.size.y)).round()
	var tag: Rect2 = GaragePlan.tag(index)
	_machine_spots[id].position = origin + cell.position
	_machine_spots[id].size = Vector2(cell.size.x, tag.end.y - cell.position.y)


func _show_machine(machine: Machine) -> void:
	var art: MachineArt = _arts[machine.id]
	var is_on: bool = _is_on(machine)
	art.load = LOADS[machine.job] if is_on else 0.0
	# The garage shows heat with a red tag and one small mark, and not with a red frame.
	# Four hot machines must not be louder than a breaker trip.
	art.hot = false
	# A machine that waits for its turn after a reset, or that plays its start, stays as it is.
	if not _waiting.has(machine.id) and art.powered != is_on:
		art.powered = is_on


## The breaker tripped: all lights go out at once, and the fans turn down.
func _trip() -> void:
	_waiting.clear()
	_trip_left = TRIP_SECONDS
	for art: MachineArt in _arts.values():
		if art.powered:
			art.stop()


## The breaker is on again: the machines come on one after the other.
func _reset() -> void:
	_trip_left = 0.0
	var turn: int = 0
	for machine: Machine in _state.machines:
		_arts[machine.id].dark = false
		if machine.is_on:
			_waiting[machine.id] = RESET_FIRST + float(turn) * RESET_STEP
			turn += 1


# ------------------------------------------------------------------- the light and the layout

func _layout() -> void:
	var origin: Vector2 = GaragePlan.origin(size)
	var spare: Vector3 = Vector3(origin.x, maxf(size.x - origin.x - GaragePlan.BLOCK.x, 0.0), origin.y + GameScene.TOP)
	for art: GarageArt in [_base, _lit]:
		art.size = GaragePlan.BLOCK
		art.spare = spare
		art.queue_redraw()
	_base.position = origin
	_mask.position = origin
	_mask.size = GaragePlan.BLOCK
	_holder.size = size
	_over.size = size
	var places: Dictionary[String, Rect2] = {
		"computer": GaragePlan.COMPUTER, "rack": GaragePlan.RACK, "workshop": GaragePlan.WORKSHOP,
		"breaker": GaragePlan.BREAKER_SPOT,
	}
	for name: String in places:
		_spots[name].position = origin + places[name].position
		_spots[name].size = places[name].size
	if _state != null:
		for index: int in _state.machines.size():
			if _arts.has(_state.machines[index].id):
				_place(_state.machines[index].id, index)
	_over.queue_redraw()


## Gives the hour and the power to the two pictures of the room, and makes the shapes of
## the light: the lamp, the sun, the small lamp of the workshop, and each machine at work.
func _show_light() -> void:
	var hour: int = _clock.hour
	var key: String = "%d %s" % [hour, _has_power]
	if _state != null:
		for index: int in _state.machines.size():
			key += " %d" % index if _gives_light(_state.machines[index]) else ""
	if key == _light_key:
		return
	_light_key = key
	_light_changes += 1
	var shapes: Array[PackedVector2Array] = []
	if _has_power:
		if GaragePlan.has_lamp_cone(hour):
			shapes.append(GaragePlan.lamp_cone())
			shapes.append(GaragePlan.bench_cone())
		if not GaragePlan.sun_beam(hour).is_empty():
			shapes.append(GaragePlan.sun_beam(hour))
	else:
		# After a trip, the only light is the moon or the sun, and the small light of the panel.
		shapes.append(GaragePlan.panel_light())
		shapes.append(GaragePlan.moon_patch() if GaragePlan.sun_beam(hour).is_empty() else GaragePlan.sun_beam(hour))
	var halos: Array[PackedVector2Array] = []
	var colors: Array[Color] = []
	if _state != null:
		for index: int in _state.machines.size():
			if _gives_light(_state.machines[index]):
				halos.append(GaragePlan.halo(GaragePlan.place(index)))
				colors.append(GarageTone.halo(hour))
	_base.tone = GarageTone.base(hour if _has_power else 0)
	_lit.tone = GarageTone.lit(hour)
	_base.halos = halos
	_base.halo_colors = colors
	for art: GarageArt in [_base, _lit]:
		art.power = _has_power
		art.hour = hour
		art.sky = GaragePlan.sky(hour)
		art.sun = GaragePlan.sun(hour)
		art.is_night = GaragePlan.phase(hour) == GaragePlan.Phase.NIGHT
		art.queue_redraw()
	_mask.shapes = shapes
	_over.queue_redraw()


## Gives the desk items of the player to the two pictures of the room. The pictures draw
## again only after a change of these items.
func _show_desk() -> void:
	var owned: Array[String] = []
	for id: String in _state.items:
		if GarageArt.DESK_ITEMS.has(id) and not owned.has(id):
			owned.append(id)
	if owned == _desk_items:
		return
	_desk_items = owned
	_desk_changes += 1
	for art: GarageArt in [_base, _lit]:
		art.items = owned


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
	var origin: Vector2 = GaragePlan.origin(size)
	if _state != null:
		for index: int in _state.machines.size():
			_paint_tag(ink, origin, index)
	# Hot air above a hot machine: three short red lines.
	for mark: Rect2 in heat_marks():
		for line: int in 3:
			var x: float = mark.position.x + mark.size.x * (0.2 + 0.3 * float(line))
			ink.edge(PackedVector2Array([
				Vector2(x - 1.5, mark.end.y - 1.0), Vector2(x + 1.5, mark.end.y - mark.size.y * 0.5),
				Vector2(x - 1.5, mark.position.y),
			]), Tone.RED, 1.6, false)
	if _has_power:
		_invite(ink, origin + Vector2(250.0, 338.0), "Q", "COMPUTER", _spots["computer"].is_pointed)
		_invite(ink, origin + Vector2(520.0, 180.0), "E", "RACK", _spots["rack"].is_pointed)
		_invite(ink, origin + Vector2(946.0, 340.0), "W", "WORKSHOP", _spots["workshop"].is_pointed)
		_tape(ink, Rect2(origin + Vector2(64.0, 318.0), Vector2(62.0, 18.0)), "BREAKER", 12, _spots["breaker"].is_pointed)
	else:
		# The one thing to do now has the spot color.
		_tape(ink, Rect2(origin + Vector2(66.0, 314.0), Vector2(130.0, 22.0)), "RESET THE BREAKER", 14, true)
	for name: String in SPOT_NAMES:
		if _spots[name].is_pointed:
			_brackets(ink, Rect2(_spots[name].position, _spots[name].size))
	for id: int in _machine_spots:
		if _machine_spots[id].is_pointed:
			_brackets(ink, Rect2(_machine_spots[id].position, _machine_spots[id].size).grow(1.0))


## The tag of one machine on the front of the shelf: its name on tape, and its job on a slip.
func _paint_tag(ink: Ink, origin: Vector2, index: int) -> void:
	var machine: Machine = _state.machines[index]
	var tag: Rect2 = GaragePlan.tag(index)
	tag.position += origin
	var texts: PackedStringArray = tag_text(machine.id)
	var name: String = texts[0].to_upper()
	var wide: float = minf(Ink.width_of(ArtFonts.head(), name, 12) + 14.0, tag.size.x - 4.0)
	var tape: Rect2 = Rect2(tag.position + Vector2(2.0, 1.0), Vector2(wide, 15.0))
	ink.tilt(tape.get_center(), [-1.5, 0.8, -0.6, 1.0, -0.9, 0.5, -1.1, 0.7][index % 8])
	Metal.label_tape(ink, tape, name, 12, Tone.NIGHT_2)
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
