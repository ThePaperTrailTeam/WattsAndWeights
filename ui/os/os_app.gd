class_name OsApp
extends Control
## The inside of one program of Shutters 99. Make a class for each program, set the values
## below in `_init`, and give the program to `OsDesktop.add_app`. The desktop makes the
## window, the icon, and the button on the task bar.
##
## This is the only class of the system that takes the state of the game. The system itself
## never reads it.

## The player wants to go to this place of the game, such as `rack/12`.
signal go_wanted(path: String)
## A short text for the player, on a card outside the computer.
signal told(text: String, is_important: bool)
## The title or the badge changed.
signal changed
## A question for the player. Use `ask`, not this signal.
signal asked(head: String, text: String, buttons: PackedStringArray, on_answer: Callable)

## The name of the program in a path, and the name of its picture in `OsIcons` if `icon` is
## empty.
var app_id: String = ""
## The text on the title bar. Emit `changed` after a change.
var title: String = ""
## The short name below the icon. If it is empty, the title takes its place.
var short_name: String = ""
var icon: String = ""
## The sizes of the full window, with its title bar. The window is never smaller than
## `smallest`. At 1280 x 720, the space above the task bar is 1212 x 513.
var first_size: Vector2 = Vector2(640.0, 400.0)
var smallest: Vector2 = Vector2(280.0, 180.0)
## The id of a program. The window opens beside the window of this one, if there is space.
var neighbor: String = ""


## Shows a game, a new one or one from a save.
func bind(_state: GameState) -> void:
	pass


## Shows the state again. It comes only while the window is on the screen, and when the
## window comes back to the screen.
func refresh() -> void:
	pass


## The window left the screen: it is closed or on the task bar, the player went to a
## different scene, or the power went off. The program stops what only a player can watch.
func leave_screen() -> void:
	pass


## Shows one thing in the program. The topic is empty when the program starts, or when a
## path has no topic. Then the program shows its first page.
func open(_topic: String) -> void:
	pass


## True if the program shows this thing now.
func is_at(topic: String) -> bool:
	return topic.is_empty()


## True while the player drags something in the program. Then the keys of the scenes do nothing.
func is_busy() -> bool:
	return false


## Closes a page in the program, for Esc. False if the window itself must close.
func go_back() -> bool:
	return false


## Uses a key that no control used, such as Ctrl and F. It comes only to the front program.
## True if the program used it.
func use_key(_event: InputEventKey) -> bool:
	return false


## The number on the icon, such as the new mails. 0 shows no number.
func badge() -> int:
	return 0


## Shows a message box in front of all windows. `on_answer` gets the index of the button, or
## -1 if the player closed the box.
func ask(head: String, text: String, buttons: PackedStringArray,
		on_answer: Callable = Callable()) -> void:
	asked.emit(head, text, buttons, on_answer)
