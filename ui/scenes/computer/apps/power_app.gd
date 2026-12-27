class_name PowerApp
extends OsApp
## The power of the hall: the load of each rack and of the cooling against the contract, the last 24 hours,
## and the works that the player can order. The program is on the computer only for a company with a hall.

## The player ordered a work.
signal ordered

## Above this part of the contract, the program warns the player.
const NEAR: float = HallPower.FULL_PART
const KW: float = 1000.0
const COOLING: String = "cooling"
const REST: Color = Color("4a9a98")

## What feeds the hall now, or what is wrong.
var state_label: Label
var load_label: Label
## The load with each server at work, because the first contract must hold this too.
var full_label: Label
var month_label: Label
var racks: OsList
var chart: DayChart
var works: OsList
var detail_label: Label
var reason_label: Label
var button: Button
## The way back: a smaller contract, or no second line.
var back_button: Button

var _state: GameState
var _key: String = ""


func _init() -> void:
	app_id = "power"
	title = "Power"
	first_size = Vector2(740.0, 580.0)
	smallest = Vector2(700.0, 580.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	_add_head(body)
	_add_load(body)
	works = OsList.new()
	works.columns = [
		OsList.Column.make("Work", 150.0, 1.0), OsList.Column.make("Price", 110.0, 0.0, true),
		OsList.Column.make("Each month", 110.0, 0.0, true), OsList.Column.make("State", 150.0, 0.0)]
	works.custom_minimum_size.y = _height(HallPower.WORKS.size())
	works.picked.connect(func(_id: String) -> void: _show_work())
	body.add_child(works)
	var page: PanelContainer = UiKit.panel()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(page)
	var line: HBoxContainer = UiKit.row(12)
	page.add_child(line)
	var side: VBoxContainer = UiKit.column(5)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(side)
	detail_label = UiKit.paragraph("")
	side.add_child(detail_label)
	reason_label = UiKit.paragraph("", "BadLabel")
	side.add_child(reason_label)
	# The buttons stand beside the text, so a long reason does not push them out of the window.
	var keys: VBoxContainer = UiKit.column(6)
	keys.custom_minimum_size.x = 176.0
	line.add_child(keys)
	button = UiKit.button("", "", "PrimaryButton")
	button.pressed.connect(_on_order)
	keys.add_child(button)
	back_button = UiKit.button("")
	back_button.pressed.connect(_on_back)
	keys.add_child(back_button)


func _add_head(body: VBoxContainer) -> void:
	var panel: PanelContainer = UiKit.panel()
	body.add_child(panel)
	var head: VBoxContainer = UiKit.column(3)
	panel.add_child(head)
	state_label = UiKit.paragraph("", "HeadLabel")
	head.add_child(state_label)
	load_label = _value(head, "The hall draws now, with the cooling")
	full_label = _value(head, "It draws when all servers work")
	month_label = _value(head, "Larger contract, second line, and plumber, each month")


func _add_load(body: VBoxContainer) -> void:
	var line: HBoxContainer = UiKit.row(6)
	body.add_child(line)
	racks = OsList.new()
	racks.columns = [OsList.Column.make("Load", 96.0, 1.0), OsList.Column.make("Watts", 142.0, 0.0, true)]
	# All racks of a full hall and the cooling show at the same time.
	racks.custom_minimum_size = Vector2(260.0, _height(SiteKind.of(Site.HALL).max_racks + 1))
	line.add_child(racks)
	var day: VBoxContainer = UiKit.column(3)
	day.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(day)
	var caption: Label = UiKit.label("kW in each hour. Blue: servers. Green: cooling. Line: contract.", "DimLabel")
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	day.add_child(caption)
	chart = DayChart.new()
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart.empty = "The first hour shows here."
	chart.words = "All: %s kW\nServers: %s kW\nContract: %s kW"
	chart.unit = KW
	chart.rest_color = REST
	day.add_child(chart)


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	works.selected = ""
	refresh()


## The topic is the id of a work, such as `water`.
func open(topic: String) -> void:
	if HallPower.WORKS.has(topic):
		select(topic)


func select(work: String) -> void:
	works.select(work)
	_show_work()


func refresh() -> void:
	if not _state.has_hall():
		return
	var site: Site = _state.find_site(Site.HALL)
	var power: HallPower = site.power
	var watts: float = _state.power_watts(Site.HALL)
	var loads: Array[OsList.Row] = _load_rows(site)
	var rows: Array[OsList.Row] = _work_rows(power)
	var key: String = "%d %d %d %d %s" % [_state.hour, floori(_state.cash * 100.0), roundi(watts),
			roundi(_state.full_hall_watts()), state_text(_state)]
	for row: OsList.Row in loads + rows:
		key += "|" + " ".join(row.cells)
	if key == _key:
		return
	_key = key
	state_label.text = state_text(_state)
	load_label.text = _of(watts, site.limit_w())
	full_label.text = _of(_state.full_hall_watts(), site.limit_w())
	UiKit.tip(full_label, "Above the contract, the main breaker trips and the whole hall stops.")
	month_label.text = UiKit.money(power.fee_per_hour() * Market.HOURS_PER_MONTH)
	UiKit.tip(month_label, "You pay a small part of it each hour. The first %d kW are in the rent, and the electricity is extra." % _kw(SiteKind.HALL_LIMIT_W))
	racks.show_rows(loads)
	chart.show_day(power.loads, power.servers, power.limits, _state.hour % HallPower.DAY - 1)
	works.show_rows(rows)
	select(HallPower.CONTRACT if works.selected.is_empty() else works.selected)


## What feeds the hall now. A problem comes before a thing that only costs money.
static func state_text(state: GameState) -> String:
	var site: Site = state.find_site(Site.HALL)
	var power: HallPower = site.power
	if not site.breaker_on:
		return "The main breaker of the hall is off."
	if power.is_running:
		return "The generator feeds the hall until %s. The fuel costs %s each hour." % [
				_time(site.cut_until), UiKit.money(power.fuel_per_hour(state.power_watts(Site.HALL)))]
	if site.is_cut():
		return PowerWords.cut(site) + (" The generator starts." if power.has_generator else "")
	if power.leak_until > 0:
		return "A water pipe leaks. The plumber is done at %s." % _time(power.leak_until)
	if power.line_out_until > 0:
		return "The second line feeds the hall. The first one is back at %s." % _time(power.line_out_until)
	var part: float = state.power_watts(Site.HALL) / site.limit_w()
	if part >= NEAR:
		return "The hall draws %d percent of its contract. Above 100, the main breaker trips." % floori(part * 100.0)
	return "The street feeds the hall."


func _load_rows(site: Site) -> Array[OsList.Row]:
	var rows: Array[OsList.Row] = []
	var sum: float = 0.0
	for number: int in range(1, site.racks.size() + 1):
		var watts: float = _state.rack_watts(number, Site.HALL)
		sum += watts
		rows.append(OsList.Row.make("rack_%d" % number, PackedStringArray(["Rack %d" % number,
			"%s of %s" % [UiKit.count(roundi(watts)), UiKit.count(roundi(site.kind.rack_limit_w))]])))
	var name: String = "Water cooling" if site.power.is_water_on() else "Cooling units"
	rows.append(OsList.Row.make(COOLING, PackedStringArray([name,
			UiKit.count(roundi(_state.power_watts(Site.HALL) - sum))])))
	return rows


func _work_rows(power: HallPower) -> Array[OsList.Row]:
	var rows: Array[OsList.Row] = []
	for work: String in HallPower.WORKS:
		var is_own: bool = power._has(work)
		var is_last: bool = work == HallPower.CONTRACT and power.contract_w >= HallPower.MOST_W
		rows.append(OsList.Row.make(work, PackedStringArray([_work_name(work, power),
			"" if is_own or is_last else UiKit.money(HallPower.PRICES[work]),
			"" if is_last else _month(work), _work_state(work, power)])))
	return rows


static func _work_name(work: String, power: HallPower) -> String:
	match work:
		HallPower.CONTRACT:
			return "Contract for %d kW" % _kw(minf(power.contract_w + HallPower.STEP_W, HallPower.MOST_W))
		HallPower.WATER:
			return "Water cooling"
		HallPower.LINE:
			return "Second line"
	return "Generator"


static func _month(work: String) -> String:
	match work:
		HallPower.CONTRACT:
			return UiKit.money(HallPower.STEP_FEE)
		HallPower.WATER:
			return UiKit.money(HallPower.WATER_FEE)
		HallPower.LINE:
			return UiKit.money(HallPower.LINE_FEE)
	return UiKit.money(HallPower.TEST_COST)


func _work_state(work: String, power: HallPower) -> String:
	if power.works.has(work):
		var days: int = ceili((power.works[work] - _state.hour) / float(HallPower.DAY))
		return "Ready in %d %s" % [days, "day" if days == 1 else "days"]
	if work == HallPower.CONTRACT:
		return "You have %d kW" % _kw(power.contract_w)
	if not power._has(work):
		return "Not in the hall"
	if work == HallPower.WATER and power.leak_until > 0:
		return "Leaks"
	if work == HallPower.GENERATOR:
		return "Runs" if power.is_running else "Waits for a cut"
	return "Feeds the hall" if work == HallPower.LINE and power.line_out_until > 0 else "Works"


func _show_work() -> void:
	var work: String = works.selected
	button.visible = false
	back_button.visible = false
	reason_label.visible = false
	if work.is_empty() or _state == null or not _state.has_hall():
		detail_label.text = "Select a work."
		return
	var power: HallPower = _state.hall_power()
	detail_label.text = effect(work, _state)
	if not power._has(work):
		_offer("Order for %s" % UiKit.money(HallPower.PRICES[work]), _state.power_work_problem(work))
	if work == HallPower.CONTRACT and power.contract_w > SiteKind.HALL_LIMIT_W:
		_offer_back("Go down to %d kW..." % _kw(power.contract_w - HallPower.STEP_W), _state.lower_contract_problem())
	elif work == HallPower.LINE and power.has_line:
		_offer_back("End the second line...", _state.end_power_line_problem())


## What a work does for the hall of now.
static func effect(work: String, state: GameState) -> String:
	var power: HallPower = state.hall_power()
	var servers: float = 0.0
	for machine: Machine in state.machines_in(Site.HALL):
		servers += machine.load_watts
	match work:
		HallPower.CONTRACT:
			return "The hall can draw %d kW. Each step gives it %d kW more, after %d days. You pay for a step in each month, used or not." % [
					_kw(power.contract_w), _kw(HallPower.STEP_W), HallPower.DAYS[work]]
		HallPower.WATER:
			var with_water: float = servers + minf(servers, HallPower.WATER_W) * HallPower.WATER_DRAW
			var text: String = "Water takes up to %d kW of heat out of the hall. It draws %d percent of the heat as power, and a cooling unit draws %d." % [
					_kw(HallPower.WATER_W), roundi(HallPower.WATER_DRAW * 100.0), roundi(Site.COOLING_DRAW * 100.0)]
			if power.has_water:
				return text + " A pipe can leak. The cooling units on the racks then help with the power that is left."
			return text + " With all servers at work, the hall would draw %.1f kW. It is %.1f kW now. The pipes need %d days, and a pipe can leak." % [
					with_water / KW, state.full_hall_watts() / KW, HallPower.DAYS[work]]
		HallPower.LINE:
			return "A cut of one line does not stop the hall. About one cut in %d takes the whole harbor, and then both lines are dead.%s" % [
					roundi(1.0 / HallPower.HARBOR_PART), "" if power.has_line else " The street is open for %d days." % HallPower.DAYS[work]]
	return "It starts one hour after a cut, and a UPS holds the PCs of its rack until then. The fuel costs %s for each kWh, so %s each hour with all servers. The test run on the first day of each month costs %s.%s" % [
			UiKit.money(HallPower.FUEL_PER_KWH),
			UiKit.money(maxf(state.full_hall_watts(), HallPower.LEAST_W) / KW * HallPower.FUEL_PER_KWH),
			UiKit.money(HallPower.TEST_COST), "" if power.has_generator else " It comes in %d days." % HallPower.DAYS[work]]


func _offer(text: String, problem: String) -> void:
	button.visible = true
	button.text = text
	button.disabled = not problem.is_empty()
	_give_reason(problem)


func _offer_back(text: String, problem: String) -> void:
	back_button.visible = true
	back_button.text = text
	back_button.disabled = not problem.is_empty()
	UiKit.tip(back_button, problem)
	if not reason_label.visible:
		_give_reason(problem)


func _give_reason(problem: String) -> void:
	reason_label.text = problem
	reason_label.visible = not problem.is_empty()


func _on_order() -> void:
	if _state.order_power_work(works.selected).is_empty():
		ordered.emit()
	_show_again()


func _on_back() -> void:
	var is_contract: bool = works.selected == HallPower.CONTRACT
	var text: String = "End the second line? A new one costs %s again." % UiKit.money(HallPower.PRICES[HallPower.LINE])
	if is_contract:
		text = "Go down to %d kW? The way back up costs %s and takes %d days." % [
				_kw(_state.hall_power().contract_w - HallPower.STEP_W),
				UiKit.money(HallPower.PRICES[HallPower.CONTRACT]), HallPower.DAYS[HallPower.CONTRACT]]
	ask(title, text, ["Yes", "Cancel"], func(index: int) -> void:
		if index != 0:
			return
		if is_contract:
			_state.lower_contract()
		else:
			_state.end_power_line()
		_show_again())


func _show_again() -> void:
	_key = ""
	refresh()
	changed.emit()


static func _time(hour: int) -> String:
	return "%02d:00" % (hour % HallPower.DAY)


static func _kw(watts: float) -> int:
	return roundi(watts / KW)


static func _of(watts: float, limit: float) -> String:
	return "%.1f of %d kW" % [watts / KW, _kw(limit)]


func _value(parent: Container, text: String) -> Label:
	var line: HBoxContainer = UiKit.row()
	line.add_child(UiKit.label(text))
	line.add_child(UiKit.spring())
	var value: Label = UiKit.label("", "NumberLabel")
	line.add_child(value)
	parent.add_child(line)
	return value


static func _height(rows: int) -> float:
	return OsList.EDGE * 2.0 + OsList.HEAD + OsList.LINE * float(rows)
