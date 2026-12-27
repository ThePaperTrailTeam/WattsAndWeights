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
## door. From there, `go_to` opens the door and walks in. To the door, `go_to` walks out
## and closes the door. Load the game before the door opens: see `go_to`.

## The view is at this place now. It comes at the end of each move, also of a move at once.
signal arrived(place: String)
## The player clicked a thing: `computer`, `rack`, `workshop`, `rack/12` (a machine), or
## `breaker`. The stage resets the breaker itself.
signal thing_pressed(path: String)
## The player clicked the paper of the sticky note, or its small cross.
signal note_pressed
signal note_hidden
## The door starts to move now. It is the time 0 of the sound `door_open` (`is_opening`)
## or `door_close`. With the setting for less motion, the door does not move, and this
## signal does not come.
signal door_started(is_opening: bool)
## The player ended the move of the door with a key or a click, before its end.
signal door_cut
## A row of lamps in the hall goes on, on the first walk into it.
signal lamps_lit
## Some new servers of the hall got their light.
signal servers_lit

const PLACES: Array[String] = ["garage", "computer", "rack", "workshop", "door"]
## The places of the office. The places `computer` and `workshop` are in each of the two rooms.
const OFFICE_PLACES: Array[String] = ["office", "rack_1", "rack_2", "rack_3"]
## The places of the hall. `control` is its control room, and the place `computer` of the hall is there too.
const HALL_PLACES: Array[String] = ["hall", "control", "hall_1", "hall_2", "hall_3", "hall_4", "hall_5", "hall_6", "hall_7", "hall_8"]
## The places, apart from the workshop, whose pictures show the top of the bench.
const BENCH_PLACES: Array[String] = ["garage", "rack", "near", "office", "rack_1", "rack_2", "rack_3", "hall"]
## The seconds of the opening, from `door_started`: when the door moves, and when the
## player walks in. They match the sound `door_open`: latch 0.00, motion from 0.18, stop
## at 1.58. The still picture of the goal comes in `FADE_SECONDS` after the walk.
const OPEN_DOOR: Vector2 = Vector2(0.18, 1.58)
const OPEN_WALK: Vector2 = Vector2(0.8, 2.4)
## The seconds of the closing. They match the sound `door_close`: pull 0.00, motion from
## 0.10, ground at 1.40, latch at 1.72.
const CLOSE_DOOR: Vector2 = Vector2(0.1, 1.4)
const CLOSE_WALK: Vector2 = Vector2(0.0, 1.3)
## The seconds of a turn of the camera, and of the fades at its start and its end.
const TURN_SECONDS: float = 0.48
const FADE_SECONDS: float = 0.1
const FADE_IN_SECONDS: float = 0.06

## The first walk into the hall. The seconds of the full way, when the player walks, when each row of lamps
## goes on, and how long a row needs. The rows go from the door to the back wall.
const FIRST_SECONDS: float = 4.8
const FIRST_WALK: Vector2 = Vector2(0.9, 4.6)
const FIRST_LAMPS: Array[float] = [0.8, 1.9, 3.0]
const LAMP_SECONDS: float = 0.12

## The longest time that the last picture of the camera stays while the still pictures
## of a new place come.
const WAIT_SECONDS: float = 2.0
## The new servers of the hall get their light in at most so many steps, and one step takes at least so long.
const LIGHT_STEPS: int = 8
const LIGHT_SECONDS: float = 0.25
## The time from the light of the last one to the normal light of all of them.
const START_SECONDS: float = 0.9

## The seconds in which the picture goes to black before the way to the other room, and comes back after it.
const VEIL_OUT: float = 0.22
const VEIL_IN: float = 0.3
## The longest time that the picture stays black while the other room makes its pictures.
const TRAVEL_SECONDS: float = 8.0

## The pictures of `warm_up`: one with the camera of a move, and one for a person at the bench.
const WARM_PICTURES: int = 2

## READY: the door waits for the pictures of the goal. DOOR: the door and the player move.
## SOFT: with less motion, the goal comes with a short fade. TRAVEL: the way to a different room, behind black.
## FIRST: the first walk into the dark hall.
enum Move { NONE, TURN, WAIT, FADE, CUT, READY, DOOR, SOFT, TRAVEL, FIRST }

## The place where the player is. During a move, it is the goal of the move.
var place: String = "garage"
## The garage.
var room: GarageRoom
## The office. It is null until the player goes there for the first time.
var office: OfficeRoom
## The hall. It is null until the player goes there for the first time.
var hall: HallRoom
## The room that shows. Only this room is in the tree, so that the others use no video memory.
var here: StillRoom
## The room of `place`: a name of `Site`. During the way to a different room, it is the goal.
var site_id: String = Site.GARAGE
## True while a message waits for the player on the computer. Then a small light on the
## monitor pulses slowly, and a letter shows on its screen.
var is_waiting: bool = false:
	set(value):
		is_waiting = value
		for one: StillRoom in rooms():
			one.is_waiting = value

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
## The way of the camera in the hall, or null in a room where the camera goes straight.
var _walk: HallWalk
var _fov_from: float = GarageLayout.FOV
var _fov_to: float = GarageLayout.FOV
var _fov_now: float = GarageLayout.FOV
## True in the first frame of a turn. The world draws its first picture for the camera in
## that frame, and this picture can be slow. So its fade starts one frame later, and the
## slow frame has no motion in it.
var _is_first_frame: bool = false
## The last step of a move. The next step waits until the engine drew it.
var _step: DrawnFrame = DrawnFrame.new()
## True from the start of a move to the door or from the door, until the view arrives.
var _is_door_move: bool = false
var _opens: bool = false
## True from the start of the way to the hall until the end of the first walk into it, and the number of the
## rows of lamps that are on.
var _is_first_walk: bool = false
var _lit_rows: int = 0
## The part of the door that is up now.
var _open: float = 0.0
## The light below the door, from the last save.
var _door_level: float = WorldDoor.LEVEL_NO_SAVE
## True from the time when the view takes a copy of the old picture until `_end` lets it go.
var _is_held: bool = false
## True if the things of the bench draw during this move.
var _has_bench: bool = false
## The pictures that the bench must still draw before the player sees the stage, and the number of its
## pictures at the last look.
var _warm_left: int = 0
var _warm_seen: int = 0
## While a short fade shows: 1 if the ink of the door comes with it, -1 if it goes, or 0.
var _sheet_fade: int = 0
## The black above the stage, and how much of it shows.
## The numbers of the new servers of the hall that the player did not see yet. They are dark.
var _new_servers: Array[int] = []
## The ones that have light, but still the bright one of their start.
var _starting: Array[int] = []
var _light_count: int = 1
var _light_wait: float = 0.0
var _veil: ColorRect
var _veil_alpha: float = 0.0
var _speed: float = 1.0


func _init() -> void:
	room = GarageRoom.new()
	room.computer_selected.connect(func() -> void: thing_pressed.emit("computer"))
	room.rack_selected.connect(func() -> void: thing_pressed.emit("rack"))
	room.bench_selected.connect(func() -> void: thing_pressed.emit("workshop"))
	room.machine_selected.connect(func(id: int) -> void: thing_pressed.emit("rack/%d" % id))
	room.breaker_selected.connect(_on_breaker)
	room.note_pressed.connect(func() -> void: note_pressed.emit())
	room.note_hidden.connect(func() -> void: note_hidden.emit())
	here = room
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
	# The sheet is above the 2D things of the room, and it has its own fade.
	room.still().add_child(door_sheet)
	_veil = ColorRect.new()
	_veil.color = Color.BLACK
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.visible = false
	add_child(_veil)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and room != null:
		fit()
	elif what == NOTIFICATION_PREDELETE:
		for one: StillRoom in rooms():
			if is_instance_valid(one) and one.get_parent() == null:
				one.free()


## A move stands still while the engine draws nothing, so the player sees all of it.
func _process(delta: float) -> void:
	if not _step.is_drawn():
		return
	_step.ask()
	advance(delta)
	_fade_sheet()


## Gives the room the size of the stage. The engine tells nothing about a size that came
## before the stage is in the tree, so the owner of the stage also calls this.
func fit() -> void:
	here.position = Vector2.ZERO
	here.size = size
	_veil.position = Vector2.ZERO
	_veil.size = size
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
	if site_id != Site.GARAGE or here != room:
		# The new game starts in the garage.
		if OFFICE_PLACES.has(place) or HALL_PLACES.has(place):
			place = "garage"
		site_id = Site.GARAGE
		_move = Move.NONE
		_end_first_walk()
		_swap()
	_new_servers.clear()
	_starting.clear()
	_show_veil(0.0)
	fit()
	room.bind(state)
	for one: StillRoom in [office, hall]:
		if one != null:
			one.bind(state)
	shelf.bind(state)


## Shows the state again.
func refresh() -> void:
	here.refresh()


## New servers stand in the hall. They stay dark until the player sees them.
func add_servers(ids: Array[int]) -> void:
	_new_servers.append_array(ids)
	_light_count = ceili(_new_servers.size() / float(LIGHT_STEPS))
	_light_wait = 0.0


## The number of the new servers that have no light yet.
func dark_servers() -> int:
	return _new_servers.size()


## Gives the next new servers their light, while the player looks at the racks. Each step waits for the
## pictures of the last one.
func _light_servers(delta: float) -> void:
	if (_new_servers.is_empty() and _starting.is_empty()) or here != hall or _move != Move.NONE or _veil_alpha > 0.0 or not HALL_PLACES.has(place) or place == "control":
		return
	var still: StillView = here.still()
	if still.can_draw() and (not still.has_view(still.shown_place()) or still.cover_alpha() > 0.0):
		return
	_light_wait += delta
	if _light_wait < (START_SECONDS if _new_servers.is_empty() else LIGHT_SECONDS) and here.motion:
		return
	_light_wait = 0.0
	if _new_servers.is_empty():
		_starting.clear()
		here.refresh()
		return
	for index: int in _light_count if here.motion else _new_servers.size():
		if not _new_servers.is_empty():
			var id: int = _new_servers.pop_at(_next_server())
			if here.motion:
				_starting.append(id)
	here.refresh()
	servers_lit.emit()


## The place in the list of the next server that gets its light: first the ones of the rack that shows.
func _next_server() -> int:
	for index: int in _new_servers.size():
		var machine: Machine = _state.find_machine(_new_servers[index])
		if machine != null and place == "hall_%d" % machine.rack:
			return index
	return 0


## The rooms that are made.
func rooms() -> Array[StillRoom]:
	var out: Array[StillRoom] = []
	for one: StillRoom in [room, office, hall]:
		if one != null:
			out.append(one)
	return out


## Uses the settings for the motion and for the light quality in each room.
func use_settings(motion: bool, is_low: bool) -> void:
	for one: StillRoom in rooms():
		if one.motion != motion:
			one.motion = motion
		one.set_low_quality(is_low)


## The setting for the colors or for the flashes of the small lights changed.
func use_lamps() -> void:
	RackModel.use_lamps()
	for one: StillRoom in rooms():
		one.use_lamps()


func set_clock_speed(speed: float) -> void:
	_speed = speed
	for one: StillRoom in rooms():
		one.set_clock_speed(speed)


## The room that a place is in. The computer and the workshop are in the room where the player is.
func site_of(new_place: String) -> String:
	if OFFICE_PLACES.has(new_place):
		return Site.OFFICE
	if HALL_PLACES.has(new_place):
		return Site.HALL
	return site_id if new_place == "computer" or new_place == "workshop" else Site.GARAGE


## True if the player can go to a place now. A rack that the office or the hall does not have is no place.
func has_place(new_place: String) -> bool:
	if PLACES.has(new_place):
		return true
	if not OFFICE_PLACES.has(new_place) and not HALL_PLACES.has(new_place):
		return false
	var found: Site = _state.find_site(site_of(new_place)) if _state != null else null
	return found != null and maxi(OfficeLayout.rack_of(new_place), HallLayout.rack_of(new_place)) < found.racks.size()


## Goes to a place of `PLACES`, `OFFICE_PLACES`, or `HALL_PLACES`. A call during a move changes the goal at once. With
## `at_once`, or with the setting for less motion, there is no move. A name that is not a
## place does nothing.
##
## From the door, the door rolls up and the player walks in. Give the stage the game
## first (`bind`), and then call this: the door waits until the pictures of the goal show
## this game, and then `door_started` comes. To the door, the player walks out, and the
## door closes. With less motion or with `at_once`, a short fade replaces the two moves.
## A key or a click ends a move of the door at once.
##
## With `is_first`, the player walks through the dark hall, and its lamps go on. A key or a click ends this
## walk too. With less motion or with `at_once`, it is a usual way.
func go_to(new_place: String, at_once: bool = false, is_first: bool = false) -> void:
	if not has_place(new_place):
		return
	if new_place == place and _move == Move.NONE:
		arrived.emit(place)
		return
	# The scene of the place goes now, and the system on the monitor with it.
	here.has_system = false
	_end_first_walk()
	_is_first_walk = is_first and new_place == "hall" and not at_once and here.motion
	var is_far: bool = _move == Move.TRAVEL or site_of(new_place) != site_id
	if is_far:
		site_id = site_of(new_place)
		place = new_place
		_travel()
		return
	var uses_door: bool = (new_place == "door") != (place == "door")
	var opens: bool = place == "door"
	place = new_place
	_is_door_move = uses_door or (_is_door_move and _move != Move.NONE)
	if uses_door and (at_once or not room.motion):
		_soften()
	elif at_once:
		_finish()
	elif uses_door:
		_start_door(opens)
	elif not room.motion:
		_finish()
	else:
		_turn()


## Starts the way to a different room. The camera cannot walk there, so the picture goes to black.
func _travel() -> void:
	here.set_active(false)
	here.set_note_active(false)
	door_sheet.active = false
	_is_door_move = false
	_time = 0.0
	if not here.still().can_draw():
		if _is_first_walk:
			_swap()
			_begin_first_walk()
		else:
			_finish()
		return
	_move = Move.TRAVEL
	if not here.motion:
		_show_veil(1.0)


## The hall is ready behind the black. The player stands at its old door, and it is dark.
func _begin_first_walk() -> void:
	_use_near()
	_show_place()
	_eye_to = here.world().view_eye(view_name())
	_fov_to = here.world().view_fov(view_name())
	_eye_from = Transform3D(Basis.IDENTITY, HallLayout.FIRST_AT).looking_at(HallLayout.CAMERA_TO)
	_eye_now = _eye_from
	_fov_now = _fov_to
	_time = 0.0
	_lit_rows = 0
	_is_first_frame = true
	_move = Move.FIRST
	hall.show_rows([0.0, 0.0, 0.0])
	here.still().set_eye(_eye_now, _fov_now)
	here.still().set_live(true)
	here.still().set_live_alpha(1.0)
	_start_bench()


## One frame of the first walk into the hall.
func _walk_first() -> void:
	var rows: Array[float] = []
	for start: float in FIRST_LAMPS:
		rows.push_front(clampf((_time - start) / LAMP_SECONDS, 0.0, 1.0))
	hall.show_rows(rows)
	while _lit_rows < FIRST_LAMPS.size() and _time >= FIRST_LAMPS[_lit_rows]:
		_lit_rows += 1
		lamps_lit.emit()
	_eye_now = eye_between(_eye_from, _eye_to, smoothstep(FIRST_WALK.x, FIRST_WALK.y, _time))
	here.still().set_eye(_eye_now, _fov_now)
	if _time >= FIRST_SECONDS:
		_come_to_goal(FIRST_SECONDS)


func _end_first_walk() -> void:
	_is_first_walk = false
	if hall != null:
		hall.end_rows()


## True until the room of `place` is in the tree.
func _needs_swap() -> bool:
	return here != _room_of(site_id)


## The room of a place of the company, or null if the game did not make it.
func _room_of(id: String) -> StillRoom:
	match id:
		Site.OFFICE:
			return office
		Site.HALL:
			return hall
	return room


## Gives a new room what the garage has: the settings, the message, the speed, and the game.
func _join(made: StillRoom) -> void:
	made.motion = room.motion
	made.is_waiting = is_waiting
	made.still().is_low = room.still().is_low
	made.set_clock_speed(_speed)
	if _state != null:
		made.bind(_state)


## Puts the room of `place` into the tree, and takes this one out.
func _swap() -> void:
	if not _needs_swap():
		return
	if site_id == Site.OFFICE and office == null:
		office = OfficeRoom.new()
		_join(office)
	elif site_id == Site.HALL and hall == null:
		hall = HallRoom.new()
		hall.dark = _new_servers
		hall.starting = _starting
		_join(hall)
	here.has_system = false
	here.still().rest()
	remove_child(here)
	here = _room_of(site_id)
	add_child(here)
	move_child(here, 0)
	here.position = Vector2.ZERO
	here.size = size
	_is_held = false
	_has_bench = false
	if _state != null:
		here.refresh()
		here.settle()


func _show_veil(alpha: float) -> void:
	_veil_alpha = clampf(alpha, 0.0, 1.0)
	_veil.color.a = _veil_alpha
	_veil.visible = _veil_alpha > 0.0


## How much of the black shows above the stage.
func veil() -> float:
	return _veil_alpha


## Draws the bench while something covers the stage, and does not show it. The first picture of the bench
## is slow, because the graphics card compiles its programs. Without this, the first move to the workshop
## stops for a moment.
func warm_up() -> void:
	_warm_left = WARM_PICTURES
	_warm_seen = bench.pictures
	_show_bench()


## True if the bench has its first pictures, or if nobody asked for them.
func is_warm() -> bool:
	return _warm_left == 0


## True while the view moves to `place`.
func is_moving() -> bool:
	return _move != Move.NONE


## True from the start of the way to the hall until the end of the first walk into it.
func is_first_walk() -> bool:
	return _is_first_walk


## Gives the door the last save: the light below the door grows with the number of PCs
## in it. With no save, the light is weak.
func set_door_save(has_save: bool, pc_count: int) -> void:
	_door_level = WorldDoor.light_level(has_save, pc_count)
	if room.door_part() > 0.0:
		room.set_door_light(room.door_part(), _door_level)


## The strength of the light below the door, from 0 to 1.
func door_level() -> float:
	return _door_level


## The part of the door that is up now, from 0 to 1.
func door_open() -> float:
	return _open


## Ends the move at once: the view is at `place`.
func skip() -> void:
	if _move == Move.NONE:
		return
	if _is_door_move and (_move == Move.READY or _move == Move.DOOR):
		door_cut.emit()
	_finish()


## The still pictures that `place` shows: its own, or those of the near PC of the rack.
func view_name() -> String:
	return "near" if place == "rack" and shelf.near_id() != 0 else place


## Starts a real turn of the camera, from the view that shows now to the view of `place`.
func _turn() -> void:
	var still: StillView = here.still()
	here.set_active(false)
	here.set_note_active(false)
	var is_turning: bool = _move in [Move.TURN, Move.WAIT, Move.FADE, Move.FIRST]
	_eye_from = _eye_now if is_turning else still.eye()
	_fov_from = _fov_now if is_turning else still.fov()
	_use_near()
	_eye_to = here.world().view_eye(view_name())
	_fov_to = here.world().view_fov(view_name())
	_walk = HallWalk.new(_eye_from, _eye_to) if here == hall else null
	_eye_now = _eye_from
	_fov_now = _fov_from
	_time = 0.0
	_is_first_frame = not is_turning
	_move = Move.TURN
	still.set_eye(_eye_now, _fov_now)
	still.set_live(true)
	_start_bench()


## The bench draws during a move that starts or ends there, also after a new goal.
func _start_bench() -> void:
	_has_bench = _has_bench or place == "workshop" or here.still().shown_place() == "workshop"
	_show_bench()


## Starts the move of the door. To open it, the pictures of the goal must show the game
## as it is now: the still layers wait while the camera moves.
func _start_door(opens: bool) -> void:
	var still: StillView = room.still()
	room.set_active(false)
	room.set_note_active(false)
	door_sheet.active = false
	var is_turning: bool = still.is_live()
	_opens = opens
	_eye_from = _eye_now if is_turning else still.eye()
	_fov_from = _fov_now if is_turning else still.fov()
	_use_near()
	_eye_to = room.world().view_eye(view_name())
	_fov_to = room.world().view_fov(view_name())
	_eye_now = _eye_from
	_fov_now = _fov_from
	_time = 0.0
	still.want_view(view_name())
	if opens and still.can_draw() and not still.has_view(view_name()):
		_move = Move.READY
	else:
		_begin_door()


## The door starts to move in the next frame.
func _begin_door() -> void:
	var still: StillView = room.still()
	_move = Move.DOOR
	_time = 0.0
	_is_first_frame = true
	_set_open(0.0 if _opens else 1.0)
	door_sheet.visible = true
	still.set_eye(_eye_now, _fov_now)
	still.set_live(true)
	_show_door_light()
	_start_bench()


## With less motion, the goal comes with a short fade, and the door does not move. With
## no picture on the screen, there is nothing to fade.
func _soften() -> void:
	var still: StillView = room.still()
	if not still.can_draw():
		_finish()
		return
	room.set_active(false)
	room.set_note_active(false)
	door_sheet.active = false
	still.set_live(false)
	_use_near()
	still.want_view(view_name())
	_move = Move.SOFT
	_time = 0.0


func _set_open(part: float) -> void:
	_open = clampf(part, 0.0, 1.0)
	door_sheet.open = _open
	if room.world().door != null:
		room.world().door.set_open(_open)


## One frame of the move of the door.
func _move_door() -> void:
	var still: StillView = room.still()
	var door: Vector2 = OPEN_DOOR if _opens else CLOSE_DOOR
	var walk: Vector2 = OPEN_WALK if _opens else CLOSE_WALK
	var moved: float = smoothstep(door.x, door.y, _time)
	_set_open(moved if _opens else 1.0 - moved)
	var eased: float = smoothstep(0.0, 1.0, clampf((_time - walk.x) / (walk.y - walk.x), 0.0, 1.0))
	_eye_now = eye_between(_eye_from, _eye_to, eased)
	_fov_now = lerpf(_fov_from, _fov_to, eased)
	still.set_eye(_eye_now, _fov_now)
	_show_door_light()
	if _time >= maxf(door.y, walk.y):
		_come_to_goal(maxf(door.y, walk.y))


## The camera is at its goal after some seconds. The still pictures of the goal come below it.
func _come_to_goal(seconds: float) -> void:
	var still: StillView = here.still()
	still.want_view(view_name())
	_time -= seconds
	if still.can_draw() and not still.has_view(view_name()):
		# The first visit of this place: the last picture of the camera stays while the view makes the
		# still pictures.
		still.pause_live()
		_move = Move.WAIT
	else:
		_show_place()
		_move = Move.FADE
		if _time >= FADE_SECONDS:
			_finish()


## The light of the night outside, and the light of the room inside: the light changes
## while the player walks through the door. The wall hides the room from the outside.
func _show_door_light() -> void:
	var still: StillView = room.still()
	var way: float = _eye_from.origin.z - _eye_to.origin.z
	var done: float = clampf((_eye_from.origin.z - _eye_now.origin.z) / way, 0.0, 1.0) if not is_zero_approx(way) else 1.0
	room.set_door_light(1.0 - done if _opens else done, _door_level)
	room.set_window(_opening_rect(still.eye(), still.fov()))
	door_sheet.repaint()


## The part of the view that shows the room through the opening of the door. From the
## inside, it is the full view.
func _opening_rect(eye: Transform3D, fov: float) -> Rect2:
	if eye.origin.z <= WorldDoor.WALL_Z:
		return Rect2(Vector2.ZERO, size)
	if _open < 0.02:
		return Rect2()
	var corners: PackedVector3Array = WorldDoor.opening_corners(_open)
	var out: Rect2 = Rect2(GarageLayout.project_from(eye, fov, corners[0], size), Vector2.ZERO)
	for index: int in range(1, 4):
		out = out.expand(GarageLayout.project_from(eye, fov, corners[index], size))
	return out


## The ink of the door comes or goes with the short fade of the still picture.
func _fade_sheet() -> void:
	if _sheet_fade == 0:
		return
	var alpha: float = room.still().cover_alpha()
	if alpha <= 0.0 or _move != Move.NONE:
		_sheet_fade = 0
		door_sheet.modulate.a = 1.0
		door_sheet.visible = room.still().shown_place() == "door" or _move == Move.DOOR
		return
	door_sheet.visible = true
	door_sheet.modulate.a = alpha if _sheet_fade < 0 else 1.0 - alpha


## Shows the things of the door as the still picture on the screen needs them.
func _show_door_things() -> void:
	if door_sheet == null or _move == Move.DOOR:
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


## The eye on the way from one view to a different one, from 0 to 1. The head turns to the side and up or
## down, as the head of a person. It never leans, so the horizon stays level.
static func eye_between(from: Transform3D, to: Transform3D, part: float) -> Transform3D:
	var side: float = lerp_angle(atan2(from.basis.z.x, from.basis.z.z), atan2(to.basis.z.x, to.basis.z.z), part)
	var down: float = lerpf(asin(clampf(from.basis.z.y, -1.0, 1.0)), asin(clampf(to.basis.z.y, -1.0, 1.0)), part)
	return Transform3D(Basis.from_euler(Vector3(-down, side, 0.0)), from.origin.lerp(to.origin, part))


## Tells the world which PC the near view shows.
func _use_near() -> void:
	here.world().near_index = shelf.place_of(shelf.near_id()) if place == "rack" else -1


## Moves the view by some seconds.
func advance(delta: float) -> void:
	if _move == Move.TRAVEL:
		_show_veil(_veil_alpha + delta / VEIL_OUT)
	elif _veil_alpha > 0.0 and (_move == Move.NONE or (_move == Move.FIRST and not _is_first_frame)):
		_show_veil(_veil_alpha - delta / VEIL_IN if here.motion else 0.0)
	_move_view(delta)
	if _move != Move.NONE:
		_warm_left = 0
	elif _warm_left > 0 and bench.pictures > _warm_seen:
		_warm_seen = bench.pictures
		_warm_left -= 1
	_light_servers(delta)
	_show_bench()


## The case, the free parts, and the lamps of the bench are not in the pictures of the room. They draw
## above them, with the camera of the picture that shows. The things stay on the bench when the player goes
## away, so they show in each place that sees the bench. A bench with no thing shows only at the workshop.
func _show_bench() -> void:
	var still: StillView = here.still()
	var is_moving: bool = still.is_live() or still.live_alpha() > 0.0
	var from: String = still.shown_place()
	var alpha: float = 1.0 if _sees_bench(from) else 0.0
	# True while the bench belongs to the old picture that fades.
	var uses_cover: bool = false
	if _has_bench or bench.has_things():
		alpha = lerpf(alpha, 1.0, still.live_alpha())
	if still.cover_alpha() > 0.0 and still.live_alpha() <= 0.0 and still.cover_place() != from:
		var cover: float = still.cover_alpha()
		if not _sees_bench(still.cover_place()):
			alpha = lerpf(alpha, 0.0, cover)
		elif not _sees_bench(from):
			alpha = cover
			uses_cover = true
		else:
			# The two pictures have different cameras, and the bench has one. It goes with the old
			# picture, and then it comes with the new one.
			alpha = absf(cover * 2.0 - 1.0)
			uses_cover = cover > 0.5
	if is_moving and here == hall:
		# The wall of the control room hides the bench.
		alpha *= smoothstep(HallWalk.GLASS_AT.z, 0.5, still.eye().origin.z)
	bench.visible = alpha > 0.0 or (is_moving and (_has_bench or bench.has_things()))
	bench.modulate.a = alpha
	bench.light_source = still
	bench.lamp_power = here.lamp_power()
	bench.way = _bench_way()
	bench.motion = here.motion
	# From the outside, the wall and the door hide the bench.
	bench.window = _opening_rect(still.eye(), still.fov()) if _move == Move.DOOR else Rect2(Vector2.ZERO, size)
	if _warm_left > 0 and not bench.visible:
		bench.visible = true
		if _warm_left == WARM_PICTURES:
			bench.follow(GarageLayout.camera(), GarageLayout.view_fov("garage", GarageLayout.aspect_of(size)))
		else:
			bench.stand()
	elif is_moving:
		bench.follow(still.eye(), still.fov())
	elif (still.cover_place() if uses_cover else from) == "workshop":
		bench.stand()
	elif uses_cover:
		bench.follow(still.cover_eye(), still.cover_fov())
	else:
		bench.follow(still.eye(), still.fov())


## The way from the bench of the garage to the bench of the room that shows.
func _bench_way() -> Vector3:
	if here == room:
		return Vector3.ZERO
	return HallLayout.BENCH_WAY if here == hall else OfficeLayout.BENCH_WAY


## True if the picture of a place shows the bench, and the bench has something to show there.
func _sees_bench(from: String) -> bool:
	return from == "workshop" or (BENCH_PLACES.has(from) and bench.has_things())


## One step of the move.
func _move_view(delta: float) -> void:
	if _move == Move.NONE:
		return
	var still: StillView = here.still()
	if (_move == Move.TURN or _move == Move.DOOR or _move == Move.FIRST) and _is_first_frame:
		_is_first_frame = false
		if _move == Move.DOOR and still.live_alpha() >= 1.0:
			door_started.emit(_opens)
		return
	if (_move == Move.TURN or _move == Move.DOOR) and still.live_alpha() < 1.0:
		# The camera and the 2D things stand until the live picture covers the still one. With a
		# move in this time, the player sees each thing two times.
		still.set_live_alpha(move_toward(still.live_alpha(), 1.0, delta / FADE_IN_SECONDS))
		if _move == Move.DOOR and still.live_alpha() >= 1.0:
			door_started.emit(_opens)
		here.repaint()
		return
	_time += delta
	match _move:
		Move.TRAVEL:
			if _veil_alpha < 1.0:
				_time = 0.0
			elif _needs_swap():
				_swap()
				_use_near()
				_show_place()
				_time = 0.0
				return
			elif here.still().is_live():
				# This way stopped a turn of the camera. The new pictures wait for a camera that moves.
				here.still().set_live(false)
			elif here.still().shown_place() != view_name():
				# The goal changed behind the black.
				_use_near()
				_show_place()
			elif here.still().is_ready() or _time > TRAVEL_SECONDS:
				if _is_first_walk:
					_begin_first_walk()
				else:
					_end()
		Move.FIRST:
			_walk_first()
		Move.READY:
			if still.has_view(view_name()) or _time > WAIT_SECONDS:
				_begin_door()
		Move.DOOR:
			_move_door()
		Move.SOFT:
			if _is_held and (still.has_view(view_name()) or not still.can_draw() or _time > WAIT_SECONDS):
				# The copy of the old picture is on the screen. The goal comes below it.
				var was_at_door: bool = still.shown_place() == "door"
				_end()
				_sheet_fade = 1 if place == "door" else (-1 if was_at_door else 0)
				_fade_sheet()
			elif not _is_held and ((still.has_view(view_name()) and not still.is_busy()) or _time > WAIT_SECONDS):
				if still.hold():
					_is_held = true
				else:
					_end()
		Move.TURN:
			var seconds: float = TURN_SECONDS if _walk == null else _walk.seconds()
			var part: float = clampf(_time / seconds, 0.0, 1.0)
			var eased: float = smoothstep(0.0, 1.0, part)
			_eye_now = eye_between(_eye_from, _eye_to, eased) if _walk == null else _walk.eye(eased)
			_fov_now = lerpf(_fov_from, _fov_to, eased)
			still.set_eye(_eye_now, _fov_now)
			if part >= 1.0:
				_come_to_goal(seconds)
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
	here.repaint()


## Puts the sticky note on the frame of the monitor: a paper with a text, one line for
## an action below it, and a small cross if the player can hide it. An empty text takes
## the paper away. The paper is at the right of the glass and covers no part of it. A
## new text makes no new picture of the room. The player clicks the paper only at the
## place `computer`.
func set_note(text: String, action: String = "", can_hide: bool = false) -> void:
	room.set_note(text, action, can_hide)


## The glass of the monitor at the place `computer`, in the units of the stage. It has the
## shape 4:3, and its sides are level. It changes only with the size of the stage.
func glass_rect() -> Rect2:
	return GarageLayout.glass_rect(size)


## Shows the still pictures of `place`.
func _show_place() -> void:
	var still: StillView = here.still()
	still.show_place(view_name())
	_show_bench()


## Ends the move: the view is at `place`. With no move, the old picture stays for some
## frames if the pictures of the place are not ready.
func _finish() -> void:
	_end_first_walk()
	_swap()
	var still: StillView = here.still()
	_use_near()
	still.want_view(view_name())
	if _move != Move.FADE and still.can_draw() and not still.has_view(view_name()):
		still.set_live(false)
		here.set_active(false)
		_move = Move.CUT
		_time = 0.0
		_set_open(0.0)
		_show_door_things()
		return
	_end()


func _end() -> void:
	_move = Move.NONE
	_end_first_walk()
	_warm_left = 0
	_is_door_move = false
	_has_bench = place == "workshop"
	# Each still picture shows the door closed.
	_set_open(0.0)
	_show_place()
	here.still().set_live(false)
	if _is_held:
		_is_held = false
		here.still().fade_in()
	# The first frame of the next move comes from this place.
	here.still().set_eye(here.world().view_eye(view_name()), here.world().view_fov(view_name()))
	_show_bench()
	here.set_note_active(place == "computer")
	here.has_system = place == "computer"
	here.set_active(place == "garage")
	_show_door_things()
	here.repaint()
	arrived.emit(place)


## A key or a click ends a move of the door and the first walk into the hall at once.
func _input(event: InputEvent) -> void:
	if not (_is_door_move or _is_first_walk) or _move == Move.NONE:
		return
	var is_key: bool = event is InputEventKey and event.is_pressed() and not event.is_echo()
	var is_click: bool = event is InputEventMouseButton and event.is_pressed()
	if is_key or is_click:
		get_viewport().set_input_as_handled()
		if _move == Move.TRAVEL:
			# The hall still makes its pictures behind the black. Then it shows with its lamps on.
			_is_first_walk = false
		else:
			skip()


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
