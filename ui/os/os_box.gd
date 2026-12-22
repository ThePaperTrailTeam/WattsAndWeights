class_name OsBox
extends Control
## A message box in front of all windows. The player must answer it first. It covers the
## screen of the computer, so nothing below it gets a click.

## The index of the button, or -1 if the player closed the box.
signal answered(index: int)

const TEXT_WIDTH: float = 290.0

var scheme: OsScheme = OsScheme.standard():
	set(value):
		scheme = value
		window.scheme = value
var window: OsWindow
var buttons: Array[Button] = []

var _text: Label
var _row: HBoxContainer
var _body: MarginContainer
var _sign: Control


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	window = OsWindow.new()
	window.small_button.visible = false
	window.full_button.visible = false
	window.grip.visible = false
	window.close_pressed.connect(answer.bind(-1))
	add_child(window)
	_body = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		_body.add_theme_constant_override("margin_" + side, 14)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	_body.add_child(column)
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	column.add_child(top)
	_sign = OsDesktop.Picture.new()
	(_sign as OsDesktop.Picture).paint = func(ink: Ink) -> void:
		Shutters.warning(ink, Vector2(3.0, 3.0), 34.0, Tone.SPOT)
	_sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sign.custom_minimum_size = Vector2(42.0, 42.0)
	_sign.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(_sign)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = TEXT_WIDTH
	_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_text)
	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 8)
	column.add_child(_row)
	window.hold(_body)
	_body.minimum_size_changed.connect(_layout)
	resized.connect(_layout)


## Shows a text with one or more buttons. The first button is the default answer: it has the
## keyboard, and Return selects it. With no button, the box has "OK".
func ask(title: String, text: String, labels: PackedStringArray) -> void:
	window.title = title
	_text.text = text
	buttons.clear()
	for old: Node in _row.get_children():
		_row.remove_child(old)
		old.queue_free()
	var names: PackedStringArray = labels if not labels.is_empty() else PackedStringArray(["OK"])
	for index: int in names.size():
		var made: Button = Button.new()
		made.text = names[index]
		made.theme_type_variation = "PrimaryButton" if index == 0 else ""
		made.custom_minimum_size = Vector2(90.0, 28.0)
		made.pressed.connect(answer.bind(index))
		_row.add_child(made)
		buttons.append(made)
	visible = true
	_layout()
	take_focus()


## Gives the keyboard to the default answer.
func take_focus() -> void:
	if visible and is_inside_tree() and is_visible_in_tree():
		buttons[0].grab_focus()


func answer(index: int) -> void:
	if not visible:
		return
	visible = false
	answered.emit(index)


## The text that the player reads now.
func text() -> String:
	return _text.text if visible else ""


func _layout() -> void:
	var need: Vector2 = _body.get_combined_minimum_size() \
			+ Vector2(OsWindow.EDGE * 2.0, OsWindow.EDGE * 2.0 + OsWindow.BAR)
	window.size = need
	window.position = ((size - need) / 2.0).max(Vector2.ZERO).round()
