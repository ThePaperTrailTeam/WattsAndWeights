class_name InternetApp
extends OsApp
## The internet of the garage: the line of now, the ports of the router, and all lines that the
## player can order.

## The player ordered or ended a line.
signal ordered

const SERVE_TEXT: String = "Each PC that serves needs one port."

var line_label: Label
var state_label: Label
var users_label: Label
var ports_label: Label
var fee_label: Label
var list: OsList
var detail_label: Label
var reason_label: Label
var button: Button

var _state: GameState
var _key: String = ""


func _init() -> void:
	app_id = "internet"
	title = "Internet"
	first_size = Vector2(620.0, 470.0)
	smallest = Vector2(560.0, 440.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	var now: PanelContainer = UiKit.panel()
	body.add_child(now)
	var top: VBoxContainer = UiKit.column(4)
	now.add_child(top)
	line_label = UiKit.label("", "HeadLabel")
	top.add_child(line_label)
	state_label = UiKit.paragraph("")
	top.add_child(state_label)
	users_label = _add_value(top, "Users on the line")
	ports_label = _add_value(top, "Ports of the router in use")
	UiKit.tip(ports_label, SERVE_TEXT + " A network switch from the store gives more ports.")
	fee_label = _add_value(top, "Fee each month")
	list = OsList.new()
	list.columns = [
		OsList.Column.make("Line", 200.0, 1.0), OsList.Column.make("Mbit/s", 64.0, 0.0, true),
		OsList.Column.make("Users", 60.0, 0.0, true), OsList.Column.make("Month", 84.0, 0.0, true),
		OsList.Column.make("State", 96.0, 0.0)]
	list.picked.connect(func(_id: String) -> void: _show_line())
	body.add_child(list)
	var page: PanelContainer = UiKit.panel()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(page)
	var side: VBoxContainer = UiKit.column(6)
	page.add_child(side)
	detail_label = UiKit.paragraph("")
	side.add_child(detail_label)
	reason_label = UiKit.paragraph("", "BadLabel")
	side.add_child(reason_label)
	button = UiKit.button("", "", "PrimaryButton")
	button.pressed.connect(_on_pressed)
	side.add_child(button)


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	var lines: int = state.internet.plans.all().size() + 1
	list.custom_minimum_size.y = OsList.EDGE * 2.0 + OsList.HEAD + OsList.LINE * float(lines)
	list.selected = ""
	refresh()
	list.select(state.internet.plan_id)
	_show_line()


func refresh() -> void:
	var net: Internet = _state.internet
	var key: String = "%d %d %d %d %s" % [floori(_state.cash * 100.0), floori(_state.paying_users()),
		_state.ports_used(), _state.ports(), net.to_dict()]
	if key == _key:
		return
	_key = key
	var plan: LinePlan = net.plan()
	line_label.text = "%s, %s" % [plan.provider, plan.name]
	state_label.text = state_text(_state)
	state_label.theme_type_variation = "BadLabel" if net.is_out() else "DimLabel"
	users_label.text = "%s of %s" % [
		UiKit.count(floori(_state.paying_users())), UiKit.count(floori(_state.line_users()))]
	ports_label.text = "%d of %d" % [_state.ports_used(), _state.ports()]
	fee_label.text = UiKit.money(net.fee_per_hour() * Market.HOURS_PER_MONTH)
	UiKit.tip(fee_label, "You pay a small part of it each hour: $%.4f." % net.fee_per_hour())
	var rows: Array[OsList.Row] = []
	for each: LinePlan in net.plans.all():
		rows.append(_row(each, "Your line" if each.id == net.plan_id else (
				"From %s" % _morning() if each.id == net.ordered_id else "")))
	var second: String = "Your second" if net.has_second else ""
	if net.changes_second:
		second = "Ends %s" % _morning() if net.has_second else "From %s" % _morning()
	rows.append(_row(net.plans.second(), second))
	list.show_rows(rows)
	_show_line()


func open(_topic: String) -> void:
	if is_inside_tree() and list.is_visible_in_tree():
		list.grab_focus()


func select(id: String) -> void:
	list.select(id)
	_show_line()


## If the line works, and who carries the users if it does not.
static func state_text(state: GameState) -> String:
	var net: Internet = state.internet
	if not net.is_out():
		return "The line works."
	var until: String = "The line is out until %02d:00." % (net.out_until % 24)
	if net.has_second:
		return "%s %s carries your users now." % [until, net.plans.second().provider]
	return until + " No user reaches your model. Rentals and repairs go on."


func _row(line: LinePlan, words: String) -> OsList.Row:
	var row: OsList.Row = OsList.Row.make(line.id, PackedStringArray([
		_name(line), UiKit.number(line.mbit),
		UiKit.count(floori(line.users())), UiKit.money(line.fee), words]))
	row.is_strong = not words.is_empty()
	return row


## The row of the second line says what it is, because it does not replace the line of now.
func _name(line: LinePlan) -> String:
	var end: String = " (second line)" if line.id == _state.internet.plans.second().id else ""
	return "%s, %s%s" % [line.provider, line.name, end]


func _show_line() -> void:
	var net: Internet = _state.internet
	var is_second: bool = list.selected == net.plans.second().id
	var line: LinePlan = net.plans.second() if is_second else net.plans.find(list.selected)
	button.visible = line != null
	reason_label.visible = line != null
	if line == null:
		detail_label.text = "Select a line."
		return
	var is_end: bool = is_second and net.has_second
	var problem: String = _state.line_problem(line.id)
	if is_second:
		problem = _state.end_second_line_problem() if is_end else _state.second_line_problem()
	var texts: PackedStringArray = PackedStringArray()
	if is_second:
		texts.append("A second line with its own fee. It carries up to %s users while the first line is out." % \
				UiKit.count(floori(line.users())))
	else:
		texts.append("It carries %s users." % UiKit.count(floori(line.users())))
	texts.append("It has no outages." if line.outage_days == 0 else
			"It is out about one time in %d days, for %d to %d hours." % [
				line.outage_days, line.outage_low, line.outage_high])
	if not is_end and line.id != net.plan_id:
		texts.append("The technician costs %s one time, and the line works from %s." % [
			UiKit.money(line.install), _morning()])
	detail_label.text = " ".join(texts)
	button.text = "End the second line" if is_end else "Order for %s" % UiKit.money(line.install)
	button.disabled = not problem.is_empty()
	button.visible = line.id != net.plan_id
	reason_label.text = problem
	reason_label.visible = not problem.is_empty()
	reason_label.theme_type_variation = "DimLabel" if line.id == net.plan_id else "BadLabel"


func _on_pressed() -> void:
	var net: Internet = _state.internet
	var problem: String = ""
	if list.selected != net.plans.second().id:
		problem = _state.order_line(list.selected)
	elif net.has_second:
		problem = _state.end_second_line()
	else:
		problem = _state.order_second_line()
	refresh()
	if problem.is_empty():
		ordered.emit()


func _add_value(parent: Container, name: String) -> Label:
	var line: HBoxContainer = UiKit.row()
	line.add_child(UiKit.label(name))
	line.add_child(UiKit.spring())
	var value: Label = UiKit.label("", "NumberLabel")
	line.add_child(value)
	parent.add_child(line)
	return value


static func _morning() -> String:
	return "%02d:00" % GameState.DELIVERY_HOUR
