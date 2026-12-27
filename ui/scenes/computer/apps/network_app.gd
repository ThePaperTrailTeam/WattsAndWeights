class_name NetworkApp
extends OsApp
## The racks of one place and the switch between their PCs. The player buys racks, cooling units,
## batteries, and faster switches here. The program is on the computer only after the move to the office.
## With a hall, it has a tab for each of the two places.

## The player bought something.
signal bought

## The places with racks, in the order of the tabs.
const PLACES: Array[String] = [Site.OFFICE, Site.HALL]
## The example of the list of switches: this many PCs in one run.
const TEAM: int = 4

## The place that the program shows.
var site_id: String = Site.OFFICE
var tabs: TabBar
var switch_label: Label
var power_label: Label
var heat_label: Label
var rent_label: Label
var racks: OsList
var switches: OsList
var detail_label: Label
var reason_label: Label
var button: Button
## The second thing for a rack: a UPS.
var ups_button: Button

var _state: GameState
var _power_head: Label
var _key: String = ""


func _init() -> void:
	app_id = "network"
	title = "Racks & Network"
	# The tabs and a reason below the text need this height.
	first_size = Vector2(620.0, 540.0)
	smallest = Vector2(620.0, 540.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	tabs = TabBar.new()
	for id: String in PLACES:
		tabs.add_tab("The %s" % SiteKind.of(id).title)
	tabs.visible = false
	tabs.tab_changed.connect(func(index: int) -> void: show_place(PLACES[index]))
	body.add_child(tabs)
	var now: PanelContainer = UiKit.panel()
	body.add_child(now)
	var top: VBoxContainer = UiKit.column(4)
	now.add_child(top)
	switch_label = UiKit.label("", "HeadLabel")
	top.add_child(switch_label)
	power_label = _add_value(top, "")
	_power_head = power_label.get_parent().get_child(0) as Label
	heat_label = _add_value(top, "Temperature of the room")
	rent_label = _add_value(top, "Rent each month")
	racks = OsList.new()
	racks.columns = [
		OsList.Column.make("Rack", 100.0, 1.0), OsList.Column.make("PCs", 78.0, 0.0, true),
		OsList.Column.make("Watts", 140.0, 0.0, true), OsList.Column.make("Cooling", 78.0, 0.0),
		OsList.Column.make("UPS", 84.0, 0.0),
		OsList.Column.make("State", 96.0, 0.0)]
	# The hall has more racks than this, so its list scrolls.
	racks.custom_minimum_size.y = _height(Site.MAX_RACKS)
	racks.picked.connect(func(_id: String) -> void: _pick(racks, switches))
	body.add_child(racks)
	switches = OsList.new()
	switches.columns = [
		OsList.Column.make("Switch", 110.0, 1.0), OsList.Column.make("Price", 118.0, 0.0, true),
		OsList.Column.make("%d PCs work like" % TEAM, 130.0, 0.0, true), OsList.Column.make("State", 96.0, 0.0)]
	switches.custom_minimum_size.y = _height(Site.SWITCH_SPEEDS.size())
	switches.picked.connect(func(_id: String) -> void: _pick(switches, racks))
	body.add_child(switches)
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
	ups_button = UiKit.button("Buy a UPS for %s" % UiKit.money(Site.UPS_PRICE))
	ups_button.pressed.connect(_on_ups_pressed)
	side.add_child(ups_button)


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	racks.selected = ""
	switches.selected = ""
	refresh()
	select("rack_1")


## Shows the racks of this place. A place that the company does not have changes nothing.
func show_place(id: String) -> void:
	if id == site_id or _state == null or not PLACES.has(id) or _state.find_site(id) == null:
		return
	site_id = id
	_key = ""
	racks.selected = ""
	switches.selected = ""
	refresh()
	select("rack_1")


func refresh() -> void:
	# A save with no hall can open while the program shows the hall.
	if _state.find_site(site_id) == null:
		site_id = Site.OFFICE
	var site: Site = _state.find_site(site_id)
	if site == null:
		return
	tabs.visible = _state.has_hall()
	if tabs.current_tab != PLACES.find(site_id):
		tabs.set_block_signals(true)
		tabs.current_tab = PLACES.find(site_id)
		tabs.set_block_signals(false)
	_power_head.text = "Power of the %s, with the cooling" % site.kind.title
	var rows: Array[OsList.Row] = _rack_rows(site)
	var fast: Array[OsList.Row] = _switch_rows(site)
	var key: String = "%d %d %d" % [floori(_state.cash * 100.0),
		roundi(_state.power_watts(site_id)), roundi(_state.temperature(site_id) * 10.0)] + Units.symbol()
	for row: OsList.Row in rows + fast:
		key += "|" + " ".join(row.cells)
	if key == _key:
		return
	_key = key
	switch_label.text = "The PCs talk at %d Gbit/s" % site.switch_gb
	power_label.text = "%s of %s W" % [UiKit.count(roundi(_state.power_watts(site_id))),
		UiKit.count(roundi(site.limit_w()))]
	heat_label.text = Units.heat(_state.temperature(site_id))
	rent_label.text = UiKit.money(site.rent_per_hour() * Market.HOURS_PER_MONTH)
	UiKit.tip(rent_label, "You pay a small part of it each hour: $%.2f." % site.rent_per_hour())
	racks.show_rows(rows)
	switches.show_rows(fast)
	_show_item()


func open(_topic: String) -> void:
	if is_inside_tree() and racks.is_visible_in_tree():
		racks.grab_focus()


## Selects `rack_1` and the next ones, or `switch_10` and the other speeds.
func select(id: String) -> void:
	var is_rack: bool = id.begins_with("rack_")
	(racks if is_rack else switches).select(id)
	_pick(racks if is_rack else switches, switches if is_rack else racks)


func _pick(list: OsList, other: OsList) -> void:
	if not list.selected.is_empty():
		other.selected = ""
		other.queue_redraw()
	_show_item()


func _rack_rows(site: Site) -> Array[OsList.Row]:
	var rows: Array[OsList.Row] = []
	for number: int in range(1, site.racks.size() + 1):
		var rack: Site.Rack = site.rack(number)
		var count: int = 0
		for machine: Machine in _state.machines_in(site_id):
			count += int(machine.rack == number)
		rows.append(OsList.Row.make("rack_%d" % number, PackedStringArray([
			"Rack %d" % number, "%d of %d" % [count, site.kind.rack_places],
			"%s of %s" % [UiKit.count(roundi(_state.rack_watts(number, site_id))), UiKit.count(roundi(site.kind.rack_limit_w))],
			_cooling_text(site, rack), _ups_text(rack), _state_text(site, number)])))
	if site.racks.size() < site.kind.max_racks:
		rows.append(OsList.Row.make("rack_%d" % (site.racks.size() + 1), PackedStringArray([
			"Space for a rack", "", "", "", "", UiKit.money(site.rack_price())]), true))
	return rows


static func _cooling_text(site: Site, rack: Site.Rack) -> String:
	if site.power != null and site.power.is_water_on():
		return "Water"
	return "Yes" if rack.has_cooling else "None"


static func _ups_text(rack: Site.Rack) -> String:
	return "%d %%" % ceili(rack.ups_wh / Site.UPS_WH * 100.0) if rack.has_ups else "None"


static func _state_text(site: Site, number: int) -> String:
	if not site.breaker_on or not site.rack(number).breaker_on:
		return "Breaker off"
	if not site.is_cut():
		return "On"
	return "On battery" if site.has_power(number) else "Power cut"


func _switch_rows(site: Site) -> Array[OsList.Row]:
	var rows: Array[OsList.Row] = []
	for gbit: int in Site.SWITCH_SPEEDS:
		var is_own: bool = gbit == site.switch_gb
		var row: OsList.Row = OsList.Row.make("switch_%d" % gbit, PackedStringArray([
			"%d Gbit/s" % gbit, UiKit.money(site.switch_price(gbit)) if gbit > site.switch_gb else "",
			"%.1f PCs" % _team_worth(gbit), "Your switch" if is_own else ""]), gbit < site.switch_gb)
		row.is_strong = is_own
		rows.append(row)
	return rows


## What `TEAM` PCs are worth on this switch, with the mean speed of the PCs in this place. With no
## PC there, it is the speed of the PCs in the garage.
func _team_worth(gbit: int) -> float:
	var sum: float = 0.0
	var count: int = 0
	for id: String in [site_id, Site.GARAGE]:
		if count == 0:
			for machine: Machine in _state.machines_in(id):
				if machine.has_card():
					sum += machine.work_tflops()
					count += 1
	return float(TEAM) * ModelMath.network_share(sum / float(maxi(count, 1)), float(gbit))


func _show_item() -> void:
	var site: Site = _state.find_site(site_id)
	var id: String = racks.selected if not racks.selected.is_empty() else switches.selected
	button.visible = false
	ups_button.visible = false
	reason_label.visible = false
	if site == null or id.is_empty():
		detail_label.text = "Select a rack or a switch."
		return
	var number: int = id.get_slice("_", 1).to_int()
	if id.begins_with("switch_"):
		detail_label.text = "PCs that train one model together send their results to each other. " \
				+ "The switch comes with a network card for each place in your racks. It moves %d Gbit each second." % number
		if number > site.switch_gb:
			_offer("Buy for %s" % UiKit.money(site.switch_price(number)), _state.switch_problem(number, site_id))
	elif site.rack(number) == null:
		detail_label.text = "A rack holds %d PCs in rack cases. It has its own breaker of %s W, and a network card for each place." % [
			site.kind.rack_places, UiKit.count(roundi(site.kind.rack_limit_w))]
		if site.kind.rack_rent_per_day > 0.0:
			detail_label.text += "\nIt adds %s to the rent of each day. You pay %s now." % [
				UiKit.money(site.kind.rack_rent_per_day), UiKit.money(site.rent_per_day())]
		_offer("Buy for %s" % UiKit.money(site.rack_price()), _state.rack_problem(site_id))
	else:
		_show_rack(number, site.rack(number))


## The cooling unit and the UPS of one rack. The reason below is for the first one that the player
## cannot buy.
func _show_rack(number: int, rack: Site.Rack) -> void:
	detail_label.text = ("Rack %d has a cooling unit. It takes" if rack.has_cooling else "Rack %d has no cooling unit. One takes") % number \
			+ " up to %s W of heat out of the room, and it draws %d percent of it as power." % [
				UiKit.count(roundi(Site.COOLING_W)), roundi(Site.COOLING_DRAW * 100.0)]
	var power: HallPower = _state.find_site(site_id).power
	if power != null and power.has_water:
		detail_label.text = "The water cooling takes the heat of rack %d out of the room. " % number \
				+ ("Its cooling unit helps while a pipe leaks." if rack.has_cooling else "A cooling unit would help only while a pipe leaks.")
	if not rack.has_cooling:
		_offer("Buy a cooling unit for %s" % UiKit.money(Site.COOLING_PRICE), _state.cooling_problem(number, site_id))
	var watts: float = _state.rack_watts(number, site_id)
	var time: String = " for %d hours" % Site.ups_hours(watts) if watts > 0.0 else ""
	detail_label.text += "\n" + ("The UPS is a battery. In a power cut, it holds the PCs of this rack%s." % time
			if rack.has_ups else "A UPS is a battery. In a power cut, it would hold the PCs of this rack%s." % time)
	if rack.has_ups:
		return
	var problem: String = _state.ups_problem(number, site_id)
	ups_button.visible = true
	ups_button.disabled = not problem.is_empty()
	if not reason_label.visible and not problem.is_empty():
		reason_label.text = problem
		reason_label.visible = true


func _offer(text: String, problem: String) -> void:
	button.visible = true
	button.text = text
	button.disabled = not problem.is_empty()
	reason_label.text = problem
	reason_label.visible = not problem.is_empty()


func _on_pressed() -> void:
	var id: String = racks.selected if not racks.selected.is_empty() else switches.selected
	var number: int = id.get_slice("_", 1).to_int()
	var problem: String = ""
	if id.begins_with("switch_"):
		problem = _state.buy_switch(number, site_id)
	elif _state.find_site(site_id).rack(number) == null:
		problem = _state.buy_rack(site_id)
	else:
		problem = _state.buy_cooling(number, site_id)
	refresh()
	if problem.is_empty():
		bought.emit()


func _on_ups_pressed() -> void:
	var problem: String = _state.buy_ups(racks.selected.get_slice("_", 1).to_int(), site_id)
	refresh()
	if problem.is_empty():
		bought.emit()


func _add_value(parent: Container, name: String) -> Label:
	var line: HBoxContainer = UiKit.row()
	line.add_child(UiKit.label(name))
	line.add_child(UiKit.spring())
	var value: Label = UiKit.label("", "NumberLabel")
	line.add_child(value)
	parent.add_child(line)
	return value


static func _height(rows: int) -> float:
	return OsList.EDGE * 2.0 + OsList.HEAD + OsList.LINE * float(rows)
