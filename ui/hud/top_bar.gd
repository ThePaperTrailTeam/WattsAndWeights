class_name TopBar
extends PanelContainer
## The bar at the top of each screen: the screens, the values of the company, and the speed.

signal view_chosen(name: String)
signal shop_pressed
signal speed_chosen(index: int)
signal menu_pressed

const SPEED_NAMES: Array[String] = ["", "0.5x", "1x", "3x", "10x", "30x", "100x"]
## The share of the way to a new cash value that is left after one second.
const CASH_LAG: float = 0.00001

## Set the clock before `bind`.
var clock: SimClock

var cash_label: Label
var rate_label: Label
var power_label: Label
var heat_label: Label
var date_label: Label
var room_button: Button
var bench_button: Button
var models_button: Button
var shop_button: Button
var menu_button: Button
var speed_buttons: Array[Button] = []

var _state: GameState
var _power_bar: Gauge
## The styles of the buttons in the bar.
var _narrow_boxes: Dictionary[String, StyleBox] = {}
var _shown_cash: float = 0.0


func _init() -> void:
	theme_type_variation = "Bar"
	var line: HBoxContainer = UiKit.row(Palette.S12)
	add_child(line)

	var views: HBoxContainer = UiKit.row(2)
	views.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(views)
	room_button = _view_button("Garage", "room", "See the garage and its machines")
	room_button.pressed.connect(func() -> void: view_chosen.emit("room"))
	views.add_child(room_button)
	bench_button = _view_button("Workbench", "workbench", "Build a PC from your parts")
	bench_button.pressed.connect(func() -> void: view_chosen.emit("workbench"))
	views.add_child(bench_button)
	models_button = _view_button("Models", "model", "Release your models, and talk to them")
	models_button.pressed.connect(func() -> void: view_chosen.emit("models"))
	views.add_child(models_button)
	shop_button = _view_button("Shop", "shop", "Buy and sell parts")
	shop_button.pressed.connect(func() -> void: shop_pressed.emit())
	views.add_child(shop_button)

	line.add_child(UiKit.spring())
	cash_label = _value(line, "Cash", "cash", 92.0)
	rate_label = _value(line, "$ / s", "chart", 62.0)
	power_label = _value(line, "Power", "power", 124.0)
	heat_label = _value(line, "Room", "temperature", 62.0)
	date_label = _value(line, "Date", "date", 92.0)
	line.add_child(UiKit.spring())
	line.add_child(_speeds())
	menu_button = UiKit.button("", "settings", "FlatButton")
	menu_button.tooltip_text = "Menu (Esc)"
	menu_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_button.pressed.connect(func() -> void: menu_pressed.emit())
	_narrow(menu_button)
	line.add_child(menu_button)


func bind(state: GameState) -> void:
	_state = state
	_shown_cash = state.cash
	refresh()


## Shows the state and the speed. The cash moves to its new value in `_process`.
func refresh() -> void:
	_show_cash()
	var net: float = _state.net_per_second()
	rate_label.text = UiKit.rate(net)
	UiKit.tint(rate_label, Palette.TEXT_DIM if absf(net) < 0.0005 else (
			Palette.GOOD if net > 0.0 else Palette.WARN))
	UiKit.tip(rate_label, "\n".join([
		"Income: %s each hour, from %s users who pay %s a month" % [
			UiKit.money(_state.income_per_hour), UiKit.count(floori(_state.paying_users())),
			UiKit.money(_state.price)],
		"Electricity: $%.4f each hour" % _state.cost_per_hour,
		"One second at 1x is %s game hours" % SimClock.HOURS_PER_SECOND,
		"(%.4f - %.4f) x %s = %s each second" % [
			_state.income_per_hour, _state.cost_per_hour, SimClock.HOURS_PER_SECOND,
			UiKit.rate(net)],
	]))
	var watts: float = _state.power_watts()
	var share: float = watts / RoomPower.LIMIT_W
	power_label.text = "%s / %s W" % [
		UiKit.count(roundi(watts)), UiKit.count(roundi(RoomPower.LIMIT_W))]
	_power_bar.share = share
	UiKit.tint(power_label, Palette.TEXT if share < 0.8 else (
			Palette.WARN if share <= 1.0 else Palette.BAD))
	UiKit.tip(power_label, _power_text(watts))
	var celsius: float = _state.temperature()
	heat_label.text = "%.1f °C" % celsius
	UiKit.tint(heat_label, Palette.WARN if _is_a_machine_hot(celsius) else Palette.TEXT)
	UiKit.tip(heat_label, _heat_text(watts, celsius))
	date_label.text = _short_date(_state.date_text())
	UiKit.tip(date_label, "%s, %02d:00\nDay %s of the company" % [
		_state.date_text(), _state.hour % 24, UiKit.count(_state.hour / 24 + 1)])
	for index: int in speed_buttons.size():
		speed_buttons[index].set_pressed_no_signal(index == clock.index)


## Shows which screen is open.
func show_place(view: String, is_shop_open: bool) -> void:
	room_button.set_pressed_no_signal(view == "room")
	bench_button.set_pressed_no_signal(view == "workbench")
	models_button.set_pressed_no_signal(view == "models")
	shop_button.set_pressed_no_signal(is_shop_open)


func _process(delta: float) -> void:
	if _state == null or _shown_cash == _state.cash:
		return
	_shown_cash = lerpf(_state.cash, _shown_cash, pow(CASH_LAG, delta))
	if absf(_shown_cash - _state.cash) < 0.006:
		_shown_cash = _state.cash
	_show_cash()


func _show_cash() -> void:
	# The shop compares a price with the cash rounded down, so the bar shows the same value.
	cash_label.text = UiKit.money(floorf(_shown_cash * 100.0 + 0.0001) / 100.0)
	UiKit.tint(cash_label, Palette.BAD if _state.cash < 0.0 else Palette.AMBER_HIGH)
	UiKit.tip(cash_label, "\n".join([
		"The money that you can spend now.",
		"This hour: %s income - $%.4f electricity" % [
			UiKit.money(_state.income_per_hour), _state.cost_per_hour],
		"All income from users: %s" % UiKit.money(_state.earned),
	]))


func _is_a_machine_hot(room_c: float) -> bool:
	return _state.machines.any(func(machine: Machine) -> bool:
		return machine.temperature(room_c) > RoomPower.HOT_C)


func _heat_text(watts: float, room_c: float) -> String:
	var lines: PackedStringArray = PackedStringArray([
		"%d °C + %d W x %s °C for each watt = %.1f °C" % [
			roundi(RoomPower.ROOM_C), roundi(watts), RoomPower.C_PER_WATT, room_c]])
	for machine: Machine in _state.machines:
		var celsius: float = machine.temperature(room_c)
		lines.append("%s: %.1f °C, %d percent of its speed" % [
			machine.name, celsius, roundi(RoomPower.speed_factor(celsius) * 100.0)])
	lines.append("A PC above %d °C slows down." % roundi(RoomPower.HOT_C))
	return "\n".join(lines)


func _power_text(watts: float) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for machine: Machine in _state.machines:
		var reason: String = "at work"
		if not machine.is_on:
			reason = "off"
		elif machine.job == Machine.Job.IDLE:
			reason = "no job, %d percent of %d W" % [
				roundi(Machine.IDLE_SHARE * 100.0), roundi(machine.load_watts)]
		lines.append("%s: %d W (%s)" % [machine.name, roundi(machine.watts()), reason])
	if lines.is_empty():
		lines.append("No machine draws power.")
	else:
		lines.append("Total: %s W" % UiKit.count(roundi(watts)))
	lines.append("Above %s W the breaker trips." % UiKit.count(roundi(RoomPower.LIMIT_W)))
	return "\n".join(lines)


## `29 February 2020` becomes `29 Feb 2020`.
func _short_date(date: String) -> String:
	var fields: PackedStringArray = date.split(" ")
	return "%s %s %s" % [fields[0], fields[1].left(3), fields[2]]


func _view_button(text: String, icon: String, tooltip: String) -> Button:
	var made: Button = UiKit.button(text, icon, "FlatButton")
	made.toggle_mode = true
	made.tooltip_text = tooltip
	_narrow(made)
	return made


## A small name above a value. The width is fixed, so the bar does not move with the number.
func _value(line: Container, name: String, icon: String, width: float) -> Label:
	var box: VBoxContainer = UiKit.column(0)
	box.custom_minimum_size.x = width
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_child(box)
	var head: HBoxContainer = UiKit.row(Palette.S4)
	head.add_child(UiKit.icon(icon, 12, Palette.TEXT_DIM))
	head.add_child(UiKit.label(name, "CapsLabel"))
	box.add_child(head)
	var number: Label = UiKit.label("", "NumberLabel")
	box.add_child(number)
	# Each value has a place for a line, so all values stand at one height.
	var gauge: Gauge = Gauge.new()
	box.add_child(gauge)
	if icon == "power":
		_power_bar = gauge
	else:
		gauge.modulate.a = 0.0
	return number


func _speeds() -> Control:
	var strip: HBoxContainer = UiKit.row(0)
	strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for index: int in SimClock.SPEEDS.size():
		var made: Button = UiKit.button(
				SPEED_NAMES[index], "pause" if index == 0 else "", "FlatButton")
		made.toggle_mode = true
		made.custom_minimum_size.x = Palette.CLICK_SIZE
		made.tooltip_text = _speed_text(index)
		made.pressed.connect(func() -> void: speed_chosen.emit(index))
		_narrow(made)
		strip.add_child(made)
		speed_buttons.append(made)
	return strip


## Many buttons stand side by side, so they have less space at their sides.
func _narrow(target: Button) -> void:
	var source: Theme = ThemeBuilder.build() if _narrow_boxes.is_empty() else null
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		if source != null:
			var box: StyleBox = source.get_stylebox(state, "FlatButton").duplicate()
			box.content_margin_left = Palette.S8
			box.content_margin_right = Palette.S8
			_narrow_boxes[state] = box
		target.add_theme_stylebox_override(state, _narrow_boxes[state])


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


## A thin line that shows a share of a limit.
class Gauge:
	extends Control

	var share: float = 0.0:
		set(value):
			if value != share:
				share = value
				queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 3.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Palette.LINE)
		var width: float = size.x * clampf(share, 0.0, 1.0)
		if width > 0.0:
			draw_rect(Rect2(0.0, 0.0, maxf(width, 2.0), size.y), Palette.load_color(share))
