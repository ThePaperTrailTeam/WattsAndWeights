class_name WorldStage
extends Control
## The room of the game, as a person in it sees it. The player stands in the garage and
## goes to a place: the computer on the left, the rack straight ahead, or the workshop on
## the right. The stage shows the room, moves the view to a place, and tells what the
## player clicks. It opens no scene itself.
##
## Each move is a real turn of the camera: the world draws in each frame at half the
## size, and the still picture of the goal comes with a short fade. The workshop and the
## rack have their own things: `bench` and `shelf`.
##
## The place `door` is the outside of the garage at night, in front of the closed roll-up
## door. The sheet with the choices of the main menu is on the door.

## The view is at this place now. It comes at the end of each move, also of a move at once.
signal arrived(place: String)
## The player clicked a thing: `computer`, `rack`, `workshop`, `rack/12` (a machine), or
## `breaker`. The stage resets the breaker itself.
signal thing_pressed(path: String)
## The player clicked the paper of the sticky note, or its small cross.
signal note_pressed
signal note_hidden

const PLACES: Array[String] = ["garage", "computer", "rack", "workshop", "door"]
## The seconds of a turn of the camera, and of the fades at its start and its end.
const TURN_SECONDS: float = 0.48
const FADE_SECONDS: float = 0.1
const FADE_IN_SECONDS: float = 0.06

## The longest time that the last picture of the camera stays while the still pictures
## of a new place come.
const WAIT_SECONDS: float = 2.0

enum Move { NONE, TURN, WAIT, FADE, CUT }

## The place where the player is. During a move, it is the goal of the move.
var place: String = "garage"
## The room that the stage shows.
var room: GarageRoom
## True while a message waits for the player on the computer. Then a small light on the
## monitor pulses slowly, and a letter shows on its screen.
var is_waiting: bool = false:
	set(value):
		is_waiting = value
		if room != null:
			room.is_waiting = value

## The workshop and the rack of the stage. Each one gives the areas of its things on the
## screen, at its place.
var bench: WorldBench
var shelf: WorldShelf
## The ink of the papers on the door, and the choices of the main menu.
var door_sheet: DoorSheet
## False while a page of the menu is above the door: then the sheet takes no key and no click.
var door_choices_on: bool = true:
	set(value):
		door_choices_on = value
		_show_door_things()

var _state: GameState
var _move: Move = Move.NONE
var _time: float = 0.0
var _eye_from: Transform3D
var _eye_to: Transform3D
var _eye_now: Transform3D
var _fov_from: float = GarageLayout.FOV
var _fov_to: float = GarageLayout.FOV
var _fov_now: float = GarageLayout.FOV
var _sway_from: float = 1.0
## True in the first frame of a turn. The world draws its first picture for the camera in
## that frame, and this picture can be slow. So the camera starts one frame later, and the
## slow frame has no motion in it.
var _is_first_frame: bool = false
## The light below the door, from the last save.
var _door_level: float = WorldDoor.LEVEL_NO_SAVE


func _init() -> void:
	room = GarageRoom.new()
	room.computer_selected.connect(func() -> void: thing_pressed.emit("computer"))
	room.rack_selected.connect(func() -> void: thing_pressed.emit("rack"))
	room.bench_selected.connect(func() -> void: thing_pressed.emit("workshop"))
	room.machine_selected.connect(func(id: int) -> void: thing_pressed.emit("rack/%d" % id))
	room.breaker_selected.connect(_on_breaker)
	room.note_pressed.connect(func() -> void: note_pressed.emit())
	room.note_hidden.connect(func() -> void: note_hidden.emit())
	add_child(room)
	bench = WorldBench.new()
	add_child(bench)
	shelf = WorldShelf.new()
	shelf.near_changed.connect(_on_near)
	add_child(shelf)
	bench.visible = false
	door_sheet = DoorSheet.new()
	door_sheet.room = room
	door_sheet.visible = false
	# The sheet is above the 2D things of the room.
	room.still().add_child(door_sheet)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and room != null:
		fit()


func _process(delta: float) -> void:
	advance(delta)


## Gives the room the size of the stage. The engine tells nothing about a size that came
## before the stage is in the tree, so the owner of the stage also calls this.
func fit() -> void:
	room.position = Vector2.ZERO
	room.size = size
	bench.position = Vector2.ZERO
	bench.size = size
	shelf.position = Vector2.ZERO
	shelf.size = size
	door_sheet.position = Vector2.ZERO
	door_sheet.size = size
	if _move == Move.NONE:
		_show_place()
		_show_door_things()


## Shows a game, a new one or one from a save.
func bind(state: GameState) -> void:
	_state = state
	fit()
	room.bind(state)
	shelf.bind(state)


## Shows the state again.
func refresh() -> void:
	room.refresh()


## Goes to a place of `PLACES`. A call during a move changes the goal at once. With
## `at_once`, or with the setting for less motion, there is no move. A name that is not a
## place does nothing. A change to the door or from it has no move.
func go_to(new_place: String, at_once: bool = false) -> void:
	if not PLACES.has(new_place):
		return
	if new_place == place and _move == Move.NONE:
		arrived.emit(place)
		return
	var uses_door: bool = (new_place == "door") != (place == "door")
	place = new_place
	if at_once or uses_door or not room.motion:
		_finish()
		return
	_turn()


## True while the view moves to `place`.
func is_moving() -> bool:
	return _move != Move.NONE


## Gives the door the last save: the light below the door grows with the number of PCs
## in it. With no save, the light is weak.
func set_door_save(has_save: bool, pc_count: int) -> void:
	_door_level = WorldDoor.light_level(has_save, pc_count)
	if room.door_part() > 0.0:
		room.set_door_light(room.door_part(), _door_level)


## The strength of the light below the door, from 0 to 1.
func door_level() -> float:
	return _door_level


## The still pictures that `place` shows: its own, or those of the near PC of the rack.
func view_name() -> String:
	return "near" if place == "rack" and shelf.near_id() != 0 else place


## Starts a real turn of the camera, from the view that shows now to the view of `place`.
func _turn() -> void:
	var still: StillView = room.still()
	room.set_active(false)
	room.set_note_active(false)
	var is_turning: bool = _move == Move.TURN or _move == Move.WAIT or _move == Move.FADE
	_eye_from = _eye_now if is_turning else still.eye()
	_fov_from = _fov_now if is_turning else still.fov()
	_use_near()
	_eye_to = room.world().view_eye(view_name())
	_fov_to = room.world().view_fov(view_name())
	_eye_now = _eye_from
	_fov_now = _fov_from
	_time = 0.0
	_is_first_frame = not is_turning
	_move = Move.TURN
	still.set_eye(_eye_now, _fov_now)
	still.set_live(true)


## Shows the things of the door as the still picture on the screen needs them.
func _show_door_things() -> void:
	if door_sheet == null:
		return
	var is_at_door: bool = room.still().shown_place() == "door"
	door_sheet.visible = is_at_door
	door_sheet.active = is_at_door and door_choices_on and _move == Move.NONE
	# A new light shows at once, so the stage gives the light only when the place changes.
	var part: float = 1.0 if is_at_door else 0.0
	if room.door_part() != part:
		room.set_door_light(part, _door_level)
	if is_at_door:
		room.set_window(Rect2())
	else:
		room.show_all()
	door_sheet.repaint()


## Tells the world which PC the near view shows.
func _use_near() -> void:
	room.world().near_index = shelf.place_of(shelf.near_id()) if place == "rack" else -1


## Moves the view by some seconds.
func advance(delta: float) -> void:
	if _move == Move.NONE:
		return
	var still: StillView = room.still()
	if _move == Move.TURN and _is_first_frame:
		_is_first_frame = false
		return
	_time += delta
	match _move:
		Move.TURN:
			var part: float = clampf(_time / TURN_SECONDS, 0.0, 1.0)
			var eased: float = smoothstep(0.0, 1.0, part)
			_eye_now = Transform3D(Basis(_eye_from.basis.get_rotation_quaternion().slerp(_eye_to.basis.get_rotation_quaternion(), eased)),
					_eye_from.origin.lerp(_eye_to.origin, eased))
			_fov_now = lerpf(_fov_from, _fov_to, eased)
			still.set_eye(_eye_now, _fov_now)
			still.set_live_alpha(move_toward(still.live_alpha(), 1.0, delta / FADE_IN_SECONDS))
			if part >= 1.0:
				# The camera is at its goal. The still pictures of the goal come below it.
				still.set_live_alpha(1.0)
				still.want_view(view_name())
				_time -= TURN_SECONDS
				if still.can_draw() and not still.has_view(view_name()):
					# The first visit of this place: the last picture of the camera stays
					# while the view makes the still pictures.
					still.pause_live()
					_move = Move.WAIT
				else:
					_show_place()
					_move = Move.FADE
					if _time >= FADE_SECONDS:
						_finish()
		Move.WAIT:
			if still.has_view(view_name()) or _time > WAIT_SECONDS:
				_show_place()
				_move = Move.FADE
				_time = 0.0
		Move.FADE:
			still.set_live_alpha(1.0 - _time / FADE_SECONDS)
			if _time >= FADE_SECONDS:
				_finish()
		Move.CUT:
			if still.has_view(view_name()) or _time > WAIT_SECONDS:
				_end()
	room.repaint()


## Puts the sticky note on the frame of the monitor: a paper with a text, one line for
## an action below it, and a small cross if the player can hide it. An empty text takes
## the paper away. The paper is at the right of the glass and covers no part of it. A
## new text makes no new picture of the room. The player clicks the paper only at the
## place `computer`.
func set_note(text: String, action: String = "", can_hide: bool = false) -> void:
	room.set_note(text, action, can_hide)


## The glass of the monitor at the place `computer`, in the units of the stage. It has the
## shape 4:3, its sides are level, and it does not move with the sway. It changes only
## with the size of the stage.
func glass_rect() -> Rect2:
	return GarageLayout.glass_rect(size)


## Shows the still pictures of `place`. Only the garage has a sway.
func _show_place() -> void:
	var still: StillView = room.still()
	still.sway_part = 1.0 if place == "garage" else 0.0
	still.show_place(view_name())
	bench.visible = place == "workshop"
	bench.light_source = still
	bench.motion = room.motion


## Ends the move: the view is at `place`. With no move, the old picture stays for some
## frames if the pictures of the place are not ready.
func _finish() -> void:
	var still: StillView = room.still()
	_use_near()
	still.want_view(view_name())
	if _move != Move.FADE and still.can_draw() and not still.has_view(view_name()):
		still.set_live(false)
		room.set_active(false)
		_move = Move.CUT
		_time = 0.0
		_show_door_things()
		return
	_end()


func _end() -> void:
	_move = Move.NONE
	_show_place()
	room.still().set_live(false)
	# The first frame of the next move comes from this place.
	room.still().set_eye(room.world().view_eye(view_name()), room.world().view_fov(view_name()))
	room.set_note_active(place == "computer")
	room.set_active(place == "garage")
	_show_door_things()
	room.repaint()
	arrived.emit(place)


## The near view of the rack changed: the camera goes to the PC, or back.
func _on_near() -> void:
	if place != "rack":
		return
	if room.motion and is_inside_tree():
		_turn()
	else:
		_finish()


func _on_breaker() -> void:
	if _state != null and not _state.breaker_on:
		_state.reset_breaker()
	thing_pressed.emit("breaker")
