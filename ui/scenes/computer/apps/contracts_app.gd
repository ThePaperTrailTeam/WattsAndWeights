class_name ContractsApp
extends OsApp
## The companies that want to use the model of the player for a fixed price. The player signs or
## declines an offer here, and sees which contracts are up. The program is on the computer only
## after the move to the office.

## The name and the letter of each customer, by its key. `Main` reads them.
var texts: Dictionary = {}

var room_label: Label
var list: OsList
var name_label: Label
var letter_label: Label
var terms_label: Label
var state_label: Label
## Why the player cannot sign, or what is missing in the office.
var reason_label: Label
var sign_button: Button
var decline_button: Button

var _state: GameState
var _key: String = ""


func _init() -> void:
	app_id = "contracts"
	title = "Contracts"
	first_size = Vector2(620.0, 500.0)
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
	room_label = UiKit.paragraph("")
	now.add_child(room_label)
	list = OsList.new()
	list.columns = [
		OsList.Column.make("Company", 150.0, 1.0), OsList.Column.make("Users", 74.0, 0.0, true),
		OsList.Column.make("Quality", 66.0, 0.0, true), OsList.Column.make("Pay a day", 96.0, 0.0, true),
		OsList.Column.make("State", 110.0, 0.0)]
	list.custom_minimum_size.y = 130.0
	list.empty_text = "No company wants a contract now. A new offer comes in some weeks."
	list.picked.connect(func(_id: String) -> void: _show_item())
	body.add_child(list)
	var page: PanelContainer = UiKit.panel()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(page)
	var side_body: VBoxContainer = UiKit.column(6)
	side_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll: ScrollContainer = UiKit.scroll(side_body)
	scroll.theme_type_variation = "PlainScroll"
	page.add_child(scroll)
	name_label = UiKit.paragraph("", "HeadLabel")
	letter_label = UiKit.paragraph("")
	terms_label = UiKit.paragraph("")
	state_label = UiKit.paragraph("", "DimLabel")
	reason_label = UiKit.paragraph("", "BadLabel")
	for each: Label in [name_label, letter_label, terms_label, state_label, reason_label]:
		side_body.add_child(each)
	var keys: HBoxContainer = UiKit.row(6)
	body.add_child(keys)
	sign_button = UiKit.button("Sign...", "", "PrimaryButton")
	sign_button.pressed.connect(_ask_to_sign)
	keys.add_child(sign_button)
	decline_button = UiKit.button("Decline")
	decline_button.pressed.connect(_on_declined)
	keys.add_child(decline_button)


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	list.selected = ""
	refresh()


func refresh() -> void:
	if not _state.has_office():
		return
	var rows: Array[OsList.Row] = []
	var key: String = "%d %d %s %d" % [_state.hour / 24, floori(_state.office_capacity()), _rooms(), _state.live_model_id]
	for one: Contract in _state.offers() + _state.signed_contracts():
		var row: OsList.Row = OsList.Row.make(str(one.id), PackedStringArray([
			company(one), UiKit.count(one.users), str(one.quality),
			UiKit.money(_state.contract_pay(one) * 24.0), _state_word(one)]))
		row.is_strong = one.start == 0
		rows.append(row)
		key += "|%s %d" % [" ".join(row.cells), one.down_hours]
	if key == _key:
		return
	_key = key
	room_label.text = "Your PCs in racks can serve %s users now. Your contracts promise %s." % [
		UiKit.count(floori(_state.office_capacity())), UiKit.count(_state.promised_users())]
	list.show_rows(rows)
	if _selected() == null:
		list.selected = ""
		if not rows.is_empty():
			list.select(rows[0].id)
	_show_item()


## The offers that the player can sign now.
func badge() -> int:
	if _state == null:
		return 0
	return _state.offers().filter(func(one: Contract) -> bool:
		return _state.sign_problem(one.id).is_empty()).size()


## The name of the customer.
func company(one: Contract) -> String:
	return company_of(one.customer)


## The name for the key of a customer.
func company_of(customer: String) -> String:
	return (texts.get(customer, {}) as Dictionary).get("name", customer)


func _selected() -> Contract:
	return _state.find_contract(list.selected.to_int())


func _state_word(one: Contract) -> String:
	if one.start == 0:
		return "New offer"
	if not one.is_running(_state.hour):
		return "Starts soon"
	return "Down" if one.is_down else "Works"


func _show_item() -> void:
	var one: Contract = _selected()
	var is_offer: bool = one != null and one.start == 0
	for each: Control in [name_label, letter_label, terms_label, state_label]:
		each.visible = one != null
	sign_button.visible = is_offer
	decline_button.visible = is_offer
	reason_label.visible = false
	if one == null:
		return
	name_label.text = company(one)
	letter_label.text = (texts.get(one.customer, {}) as Dictionary).get("letter", "")
	terms_label.text = ("Your PCs in racks serve %s users at all hours, with a model of quality %d or more. " \
			+ "The company pays %s a day for %d days, and more for a better model up to the quality %d. In each month of 30 days, %d hours down are free. " \
			+ "Each hour after that costs %s. After %d hours down, the company leaves.") % [
				UiKit.count(one.users), one.quality, UiKit.money(_state.contract_pay(one) * 24.0), Contract.TERM_DAYS, roundi(one.best_paid()),
				Contract.FREE_HOURS, UiKit.money(one.penalty_per_hour()), Contract.LEAVE_HOURS]
	state_label.text = _state_text(one)
	var reason: String = _state.sign_problem(one.id) if is_offer else ""
	sign_button.disabled = not reason.is_empty()
	if reason.is_empty():
		reason = _room_text(one)
	reason_label.text = reason
	reason_label.visible = not reason.is_empty()


func _state_text(one: Contract) -> String:
	if one.start == 0:
		if one.until == 0:
			return "The offer has no end. The service starts %d days after you sign." % ContractBook.SETUP_DAYS
		return "The offer ends on %s. The service starts %d days after you sign." % [
			GameState.date_of(one.until), ContractBook.SETUP_DAYS]
	if not one.is_running(_state.hour):
		return "The service starts on %s." % GameState.date_of(one.start)
	return "The contract ends on %s. This month, it was down for %d hours. Free hours left: %d." % [
		GameState.date_of(one.end), one.down_hours, one.free_hours()]


## What is missing if the PCs in racks serve this contract and all others, or an empty text.
func _room_text(one: Contract) -> String:
	var need: int = _state.promised_users() + (one.users if one.start == 0 else 0)
	var room: Vector2i = _rooms()
	var who: String = "With this one," if one.start == 0 else "Now"
	if need > room.x:
		return "%s your contracts need room for %s users, and your PCs in racks can serve %s. Let more of them serve." % [
			who, UiKit.count(need), UiKit.count(room.x)]
	if need > room.y:
		return "%s your contracts need room for %s users. At night, some of your racks train, and the others can serve %s." % [
			who, UiKit.count(need), UiKit.count(room.y)]
	return ""


## The users that the PCs in racks can serve in the day, and the ones at night, when some racks can train.
func _rooms() -> Vector2i:
	if not _state.shift_plan.shifts.any(func(one: ShiftPlan.Shift) -> bool: return one.run != null):
		return Vector2i.ONE * floori(_state.office_capacity())
	var outlook: ShiftOutlook = ShiftOutlook.of(_state)
	return Vector2i(floori(outlook.day_users), floori(outlook.night_users))


func _ask_to_sign() -> void:
	var one: Contract = _selected()
	if one == null:
		return
	var id: int = one.id
	ask(title, "Sign with %s for %d days? You cannot end a contract early." % [company(one), Contract.TERM_DAYS],
			["Sign", "Cancel"], func(index: int) -> void:
				if index == 0 and _state.sign_contract(id).is_empty():
					_show_again())


func _on_declined() -> void:
	var one: Contract = _selected()
	if one != null and _state.decline_contract(one.id).is_empty():
		_show_again()


func _show_again() -> void:
	_key = ""
	refresh()
	changed.emit()
