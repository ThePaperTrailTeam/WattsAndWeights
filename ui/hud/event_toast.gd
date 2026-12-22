class_name EventToast
extends Control
## The events of the game, on tags of a workshop. Let it fill the area of the scene.
##
## A tag hangs on a string. The fact is typed, and the joke is in the hand of the owner.
## A tag is as high as its text, so a long joke has room. It goes away after a time that
## fits its length, or with a click. It waits while the pointer is on it. If there are
## more events than `MAX_CARDS`, the next event waits for a free place.

## The player pushed the button of a tag that leads to this place.
signal go_wanted(path: String)

const WIDTH: float = 452.0
const TOP: float = 12.0
const GAP: float = 10.0
const MAX_CARDS: int = 3
## A person reads this many letters in one second.
const LETTERS_PER_SECOND: float = 16.0
const SECONDS_MIN: float = 4.0
const SECONDS_MAX: float = 16.0
## The seconds in which a tag comes and goes.
const FADE: float = 0.22
## No tag of the game is higher than this.
const MAX_HIGH: float = 300.0
## The room for the eyelet at the left of a tag, and the space around its text.
const EYELET: float = 36.0
const PAD: float = 14.0
const FACT_SIZE: int = 13
const FACT_LINE: float = 17.0
const JOKE_SIZE: int = 16
const JOKE_LINE: float = 20.0
const BUTTON_HIGH: float = 30.0
const MANILA: Color = Color("dcc089")
const MANILA_LOW: Color = Color("b8975c")
const STRING: Color = Color("c9c2ac")

## One tag and its time.
class Card:
	extends Control
	var fact: String
	var joke: String
	var important: bool
	## The place of the event, and the button that leads there. Null if there is no place.
	var path: String = ""
	var button: Button
	## The seconds that the tag stays.
	var total: float
	var left: float
	## True while the pointer is on the tag.
	var held: bool = false
	var age: float = 0.0
	## The seconds since the tag started to go away, or a negative number.
	var gone: float = -1.0

	func _draw() -> void:
		var ink: Ink = Ink.new(self)
		var shape: PackedVector2Array = PackedVector2Array([
			Vector2(18.0, 0.0), Vector2(size.x, 0.0), size, Vector2(18.0, size.y), Vector2(0.0, size.y - 22.0),
			Vector2(0.0, 22.0),
		])
		var shadow: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in shape:
			shadow.append(point + Vector2(5.0, 5.0))
		ink.fill(shadow, Tone.NIGHT_0)
		ink.fill(shape, MANILA)
		ink.edge(shape, Tone.NIGHT_0, 1.2)
		# The eyelet. It is red on a tag that warns.
		var hole: Vector2 = Vector2(16.0, size.y / 2.0)
		ink.disc(hole, 7.0, Tone.RED if important else MANILA_LOW)
		ink.ring(hole, 7.0, Tone.NIGHT_0, 1.0)
		ink.disc(hole, 3.0, Tone.NIGHT_0)
		# The string goes up, out of the area of the tags.
		ink.edge(PackedVector2Array([
			hole + Vector2(-1.0, 1.0), hole + Vector2(-9.0, -24.0), Vector2(hole.x - 4.0, -position.y),
		]), STRING, 1.3, false)
		# A line of the pen shows the time that is left.
		var share: float = clampf(left / maxf(total, 0.001), 0.0, 1.0)
		ink.box(Rect2(EYELET, size.y - 6.0, (size.x - EYELET - PAD) * share, 1.5), Tone.NIGHT_0)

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


## The height of the tag for an event text, with or with no button.
static func tag_height(text: String, has_button: bool) -> float:
	var parts: PackedStringArray = split(text)
	var inner: float = WIDTH - EYELET - PAD
	var high: float = PAD + float(Ink.line_count(ArtFonts.typed_bold(), parts[0], FACT_SIZE, inner)) * FACT_LINE
	if not parts[1].is_empty():
		high += 6.0 + float(Ink.line_count(ArtFonts.hand(), parts[1], JOKE_SIZE, inner)) * JOKE_LINE
	if has_button:
		high += 8.0 + BUTTON_HIGH
	return high + PAD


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
		var x: float = (size.x - WIDTH) / 2.0
		# A new tag comes down into its place. The tags below a tag that went away move up.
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
	shown.size = Vector2(WIDTH, tag_height(text, not path.is_empty()))
	# A person hung the tag, so it is not straight.
	shown.pivot_offset = shown.size / 2.0
	shown.rotation = deg_to_rad(-1.2 if _cards.size() % 2 == 0 else 0.8)
	shown.mouse_filter = Control.MOUSE_FILTER_STOP
	shown.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	shown.tooltip_text = "Click to close this message."
	shown.modulate.a = 0.0
	shown.position = Vector2((size.x - WIDTH) / 2.0, TOP - 14.0)
	shown.mouse_entered.connect(func() -> void: shown.held = true)
	shown.mouse_exited.connect(func() -> void: shown.held = false)
	shown.gui_input.connect(_on_card_input.bind(shown))
	var inner: float = WIDTH - EYELET - PAD
	var y: float = PAD - 3.0
	var fact_high: float = float(Ink.line_count(ArtFonts.typed_bold(), shown.fact, FACT_SIZE, inner)) * FACT_LINE
	shown.add_child(_line(shown.fact, ArtFonts.typed_bold(), FACT_SIZE, FACT_LINE, Tone.NIGHT_0,
			Rect2(EYELET, y, inner, fact_high)))
	y += fact_high
	if not shown.joke.is_empty():
		var joke_high: float = float(Ink.line_count(ArtFonts.hand(), shown.joke, JOKE_SIZE, inner)) * JOKE_LINE
		shown.add_child(_line(shown.joke, ArtFonts.hand(), JOKE_SIZE, JOKE_LINE, Metal.PEN,
				Rect2(EYELET, y + 4.0, inner, joke_high)))
		y += 6.0 + joke_high
	if not path.is_empty():
		shown.path = path
		shown.button = Button.new()
		shown.button.text = action
		Metal.style_key(shown.button, true)
		shown.button.position = Vector2(EYELET, y + 10.0)
		shown.button.custom_minimum_size = Vector2(0.0, BUTTON_HIGH - 6.0)
		shown.button.pressed.connect(func() -> void:
			dismiss(shown)
			go_wanted.emit(path))
		shown.add_child(shown.button)
	add_child(shown)
	_cards.append(shown)


## One text of a tag. Its lines break as `Ink.line_count` counts them.
func _line(text: String, font: Font, size_px: int, line_high: float, color: Color, place: Rect2) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("line_spacing", roundi(line_high - font.get_height(size_px)))
	label.position = place.position
	label.size = place.size
	label.custom_minimum_size = Vector2(place.size.x, 0.0)
	return label


func _on_card_input(event: InputEvent, shown: Card) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		shown.accept_event()
		if shown.gone < 0.0:
			shown.gone = 0.0
