class_name ApiApp
extends OsApp
## The API: the player opens it, sets the price of a million tokens, and sees how many requests of each hour
## the hall answers. The program is on the computer only for a company with a hall.

## The player set a price.
signal price_chosen

const PRICE_STEP: float = 0.5

var state_label: Label
var open_button: Button
var price_field: LineEdit
var price_hint: Label
var chart: DayChart
var answered_label: Label
var tokens_label: Label
var money_label: Label
var customers_label: Label
var room_label: Label
## What the customers do at the end of this day, and why.
var outlook_label: Label

var _state: GameState
var _key: String = ""
var _steps: Array[Button] = []
## True while the player has a price in the field that the game does not have.
var _has_draft: bool = false
## The answer to a price that is not possible.
var _error: String = ""


func _init() -> void:
	app_id = "api"
	title = "API"
	first_size = Vector2(600.0, 540.0)
	smallest = Vector2(540.0, 500.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	_add_head(body)
	var caption: Label = UiKit.label("Users of the API in each hour. Blue got an answer, red got none. The line is your room.", "DimLabel")
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(caption)
	chart = DayChart.new()
	chart.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(chart)
	var panel: PanelContainer = UiKit.panel()
	body.add_child(panel)
	var values: VBoxContainer = UiKit.column(3)
	panel.add_child(values)
	answered_label = _value(values, "Requests with an answer, last 24 hours")
	tokens_label = _value(values, "Tokens, last 24 hours")
	money_label = _value(values, "Income, last 24 hours")
	customers_label = _value(values, "Users of all customers, at the peak")
	room_label = _value(values, "Users that the hall can serve now")
	outlook_label = UiKit.paragraph("")
	body.add_child(outlook_label)


func _add_head(body: VBoxContainer) -> void:
	var panel: PanelContainer = UiKit.panel()
	body.add_child(panel)
	var head: VBoxContainer = UiKit.column(5)
	panel.add_child(head)
	var first: HBoxContainer = UiKit.row(6)
	head.add_child(first)
	state_label = UiKit.paragraph("")
	state_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	first.add_child(state_label)
	open_button = UiKit.button("Open the API")
	open_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	open_button.pressed.connect(_on_open)
	first.add_child(open_button)
	var line: HBoxContainer = UiKit.row(6)
	head.add_child(line)
	line.add_child(UiKit.label("Dollars for a million tokens"))
	line.add_child(UiKit.spring())
	_steps.append(_step_button("-", "50 cents less", -PRICE_STEP))
	line.add_child(_steps[0])
	price_field = LineEdit.new()
	price_field.custom_minimum_size.x = 84.0
	price_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_field.max_length = 10
	price_field.add_theme_font_override("font", ArtFonts.typed_bold())
	price_field.tooltip_text = "The price in dollars that a customer pays for each million tokens"
	price_field.text_submitted.connect(enter_price)
	price_field.focus_exited.connect(_on_price_left)
	line.add_child(price_field)
	_steps.append(_step_button("+", "50 cents more", PRICE_STEP))
	line.add_child(_steps[1])
	price_hint = UiKit.paragraph("", "DimLabel")
	head.add_child(price_hint)


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	_has_draft = false
	_error = ""
	refresh()


func refresh() -> void:
	if not _state.has_hall():
		return
	var room: float = _state.api_room()
	var key: String = "%d %s %.2f %.1f %.1f %d %s %s" % [_state.hour, _state.api.is_open, _state.api.price,
			_state.api.reach, room, _state.live_model_id, _state.api_problem(), _error]
	if key == _key:
		return
	_key = key
	var api: ApiDesk = _state.api
	var model: AiModel = _state.live_model()
	var problem: String = _state.api_problem()
	open_button.text = "Close the API..." if api.is_open else "Open the API"
	open_button.disabled = not api.is_open and not problem.is_empty()
	if api.is_open:
		state_label.text = "The API is open. %s" % (
				"No model is on sale, so nobody answers." if model == null else "%s answers the requests." % model.name)
	else:
		state_label.text = "The API is closed. %s" % (problem if not problem.is_empty()
				else "Other companies can send requests to %s and pay for each one." % model.name)
	_show_price(model)
	chart.show_day(api.wanted, api.served, api.room, _state.hour % ApiDesk.DAY - 1)
	var has_log: bool = ApiDesk.sum(api.wanted) > 0.0
	answered_label.text = "%d percent" % floori(api.answered() * 100.0) if has_log else "None yet"
	tokens_label.text = "%s million" % UiKit.count(roundi(ApiDesk.tokens(ApiDesk.sum(api.served))))
	money_label.text = UiKit.money(ApiDesk.sum(api.paid))
	customers_label.text = UiKit.count(roundi(api.reach))
	UiKit.tip(customers_label, "The most come at %02d:00. At %02d:00, only a quarter of them." % [
			ApiDesk.NOON, (ApiDesk.NOON + 12) % ApiDesk.DAY])
	room_label.text = UiKit.count(floori(room))
	UiKit.tip(room_label, "Only the PCs in the hall work for the API. Contracts come first, and your own users get the rest.")
	outlook_label.text = outlook(_state)


## What the customers do at the end of the day if it goes on like the last 24 hours.
static func outlook(state: GameState) -> String:
	var api: ApiDesk = state.api
	if not api.is_open:
		return "" if api.reach <= 0.0 else "The customers of before look for another company. Each day, fewer of them come back."
	var quality: float = state.live_model().quality if state.live_model() != null else 0.0
	var goal: float = ApiDesk.goal(quality, api.price, state.effect("api_demand"))
	if goal <= 0.0:
		return "The customers want a model of quality %d or more. They leave." % roundi(ApiDesk.MIN_QUALITY)
	var part: float = api.answered()
	if part < ApiDesk.BAD:
		return "Too many requests get no answer, so customers leave. You need more servers, or a higher price and fewer customers."
	if api.reach > goal * 1.001:
		return "This price is too high for some of the customers. They leave."
	if part < ApiDesk.GOOD:
		return "Some requests get no answer, so nobody new comes. More servers bring more customers."
	if api.reach >= goal * 0.999:
		return "All companies that pay this price are here. A better model or a lower price brings more."
	return "New customers come each day. A lower price brings them faster."


## What the customers think of a price.
static func price_words(price: float, market: float) -> String:
	var share: float = price / market
	if share < 0.8:
		return "Yours is low, so customers come faster."
	if share <= 1.1:
		return "Yours is about the same."
	if share <= 1.5:
		return "Yours is higher. Fewer customers pay it, and each one brings more."
	return "Yours is much higher. Most of the customers stay away."


## Takes a price from the player. A price that is not possible changes nothing.
func enter_price(text: String) -> void:
	_has_draft = false
	var clean: String = text.strip_edges().trim_prefix("$").strip_edges()
	_error = _state.set_api_price(clean.to_float() if clean.is_valid_float() else NAN)
	_write_price()
	_key = ""
	refresh()
	if _error.is_empty():
		price_chosen.emit()


func _show_price(model: AiModel) -> void:
	if not _has_draft and not (price_field.is_inside_tree() and price_field.is_editing()):
		_write_price()
	var has_market: bool = model != null and model.quality >= ApiDesk.MIN_QUALITY
	price_hint.theme_type_variation = "DimLabel" if _error.is_empty() else "BadLabel"
	if not _error.is_empty():
		price_hint.text = _error
	elif not has_market:
		price_hint.text = "The customers want a model of quality %d or more." % roundi(ApiDesk.MIN_QUALITY)
	else:
		var market: float = ApiDesk.market_price(model.quality)
		price_hint.text = "Other companies ask %s for a model like %s. %s" % [
				UiKit.money(market), model.name, price_words(_shown_price(), market)]


## The price of the player, or the one with which the API would open.
func _shown_price() -> float:
	if _state.api.price > 0.0:
		return _state.api.price
	var model: AiModel = _state.live_model()
	return snappedf(ApiDesk.market_price(model.quality), 0.01) if model != null else 0.0


func _write_price() -> void:
	var text: String = "%.2f" % _shown_price()
	if price_field.text != text:
		price_field.text = text


## A click next to the field takes the new price. If the window went away, the text stays and the price
## does not change.
func _on_price_left() -> void:
	if price_field.text == "%.2f" % _shown_price():
		return
	if price_field.is_visible_in_tree():
		enter_price(price_field.text)
	else:
		_has_draft = true


func _step_price(change: float) -> void:
	enter_price("%.2f" % clampf(_shown_price() + change, ApiDesk.PRICE_MIN, ApiDesk.PRICE_MAX))


func _on_open() -> void:
	if not _state.api.is_open:
		if _state.open_api().is_empty():
			_show_again()
		return
	ask(title, "Close the API? Its customers look for another company, and in some days nobody is left.",
			["Close it", "Cancel"], func(index: int) -> void:
				if index == 0 and _state.close_api().is_empty():
					_show_again())


func _show_again() -> void:
	_key = ""
	refresh()
	changed.emit()


func _step_button(text: String, tip: String, change: float) -> Button:
	var made: Button = UiKit.button(text)
	made.custom_minimum_size.x = 30.0
	made.tooltip_text = tip
	made.pressed.connect(_step_price.bind(change))
	return made


func _value(parent: Container, text: String) -> Label:
	var line: HBoxContainer = UiKit.row()
	line.add_child(UiKit.label(text))
	line.add_child(UiKit.spring())
	var value: Label = UiKit.label("", "NumberLabel")
	line.add_child(value)
	parent.add_child(line)
	return value
