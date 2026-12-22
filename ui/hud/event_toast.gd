class_name EventToast
extends Control
## The cards of the events, on top of the room. Let it fill the room.
##
## Each card shows the fact in strong text and the joke below it. A card goes away after
## a time that fits its length, or with a click. It waits while the pointer is on it.
## If there are more events than `MAX_CARDS`, the next event waits for a free place.

## The player pushed the button of a card that leads to this place.
signal go_wanted(path: String)

const WIDTH: float = 440.0
const TOP: float = 12.0
const GAP: float = 8.0
const MAX_CARDS: int = 3
## A person reads this many letters in one second.
const LETTERS_PER_SECOND: float = 16.0
const SECONDS_MIN: float = 4.0
const SECONDS_MAX: float = 16.0
## The seconds in which a card comes and goes.
const FADE: float = 0.22

## One card and its time.
class Card:
	extends PanelContainer
	var fact: String
	var joke: String
	var important: bool
	## The place of the event, and the button that leads there. Null if there is no place.
	var path: String = ""
	var button: Button
	## The seconds that the card stays.
	var total: float
	var left: float
	## True while the pointer is on the card.
	var held: bool = false
	var age: float = 0.0
	## The seconds since the card started to go away, or a negative number.
	var gone: float = -1.0

	func _draw() -> void:
		var share: float = clampf(left / maxf(total, 0.001), 0.0, 1.0)
		var color: Color = Palette.AMBER if important else Palette.LINE_HIGH
		draw_rect(Rect2(10.0, size.y - 4.0, (size.x - 20.0) * share, 2.0), color)

var _cards: Array[Card] = []
var _waiting: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows one event. The first line of `text` is the fact. The text after the first line
## break is the joke. An important event has a stronger frame. With `path`, the card has a
## button with the text `action` that leads to this place.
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


## The seconds that a card with this text stays.
static func seconds_for(text: String) -> float:
	var letters: float = float(text.strip_edges().length())
	return clampf(2.0 + letters / LETTERS_PER_SECOND, SECONDS_MIN, SECONDS_MAX)


## The number of cards that show now.
func card_count() -> int:
	return _cards.size()


## The number of events that wait for a free place.
func waiting_count() -> int:
	return _waiting.size()


## The card at this index. Index 0 is the oldest card.
func card(index: int) -> Card:
	return _cards[index]


## Removes one card at once and shows the next event that waits.
func dismiss(shown: Card) -> void:
	if not _cards.has(shown):
		return
	_cards.erase(shown)
	remove_child(shown)
	shown.queue_free()
	if not _waiting.is_empty():
		var next: Dictionary = _waiting.pop_front()
		_add(next["text"], next["important"], next["action"], next["path"])


func _process(delta: float) -> void:
	var y: float = TOP
	for shown: Card in _cards.duplicate():
		shown.age += delta
		if shown.gone >= 0.0:
			shown.gone += delta
			if shown.gone >= FADE:
				dismiss(shown)
				continue
		elif not shown.held:
			shown.left -= delta
			if shown.left <= 0.0:
				shown.gone = 0.0
		shown.reset_size()
		var x: float = (size.x - WIDTH) / 2.0
		# A new card comes down into its place. The cards below a card that went away move up.
		var coming: float = clampf(shown.age / FADE, 0.0, 1.0)
		var goal: float = y - (1.0 - coming) * 14.0
		shown.position = Vector2(x, lerpf(shown.position.y, goal, minf(delta * 14.0, 1.0)))
		var going: float = 0.0 if shown.gone < 0.0 else clampf(shown.gone / FADE, 0.0, 1.0)
		shown.modulate.a = coming * (1.0 - going)
		shown.queue_redraw()
		y += shown.size.y + GAP


func _add(text: String, important: bool, action: String, path: String) -> void:
	var parts: PackedStringArray = split(text)
	var shown: Card = Card.new()
	shown.fact = parts[0]
	shown.joke = parts[1]
	shown.important = important
	shown.total = seconds_for(text)
	shown.left = shown.total
	shown.theme_type_variation = "ToastStrong" if important else "Toast"
	shown.custom_minimum_size = Vector2(WIDTH, 0.0)
	shown.mouse_filter = Control.MOUSE_FILTER_STOP
	shown.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	shown.tooltip_text = "Click to close this message."
	shown.modulate.a = 0.0
	shown.position = Vector2((size.x - WIDTH) / 2.0, TOP - 14.0)
	shown.mouse_entered.connect(func() -> void: shown.held = true)
	shown.mouse_exited.connect(func() -> void: shown.held = false)
	shown.gui_input.connect(_on_card_input.bind(shown))

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", Palette.S12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shown.add_child(row)
	var icon: Icon = Icon.new()
	icon.kind = "warning" if important else "info"
	icon.color = Palette.AMBER if important else Palette.TEXT_DIM
	icon.side = 20
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override("separation", Palette.S4)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lines)
	var fact: Label = Label.new()
	fact.text = shown.fact
	fact.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fact.add_theme_font_override("font", ThemeBuilder.semibold())
	lines.add_child(fact)
	if not shown.joke.is_empty():
		var joke: Label = Label.new()
		joke.text = shown.joke
		joke.theme_type_variation = "DimLabel"
		joke.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lines.add_child(joke)
	if not path.is_empty():
		shown.path = path
		shown.button = UiKit.button(action)
		shown.button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		shown.button.pressed.connect(func() -> void:
			dismiss(shown)
			go_wanted.emit(path))
		lines.add_child(shown.button)
	add_child(shown)
	_cards.append(shown)


func _on_card_input(event: InputEvent, shown: Card) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		shown.accept_event()
		if shown.gone < 0.0:
			shown.gone = 0.0
