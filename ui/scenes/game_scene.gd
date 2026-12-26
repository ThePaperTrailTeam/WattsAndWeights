class_name GameScene
extends Control
## One place of the game: the computer, the workshop, the rack, the garage, or the office. It
## fills the window.
##
## `Main` makes each scene one time and shows one of them. A scene reads the state and sends
## commands to it. It never opens a different scene itself: it emits `go_wanted` with a path,
## such as `garage`, `rack/12` (a machine), `computer/shop/gpu`, or `computer/models/3`. The path
## `back` is the full room where the player is.

## The player wants to go to this place.
signal go_wanted(path: String)
## A short text for the player.
signal told(text: String, is_important: bool)
## Something that the guide shows changed, but not the state.
signal view_changed
## Something that `remember` writes changed.
signal memory_changed

## Nothing stands above a scene.
const TOP: float = 0.0

## The place of the company where the player is: `Site.GARAGE` or `Site.OFFICE`. `Main` sets it before
## `enter`. The computer and the workshop are in each of the two.
var site_id: String = Site.GARAGE


## Shows a game, a new one or one from a save.
func bind(_state: GameState) -> void:
	pass


## The player comes to this scene. It is visible, and `refresh` comes after this.
func enter() -> void:
	pass


## The player wants to leave. False if a question needs an answer first. A scene puts a part
## from the hand back before it returns true.
func leave() -> bool:
	return true


## Shows the state again. It comes at most one time in each frame, and only while the scene
## is open.
func refresh() -> void:
	pass


## The speed of the game clock, from `SimClock.SPEEDS`. 0 is a pause.
func set_clock_speed(_speed: float) -> void:
	pass


## Shows one thing in this scene: the part of a path after the name of the scene.
func open(_topic: String) -> void:
	pass


## True if the scene shows this thing now. Then no line has a button that leads to it.
func is_at(_topic: String) -> bool:
	return false


## True while the player drags something or must answer a question. Then the keys of the
## scenes do nothing.
func is_busy() -> bool:
	return false


## Uses a key that the game itself does not use, such as an arrow. True if the scene used it.
func handle_key(_event: InputEventKey) -> bool:
	return false


## Closes the thing on top, for Esc. False if there is nothing to close.
func go_back() -> bool:
	return false


## Writes the things that a save keeps for this scene. Use only values that JSON has.
func remember(_memory: Dictionary) -> void:
	pass
