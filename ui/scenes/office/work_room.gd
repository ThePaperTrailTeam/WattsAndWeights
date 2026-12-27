@abstract
class_name WorkRoom
extends StillRoom
## A room of the company as a 3D room: the office, or the hall. A still view shows the room in pictures, as
## `GarageRoom` does. This class mixes the light of the hour, and its child gives the world the state of the
## game. The room has no click areas: its scene has them.

var _state: GameState
var _still: StillView
var _world: RoomWorld
var _live: Live
var _clock: LightClock = LightClock.new()
var _speed: float = 1.0
var _light_hour: int = -1
var _seconds: float = 0.0


## The things that draw in 2D above the pictures.
class Live:
	extends Control
	var room: WorkRoom

	func _draw() -> void:
		room.paint_live(self)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still = StillView.new()
	_still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_still)
	_world = _make_world()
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


## A new world of this room.
@abstract func _make_world() -> RoomWorld


## Gives the world the state of the game.
@abstract func _show_state() -> void


## The place of the company that the room shows: a name of `Site`.
@abstract func _site_id() -> String


## The corners of the glass of its monitor.
@abstract func _glass_corners() -> PackedVector3Array


func still() -> StillView:
	return _still


func world() -> RoomWorld:
	return _world


func bind(state: GameState) -> void:
	_state = state
	refresh()
	settle()


func refresh() -> void:
	if _state == null:
		return
	_show_state()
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
	return _state != null and _state.has_light(_site_id())


func lamp_power() -> float:
	return 1.0 if has_power() else 0.0


func _show_light(at_once: bool = false) -> void:
	_light_hour = _clock.hour
	_still.set_mix(RoomWorld.mix(float(_light_hour)), GarageLight.exposure(float(_light_hour)), at_once)
	_redraw_live()


func _redraw_live() -> void:
	_live.queue_redraw()


## The world draws the picture of the monitor. Only the letter is above it.
func paint_live(item: CanvasItem) -> void:
	if not shows_letter():
		return
	var eye: Transform3D = _still.eye()
	var corners: PackedVector2Array = PackedVector2Array()
	for corner: Vector3 in _glass_corners():
		if not GarageLayout.in_view(eye, _still.fov(), size.x / maxf(size.y, 1.0), corner):
			return
		corners.append(GarageLayout.project_from(eye, _still.fov(), corner, size))
	GlassInk.letter(item, corners, 0.45 + 0.55 * GarageRoom.rhythm("wait", _seconds, not motion))
