class_name OsWindow
extends Control
## One window of Shutters 99: a title bar, three small buttons, a grip at the lower right
## corner, and one content. It moves nothing itself: `OsDesktop` has the rules.

signal close_pressed
signal small_pressed
signal full_pressed
## The player took the title bar (`move`) or the grip (`size`) at a point of the screen.
signal grabbed(kind: String, at: Vector2)
signal pulled(at: Vector2)
signal let_go

const EDGE: float = 4.0
const BAR: float = 24.0
const GRIP: float = 14.0
const KEY: Vector2 = Vector2(20.0, 18.0)
## The width of the small buttons at the right side of the title bar.
const KEYS: float = 70.0

var title: String = "":
	set(value):
		title = value
		_bar.queue_redraw()
## The name of a picture in `OsIcons`. With an empty text, the shutter of the system shows.
var icon: String = "":
	set(value):
		if value != icon:
			icon = value
			_bar.queue_redraw()
var scheme: OsScheme = OsScheme.standard():
	set(value):
		scheme = value
		_draw_again()
var is_front: bool = true:
	set(value):
		if value != is_front:
			is_front = value
			_bar.queue_redraw()
## True if the window fills the screen. The middle button then has a different picture.
var is_full: bool = false:
	set(value):
		if value != is_full:
			is_full = value
			grip.visible = not value
			full_button.queue_redraw()

var close_button: OsButton
var full_button: OsButton
var small_button: OsButton
var grip: Control

var _bar: Control
var _place: Control


## A part of the frame that the player can drag.
class Handle:
	extends Control
	signal grabbed(at: Vector2)
	signal pulled(at: Vector2)
	signal let_go
	signal double_clicked
	var paint: Callable
	var _is_held: bool = false

	func _draw() -> void:
		paint.call(Ink.new(self))

	func _gui_input(event: InputEvent) -> void:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button != null and button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed and button.double_click:
				double_clicked.emit()
			elif button.pressed:
				_is_held = true
				grabbed.emit(button.global_position)
			elif _is_held:
				_is_held = false
				let_go.emit()
			accept_event()
		elif event is InputEventMouseMotion and _is_held:
			pulled.emit((event as InputEventMouseMotion).global_position)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bar = _handle("move", _draw_bar)
	(_bar as Handle).double_clicked.connect(func() -> void: full_pressed.emit())
	_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_bar.offset_left = EDGE
	_bar.offset_right = -EDGE
	_bar.offset_top = EDGE
	_bar.offset_bottom = EDGE + BAR
	add_child(_bar)
	_place = Control.new()
	_place.clip_contents = true
	_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_place.offset_left = EDGE
	_place.offset_right = -EDGE
	_place.offset_bottom = -EDGE
	_place.offset_top = EDGE + BAR
	add_child(_place)
	small_button = _key("Put it on the task bar", 0, func() -> void: small_pressed.emit())
	full_button = _key("Fill the screen, or go back", 1, func() -> void: full_pressed.emit())
	close_button = _key("Close (Esc)", 2, func() -> void: close_pressed.emit())
	grip = _handle("size", _draw_grip)
	grip.mouse_default_cursor_shape = Control.CURSOR_FDIAGSIZE
	grip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grip.offset_left = -GRIP - 2.0
	grip.offset_top = -GRIP - 2.0
	grip.offset_right = -2.0
	grip.offset_bottom = -2.0
	add_child(grip)
	resized.connect(queue_redraw)


## Puts the content below the title bar. The window cuts what does not fit.
func hold(content: Control) -> void:
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_place.add_child(content)


## The part of the title bar with no button, from the corner of the window.
func handle_rect() -> Rect2:
	return Rect2(EDGE, EDGE, size.x - EDGE * 2.0 - KEYS, BAR)


func _handle(kind: String, paint: Callable) -> Handle:
	var made: Handle = Handle.new()
	made.paint = paint
	made.resized.connect(made.queue_redraw)
	made.grabbed.connect(func(at: Vector2) -> void: grabbed.emit(kind, at))
	made.pulled.connect(func(at: Vector2) -> void: pulled.emit(at))
	made.let_go.connect(func() -> void: let_go.emit())
	return made


## The buttons stand from left to right: 0, 1, and 2.
func _key(tip: String, index: int, action: Callable) -> OsButton:
	var made: OsButton = OsButton.new(_draw_key.bind(index))
	made.tooltip_text = tip
	# The keyboard goes to the content. Esc closes the window.
	made.focus_mode = Control.FOCUS_NONE
	made.pressed.connect(action)
	made.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# The button that closes the window has a small distance from the other two.
	var right: float = -EDGE - 3.0 - float(2 - index) * KEY.x - (2.0 if index < 2 else 0.0)
	made.offset_left = right - KEY.x
	made.offset_right = right
	made.offset_top = EDGE + 3.0
	made.offset_bottom = EDGE + 3.0 + KEY.y
	add_child(made)
	return made


func _draw() -> void:
	var ink: Ink = Ink.new(self)
	ink.box(Rect2(Vector2(4.0, 4.0), size), Color(Tone.NIGHT_0, 0.35))
	Shutters.raised(ink, Rect2(Vector2.ZERO, size), scheme)


func _draw_bar(ink: Ink) -> void:
	ink.box(Rect2(Vector2.ZERO, _bar.size), scheme.title if is_front else scheme.title_off)
	if icon.is_empty():
		Shutters.mark(ink, Vector2(5.0, 5.0), 14.0)
	else:
		OsIcons.draw(ink, icon, Rect2(4.0, 4.0, 16.0, 16.0), scheme,
				scheme.title if is_front else scheme.title_off)
	var font: Font = ArtFonts.sans_bold()
	ink.text(font, Vector2(25.0, 17.0), short(font, title, 14, _bar.size.x - KEYS - 29.0), 14,
			scheme.title_text)


## The text, or its start with three dots if it is wider than `room`.
static func short(font: Font, text: String, font_size: int, room: float) -> String:
	if Ink.width_of(font, text, font_size) <= room:
		return text
	var used: String = text
	while not used.is_empty() and Ink.width_of(font, used + "...", font_size) > room:
		used = used.left(-1)
	return used.strip_edges(false) + "..."


func _draw_key(ink: Ink, me: OsButton, index: int) -> void:
	Shutters.button(ink, Rect2(Vector2.ZERO, me.size), me.is_down(), me.is_hovered(), scheme)
	var o: Vector2 = ((me.size - Vector2(10.0, 10.0)) / 2.0).floor()
	if me.is_down():
		o += Vector2.ONE
	var color: Color = scheme.text
	match index:
		0:
			ink.box(Rect2(o + Vector2(1.0, 7.0), Vector2(6.0, 2.0)), color)
		1:
			if is_full:
				ink.frame(Rect2(o + Vector2(3.5, 0.5), Vector2(6.0, 5.0)), color, 1.0)
				ink.box(Rect2(o + Vector2(0.0, 3.0), Vector2(8.0, 7.0)), scheme.face)
				ink.frame(Rect2(o + Vector2(0.5, 3.5), Vector2(6.0, 5.0)), color, 1.0)
			else:
				ink.frame(Rect2(o + Vector2(0.5, 0.5), Vector2(9.0, 8.0)), color, 1.0)
				ink.box(Rect2(o, Vector2(10.0, 2.0)), color)
		2:
			ink.line(o + Vector2(1.0, 1.0), o + Vector2(9.0, 9.0), color, 1.8)
			ink.line(o + Vector2(9.0, 1.0), o + Vector2(1.0, 9.0), color, 1.8)


## Three short lines, as on the corner of an old window.
func _draw_grip(ink: Ink) -> void:
	for step: int in 3:
		var from: Vector2 = Vector2(GRIP - 2.0, 2.0 + float(step) * 4.0)
		var to: Vector2 = Vector2(2.0 + float(step) * 4.0, GRIP - 2.0)
		ink.line(from, to, scheme.shadow, 1.2)
		ink.line(from + Vector2(1.0, 1.0), to + Vector2(1.0, 1.0), scheme.light, 1.0)


func _draw_again() -> void:
	queue_redraw()
	for item: Control in [_bar, small_button, full_button, close_button, grip]:
		item.queue_redraw()
