class_name GameScene
extends Control
## One place of the game: the computer, the workshop, the rack, or the garage. It fills the
## window, and the status bar is on top of its first `TOP` pixels.
##
## `Main` makes each scene one time and shows one of them. A scene reads the state and sends
## commands to it. It never opens a different scene itself: it emits `go_wanted` with a path,
## such as `garage`, `rack/12` (a machine), `computer/shop/gpu`, or `computer/models/3`.

## The player wants to go to this place.
signal go_wanted(path: String)
## A short text for the player, on a card.
signal told(text: String, is_important: bool)
## Something that the guide shows changed, but not the state.
signal view_changed
## Something that `remember` writes changed.
signal memory_changed

const TOP: float = StatusBar.HIGH


## The look of the status bar in this scene.
func skin() -> StatusSkin.Kind:
	return StatusSkin.Kind.METAL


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


## True while the screen with the status bar has no power.
func is_dark() -> bool:
	return false


## True if the scene shows this step of the guide itself. Then the line of the guide hides.
func shows_step(_step: String) -> bool:
	return false


## The area for the line of the guide. The line is at the bottom of the area.
func guide_place() -> Rect2:
	return Rect2(0.0, TOP, size.x, size.y - TOP)


## The area for the cards of the events. The cards are at the top of the area.
func card_place() -> Rect2:
	return Rect2(0.0, TOP, size.x, size.y - TOP)


## Writes the things that a save keeps for this scene. Use only values that JSON has.
func remember(_memory: Dictionary) -> void:
	pass
