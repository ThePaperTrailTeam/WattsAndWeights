class_name RivalsApp
extends OsApp
## The other companies, the users of the player, and the name of the player. It has one page for each. A letter of
## a lawyer that waits for an answer stands above the pages. The program is on the computer after the first dollar.
## A topic is `companies`, `users`, or `name`.

const PAGES: Array[String] = ["companies", "users", "name"]
const TITLES: Array[String] = ["Companies", "Your users", "Your name"]
## The id of the row of the player.
const YOU: String = "you"
## What a group looks at most.
const TASTES: Dictionary[String, String] = {
	"students": "A low price", "hobby": "Fame and price", "programmers": "Quality", "writers": "Quality",
	"small": "Trust", "large": "Trust, then quality",
}

var tabs: TabBar
var letter: PanelContainer
var letter_label: Label
var pay_button: Button

var companies: OsList
var name_label: Label
var about_label: Label
var report_label: Label
var partner_label: Label
var reason_label: Label
var report_button: Button
var partner_button: Button

var market_label: Label
var groups: OsList

var fame_label: Label
var trust_label: Label
var plan_label: Label
var plan_button: Button
var own_models: OsList
var open_label: Label
var open_button: Button
var reasons: OsList

var _state: GameState
var _pages: Array[Control] = []
var _bars: Array[ProgressBar] = []
## What the program shows. It does no work in a frame with no change.
var _key: String = ""


func _init() -> void:
	app_id = "rivals"
	title = "Rivals"
	first_size = Vector2(680.0, 560.0)
	smallest = Vector2(620.0, 520.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	_add_letter(body)
	tabs = TabBar.new()
	for text: String in TITLES:
		tabs.add_tab(text)
	tabs.tab_changed.connect(func(_index: int) -> void: refresh())
	body.add_child(tabs)
	_pages = [_make_companies(), _make_users(), _make_name()]
	for page: Control in _pages:
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_child(page)


func bind(state: GameState) -> void:
	_state = state
	companies.selected = ""
	own_models.selected = ""
	groups.selected = ""
	reasons.selected = ""
	_key = ""
	refresh()


func refresh() -> void:
	var rivals: Rivals = _state.rivals()
	var key: String = "%d %d %.2f %.2f %d %d" % [
			tabs.current_tab, _state.hour, _state.cash, _state.price, _state.live_model_id, _state.models.size()]
	if key == _key:
		return
	_key = key
	letter.visible = not rivals.letter_from.is_empty()
	if letter.visible:
		letter_label.text = ("The lawyers of %s want %s for an agreement. With no payment until %s, a judge decides. " \
				+ "You win with a chance of %d percent. If you lose, it costs %s and %d points of trust.") % [
					rivals.find(rivals.letter_from).company.name, Money.text(rivals.letter_cost), GameState.date_of(rivals.letter_until),
					roundi(Rivals.WIN_CHANCE * 100.0), Money.text(rivals.letter_cost * Rivals.LOST), roundi(Rivals.CASE_TRUST)]
		pay_button.text = "Pay %s..." % Money.text(rivals.letter_cost)
		pay_button.disabled = not rivals.pay_letter_problem(_state).is_empty()
		pay_button.tooltip_text = rivals.pay_letter_problem(_state)
	for index: int in _pages.size():
		_pages[index].visible = index == tabs.current_tab
	match PAGES[tabs.current_tab]:
		"companies":
			_show_companies()
		"users":
			_show_users()
		"name":
			_show_name()


func open(topic: String) -> void:
	if PAGES.has(topic):
		tabs.current_tab = PAGES.find(topic)
		refresh()


func is_at(topic: String) -> bool:
	return topic.is_empty() or topic == PAGES[tabs.current_tab]


## A letter that waits for an answer.
func badge() -> int:
	return 0 if _state == null or _state.rivals().letter_from.is_empty() else 1


# ---------------------------------------------------------------- the letter

func _add_letter(body: Container) -> void:
	letter = UiKit.panel()
	body.add_child(letter)
	var line: HBoxContainer = UiKit.row()
	letter.add_child(line)
	letter_label = UiKit.paragraph("")
	letter_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(letter_label)
	pay_button = UiKit.button("", "", "PrimaryButton")
	pay_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pay_button.pressed.connect(_ask_to_pay)
	line.add_child(pay_button)


func _ask_to_pay() -> void:
	var rivals: Rivals = _state.rivals()
	ask(title, "Pay %s to %s? Then the case is over." % [
			Money.text(rivals.letter_cost), rivals.find(rivals.letter_from).company.name], ["Pay", "Cancel"],
			func(index: int) -> void:
				if index == 0:
					_do(rivals.pay_letter(_state)))


# ---------------------------------------------------------------- the companies

func _make_companies() -> Control:
	var page: VBoxContainer = UiKit.column(6)
	companies = OsList.new()
	companies.columns = [
		OsList.Column.make("Company", 130.0, 1.0), OsList.Column.make("Model", 130.0, 0.0),
		OsList.Column.make("Quality", 62.0, 0.0, true), OsList.Column.make("Price", 76.0, 0.0, true),
		OsList.Column.make("Users", 84.0, 0.0, true), OsList.Column.make("State", 100.0, 0.0)]
	companies.custom_minimum_size.y = _height(7)
	companies.picked.connect(func(_id: String) -> void: _show_company())
	page.add_child(companies)
	var panel: PanelContainer = UiKit.panel()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(panel)
	var side: VBoxContainer = UiKit.column(6)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll: ScrollContainer = UiKit.scroll(side)
	scroll.theme_type_variation = "PlainScroll"
	panel.add_child(scroll)
	name_label = UiKit.paragraph("", "HeadLabel")
	about_label = UiKit.paragraph("")
	report_label = UiKit.paragraph("")
	partner_label = UiKit.paragraph("")
	reason_label = UiKit.paragraph("", "DimLabel")
	for label: Label in [name_label, about_label, report_label, partner_label, reason_label]:
		side.add_child(label)
	var keys: HBoxContainer = UiKit.row(6)
	page.add_child(keys)
	report_button = UiKit.button("")
	report_button.pressed.connect(func() -> void: _do(_state.rivals().buy_report(_state, companies.selected)))
	keys.add_child(report_button)
	partner_button = UiKit.button("", "", "PrimaryButton")
	partner_button.pressed.connect(_ask_to_partner)
	keys.add_child(partner_button)
	return page


func _show_companies() -> void:
	var rows: Array[OsList.Row] = []
	for rival: Rival in _state.rivals().table(_state):
		rows.append(_your_row() if rival == null else _row(rival))
	companies.show_rows(rows)
	if companies.index_of(companies.selected) < 0:
		companies.select(YOU)
	_show_company()


func _your_row() -> OsList.Row:
	var model: AiModel = _state.live_model()
	var row: OsList.Row = OsList.Row.make(YOU, PackedStringArray([
		"You", "no model" if model == null else model.name, "" if model == null else str(roundi(model.quality)),
		"" if model == null else Money.text(_state.price), UiKit.count(roundi(_state.paying_users())), ""]))
	row.is_strong = true
	return row


func _row(rival: Rival) -> OsList.Row:
	var id: String = rival.company.id
	if rival.is_closed:
		return OsList.Row.make(id, PackedStringArray([rival.company.name, "", "", "", "", "Closed"]), true)
	var has_model: bool = rival.quality > 0.0
	return OsList.Row.make(id, PackedStringArray([
		rival.company.name, rival.model_name(), str(roundi(rival.told_quality())) if has_model else "",
		("Free" if rival.company.is_open else Money.text(rival.price())) if has_model else "",
		UiKit.count(roundi(rival.users)) if _state.rivals().has_report(_state, id) else "?", _word(rival)]))


func _word(rival: Rival) -> String:
	var rivals: Rivals = _state.rivals()
	if rivals.letter_from == rival.company.id:
		return "Lawyers"
	if rivals.partner_id == rival.company.id:
		return "Partner"
	if rival.company.is_open and rivals.war_until > _state.hour:
		return "Price war"
	if rival.company.id == Rivals.GIANT and rivals.copy_until > _state.hour:
		return "Copies you"
	return "Friend" if rival.company.is_friend else ""


func _show_company() -> void:
	var rivals: Rivals = _state.rivals()
	var rival: Rival = rivals.find(companies.selected)
	report_button.visible = rival != null and not rival.is_closed
	partner_button.visible = report_button.visible
	for label: Label in [report_label, partner_label, reason_label]:
		label.visible = report_button.visible
	if rival == null:
		name_label.text = "You"
		about_label.text = _your_text()
		return
	name_label.text = "%s, %s" % [rival.company.name, rival.company.leader]
	about_label.text = rival.company.about
	if rival.is_closed:
		about_label.text += " The company closed on %s." % GameState.date_of(rival.closed_hour)
		return
	var has_report: bool = rivals.has_report(_state, rival.company.id)
	report_label.text = _report_text(rival) if has_report else \
			"A report shows its users, its money, its cards, the true quality of its model, and the date of the next one, for %d days." % Rivals.REPORT_DAYS
	report_button.text = "Buy a report for %s" % Money.text(rivals.report_cost(_state))
	report_button.disabled = not rivals.report_problem(_state, rival.company.id).is_empty()
	var is_partner: bool = rivals.partner_id == rival.company.id
	partner_label.text = "As your partner for %d days: %s" % [Rivals.PARTNER_DAYS, rival.company.gift_text]
	partner_button.text = "Partnership for %s..." % Money.text(rivals.partner_cost(_state, rival.company.id))
	var problem: String = rivals.partner_problem(_state, rival.company.id)
	partner_button.disabled = not problem.is_empty()
	reason_label.text = "This company is your partner until %s." % GameState.date_of(rivals.partner_until) if is_partner else problem
	reason_label.visible = not reason_label.text.is_empty()


func _your_text() -> String:
	var rivals: Rivals = _state.rivals()
	if _state.live_model() == null:
		return "You have no model on sale. The usual model of the others has the quality %d." % roundi(rivals.usual)
	var factor: float = rivals.market_factor(_state)
	var text: String = "The usual model of the others has the quality %d, and yours has %d. " % [
			roundi(rivals.usual), roundi(_state.live_model().quality)]
	if factor > 1.0:
		text += "Yours is much better, so more people want it: %s." % _change(factor)
	elif factor < 1.0:
		text += "Yours is far behind, so fewer people want it: %s. Train a better one." % _change(factor)
	else:
		text += "People accept this difference, so the market changes nothing for you."
	if rivals.war_until > _state.hour:
		text += " In the price war, users find a price fair that is %d percent lower, until %s." % [
				roundi((1.0 - Rivals.WAR_PRICE) * 100.0), GameState.date_of(rivals.war_until)]
	if rivals.copy_until > _state.hour:
		text += " A copy of your product takes %d percent of the demand, until %s." % [
				roundi((1.0 - Rivals.COPY_USERS) * 100.0), GameState.date_of(rivals.copy_until)]
	return text


func _report_text(rival: Rival) -> String:
	var text: String = "The report, good until %s: %s users, %s in cash, and cards for %s TFLOPS." % [
			GameState.date_of(_state.rivals().reports[rival.company.id]), UiKit.count(roundi(rival.users)),
			Money.text(roundf(rival.cash)), UiKit.count(roundi(rival.tflops))]
	if rival.quality > 0.0 and rival.company.boast > 0.0:
		text += " The true quality of its model is %d." % roundi(rival.quality)
	if rival.weeks_of_debt > 0:
		text += " It cannot pay its bills."
	var weeks: int = maxi(rival.weeks_left, 1)
	return text + " Its training run ends in %s." % ("a week" if weeks == 1 else "%d weeks" % weeks)


func _ask_to_partner() -> void:
	var rivals: Rivals = _state.rivals()
	var id: String = companies.selected
	ask(title, "Pay %s for a partnership with %s? It has %d days, and you cannot end it early." % [
			Money.text(rivals.partner_cost(_state, id)), rivals.find(id).company.name, Rivals.PARTNER_DAYS],
			["Pay", "Cancel"], func(index: int) -> void:
				if index == 0:
					_do(rivals.start_partnership(_state, id)))


# ---------------------------------------------------------------- the users

func _make_users() -> Control:
	var page: VBoxContainer = UiKit.column(6)
	var panel: PanelContainer = UiKit.panel()
	page.add_child(panel)
	market_label = UiKit.paragraph("")
	panel.add_child(market_label)
	groups = OsList.new()
	groups.columns = [
		OsList.Column.make("Group", 130.0, 1.0), OsList.Column.make("Your users", 90.0, 0.0, true),
		OsList.Column.make("Looks at", 150.0, 0.0), OsList.Column.make("From quality, trust, and fame", 200.0, 0.0, true)]
	groups.custom_minimum_size.y = _height(Crowd.all().size())
	page.add_child(groups)
	page.add_child(UiKit.paragraph("Students leave first when the price is high. Companies stay when it is high, but they leave when they do not trust you. "
			+ "A better model than the usual one brings programmers and writers.", "DimLabel"))
	page.add_child(UiKit.spring())
	return page


func _show_users() -> void:
	market_label.text = _your_text()
	var here: Standing = _state.standing()
	var fair: float = 0.0 if _state.live_model() == null else Market.fair_price(_state.live_model().quality)
	var parts: Array[float] = Crowd.parts(_state.price / fair if fair > 0.0 else 1.0)
	var factors: Array[float] = []
	var total: float = 0.0
	for index: int in parts.size():
		factors.append(Crowd.factor(Crowd.all()[index], _state.rivals().market_factor(_state), here.trust, here.fame))
		total += parts[index] * factors[index]
	var rows: Array[OsList.Row] = []
	for index: int in parts.size():
		var group: Crowd.Group = Crowd.all()[index]
		var users: float = _state.paying_users() * parts[index] * factors[index] / total if total > 0.0 else 0.0
		rows.append(OsList.Row.make(group.id, PackedStringArray([
			group.name, UiKit.count(roundi(users)), TASTES[group.id], _change(factors[index])])))
	groups.show_rows(rows)


# ---------------------------------------------------------------- the name of the player

func _make_name() -> Control:
	var page: VBoxContainer = UiKit.column(6)
	var panel: PanelContainer = UiKit.panel()
	page.add_child(panel)
	var top: VBoxContainer = UiKit.column(4)
	panel.add_child(top)
	fame_label = _add_bar(top, "Fame", "So many people know you. With more fame, new users come faster. It goes back slowly to %d." % roundi(Standing.START_FAME))
	trust_label = _add_bar(top, "Trust", "So many people believe you. Companies look at this first. It goes back slowly to %d." % roundi(Standing.START_TRUST))
	var plan: HBoxContainer = UiKit.row()
	top.add_child(plan)
	plan_label = UiKit.paragraph("")
	plan_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plan.add_child(plan_label)
	plan_button = UiKit.button("")
	plan_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plan_button.pressed.connect(func() -> void:
		_do(_state.rivals().set_free_plan(_state, not _state.rivals().has_free_plan)))
	plan.add_child(plan_button)
	own_models = OsList.new()
	own_models.columns = [
		OsList.Column.make("Your model", 150.0, 1.0), OsList.Column.make("Quality", 66.0, 0.0, true),
		OsList.Column.make("Fame if it is free", 130.0, 0.0, true), OsList.Column.make("State", 110.0, 0.0)]
	own_models.custom_minimum_size.y = _height(4)
	own_models.empty_text = "You have no model yet."
	own_models.picked.connect(func(_id: String) -> void: _show_open_key())
	page.add_child(own_models)
	var give: HBoxContainer = UiKit.row()
	page.add_child(give)
	open_label = UiKit.paragraph("", "DimLabel")
	open_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	give.add_child(open_label)
	open_button = UiKit.button("Give it to everybody...")
	open_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	open_button.pressed.connect(_ask_to_open)
	give.add_child(open_button)
	reasons = OsList.new()
	reasons.columns = [
		OsList.Column.make("What changed your name", 220.0, 1.0), OsList.Column.make("Change", 108.0, 0.0, true),
		OsList.Column.make("Date", 104.0, 0.0)]
	reasons.custom_minimum_size.y = _height(3)
	reasons.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reasons.empty_text = "Nothing yet. People know as much about you as about each other garage."
	page.add_child(reasons)
	return page


func _add_bar(top: Container, name: String, text: String) -> Label:
	var line: HBoxContainer = UiKit.row()
	UiKit.tip(line, text)
	top.add_child(line)
	var head: Label = UiKit.label(name)
	head.custom_minimum_size.x = 50.0
	line.add_child(head)
	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.custom_minimum_size.y = 14.0
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(bar)
	_bars.append(bar)
	var value: Label = UiKit.label("", "NumberLabel")
	value.custom_minimum_size.x = 76.0
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	line.add_child(value)
	return value


func _show_name() -> void:
	var rivals: Rivals = _state.rivals()
	var here: Standing = _state.standing()
	_bars[0].value = here.fame
	_bars[1].value = here.trust
	fame_label.text = "%d of 100" % roundi(here.fame)
	trust_label.text = "%d of 100" % roundi(here.trust)
	plan_label.text = "%s a free plan. It takes %d percent of the room of your PCs, and it brings fame each day." % [
			"You have" if rivals.has_free_plan else "You can add", roundi((1.0 - Rivals.FREE_ROOM) * 100.0)]
	plan_button.text = "End the free plan" if rivals.has_free_plan else "Start a free plan"
	var rows: Array[OsList.Row] = []
	for model: AiModel in _state.models:
		var is_open: bool = rivals.opened.has(model.id)
		rows.append(OsList.Row.make(str(model.id), PackedStringArray([
			model.name, str(roundi(model.quality)), "" if is_open else "+%.1f" % rivals.open_fame(model),
			"On sale" if model.id == _state.live_model_id else ("Free for all" if is_open else "")])))
	rows.reverse()
	own_models.show_rows(rows)
	if own_models.index_of(own_models.selected) < 0:
		own_models.selected = ""
	_show_open_key()
	var lines: Array[OsList.Row] = []
	for index: int in range(here.reasons.size() - 1, -1, -1):
		var one: Standing.Reason = here.reasons[index]
		lines.append(OsList.Row.make(str(index), PackedStringArray([
			one.text, "%s %+.1f" % [one.of.capitalize(), one.amount], ReaderApp.date_of(one.hour)])))
	reasons.show_rows(lines)


func _show_open_key() -> void:
	var problem: String = _state.rivals().open_problem(_state, own_models.selected.to_int())
	open_button.disabled = not problem.is_empty()
	open_label.text = "Everybody can load it, also the rivals. They learn from it." if problem.is_empty() else problem


func _ask_to_open() -> void:
	var id: int = own_models.selected.to_int()
	ask(title, "Give %s to everybody? You cannot take it back, and the rivals learn from it." % _state.find_model(id).name,
			["Give it", "Cancel"], func(index: int) -> void:
				if index == 0:
					_do(_state.rivals().open_model(_state, id)))


# ---------------------------------------------------------------- helpers

func _do(problem: String) -> void:
	if problem.is_empty():
		changed.emit()
	_key = ""
	refresh()


static func _change(factor: float) -> String:
	var percent: int = roundi((factor - 1.0) * 100.0)
	return "as usual" if percent == 0 else "%+d %%" % percent


static func _height(rows: int) -> float:
	return OsList.HEAD + OsList.LINE * float(rows) + 2.0 * OsList.EDGE
