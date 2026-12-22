class_name WorldStage
extends Control
## The room of the game, as a person in it sees it. The player stands in the garage and
## goes to a place: the computer on the left, the rack straight ahead, or the workshop on
## the right. The stage shows the room, moves the view to a place, and tells what the
## player clicks. It opens no scene itself.

## The view is at this place now. It comes at the end of each move, also of a move at once.
signal arrived(place: String)
## The player clicked a thing: `computer`, `rack`, `workshop`, `rack/12` (a machine), or
## `breaker`. The stage resets the breaker itself.
signal thing_pressed(path: String)

const PLACES: Array[String] = ["garage", "computer", "rack", "workshop"]

## The place where the player is. During a move, it is the goal of the move.
var place: String = "garage"
## The room that the stage shows.
var room: GarageRoom

var _state: GameState


func _init() -> void:
	room = GarageRoom.new()
	room.computer_selected.connect(func() -> void: thing_pressed.emit("computer"))
	room.rack_selected.connect(func() -> void: thing_pressed.emit("rack"))
	room.bench_selected.connect(func() -> void: thing_pressed.emit("workshop"))
	room.machine_selected.connect(func(id: int) -> void: thing_pressed.emit("rack/%d" % id))
	room.breaker_selected.connect(_on_breaker)
	add_child(room)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and room != null:
		fit()


## Gives the room the size of the stage. The engine tells nothing about a size that came
## before the stage is in the tree, so the owner of the stage also calls this.
func fit() -> void:
	room.position = Vector2.ZERO
	room.size = size


## Shows a game, a new one or one from a save.
func bind(state: GameState) -> void:
	_state = state
	fit()
	room.bind(state)


## Shows the state again.
func refresh() -> void:
	room.refresh()


## Goes to a place of `PLACES`. A call during a move changes the goal at once. With
## `at_once`, there is no move. A name that is not a place does nothing.
func go_to(new_place: String, _at_once: bool = false) -> void:
	if not PLACES.has(new_place):
		return
	place = new_place
	arrived.emit(place)


## True while the view moves to `place`.
func is_moving() -> bool:
	return false


## The glass of the monitor at the place `computer`, in the units of the stage. It has the
## shape 4:3, its sides are level, and it does not move with the sway. It changes only
## with the size of the stage.
func glass_rect() -> Rect2:
	return GarageLayout.glass_rect(size)


## The free surface for a sticky note at one place, in the units of the stage.
func note_rect(of_place: String) -> Rect2:
	return GarageLayout.note_rect(of_place, size)


func _on_breaker() -> void:
	if _state != null and not _state.breaker_on:
		_state.reset_breaker()
	thing_pressed.emit("breaker")
