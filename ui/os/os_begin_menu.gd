class_name OsBeginMenu
extends PanelContainer
## The menu of the Begin button: all programs, the settings of the display, and "Shut
## down...". The strip at its left side has the name of the system.

signal app_chosen(app_id: String)
signal shut_down_pressed

const STRIP: float = 26.0
const WIDE: float = 262.0
const LINE: float = 26.0

## The lines of the menu, by the id of the program.
var items: Dictionary[String, Button] = {}
var shut_down: Line
## Short hints for the player. The menu shows one of them, and a different one each time.
var tips: Array[String] = []:
	set(value):
		tips = value
		_tip = randi() % maxi(tips.size(), 1)
		next_tip()
var tip_label: Label

var _scheme: OsScheme = OsScheme.standard()
var _lines: VBoxContainer
var _tip: int = 0


class Strip:
	extends Control
	var paint: Callable

	func _draw() -> void:
		paint.call(Ink.new(self), self)


## A line with a picture in front of its text.
class Line:
	extends Button
	var picture: String = ""
	var scheme: OsScheme = OsScheme.standard()

	func _draw() -> void:
		OsIcons.draw(Ink.new(self), picture, Rect2(6.0, 2.0, 22.0, 22.0), scheme)


func _init() -> void:
	visible = false
	theme_type_variation = "Raised"
	mouse_filter = Control.MOUSE_FILTER_STOP
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	add_child(row)
	var strip: Strip = Strip.new()
	strip.custom_minimum_size.x = STRIP
	strip.paint = _draw_strip
	row.add_child(strip)
	_lines = VBoxContainer.new()
	_lines.add_theme_constant_override("separation", 0)
	_lines.custom_minimum_size.x = WIDE
	var body: VBoxContainer = VBoxContainer.new()
	body.add_theme_constant_override("separation", 0)
	row.add_child(body)
	body.add_child(_lines)
	tip_label = Label.new()
	tip_label.theme_type_variation = "SmallLabel"
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_label.visible = false
	var space: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "bottom"]:
		space.add_theme_constant_override("margin_" + side, 6 if side != "bottom" else 3)
	space.add_child(tip_label)
	body.add_child(space)


func show_apps(apps: Dictionary[String, OsApp], scheme: OsScheme) -> void:
	_scheme = scheme
	items.clear()
	for old: Node in _lines.get_children():
		_lines.remove_child(old)
		old.queue_free()
	for id: String in apps:
		if id != OsDesktop.SETTINGS:
			_add_app(apps[id])
	_lines.add_child(HSeparator.new())
	if apps.has(OsDesktop.SETTINGS):
		_add_app(apps[OsDesktop.SETTINGS])
	shut_down = _add_line("Shut down...", "shut_down")
	shut_down.pressed.connect(func() -> void: shut_down_pressed.emit())
	_lines.add_child(HSeparator.new())


## Shows the next hint, and the first one after the last one.
func next_tip() -> void:
	tip_label.visible = not tips.is_empty()
	if tips.is_empty():
		return
	_tip = (_tip + 1) % tips.size()
	tip_label.text = "%s %s" % [Language.of("Tip:"), Language.of(tips[_tip])]


func take_focus() -> void:
	if is_inside_tree() and not items.is_empty():
		(items.values()[0] as Button).grab_focus()


func _add_app(app: OsApp) -> void:
	var text: String = app.title if app.short_name.is_empty() else app.short_name
	var line: Button = _add_line(text, app.app_id if app.icon.is_empty() else app.icon)
	line.pressed.connect(func() -> void: app_chosen.emit(app.app_id))
	items[app.app_id] = line


func _add_line(text: String, picture: String) -> Line:
	var made: Line = Line.new()
	made.text = "        " + text
	made.picture = picture
	made.scheme = _scheme
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.theme_type_variation = "MenuItem"
	made.custom_minimum_size.y = LINE
	# The pointer and the keyboard have one selection together, as in an old menu.
	made.mouse_entered.connect(func() -> void:
		if made.is_visible_in_tree():
			made.grab_focus())
	_lines.add_child(made)
	return made


func _draw_strip(ink: Ink, me: Control) -> void:
	ink.box(Rect2(Vector2.ZERO, me.size), _scheme.title)
	# With few programs, the name needs the full height.
	if me.size.y > 130.0:
		Shutters.mark(ink, Vector2(6.0, 6.0), 17.0)
	if ink.item == null:
		return
	# The name goes from the bottom to the top.
	ink.item.draw_set_transform(Vector2(19.0, me.size.y - 8.0), -PI / 2.0)
	ink.text(ArtFonts.head_tight(), Vector2.ZERO, Shutters.NAME, 20, _scheme.title_text)
	ink.item.draw_set_transform(Vector2.ZERO)
