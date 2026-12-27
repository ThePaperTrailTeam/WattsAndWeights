class_name StatusBar
extends Control
## The numbers of the company on the task bar of Shutters 99: the cash, the money each second,
## the power, the date, the speed, and the alerts. Only the work computer has it.
##
## Set `clock` before `bind`. Call `refresh` after a change of the state or of the speed.

signal speed_chosen(index: int)
signal alerts_pressed

const HIGH: float = 38.0
const VALUES: Array[String] = ["cash", "rate", "power", "time"]
const SPEED_NAMES: Array[String] = ["", "0.5x", "1x", "3x", "10x", "30x", "100x"]
## The share of the way to a new cash value that is left after one second.
const CASH_LAG: float = 0.00000001

## The space between the sides of the task bar and the first and the last item.
const SIDE: float = 5.0
const VALUE_WIDTHS: Array[float] = [104.0, 92.0, 156.0, 146.0]
const SPEED_WIDTHS: Array[float] = [30.0, 43.0, 30.0, 30.0, 38.0, 38.0, 44.0]
const ALERT_WIDTH: float = 44.0

var clock: SimClock
## The colors of the work computer.
var scheme: OsScheme = OsScheme.standard():
	set(value):
		scheme = value
		_draw_again()

var speed_buttons: Array[Button] = []
var alert_button: Button

var _state: GameState
var _alert_count: int = 0
var _is_alert_red: bool = false
var _shown_cash: float = 0.0
## The speed that the buttons show, or -1.
var _shown_speed: int = -1
var _values: Dictionary[String, Value] = {}
var _numbers: Dictionary[String, String] = {}
var _heads: Dictionary[String, String] = {}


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
	for name: String in VALUES:
		var value: Value = Value.new()
		value.mouse_filter = Control.MOUSE_FILTER_STOP
		value.paint = draw_value.bind(name)
		add_child(value)
		_values[name] = value
		_numbers[name] = ""
		_heads[name] = {"cash": "CASH", "rate": "$ / S", "power": "POWER", "time": "DATE"}[name]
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
	set_alerts(0, false)
	resized.connect(_layout)
	_layout()


func bind(state: GameState) -> void:
	_state = state
	_shown_cash = state.cash
	refresh()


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
	var is_daily: bool = GameSettings.active != null and GameSettings.active.profit_time == "day"
	_show("rate", short_money(_state.net_per_hour() * 24.0 if is_daily else _state.net_per_second(), 8, true))
	var rate_head: String = "$ / DAY" if is_daily else "$ / S"
	if _heads["rate"] != rate_head:
		_heads["rate"] = rate_head
		_values["rate"].queue_redraw()
	var place: String = power_place(_state)
	_show("power", power_text(_state.power_watts(place), _state.power_limit(place)))
	var head: String = "POWER" if _state.sites.size() < 2 else SiteKind.of(place).title.to_upper()
	if _heads["power"] != head:
		_heads["power"] = head
		_values["power"].queue_redraw()
	var date: PackedStringArray = _state.date_text().split(" ")
	# 1 January 2020 was a Wednesday.
	var day: String = ["WED", "THU", "FRI", "SAT", "SUN", "MON", "TUE"][_state.hour / 24 % 7]
	_show("time", "%s %s %s %s" % [day, date[0], date[1].left(3).to_upper(), date[2]])
	for name: String in VALUES:
		_values[name].tooltip_text = value_tip(name)
	var speed: int = clock.index if clock != null else -1
	if speed != _shown_speed:
		_shown_speed = speed
		for item: Button in speed_buttons:
			item.queue_redraw()


## The place whose power shows: the one that draws the most, or the newest one of two that draw the same. But a
## place above its limit goes first, because its breaker trips.
static func power_place(state: GameState) -> String:
	var best: String = Site.GARAGE
	for site: Site in state.sites:
		if state.power_watts(site.id) > state.power_limit(site.id):
			return site.id
		if state.power_watts(site.id) >= state.power_watts(best):
			best = site.id
	return best


## The power and its limit. A place with a large limit has it in kW, so that the text fits.
static func power_text(watts: float, limit: float) -> String:
	if limit < 10000.0:
		return "%s / %s W" % [UiKit.count(roundi(watts)), UiKit.count(roundi(limit))]
	return "%.1f / %d kW" % [watts / 1000.0, roundi(limit / 1000.0)]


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


## The place of a value on the bar.
func value_rect(name: String) -> Rect2:
	return Rect2(_values[name].position, _values[name].size)


## The places of all buttons and values, from left to right.
func item_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var items: Array[Control] = []
	items.append_array(_values.values())
	items.append_array(speed_buttons)
	items.append(alert_button)
	for item: Control in items:
		rects.append(Rect2(item.position, item.size))
	return rects


func draw_value(ink: Ink, name: String) -> void:
	var share: float = -1.0
	var is_bad: bool = false
	if name == "power" and _state != null:
		var place: String = power_place(_state)
		share = _state.power_watts(place) / _state.power_limit(place)
		is_bad = share > 1.0
	elif name == "cash":
		is_bad = _state != null and _state.cash < 0.0
	StatusSkin.value(ink, _look(), _values[name].size, _heads[name], _numbers[name],
			share, is_bad)


## How the game calculates a value.
func value_tip(name: String) -> String:
	match name:
		"cash":
			return "\n".join([
				"The money that you can spend now: %s" % UiKit.cash(_state.cash),
				"This hour: %s income - $%.4f electricity - $%.4f internet" % [
					UiKit.money(_state.income_per_hour), _state.cost_per_hour, _state.internet.fee_per_hour()],
				"All income from users: %s" % UiKit.money(_state.earned),
			])
		"rate":
			return _rate_tip()
		"power":
			return _power_tip()
	return "%s, %02d:00\nDay %s of the company" % [
		_state.date_text(), _state.hour % 24, UiKit.count(_state.rules().day_of(_state.hour))]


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
	# The engine sends no signal for a size that came before the tree.
	_layout()
	get_viewport().size_changed.connect(_on_view_changed)


func _exit_tree() -> void:
	get_viewport().size_changed.disconnect(_on_view_changed)


## The bevels of the bar have lines of one real pixel, so a new scale draws them again.
func _on_view_changed() -> void:
	Shutters.measure(get_viewport())
	_draw_again()


func _process(delta: float) -> void:
	advance(delta)


func _show_cash() -> void:
	_show("cash", short_money(_shown_cash, 10))


func _show(name: String, text: String) -> void:
	if _numbers[name] != text:
		_numbers[name] = text
		_values[name].queue_redraw()


## All money of one hour. A line that the company does not have yet is not there.
func _rate_tip() -> String:
	var lines: PackedStringArray = PackedStringArray([
		"Income: %s each hour, from %s users who pay %s a month" % [
			UiKit.money(_state.income_per_hour),
			UiKit.count(floori(_state.paying_users())), UiKit.money(_state.price)],
		"Rental of cards: %s each hour" % UiKit.money(_state.rent_per_hour()),
	])
	if not _state.signed_contracts().is_empty():
		lines.append("Contracts: %s each hour" % UiKit.money(_state.contract_money_per_hour()))
	if _state.api.is_open:
		lines.append("API: %s each hour, for the requests of %02d:00" % [
			UiKit.money(_state.api_money_per_hour()), _state.hour % 24])
	var power: String = "Electricity: $%.4f each hour" % _state.cost_per_hour
	if _state.has_office():
		power += ", at %d percent of the mean price" % roundi(_state.power_factor() * 100.0)
	lines.append(power)
	lines.append("Internet: $%.4f each hour" % _state.internet.fee_per_hour())
	if _state.has_office():
		lines.append("Rooms: %s each hour" % UiKit.money(_state.office_rent_per_hour()))
	if _state.hall_power_per_hour() > 0.0:
		lines.append("Power of the hall: %s each hour, without the electricity" % UiKit.money(_state.hall_power_per_hour()))
	if not _state.staff.is_empty():
		lines.append("Wages: %s each hour" % UiKit.money(_state.wages_per_hour()))
	if _state.bank.has_loan():
		lines.append("Interest of the loan: %s each hour, paid one time a month" % UiKit.money(_state.bank.interest_per_hour()))
	lines.append("One second at 1x is %s game hours" % SimClock.HOURS_PER_SECOND)
	lines.append("Together: %s each hour x %s = %s each second" % [
		UiKit.money(_state.net_per_hour()), SimClock.HOURS_PER_SECOND, UiKit.rate(_state.net_per_second())])
	return "\n".join(lines)


## The place on the bar with all its facts, and one line for each other place.
func _power_tip() -> String:
	var place: String = power_place(_state)
	var site: Site = _state.find_site(place)
	var text: String = _racks_tip(site) if site != null and site.has_racks() else _garage_tip()
	for other: Site in _state.sites:
		if other.id != place:
			text += "\nThe %s: %s" % [other.kind.title, power_text(
					_state.power_watts(other.id), _state.power_limit(other.id))]
	return text


func _garage_tip() -> String:
	# The equipment draws power, but it does not heat the room.
	var watts: float = _state.power_watts() - _state.equipment_watts()
	var room_c: float = _state.temperature()
	var lines: PackedStringArray = PackedStringArray()
	for machine: Machine in _state.machines_in(Site.GARAGE):
		var reason: String = "at work"
		if not machine.is_on:
			reason = "off"
		elif machine.job == Machine.Job.IDLE:
			reason = "no job"
		var celsius: float = machine.temperature(room_c)
		lines.append("%s: %d W, %s (%s)" % [
			machine.name, roundi(machine.watts()), Units.heat(celsius), reason])
	if lines.is_empty():
		lines.append("No machine draws power.")
	if _state.equipment_watts() > 0.0:
		lines.append("The equipment: %d W" % roundi(_state.equipment_watts()))
	lines.append("Above %s W the breaker trips." % UiKit.count(roundi(_state.power_limit())))
	lines.append("The room: %s + %s W x %s for each watt = %s" % [
		Units.heat(RoomPower.ROOM_C), UiKit.count(roundi(watts)),
		Units.heat_step(RoomPower.C_PER_WATT * (1.0 + _state.heat_change()), 4), Units.heat(room_c, 1)])
	if _state.dust().warming(Site.GARAGE) >= 0.05:
		lines.append("The dust adds %s of this. Compressed air removes it." % Units.heat_step(_state.dust().warming(Site.GARAGE)))
	lines.append("A PC above %s slows down." % Units.heat(RoomPower.HOT_C))
	return "\n".join(lines)


## A place with racks can have many PCs, so each rack has one line.
func _racks_tip(site: Site) -> String:
	var lines: PackedStringArray = PackedStringArray()
	var watts: float = 0.0
	for number: int in range(1, site.racks.size() + 1):
		var own: float = _state.rack_watts(number, site.id)
		watts += own
		lines.append("Rack %d: %s of %s W%s" % [number, UiKit.count(roundi(own)),
				UiKit.count(roundi(site.kind.rack_limit_w)), "" if site.rack(number).breaker_on else " (breaker off)"])
	lines.append("The cooling: %s W" % UiKit.count(roundi(site.cooling_watts(watts))))
	lines.append("Above %s W the main breaker trips." % UiKit.count(roundi(site.limit_w())))
	lines.append("The room: %s" % Units.heat(_state.temperature(site.id)))
	if _state.dust().warming(Site.GARAGE) >= 0.05:
		lines.append("The dust adds %s of this. Compressed air removes it." % Units.heat_step(_state.dust().warming(Site.GARAGE)))
	lines.append("A PC above %s slows down." % Units.heat(RoomPower.HOT_C))
	return "\n".join(lines)


func _speed_text(index: int) -> String:
	if index == 0:
		return "Pause (%s)\nYou can build, buy, and plan during a pause." % KeyMap.label("speed_pause")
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
	look.scheme = scheme
	if item != null:
		look.hovered = item.is_hovered()
		look.pushed = item.get_draw_mode() in [
			BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
		look.focused = item.has_focus(true)
	return look


func _draw_again() -> void:
	for child: Node in get_children():
		(child as Control).queue_redraw()


## The values stand at the left side, and the keys at the right side.
func _layout() -> void:
	var x: float = SIDE
	for index: int in VALUES.size():
		_set_place(_values[VALUES[index]], Rect2(x, 0.0, VALUE_WIDTHS[index], HIGH))
		x += VALUE_WIDTHS[index]
	x = size.x - SIDE - ALERT_WIDTH
	_set_place(alert_button, Rect2(x, 0.0, ALERT_WIDTH, HIGH))
	x -= 8.0
	for index: int in range(speed_buttons.size() - 1, -1, -1):
		x -= SPEED_WIDTHS[index]
		_set_place(speed_buttons[index], Rect2(x, 0.0, SPEED_WIDTHS[index], HIGH))
		x -= 2.0


func _set_place(item: Control, rect: Rect2) -> void:
	item.position = rect.position
	item.size = rect.size
