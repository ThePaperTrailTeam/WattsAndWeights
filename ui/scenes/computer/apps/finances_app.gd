class_name FinancesApp
extends OsApp
## The money of the company: the sums of the ledger, the cash of each day, and the profit of
## each machine that earns money.

const NAMES: Dictionary[String, String] = {
	"income": "Income from users", "rent": "Rental of cards", "repairs": "Pay for repairs",
	"electricity": "Electricity", "internet": "Internet", "parts": "New parts",
	"sales": "Sales of parts", "items": "Items and equipment", "office": "Rent of the rooms",
	"contracts": "Contracts", "penalties": "Penalties", "wages": "Wages", "api": "API",
	"interest": "Interest and fees of the bank", "capital": "Loans and investors",
	"power": "Power of the hall", "rivals": "Reports, partners, lawyers", "data": "Training text", "products": "Code, images, voice, video",
	"events": "Surprises", "shares": "Paid to the other owners", "last_run": "The last run",
	"total": "Change of the cash",
}

var table: OsList
var chart: CashChart
var chart_label: Label
var machines: OsList
var last_label: Label

var _state: GameState
## What the program shows. It does no work in a frame with no change.
var _key: String = ""


func _init() -> void:
	app_id = "finances"
	title = "Finances"
	first_size = Vector2(700.0, 560.0)
	smallest = Vector2(560.0, 540.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(5)
	margin.add_child(body)
	table = _list([
		OsList.Column.make("Money", 190.0, 1.0), OsList.Column.make("Today", 100.0, 0.3, true),
		OsList.Column.make("Month", 110.0, 0.3, true),
		OsList.Column.make("Last 90 days", 110.0, 0.3, true)] as Array[OsList.Column], 1)
	body.add_child(table)
	chart_label = UiKit.label("", "CapsLabel")
	chart_label.uppercase = false
	body.add_child(chart_label)
	chart = CashChart.new()
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(chart)
	machines = _list([
		OsList.Column.make("PC that earns", 190.0, 1.0),
		OsList.Column.make("Income a day", 110.0, 0.3, true),
		OsList.Column.make("Electricity", 100.0, 0.3, true),
		OsList.Column.make("Profit a day", 110.0, 0.3, true)] as Array[OsList.Column], 4)
	machines.empty_text = "No PC serves a model or rents out its card, so no PC earns money."
	machines.activated.connect(func(id: String) -> void: go_wanted.emit("rack/" + id))
	machines.tooltip_text = "Two clicks show the PC in the rack."
	body.add_child(machines)
	var status: PanelContainer = UiKit.panel("Status")
	last_label = UiKit.label("")
	last_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status.add_child(last_label)
	body.add_child(status)


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	refresh()


func refresh() -> void:
	var key: String = "%d %.4f %.6f %.6f %.6f %.4f" % [_state.hour, _state.cash, _state.income_per_hour,
		_state.cost_per_hour, _state.internet.fee_per_hour(), _state.office_rent_per_hour()]
	for machine: Machine in _state.machines:
		key += " %s%d%s" % [machine.name, machine.job, machine.is_on]
	if key == _key:
		return
	_key = key
	_show_sums()
	var bars: PackedFloat64Array = MoneyReport.cash_by_day(_state)
	chart_label.text = "Cash of today" if bars.size() == 1 else "Cash, last %d days" % bars.size()
	chart.show_bars(bars)
	_show_machines()
	last_label.text = MoneyReport.days_left_text(_state)


func open(_topic: String) -> void:
	if is_inside_tree() and table.is_visible_in_tree():
		table.grab_focus()


## The text of one sum: a kind of the ledger or `total`, and the column of the time.
func cell(kind: String, column: int) -> String:
	return table.rows[table.index_of(kind)].cells[column + 1]


func _show_sums() -> void:
	table.columns[2].title = "In %s" % MoneyReport.month_name(_state)
	var starts: Array[int] = MoneyReport.starts(_state)
	var totals: Array[float] = [0.0, 0.0, 0.0]
	var rows: Array[OsList.Row] = []
	for kind: String in MoneyReport.kinds(_state):
		var cells: PackedStringArray = PackedStringArray([_name_of(kind)])
		for column: int in starts.size():
			var sum: float = MoneyReport.sum(_state, kind, starts[column])
			totals[column] += sum
			cells.append(MoneyReport.signed(sum))
		rows.append(OsList.Row.make(kind, cells))
	var last: PackedStringArray = PackedStringArray([NAMES["total"]])
	for total: float in totals:
		last.append(MoneyReport.signed(total))
	rows.append(OsList.Row.make("total", last))
	table.custom_minimum_size.y = _height(rows.size())
	# A company with a hall has more kinds of money, and the window does not get higher.
	machines.custom_minimum_size.y = _height(2 if _state.has_hall() else 4)
	chart.custom_minimum_size.y = 56.0 if _state.has_hall() else 90.0
	table.show_rows(rows)


## The rent of the hall grows with its racks, so its line tells the rent of one day of now.
func _name_of(kind: String) -> String:
	var name_text: String = NAMES.get(kind, kind)
	if kind == "office" and _state.has_hall():
		name_text += ", %s a day" % UiKit.money(_state.office_rent_per_hour() * 24.0).trim_suffix(".00")
	return name_text


func _show_machines() -> void:
	var rows: Array[OsList.Row] = []
	for line: MoneyReport.Line in MoneyReport.machine_lines(_state):
		rows.append(OsList.Row.make(str(line.machine.id), PackedStringArray([
			line.machine.name, MoneyReport.signed(line.income), MoneyReport.signed(-line.cost),
			MoneyReport.signed(line.income - line.cost)])))
	machines.show_rows(rows)


## A list that always has space for this many rows.
func _list(columns: Array[OsList.Column], rows: int) -> OsList:
	var made: OsList = OsList.new()
	made.columns = columns
	made.custom_minimum_size.y = _height(rows)
	return made


static func _height(rows: int) -> float:
	return OsList.EDGE * 2.0 + OsList.HEAD + OsList.LINE * float(rows)
