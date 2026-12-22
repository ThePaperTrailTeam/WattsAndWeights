class_name ComputerScene
extends GameScene
## The work computer: the main scene. The shop and the models are two windows on a simple
## desktop, until Shutters 99 takes their place.
##
## The topics are `shop`, `shop/<type of part>`, `models`, and `models/<id of a model>`.

## The player opened the shop, or bought a part.
signal shopping
## The player set a price, also if it is the same price.
signal price_chosen

const WINDOWS: Array[String] = ["shop", "models"]
const TITLES: Dictionary[String, String] = {
	"shop": "Parts Barn - Shop", "models": "Models",
}
const NAMES: Dictionary[String, String] = {"shop": "Shop", "models": "Models"}
const ICON_WIDTH: float = 84.0

var shop: ShopPanel
var models: ModelPanel
## The name of the open window, or an empty text.
var window: String = ""
var windows: Dictionary[String, OsWindow] = {}
## The icons on the desktop and the buttons at the bottom, by the name of the window.
var icons: Dictionary[String, Button] = {}
var tasks: Dictionary[String, Button] = {}
## The note on the black screen after a breaker trip, and its button.
var dark_note: PanelContainer
var garage_button: Button

var _state: GameState
var _art: DeskArt
var _clock: Label


func _init() -> void:
	_art = DeskArt.new()
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_art)
	for name: String in WINDOWS:
		_make_icon(name)
		_make_task(name)
	_clock = UiKit.label("")
	_clock.add_theme_font_override("font", ArtFonts.sans_medium())
	_clock.add_theme_font_size_override("font_size", 13)
	_clock.add_theme_color_override("font_color", Shutters.TEXT)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_clock)
	shop = ShopPanel.new()
	shop.bought.connect(func() -> void: shopping.emit())
	_make_window("shop", shop)
	models = ModelPanel.new()
	models.chat.answered.connect(func() -> void: memory_changed.emit())
	models.price_chosen.connect(func() -> void: price_chosen.emit())
	models.rack_wanted.connect(func() -> void: go_wanted.emit("rack"))
	models.machine_wanted.connect(func(id: int) -> void: go_wanted.emit("rack/%d" % id))
	_make_window("models", models)
	_make_dark_note()
	resized.connect(_layout)
	_layout()


func skin() -> StatusSkin.Kind:
	return StatusSkin.Kind.SHUTTERS


func bind(state: GameState) -> void:
	_state = state
	shop.bind(state)
	shop.show_type("")
	models.bind(state)
	var memory: Variant = state.text_memory.get("chat")
	models.chat.book.restore(
			(memory as Dictionary).duplicate(true) if memory is Dictionary else {})
	_show_window("shop" if state.models.is_empty() else "models")


func refresh() -> void:
	if _art.is_dark == _state.breaker_on:
		_set_dark(not _state.breaker_on)
	if is_dark():
		return
	_clock.text = "%02d:00" % (_state.hour % 24)
	if window == "shop":
		shop.refresh()
	elif window == "models":
		models.refresh()


func open(topic: String) -> void:
	var fields: PackedStringArray = topic.split("/")
	if not windows.has(fields[0]):
		return
	if fields[0] == "shop":
		shop.show_type(fields[1] if fields.size() > 1 else "")
	elif fields.size() > 1:
		models.select(fields[1].to_int())
	_show_window(fields[0])


func is_at(topic: String) -> bool:
	var fields: PackedStringArray = topic.split("/")
	if topic.is_empty():
		return true
	if fields[0] != window or is_dark():
		return false
	if fields.size() == 1:
		return true
	return fields[1] == (shop.type if window == "shop" else str(models.selected_id))


func is_dark() -> bool:
	return _art.is_dark


func shows_step(step: String) -> bool:
	# The note on the black screen says this.
	return step == "breaker"


func go_back() -> bool:
	if is_dark():
		return false
	if window == "shop" and not shop.details_id.is_empty():
		shop.close_details()
		return true
	if window.is_empty():
		return false
	_show_window("")
	return true


func guide_place() -> Rect2:
	# The line is a note on the frame of the monitor, so it covers no window.
	return Rect2(0.0, TOP, size.x, size.y - TOP - 60.0)


func card_place() -> Rect2:
	var screen: Rect2 = DeskArt.screen_rect(size)
	return Rect2(screen.position.x, TOP, screen.size.x, screen.end.y - TOP)


func remember(memory: Dictionary) -> void:
	memory["chat"] = models.chat.book.to_dict()


## Opens a window from its icon. The shop then shows all parts.
func _on_chosen(name: String) -> void:
	if window != name:
		open(name)


func _show_window(name: String) -> void:
	window = name
	for each: String in windows:
		windows[each].visible = each == name and not is_dark()
		tasks[each].queue_redraw()
	if _state != null:
		refresh()
	if name == "shop" and not is_dark():
		shopping.emit()
	view_changed.emit()


## Without power, the screen is black. The windows are the same when the power is back.
func _set_dark(is_off: bool) -> void:
	_art.is_dark = is_off
	for name: String in WINDOWS:
		icons[name].visible = not is_off
		tasks[name].visible = not is_off
		windows[name].visible = not is_off and name == window
	_clock.visible = not is_off
	dark_note.visible = is_off
	view_changed.emit()


# ---------------------------------------------------------------- the controls

## A paper note on the glass. It is not a window, because the computer is off.
func _make_dark_note() -> void:
	dark_note = PanelContainer.new()
	dark_note.visible = false
	dark_note.add_theme_stylebox_override("panel", Metal.sheet(Metal.MASKING, 20.0))
	var body: VBoxContainer = UiKit.column(Palette.S12)
	dark_note.add_child(body)
	var head: Label = UiKit.label("No power")
	head.add_theme_font_override("font", ArtFonts.hand())
	head.add_theme_font_size_override("font_size", 28)
	var text: Label = UiKit.paragraph(
			"The breaker tripped, and the computer uses the same circuit. Reset the breaker "
			+ "in the garage. Nothing that you bought is lost.")
	text.add_theme_font_override("font", ArtFonts.sans_medium())
	text.add_theme_font_size_override("font_size", 16)
	text.custom_minimum_size.x = 340.0
	for label: Label in [head, text]:
		label.add_theme_color_override("font_color", Metal.PEN)
		body.add_child(label)
	garage_button = UiKit.button("Go to the garage")
	Metal.style_key(garage_button, true)
	garage_button.pressed.connect(func() -> void: go_wanted.emit("garage"))
	body.add_child(garage_button)
	add_child(dark_note)
	dark_note.minimum_size_changed.connect(_place_dark_note)


func _place_dark_note() -> void:
	dark_note.reset_size()
	var screen: Rect2 = DeskArt.screen_rect(size)
	# The card of the event hangs above the note.
	dark_note.position = Vector2(screen.get_center().x - dark_note.size.x / 2.0,
			screen.end.y - dark_note.size.y - 48.0).round()


func _make_window(name: String, content: Control) -> void:
	var made: OsWindow = OsWindow.new()
	made.title = TITLES[name]
	made.hold(content)
	made.close_pressed.connect(func() -> void: _show_window(""))
	windows[name] = made
	add_child(made)


func _make_icon(name: String) -> void:
	var made: StatusBar.Item = StatusBar.Item.new()
	made.tooltip_text = "Open: %s" % TITLES[name]
	made.paint = func(ink: Ink, me: Button) -> void:
		if me.is_hovered() or me.has_focus(true):
			ink.box(Rect2(Vector2.ZERO, me.size), Shutters.WALL_LOW)
			ink.frame(Rect2(Vector2.ZERO, me.size), Shutters.LIGHT, 1.0)
		var at: Vector2 = Vector2(me.size.x / 2.0 - 16.0, 8.0)
		if name == "shop":
			_draw_shop(ink, at)
		else:
			_draw_models(ink, at)
		ink.text_center(ArtFonts.sans_medium(), Vector2(me.size.x / 2.0, 56.0), NAMES[name], 13,
				Shutters.LIGHT)
	made.pressed.connect(_on_chosen.bind(name))
	icons[name] = made
	add_child(made)


func _make_task(name: String) -> void:
	var made: StatusBar.Item = StatusBar.Item.new()
	made.tooltip_text = "Open: %s" % TITLES[name]
	made.paint = func(ink: Ink, me: Button) -> void:
		var is_open: bool = window == name
		Shutters.button(ink, Rect2(Vector2.ZERO, me.size), is_open, me.is_hovered())
		var move: Vector2 = Vector2.ONE if is_open else Vector2.ZERO
		ink.icon("shop" if name == "shop" else "model", Vector2(7.0, 4.0) + move, 16.0,
				Shutters.TEXT)
		ink.text(ArtFonts.sans_bold() if is_open else ArtFonts.sans_medium(),
				Vector2(29.0, 17.0) + move, TITLES[name], 13, Shutters.TEXT)
		if me.has_focus(true):
			ink.frame(Rect2(3.0, 3.0, me.size.x - 6.0, me.size.y - 6.0), Shutters.TEXT, 1.0)
	made.pressed.connect(_on_chosen.bind(name))
	tasks[name] = made
	add_child(made)


## The shop: a box with a price tag.
func _draw_shop(ink: Ink, o: Vector2) -> void:
	var lid: PackedVector2Array = PackedVector2Array([
		o + Vector2(2.0, 10.0), o + Vector2(8.0, 3.0), o + Vector2(24.0, 3.0), o + Vector2(30.0, 10.0),
	])
	_box(ink, Rect2(o + Vector2(2.0, 10.0), Vector2(28.0, 20.0)), Color("dcc089"))
	ink.line(o + Vector2(16.0, 10.0), o + Vector2(16.0, 30.0), Tone.NIGHT_0, 1.5)
	ink.fill(lid, Metal.MASKING)
	ink.edge(lid, Tone.NIGHT_0, 2.0)
	_box(ink, Rect2(o + Vector2(20.0, 18.0), Vector2(14.0, 9.0)), Tone.SPOT)


## The models: three layers.
func _draw_models(ink: Ink, o: Vector2) -> void:
	var colors: Array[Color] = [Tone.BLUE, Tone.BONE, Tone.SPOT]
	for layer: int in 3:
		var middle: Vector2 = o + Vector2(16.0, 24.0 - float(layer) * 7.0)
		var shape: PackedVector2Array = PackedVector2Array([
			middle + Vector2(-15.0, 0.0), middle + Vector2(0.0, -6.0), middle + Vector2(15.0, 0.0),
			middle + Vector2(0.0, 6.0),
		])
		ink.fill(shape, colors[layer])
		ink.edge(shape, Tone.NIGHT_0, 2.0)


func _box(ink: Ink, rect: Rect2, color: Color) -> void:
	ink.box(rect, color)
	ink.frame(rect, Tone.NIGHT_0, 2.0)


func _layout() -> void:
	var screen: Rect2 = DeskArt.screen_rect(size)
	var low: float = screen.end.y - DeskArt.TASK_BAR
	for index: int in WINDOWS.size():
		var name: String = WINDOWS[index]
		_put(icons[name], Rect2(screen.position.x + 10.0,
				screen.position.y + 48.0 + float(index) * 76.0, ICON_WIDTH, 68.0))
		_put(tasks[name], Rect2(screen.position.x + 4.0 + float(index) * 186.0, low + 3.0,
				182.0, 24.0))
		if windows.has(name):
			var left: float = screen.position.x + ICON_WIDTH + 22.0
			_put(windows[name], Rect2(left, screen.position.y + 44.0,
					screen.end.x - left - 12.0, low - screen.position.y - 54.0))
	_place_dark_note()
	_put(_clock, Rect2(screen.end.x - 80.0, low, 68.0, DeskArt.TASK_BAR))


func _put(item: Control, rect: Rect2) -> void:
	item.position = rect.position
	item.size = rect.size
