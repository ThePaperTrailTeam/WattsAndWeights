class_name OfficeRoom
extends StillRoom
## The office as a 3D room. A still view shows the room in pictures, as `GarageRoom` does. This room gives
## the world the state of the game, and it mixes the light of the hour. It has no click areas:
## `OfficeScene` has them.

var _state: GameState
var _still: StillView
var _world: OfficeWorld
var _live: Live
var _clock: LightClock = LightClock.new()
var _speed: float = 1.0
var _light_hour: int = -1
var _seconds: float = 0.0


## The things that draw in 2D above the pictures.
class Live:
	extends Control
	var room: OfficeRoom

	func _draw() -> void:
		room.paint_live(self)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still = StillView.new()
	_still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_still)
	_world = OfficeWorld.new()
	_still.set_world(_world)
	_live = Live.new()
	_live.room = self
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_still.live.add_child(_live)
	_show_light(true)


func _notification(what: int) -> void:
	# The world is not in the tree before the first picture.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_world) and not _world.is_inside_tree():
		_world.free()


func _process(delta: float) -> void:
	advance(delta)


## What the room shows for a game with an office.
static func state_of(game: GameState) -> OfficeWorld.State:
	var out: OfficeWorld.State = OfficeWorld.State.new()
	var site: Site = game.find_site(Site.OFFICE)
	if site == null:
		return out
	var pcs: Array[Machine] = game.machines_in(Site.OFFICE)
	out.is_first_day = pcs.is_empty()
	out.has_dentist_chair = site.racks.size() < 2
	for index: int in Staff.JOBS.size():
		if game.person(Staff.JOBS[index]) != null:
			out.desks[index] = OfficeWorld.Desk.USED
		elif not out.is_first_day:
			out.desks[index] = OfficeWorld.Desk.FREE
	out.breaker_on = site.breaker_on
	out.is_power_cut = site.is_cut()
	for rack: Site.Rack in site.racks:
		var shown: OfficeWorld.RackState = OfficeWorld.RackState.new()
		shown.breaker_on = rack.breaker_on
		shown.has_cooling = rack.has_cooling
		shown.has_ups = rack.has_ups
		shown.ups_charge = rack.ups_wh / Site.UPS_WH
		shown.switch_level = maxi(Site.SWITCH_SPEEDS.find(site.switch_gb), 0)
		out.racks.append(shown)
	for machine: Machine in pcs:
		var box: Array[Part] = machine.build.parts_in("case")
		if machine.rack < 1 or machine.rack > out.racks.size() or box.is_empty():
			continue
		out.racks[machine.rack - 1].pcs[machine.slot - 1] = OfficeWorld.RackPc.new(machine.id, machine.name, box[0], light_of(machine))
	return out


## The light of a PC, while its rack has power.
static func light_of(machine: Machine) -> RackModel.Light:
	if not machine.dead_part.is_empty():
		return RackModel.Light.BAD
	return RackModel.Light.GOOD if machine.is_on else RackModel.Light.OFF


func still() -> StillView:
	return _still


func world() -> OfficeWorld:
	return _world


func bind(state: GameState) -> void:
	_state = state
	refresh()
	settle()


func refresh() -> void:
	if _state == null:
		return
	_world.set_state(state_of(_state))
	_still.refresh()
	_redraw_live()


func settle() -> void:
	if _state != null:
		_clock.hour = posmod(_state.hour, 24)
	_show_light(true)


func repaint() -> void:
	_redraw_live()


func set_clock_speed(speed: float) -> void:
	_speed = speed


## Moves the light by some seconds.
func advance(delta: float) -> void:
	_seconds += delta
	if _state != null and _clock.advance(delta, _state.hour, _speed):
		_show_light()
	if (is_waiting and motion) or _still.is_live():
		_redraw_live()


## The hour that the light shows.
func light_hour() -> int:
	return _light_hour


## True if the monitor shows that a message waits.
func shows_letter() -> bool:
	return is_waiting and not has_system and _state != null and has_power()


## True if the cables of the room have power.
func has_power() -> bool:
	return _state != null and _state.has_light(Site.OFFICE)


func lamp_power() -> float:
	return 1.0 if has_power() else 0.0


func _show_light(at_once: bool = false) -> void:
	_light_hour = _clock.hour
	_still.set_mix(OfficeWorld.mix(float(_light_hour)), GarageLight.exposure(float(_light_hour)), at_once)
	_redraw_live()


func _redraw_live() -> void:
	_live.queue_redraw()


## The world draws the picture of the monitor. Only the letter is above it.
func paint_live(item: CanvasItem) -> void:
	if not shows_letter():
		return
	var eye: Transform3D = _still.eye()
	var corners: PackedVector2Array = PackedVector2Array()
	for corner: Vector3 in OfficeLayout.glass_corners():
		if not GarageLayout.in_view(eye, _still.fov(), size.x / maxf(size.y, 1.0), corner):
			return
		corners.append(GarageLayout.project_from(eye, _still.fov(), corner, size))
	GlassInk.letter(item, corners, 0.45 + 0.55 * GarageRoom.rhythm("wait", _seconds, not motion))
