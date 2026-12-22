class_name OsNotices
extends Control
## The messages of the game on the screen of Shutters 99. Each one is a small box above the
## task bar. It takes no key from the player, and the windows behind it still work.
##
## An important box stays until the player closes it. Any other box goes away after a click on
## it, or after a time that fits its length. It waits while the pointer is on it. If there are more messages
## than `MAX_CARDS`, the next one waits for a free place. A box that nobody sees does not
## become older, because the engine stops this control with the computer.

## The player pushed the button of a box that leads to this place.
signal go_wanted(path: String)

const WIDTH: float = 340.0
const GAP: float = 6.0
const MAX_CARDS: int = 2
## A person reads this many letters in one second.
const LETTERS_PER_SECOND: float = 16.0
const SECONDS_MIN: float = 4.0
const SECONDS_MAX: float = 16.0


## One message in its window.
class Card:
	extends OsWindow
	var fact: String
	var joke: String
	var important: bool
	## The place of the event, and the button that leads there. Null if there is no place.
	var path: String = ""
	var button: Button
	var left: float
	## The seconds that the player could see the box.
	var age: float = 0.0
	var body: Control

	func need() -> Vector2:
		return Vector2(WIDTH, body.get_combined_minimum_size().y + EDGE * 2.0 + BAR)


var scheme: OsScheme = OsScheme.standard():
	set(value):
		scheme = value
		for shown: Card in _cards:
			shown.scheme = value

var _cards: Array[Card] = []
var _waiting: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows one message. The first line of `text` is the fact, and the rest is the joke. With
## `path`, the box has a button with the text `action` that leads to this place.
func show_event(text: String, important: bool, action: String = "", path: String = "") -> void:
	if text.strip_edges().is_empty():
		return
	if _cards.size() >= MAX_CARDS:
		_waiting.append({"text": text, "important": important, "action": action, "path": path})
		return
	_add(text, important, action, path)


## The fact and the joke of an event text. The joke is empty if the text has one line.
static func split(text: String) -> PackedStringArray:
	var clean: String = text.strip_edges()
	var at: int = clean.find("\n")
	if at < 0:
		return PackedStringArray([clean, ""])
	return PackedStringArray(
			[clean.substr(0, at).strip_edges(), clean.substr(at + 1).strip_edges()])


## The seconds that a person needs for this text.
static func seconds_for(text: String) -> float:
	var letters: float = float(text.strip_edges().length())
	return clampf(2.0 + letters / LETTERS_PER_SECOND, SECONDS_MIN, SECONDS_MAX)


func card_count() -> int:
	return _cards.size()


func waiting_count() -> int:
	return _waiting.size()


## The box at this index. Index 0 is the oldest one.
func card(index: int) -> Card:
	return _cards[index]


## Removes one box, and shows the next message that waits.
func dismiss(shown: Card) -> void:
	if not _cards.has(shown):
		return
	_cards.erase(shown)
	remove_child(shown)
	shown.queue_free()
	if not _waiting.is_empty():
		var next: Dictionary = _waiting.pop_front()
		_add(next["text"], next["important"], next["action"], next["path"])
	arrange()


## Removes all messages, for a new game.
func clear() -> void:
	_waiting.clear()
	while not _cards.is_empty():
		dismiss(_cards[0])


func _process(delta: float) -> void:
	for shown: Card in _cards.duplicate():
		shown.age += delta
		var is_held: bool = is_inside_tree() \
				and shown.get_global_rect().has_point(get_global_mouse_position())
		if shown.important or is_held:
			continue
		shown.left -= delta
		if shown.left <= 0.0:
			dismiss(shown)


## The newest box is the lowest one, above the task bar. It is at the left side, because the
## programs have their buttons at the right side, and a box must not cover them.
func arrange() -> void:
	var low: float = size.y - GAP
	for index: int in range(_cards.size() - 1, -1, -1):
		var shown: Card = _cards[index]
		shown.size = shown.need()
		low -= shown.size.y
		shown.position = Vector2(GAP, low).round()
		low -= GAP


func _add(text: String, important: bool, action: String, path: String) -> void:
	var parts: PackedStringArray = split(text)
	var shown: Card = Card.new()
	shown.fact = parts[0]
	shown.joke = parts[1]
	shown.important = important
	shown.path = path
	shown.left = seconds_for(text)
	shown.scheme = scheme
	shown.title = "Important" if important else "Message"
	for part: Control in [shown.small_button, shown.full_button, shown.grip]:
		part.visible = false
	shown.close_pressed.connect(dismiss.bind(shown))
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	var row: HBoxContainer = UiKit.row(10)
	margin.add_child(row)
	if important:
		var sign: OsDesktop.Picture = OsDesktop.Picture.new()
		sign.paint = func(ink: Ink) -> void: Shutters.warning(ink, Vector2(2.0, 2.0), 24.0, Tone.SPOT)
		sign.custom_minimum_size = Vector2(28.0, 28.0)
		sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(sign)
	var column: VBoxContainer = UiKit.column(6)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	for line: String in parts:
		if not line.is_empty():
			var label: Label = UiKit.paragraph(line, "" if line == shown.fact else "DimLabel")
			label.custom_minimum_size.x = WIDTH - 2.0 * OsWindow.EDGE - (58.0 if important else 20.0)
			column.add_child(label)
	if not path.is_empty():
		shown.button = Button.new()
		shown.button.text = action
		shown.button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		shown.button.pressed.connect(func() -> void:
			dismiss(shown)
			go_wanted.emit(path))
		column.add_child(shown.button)
	shown.body = margin
	if not important:
		margin.mouse_filter = Control.MOUSE_FILTER_STOP
		margin.gui_input.connect(func(event: InputEvent) -> void:
			var push: InputEventMouseButton = event as InputEventMouseButton
			if push != null and push.pressed and push.button_index == MOUSE_BUTTON_LEFT:
				margin.accept_event()
				dismiss(shown))
	shown.hold(margin)
	margin.minimum_size_changed.connect(arrange)
	add_child(shown)
	_cards.append(shown)
	arrange()
