class_name StatusBar
extends Control
## The bar at the top of each scene: the way to the scenes, the values of the company, the
## speed, the alerts, and the menu. It has one set of places and three looks.
##
## Set `clock` before `bind`. Call `refresh` after a change of the state or of the speed.

signal scene_chosen(name: String)
signal speed_chosen(index: int)
signal alerts_pressed
signal menu_pressed

const HIGH: float = StatusSkin.HIGH
## The scenes in the order of their keys.
const SCENES: Array[String] = ["computer", "workshop", "rack", "garage"]
const LETTERS: Array[String] = ["Q", "W", "E", "R"]
const SCENE_TIPS: Array[String] = [
	"The work computer: the shop and your models", "The workshop: build a PC from your parts",
	"The rack: your PCs and their jobs", "The garage: the full room and the breaker",
]
const VALUES: Array[String] = ["cash", "rate", "power", "time"]
const SPEED_NAMES: Array[String] = ["", "0.5x", "1x", "3x", "10x", "30x", "100x"]
## The share of the way to a new cash value that is left after one second.
const CASH_LAG: float = 0.00000001

## The places, in a window that is 1280 wide.
const BASE_WIDTH: float = 1280.0
const SCENE_X: float = 40.0
const VALUE_X: float = 408.0
const VALUE_Y: float = 7.0
const VALUE_WIDTHS: Array[float] = [100.0, 88.0, 150.0, 148.0]
const SPEED_X: float = 906.0
const SPEED_WIDTHS: Array[float] = [30.0, 43.0, 30.0, 30.0, 38.0, 38.0, 44.0]
const ALERT: Rect2 = Rect2(1174.0, 12.0, 40.0, 32.0)
const GEAR: Rect2 = Rect2(1217.0, 12.0, 27.0, 32.0)
## Label tape is not straight.
const TURNS: Array[float] = [-1.0, 0.6, 0.0, -0.8]

var clock: SimClock
var skin: StatusSkin.Kind = StatusSkin.Kind.METAL
## True while the computer has no power. The bar is on its screen.
var is_dark: bool = false:
	set(value):
		if value != is_dark:
			is_dark = value
			_draw_again()

## The colors of the work computer.
var scheme: OsScheme = OsScheme.standard():
	set(value):
		scheme = value
		_draw_again()

var scene_buttons: Dictionary[String, Button] = {}
var speed_buttons: Array[Button] = []
var alert_button: Button
var menu_button: Button

var _state: GameState
var _scene: String = ""
var _alert_count: int = 0
var _is_alert_red: bool = false
var _shown_cash: float = 0.0
## The speed that the buttons show, or -1.
var _shown_speed: int = -1
var _values: Dictionary[String, Value] = {}
var _numbers: Dictionary[String, String] = {}
var _heads: Dictionary[String, String] = {}
var _speed_head: Value


## A button that draws itself with the look of the bar.
class Item:
	extends Button
	var paint: Callable

	func _init() -> void:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for name: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(name, StyleBoxEmpty.new())

	func _draw() -> void:
		paint.call(Ink.new(self), self)


## A picture with a tooltip and no action.
class Value:
	extends Control
	var paint: Callable

	func _draw() -> void:
		paint.call(Ink.new(self))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index: int in SCENES.size():
		var name: String = SCENES[index]
		var item: Item = _item("%s (%s)" % [SCENE_TIPS[index], LETTERS[index]])
		item.paint = func(ink: Ink, me: Button) -> void:
			StatusSkin.scene(ink, _look(me), me.size, LETTERS[index], name.capitalize(),
					name == _scene, TURNS[index])
		item.pressed.connect(func() -> void: scene_chosen.emit(name))
		scene_buttons[name] = item
	for name: String in VALUES:
		var value: Value = Value.new()
		value.mouse_filter = Control.MOUSE_FILTER_STOP
		value.paint = draw_value.bind(name)
		add_child(value)
		_values[name] = value
		_numbers[name] = ""
		_heads[name] = {"cash": "CASH", "rate": "$ / S", "power": "POWER", "time": ""}[name]
	_speed_head = Value.new()
	_speed_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_head.paint = func(ink: Ink) -> void: StatusSkin.speed_head(ink, _look())
	add_child(_speed_head)
	for index: int in SimClock.SPEEDS.size():
		var item: Item = _item(_speed_text(index))
		item.paint = func(ink: Ink, me: Button) -> void:
			StatusSkin.speed(ink, _look(me), me.size, SPEED_NAMES[index],
					clock != null and clock.index == index)
		item.pressed.connect(func() -> void: speed_chosen.emit(index))
		speed_buttons.append(item)
	alert_button = _item("")
	(alert_button as Item).paint = func(ink: Ink, me: Button) -> void:
		StatusSkin.alert(ink, _look(me), me.size, _alert_count, _is_alert_red)
	alert_button.pressed.connect(func() -> void: alerts_pressed.emit())
	menu_button = _item("Menu (Esc)")
	(menu_button as Item).paint = func(ink: Ink, me: Button) -> void:
		StatusSkin.gear(ink, _look(me), me.size)
	menu_button.pressed.connect(func() -> void: menu_pressed.emit())
	set_alerts(0, false)
	resized.connect(_layout)
	_layout()


func bind(state: GameState) -> void:
	_state = state
	_shown_cash = state.cash
	refresh()


func set_skin(kind: StatusSkin.Kind) -> void:
	if kind != skin:
		skin = kind
		_draw_again()


## Marks the scene that is open.
func set_scene(name: String) -> void:
	if name != _scene:
		_scene = name
		for item: Button in scene_buttons.values():
			item.queue_redraw()


func set_alerts(count: int, is_red: bool) -> void:
	if count != _alert_count or is_red != _is_alert_red:
		_alert_count = count
		_is_alert_red = is_red
		alert_button.queue_redraw()
	alert_button.tooltip_text = "Nothing needs your attention" if count == 0 else (
			"1 thing needs your attention" if count == 1 else
			"%d things need your attention" % count)


## Shows the state and the speed. The cash moves to its new value in `advance`.
func refresh() -> void:
	_show_cash()
	_show("rate", short_money(_state.net_per_second(), 8, true))
	_show("power", "%s / %s W" % [
		UiKit.count(roundi(_state.power_watts())), UiKit.count(roundi(_state.power_limit()))])
	var date: PackedStringArray = _state.date_text().split(" ")
	# 1 January 2020 was a Wednesday.
	var day: String = ["WED", "THU", "FRI", "SAT", "SUN", "MON", "TUE"][_state.hour / 24 % 7]
	var head_text: String = "%s %s %s %s" % [day, date[0], date[1].left(3).to_upper(), date[2]]
	if _heads["time"] != head_text:
		_heads["time"] = head_text
		_values["time"].queue_redraw()
	_show("time", "%02d:00" % (_state.hour % 24))
	for name: String in VALUES:
		_values[name].tooltip_text = value_tip(name)
	var speed: int = clock.index if clock != null else -1
	if speed != _shown_speed:
		_shown_speed = speed
		for item: Button in speed_buttons:
			item.queue_redraw()


## Moves the cash on the bar toward the cash of the state.
func advance(delta: float) -> void:
	if _state == null or _shown_cash == _state.cash:
		return
	_shown_cash = lerpf(_state.cash, _shown_cash, pow(CASH_LAG, delta))
	if absf(_shown_cash - _state.cash) < 0.006:
		_shown_cash = _state.cash
	_show_cash()


func alert_count() -> int:
	return _alert_count


func number(name: String) -> String:
	return _numbers[name]


func head(name: String) -> String:
	return _heads[name]


## The place of a value on the bar. It is the same in each look.
func value_rect(name: String) -> Rect2:
	return Rect2(_values[name].position, _values[name].size)


## The places of all buttons and values, from left to right.
func item_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var items: Array[Control] = []
	items.append_array(scene_buttons.values())
	items.append_array(_values.values())
	items.append_array(speed_buttons)
	items.append_array([alert_button, menu_button])
	for item: Control in items:
		rects.append(Rect2(item.position, item.size))
	return rects


func draw_value(ink: Ink, name: String) -> void:
	var share: float = -1.0
	var is_bad: bool = false
	if name == "power" and _state != null:
		share = _state.power_watts() / _state.power_limit()
		is_bad = share > 1.0
	elif name == "cash":
		is_bad = _state != null and _state.cash < 0.0
	StatusSkin.value(ink, _look(), _values[name].size, _heads[name], _numbers[name],
			name == VALUES[0], share, is_bad)


## How the game calculates a value.
func value_tip(name: String) -> String:
	match name:
		"cash":
			return "\n".join([
				"The money that you can spend now: %s" % UiKit.cash(_state.cash),
				"This hour: %s income - $%.4f electricity" % [
					UiKit.money(_state.income_per_hour), _state.cost_per_hour],
				"All income from users: %s" % UiKit.money(_state.earned),
			])
		"rate":
			return "\n".join([
				"Income: %s each hour, from %s users who pay %s a month" % [
					UiKit.money(_state.income_per_hour),
					UiKit.count(floori(_state.paying_users())), UiKit.money(_state.price)],
				"Electricity: $%.4f each hour" % _state.cost_per_hour,
				"One second at 1x is %s game hours" % SimClock.HOURS_PER_SECOND,
				"(%.4f - %.4f) x %s = %s each second" % [
					_state.income_per_hour, _state.cost_per_hour, SimClock.HOURS_PER_SECOND,
					UiKit.rate(_state.net_per_second())],
			])
		"power":
			return _power_tip()
	return "%s, %02d:00\nDay %s of the company" % [
		_state.date_text(), _state.hour % 24, UiKit.count(_state.hour / 24 + 1)]


## Money in `room` letters or less. A long number loses its cents, and then it is in millions.
static func short_money(value: float, room: int, is_rate: bool = false) -> String:
	var text: String = UiKit.rate(value) if is_rate else UiKit.cash(value)
	if text.length() <= room:
		return text
	var sign: String = "-" if value < 0.0 else ("+" if is_rate else "")
	var size: float = absf(value)
	text = "%s$%s" % [sign, UiKit.count(floori(size))]
	if text.length() <= room:
		return text
	return "%s$%.1fM" % [sign, floorf(size / 100000.0) / 10.0]


func _enter_tree() -> void:
	Shutters.measure(get_viewport())
	get_viewport().size_changed.connect(_on_view_changed)


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_on_view_changed)


## The bevels of the bar have lines of one real pixel, so a new scale draws them again.
func _on_view_changed() -> void:
	Shutters.measure(get_viewport())
	_draw_again()


func _process(delta: float) -> void:
	advance(delta)


func _draw() -> void:
	var ink: Ink = Ink.new(self)
	StatusSkin.back(ink, _look(), size.x)
	var wide: float = 0.0
	for width: float in VALUE_WIDTHS:
		wide += width
	StatusSkin.plate(ink, _look(), Rect2(_values["cash"].position, Vector2(wide, 40.0)))


func _show_cash() -> void:
	_show("cash", short_money(_shown_cash, 10))


func _show(name: String, text: String) -> void:
	if _numbers[name] != text:
		_numbers[name] = text
		_values[name].queue_redraw()


func _power_tip() -> String:
	# The equipment draws power, but it does not heat the room.
	var watts: float = _state.power_watts() - _state.equipment_watts()
	var room_c: float = _state.temperature()
	var lines: PackedStringArray = PackedStringArray()
	for machine: Machine in _state.machines:
		var reason: String = "at work"
		if not machine.is_on:
			reason = "off"
		elif machine.job == Machine.Job.IDLE:
			reason = "no job"
		var celsius: float = machine.temperature(room_c)
		lines.append("%s: %d W, %d °C (%s)" % [
			machine.name, roundi(machine.watts()), roundi(celsius), reason])
	if lines.is_empty():
		lines.append("No machine draws power.")
	if _state.equipment_watts() > 0.0:
		lines.append("The equipment: %d W" % roundi(_state.equipment_watts()))
	lines.append("Above %s W the breaker trips." % UiKit.count(roundi(_state.power_limit())))
	lines.append("The room: %d °C + %s W x %s °C for each watt = %.1f °C" % [
		roundi(RoomPower.ROOM_C), UiKit.count(roundi(watts)),
		UiKit.number(RoomPower.C_PER_WATT * (1.0 + _state.heat_change()), 5), room_c])
	lines.append("A PC above %d °C slows down." % roundi(RoomPower.HOT_C))
	return "\n".join(lines)


func _speed_text(index: int) -> String:
	if index == 0:
		return "Pause (Space)\nYou can build, buy, and plan during a pause."
	var speed: float = SimClock.SPEEDS[index]
	var day: float = 24.0 / SimClock.HOURS_PER_SECOND / speed
	var year: float = day * 365.0
	var year_text: String = "%d seconds" % roundi(year)
	if year >= 3600.0:
		year_text = "%s hours" % UiKit.number(year / 3600.0, 1)
	elif year >= 120.0:
		year_text = "%d minutes" % roundi(year / 60.0)
	return "Speed %s (key %d)\nOne game day is %s seconds. One year is %s." % [
		SPEED_NAMES[index], index, UiKit.number(day, 1), year_text]


func _item(tooltip: String) -> Item:
	var made: Item = Item.new()
	made.tooltip_text = tooltip
	add_child(made)
	return made


func _look(item: Button = null) -> StatusSkin.Look:
	var look: StatusSkin.Look = StatusSkin.Look.new()
	look.kind = skin
	look.scheme = scheme
	look.dark = is_dark and skin == StatusSkin.Kind.SHUTTERS
	if item != null:
		look.hovered = item.is_hovered()
		look.pushed = item.get_draw_mode() in [
			BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
		look.focused = item.has_focus(true)
	return look


func _draw_again() -> void:
	queue_redraw()
	for child: Node in get_children():
		(child as Control).queue_redraw()


## A wider window moves the right groups to the right, and the values to the middle.
func _layout() -> void:
	var extra: float = maxf(size.x - BASE_WIDTH, 0.0)
	var x: float = SCENE_X
	for name: String in SCENES:
		var wide: float = ceilf(Ink.width_of(ArtFonts.head(), name.to_upper(), 14)) + 37.0
		_set_place(scene_buttons[name], Rect2(x, 10.0, wide, 38.0))
		x += wide + 3.0
	x = VALUE_X + roundf(extra / 2.0)
	for index: int in VALUES.size():
		_set_place(_values[VALUES[index]], Rect2(x, VALUE_Y, VALUE_WIDTHS[index], 40.0))
		x += VALUE_WIDTHS[index]
	x = SPEED_X + extra
	_set_place(_speed_head, Rect2(x, 10.0, 10.0, 10.0))
	for index: int in speed_buttons.size():
		_set_place(speed_buttons[index], Rect2(x, 10.0, SPEED_WIDTHS[index], 36.0))
		x += SPEED_WIDTHS[index] + 2.0
	_set_place(alert_button, Rect2(ALERT.position + Vector2(extra, 0.0), ALERT.size))
	_set_place(menu_button, Rect2(GEAR.position + Vector2(extra, 0.0), GEAR.size))
	queue_redraw()


func _set_place(item: Control, rect: Rect2) -> void:
	item.position = rect.position
	item.size = rect.size
