class_name SharesApp
extends OsApp
## The owners of the company: the player, the investors, and the one who wants to buy a part now. The player signs
## an offer here, and buys a part back. The full cost shows before the signature.

## The rows of the list that are no investor with a part.
const YOU: String = "you"
const OFFER: String = "offer"
const NO_OFFER: String = "Nobody asks for a part of the company now. Investors write when the profit grows."

var state_label: Label
var rescue_label: Label
var list: OsList
var name_label: Label
var about_label: Label
var names: Array[Label] = []
var values: Array[Label] = []
var hint_label: Label
var sign_button: Button
var refuse_button: Button
var back_button: Button

var _state: GameState
var _key: String = ""
var _used: int = 0
var _last_offer: String = ""


func _init() -> void:
	app_id = "shares"
	title = "Shares"
	first_size = Vector2(600.0, 540.0)
	smallest = Vector2(540.0, 510.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	state_label = UiKit.paragraph("")
	body.add_child(state_label)
	rescue_label = UiKit.paragraph("")
	body.add_child(rescue_label)
	list = OsList.new()
	list.columns = [
		OsList.Column.make("Owner", 170.0, 1.0), OsList.Column.make("Part", 60.0, 0.0, true),
		OsList.Column.make("Wants", 170.0, 0.0), OsList.Column.make("Until", 104.0, 0.0)]
	list.custom_minimum_size.y = OsList.HEAD + OsList.LINE * 4.0
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.picked.connect(func(_id: String) -> void: _show_owner())
	body.add_child(list)
	var panel: PanelContainer = UiKit.panel()
	body.add_child(panel)
	var lines: VBoxContainer = UiKit.column(4)
	panel.add_child(lines)
	name_label = UiKit.paragraph("", "HeadLabel")
	about_label = UiKit.paragraph("")
	lines.add_child(name_label)
	lines.add_child(about_label)
	for index: int in 6:
		var line: HBoxContainer = UiKit.row()
		names.append(UiKit.label(""))
		line.add_child(names[index])
		line.add_child(UiKit.spring())
		values.append(UiKit.label("", "NumberLabel"))
		line.add_child(values[index])
		lines.add_child(line)
	hint_label = UiKit.paragraph("", "DimLabel")
	lines.add_child(hint_label)
	var keys: HBoxContainer = UiKit.row(6)
	body.add_child(keys)
	sign_button = UiKit.button("Sign...", "", "PrimaryButton")
	sign_button.pressed.connect(_ask_to_sign)
	refuse_button = UiKit.button("No, thank you")
	refuse_button.pressed.connect(_refuse)
	back_button = UiKit.button("Buy this part back...")
	back_button.pressed.connect(_ask_to_buy_back)
	for button: Button in [sign_button, refuse_button, back_button]:
		keys.add_child(button)


func bind(state: GameState) -> void:
	_state = state
	list.selected = ""
	_last_offer = ""
	_key = ""
	refresh()


func refresh() -> void:
	var area: Investors = _state.investors()
	var key: String = "%d %.2f %s %d %s" % [_state.hour, _state.cash, area.offer_id, area.shares.size(), _state.rescue().is_on]
	if key == _key:
		return
	_key = key
	if _last_offer != area.offer_id:
		# A new offer is what the player came for.
		_last_offer = area.offer_id
		if not area.offer_id.is_empty():
			list.selected = OFFER
	state_label.text = "You own %s of the company. All of it is worth about %s." % [
			percent(area.own_part()), whole(Investors.worth(_state))]
	if not area.has_control():
		state_label.text += " You have less than a half, so the board can send you away."
	rescue_label.visible = _state.rescue().is_on
	rescue_label.text = "The cash is below zero. The company closes on %s if it stays there. Sell parts, take a loan, or find an investor." % \
			_state.rescue().until_text(_state)
	_show_list(area)
	_show_owner()


## One if an offer waits.
func badge() -> int:
	return 0 if _state == null or _state.investors().offer_id.is_empty() else 1


static func percent(part: float) -> String:
	var value: float = part * 100.0
	return "%d %%" % roundi(value) if absf(value - roundf(value)) < 0.05 else "%.1f %%" % value


## Whole dollars, because an estimate has no cents.
static func whole(value: float) -> String:
	return Money.text(roundf(value)).trim_suffix(".00")


## What an investor wants, in words.
static func goal_text(goal: String, value: float) -> String:
	match goal:
		"profit":
			return "%s of profit a day" % whole(value)
		"quality":
			return "Model quality %d" % roundi(value)
	return "Trust of %d on the date" % roundi(value)


func _show_list(area: Investors) -> void:
	var rows: Array[OsList.Row] = []
	if not area.offer_id.is_empty():
		var one: InvestorBook.Investor = area.book.find(area.offer_id)
		var row: OsList.Row = OsList.Row.make(OFFER, PackedStringArray([
				one.name, percent(one.share), "To buy this part", ReaderApp.date_of(area.offer_until)]))
		row.is_strong = true
		rows.append(row)
	rows.append(OsList.Row.make(YOU, PackedStringArray(["You", percent(area.own_part()), "To sleep", ""])))
	for share: Investors.Share in area.shares:
		var one: InvestorBook.Investor = area.book.find(share.id)
		rows.append(OsList.Row.make(share.id, PackedStringArray([one.name, percent(share.part),
				goal_text(one.goal, share.goal) if share.until > 0 else "Nothing more",
				ReaderApp.date_of(share.until) if share.until > 0 else ""])))
	list.show_rows(rows)
	if list.index_of(list.selected) < 0:
		list.select(rows[0].id)


func _show_owner() -> void:
	var area: Investors = _state.investors()
	var id: String = list.selected
	var share: Investors.Share = area.share_of(id)
	sign_button.visible = id == OFFER
	refuse_button.visible = id == OFFER
	back_button.visible = share != null
	_used = 0
	if id == OFFER and not area.offer_id.is_empty():
		_show_offer(area, area.book.find(area.offer_id))
	elif share != null:
		_show_share(area, share, area.book.find(id))
	else:
		_show_you(area)
	for index: int in names.size():
		names[index].get_parent().visible = index < _used


func _show_offer(area: Investors, one: InvestorBook.Investor) -> void:
	name_label.text = one.name
	about_label.text = one.about
	_line("They pay now", whole(area.offer_cash))
	_line("They get", percent(one.share))
	_line("You own after it", percent(area.part_after()))
	_line("Their part of the profit, each month", whole(_month_cost(one)))
	_line("They want in %d days" % one.days, goal_text(one.goal, Investors.goal_of(_state, one)))
	hint_label.text = one.gives + " " + _rule(area.part_after() >= Investors.CONTROL)


func _show_share(area: Investors, share: Investors.Share, one: InvestorBook.Investor) -> void:
	name_label.text = one.name
	about_label.text = one.about
	var is_story: bool = one.writes == "story"
	if not is_story:
		_line("They paid", whole(share.paid))
	_line("Their part of the profit, each month", whole(
			maxf(_state.daily_profit(), 0.0) * Investors.MONTH / 24.0 * Investors.PAYOUT * share.part))
	if share.until > 0:
		_line("They want until %s" % GameState.date_of(share.until), goal_text(one.goal, share.goal))
		_line("Now", goal_text(one.goal, Investors.value_of(_state, one.goal)).trim_suffix(" on the date"))
	if not is_story:
		_line("To buy this part back", whole(area.back_price(_state, share.id)))
	var problem: String = area.back_problem(_state, share.id)
	back_button.disabled = not problem.is_empty()
	back_button.tooltip_text = problem
	if share.until > 0:
		hint_label.text = one.gives + " " + _rule(area.has_control())
	else:
		hint_label.text = one.gives + ("" if is_story else " They have what they wanted.")


func _show_you(area: Investors) -> void:
	name_label.text = "You"
	about_label.text = "The founder. You have the only key of the garage that works."
	_line("Your part is worth", whole(Investors.worth(_state) * area.own_part()))
	_line("The other owners get each month", whole(area.payout(_state)))
	hint_label.text = NO_OFFER if area.offer_id.is_empty() else "An offer waits for your answer."


## What happens after a missed date.
static func _rule(has_control: bool) -> String:
	if has_control:
		return "With a half or more, a missed date only costs you trust."
	return "With less than a half, the second missed date costs you the company."


func _month_cost(one: InvestorBook.Investor) -> float:
	return maxf(_state.daily_profit(), 0.0) * Investors.MONTH / 24.0 * Investors.PAYOUT * one.share


func _line(name: String, value: String) -> void:
	names[_used].text = name
	values[_used].text = value
	_used += 1


## The question has the full price, and a warning before the player loses the control.
func _ask_to_sign() -> void:
	var area: Investors = _state.investors()
	var id: String = area.offer_id
	if id.is_empty():
		return
	var one: InvestorBook.Investor = area.book.find(id)
	var text: String = "Sell %s of the company to %s for %s? You own %s after it." % [
			percent(one.share), one.name, whole(area.offer_cash), percent(area.part_after())]
	if area.has_control() and area.part_after() < Investors.CONTROL:
		text += " This is less than a half, so the board can send you away."
	ask(title, text, ["Sign", "Cancel"], func(index: int) -> void:
		if index == 0 and area.offer_id == id and area.sign_offer(_state).is_empty():
			list.selected = id
			_show_again())


func _refuse() -> void:
	if _state.investors().refuse_offer(_state).is_empty():
		_show_again()


func _ask_to_buy_back() -> void:
	var area: Investors = _state.investors()
	var id: String = list.selected
	if area.share_of(id) == null:
		return
	ask(title, "Buy the part of %s back for %s? They do not come again." % [
			area.book.find(id).name, whole(area.back_price(_state, id))], ["Buy", "Cancel"], func(index: int) -> void:
		if index == 0 and area.buy_back(_state, id).is_empty():
			_show_again())


func _show_again() -> void:
	_key = ""
	refresh()
	changed.emit()
