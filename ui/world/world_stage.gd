class_name WorldStage
extends Control
## The room of the game, as a person in it sees it. The player stands in the garage and
## goes to a place: the computer on the left, the rack straight ahead, or the workshop on
## the right. The stage shows the room, moves the view to a place, and tells what the
## player clicks. It opens no scene itself.
##
## A move to the rack or to the workshop is a push into the still picture of the garage.
## A move to or from the computer is a real turn of the camera: the world draws in each
## frame at half the size, and the still picture of the goal comes with a short fade.

## The view is at this place now. It comes at the end of each move, also of a move at once.
signal arrived(place: String)
## The player clicked a thing: `computer`, `rack`, `workshop`, `rack/12` (a machine), or
## `breaker`. The stage resets the breaker itself.
signal thing_pressed(path: String)

const PLACES: Array[String] = ["garage", "computer", "rack", "workshop"]
## The seconds of a push, of a turn of the camera, and of the fades at its start and its end.
const PUSH_SECONDS: float = 0.45
const TURN_SECONDS: float = 0.48
const FADE_SECONDS: float = 0.1
const FADE_IN_SECONDS: float = 0.06

enum Move { NONE, PUSH, TURN, FADE }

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

var _state: GameState
var _move: Move = Move.NONE
var _time: float = 0.0
var _window_from: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)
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


func _init() -> void:
	room = GarageRoom.new()
	room.computer_selected.connect(func() -> void: thing_pressed.emit("computer"))
	room.rack_selected.connect(func() -> void: thing_pressed.emit("rack"))
	room.bench_selected.connect(func() -> void: thing_pressed.emit("workshop"))
	room.machine_selected.connect(func(id: int) -> void: thing_pressed.emit("rack/%d" % id))
	room.breaker_selected.connect(_on_breaker)
	add_child(room)
	bench = WorldBench.new()
	add_child(bench)
	shelf = WorldShelf.new()
	add_child(shelf)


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
	if _move == Move.NONE:
		_show_place()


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
## place does nothing.
func go_to(new_place: String, at_once: bool = false) -> void:
	if not PLACES.has(new_place):
		return
	var still: StillView = room.still()
	var was_moving: bool = _move != Move.NONE
	var is_near_computer: bool = _move == Move.TURN or _move == Move.FADE or still.shown_place() == "computer"
	if new_place == place and not was_moving:
		arrived.emit(place)
		return
	place = new_place
	if at_once or not room.motion:
		_finish()
		return
	room.set_active(false)
	_time = 0.0
	if new_place != "computer" and not is_near_computer:
		# A push: the part of the picture of the garage changes, from the part that shows now.
		_window_from = still.window
		_move = Move.PUSH
		return
	# A real turn of the camera, from the view that shows now.
	if _move == Move.TURN or _move == Move.FADE:
		_eye_from = _eye_now
		_fov_from = _fov_now
	elif still.shown_place() == "computer":
		_eye_from = GarageLayout.view("computer")
		_fov_from = GarageLayout.view_fov("computer")
	else:
		_eye_from = GarageLayout.window_eye(still.window, size, still.turn)
		_fov_from = GarageLayout.window_fov(still.window)
	if new_place == "computer":
		_eye_to = GarageLayout.view("computer")
		_fov_to = GarageLayout.view_fov("computer")
	else:
		var goal: Rect2 = GarageLayout.push_window(new_place, size)
		_eye_to = GarageLayout.window_eye(goal, size)
		_fov_to = GarageLayout.window_fov(goal)
	_sway_from = still.sway_part
	_eye_now = _eye_from
	_fov_now = _fov_from
	_is_first_frame = _move != Move.TURN and _move != Move.FADE
	_move = Move.TURN
	still.set_eye(_eye_now, _fov_now)
	still.set_live(true)


## True while the view moves to `place`.
func is_moving() -> bool:
	return _move != Move.NONE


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
		Move.PUSH:
			var part: float = clampf(_time / PUSH_SECONDS, 0.0, 1.0)
			var goal: Rect2 = GarageLayout.push_window(place, size)
			var eased: float = smoothstep(0.0, 1.0, part)
			still.window = Rect2(_window_from.position.lerp(goal.position, eased), _window_from.size.lerp(goal.size, eased))
			if part >= 1.0:
				_finish()
		Move.TURN:
			var part: float = clampf(_time / TURN_SECONDS, 0.0, 1.0)
			var eased: float = smoothstep(0.0, 1.0, part)
			_eye_now = Transform3D(Basis(_eye_from.basis.get_rotation_quaternion().slerp(_eye_to.basis.get_rotation_quaternion(), eased)),
					_eye_from.origin.lerp(_eye_to.origin, eased))
			_fov_now = lerpf(_fov_from, _fov_to, eased)
			still.set_eye(_eye_now, _fov_now)
			still.set_live_alpha(move_toward(still.live_alpha(), 1.0, delta / FADE_IN_SECONDS))
			if part >= 1.0:
				# The camera is at its goal. The still picture of the goal comes below it.
				_show_place()
				still.set_live_alpha(1.0)
				_move = Move.FADE
				_time -= TURN_SECONDS
				if _time >= FADE_SECONDS:
					_finish()
		Move.FADE:
			still.set_live_alpha(1.0 - _time / FADE_SECONDS)
			if _time >= FADE_SECONDS:
				_finish()
	room.repaint()


## The glass of the monitor at the place `computer`, in the units of the stage. It has the
## shape 4:3, its sides are level, and it does not move with the sway. It changes only
## with the size of the stage.
func glass_rect() -> Rect2:
	return GarageLayout.glass_rect(size)


## The free surface for a sticky note at one place, in the units of the stage.
func note_rect(of_place: String) -> Rect2:
	return GarageLayout.note_rect(of_place, size)


## Shows the still picture of `place`: the picture of the computer, or the part of the
## picture of the garage. Only the garage and its parts have a sway.
func _show_place() -> void:
	var still: StillView = room.still()
	still.sway_part = 0.0 if place == "computer" else 1.0
	still.window = GarageLayout.push_window(place, size)
	still.show_place("computer" if place == "computer" else "garage")


## Ends the move: the view is at `place`.
func _finish() -> void:
	_move = Move.NONE
	_show_place()
	room.still().set_live(false)
	room.set_active(place == "garage")
	room.repaint()
	arrived.emit(place)


func _on_breaker() -> void:
	if _state != null and not _state.breaker_on:
		_state.reset_breaker()
	thing_pressed.emit("breaker")
