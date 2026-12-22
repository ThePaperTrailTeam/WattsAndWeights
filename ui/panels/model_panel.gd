class_name ModelPanel
extends Control
## The Models screen: all models, the sale of the live model, and the chat.

signal rack_wanted
## The player wants to see this machine in the rack.
signal machine_wanted(machine_id: int)
## The player set a price, also if it is the same price.
signal price_chosen

const LIST_WIDTH: float = 300.0
const PRICE_STEP: float = 1.0
## The text for a model of a quality below the key.
const QUALITY_WORDS: Dictionary[int, String] = {
	20: "It knows many words. The order of the words is still open.",
	40: "It writes full sentences with full confidence. Few of them are true.",
	60: "It is right about half of the time. It does not say which half.",
	80: "It is useful. People start to trust it, which is a new problem.",
	101: "It is very good. It knows this, and it tells people.",
}

var selected_id: int = 0

var empty_card: Control
var empty_label: Label
var release_button: Button
var reason_label: Label
var step_card: PanelContainer
var step_label: Label
var serve_button: Button
var users_label: Label
var target_label: Label
var capacity_label: Label
var income_label: Label
var price_field: LineEdit
var price_hint: Label
var price_error: Label
var chat: ChatBox

var _state: GameState
## What the list shows. The list is made again only after a change of this text.
var _list_key: String = ""
var _list: VBoxContainer
var _rows: Dictionary[int, Button] = {}
## The label with the progress of each run, by the id of its machine.
var _run_labels: Dictionary[int, Label] = {}
var _columns: HBoxContainer
var _empty_button: Button
var _name_label: Label
var _sale_label: Label
var _quality_label: Label
var _quality_bar: ProgressBar
var _words_label: Label
var _size_label: Label
var _tokens_label: Label
var _market: Control
var _step_machine: int = 0
var _step_room_button: Button


func _init() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for name: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + name, Palette.S12)
	add_child(margin)
	_columns = UiKit.row(Palette.S12)
	margin.add_child(_columns)
	_columns.add_child(_make_list())
	_columns.add_child(_make_middle())
	chat = ChatBox.new()
	chat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columns.add_child(chat)
	margin.add_child(_make_empty())


func bind(state: GameState) -> void:
	_state = state
	selected_id = 0
	_list_key = ""
	price_error.visible = false
	chat.talk_to(null)
	refresh()


func select(model_id: int) -> void:
	selected_id = model_id
	refresh()


func refresh() -> void:
	_select_a_model()
	var model: AiModel = _state.find_model(selected_id)
	_columns.visible = model != null
	empty_card.visible = model == null
	if model == null:
		_show_empty()
		return
	_show_list()
	_show_model(model)
	_show_market(model)
	chat.talk_to(model)


## Takes a price from the player. A price that is not possible changes nothing.
func enter_price(text: String) -> void:
	var clean: String = text.strip_edges().trim_prefix("$").strip_edges()
	var value: float = clean.to_float() if clean.is_valid_float() else NAN
	var problem: String = _state.set_price(value)
	price_error.text = problem
	price_error.visible = not problem.is_empty()
	_write_price()
	if problem.is_empty():
		price_chosen.emit()


## What users think of a price, with no number, so that the player looks for a good price.
static func price_words(price: float, fair: float) -> String:
	var share: float = price / fair if fair > 0.0 else INF
	if share < 0.5:
		return "Users find this price very low. They think that something is wrong."
	if share < 0.85:
		return "Users find this price low. You can ask for more."
	if share <= 1.2:
		return "Users find this price fair."
	if share <= 2.0:
		return "Users find this price high. Some of them stay away."
	return "Users find this price very high. Most of them stay away."


static func quality_words(quality: float) -> String:
	for limit: int in QUALITY_WORDS:
		if quality < float(limit):
			return QUALITY_WORDS[limit]
	return ""


## The live model comes first, and then the newest model.
func _select_a_model() -> void:
	if _state.find_model(selected_id) != null:
		return
	selected_id = _state.live_model_id
	if selected_id == 0 and not _state.models.is_empty():
		selected_id = _state.models[-1].id


# ---------------------------------------------------------------- what the screen shows

func _show_empty() -> void:
	var text: String = "You have no model. Go to the rack and start a training run on a PC."
	if _state.machines.is_empty():
		text = "You have no model. Build a PC first, and then train a model on it."
	elif not _state.runs.is_empty():
		text = "%s is in training now. It comes to this screen when the run ends." % \
				_state.runs[0].model.name
	empty_label.text = text


func _show_list() -> void:
	var key: String = "%d|%d" % [selected_id, _state.live_model_id]
	for model: AiModel in _state.models:
		key += "|%d" % model.id
	for run: TrainingRun in _state.runs:
		key += "|r%d" % run.model.id
	if key != _list_key:
		_list_key = key
		_make_rows()
	for run: TrainingRun in _state.runs:
		_run_labels[run.machine_id].text = "In training, %d percent" % floori(run.progress() * 100.0)


func _make_rows() -> void:
	UiKit.clear(_list)
	_rows.clear()
	_run_labels.clear()
	for run: TrainingRun in _state.runs:
		var row: Button = _make_row(run.model.name, "", "", false)
		row.tooltip_text = "Show the PC that trains this model"
		row.pressed.connect(func() -> void: machine_wanted.emit(run.machine_id))
		_run_labels[run.machine_id] = row.find_child("Detail", true, false) as Label
		UiKit.tint(_run_labels[run.machine_id], Palette.AMBER_HIGH)
		_list.add_child(row)
	# The newest model is at the top.
	for index: int in range(_state.models.size() - 1, -1, -1):
		var model: AiModel = _state.models[index]
		var row: Button = _make_row(model.name, "%s billion, %s billion tokens" % [
			UiKit.number(model.params_b), UiKit.number(model.tokens_b)],
			"%d" % roundi(model.quality), model.id == _state.live_model_id)
		row.toggle_mode = true
		row.set_pressed_no_signal(model.id == selected_id)
		row.tooltip_text = "Quality %d of 100%s" % [
			roundi(model.quality), "\nOn sale now" if model.id == _state.live_model_id else ""]
		row.pressed.connect(func() -> void:
			row.set_pressed_no_signal(true)
			select(model.id))
		_rows[model.id] = row
		_list.add_child(row)


func _make_row(name: String, detail: String, number: String, is_live: bool) -> Button:
	var row: Button = UiKit.button("")
	row.custom_minimum_size.y = 56.0
	var line: HBoxContainer = UiKit.row()
	line.set_anchors_and_offsets_preset(
			Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, Palette.S8)
	line.offset_left = Palette.S12
	line.offset_right = -Palette.S12
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var texts: VBoxContainer = UiKit.column(0)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(texts)
	var name_label: Label = UiKit.label(name, "HeadLabel")
	name_label.add_theme_font_size_override("font_size", Palette.FONT_BODY)
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(name_label)
	var detail_label: Label = UiKit.label(detail, "SmallLabel")
	detail_label.name = "Detail"
	texts.add_child(detail_label)
	if is_live:
		line.add_child(UiKit.icon("cash", 16, Palette.GOOD))
	var number_label: Label = UiKit.label(number, "NumberLabel")
	number_label.add_theme_font_size_override("font_size", Palette.FONT_HEAD)
	number_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(number_label)
	return row


func _show_model(model: AiModel) -> void:
	var is_live: bool = model.id == _state.live_model_id
	_name_label.text = model.name
	_sale_label.visible = is_live
	_quality_label.text = "%d" % roundi(model.quality)
	UiKit.tip(_quality_label, "The loss at the end of the training was %.2f.\n" % \
			ModelMath.loss(model.params_b, model.tokens_b, 1.0)
			+ "100 x (1 - (loss - 1.5) / 2) = %d of 100" % roundi(model.quality))
	_quality_bar.value = model.quality
	_words_label.text = quality_words(model.quality)
	_size_label.text = "%s billion parameters" % UiKit.number(model.params_b)
	_tokens_label.text = "%s billion tokens" % UiKit.number(model.tokens_b)
	var problem: String = _state.release_problem(model.id)
	release_button.visible = not is_live
	release_button.disabled = not problem.is_empty()
	release_button.text = "Release %s" % model.name
	var live: AiModel = _state.live_model()
	reason_label.visible = not is_live
	reason_label.text = problem
	if problem.is_empty():
		reason_label.text = "Then users can pay for it each month." if live == null else \
				"It takes the place of %s. Your users stay." % live.name
	UiKit.tint(reason_label, Palette.TEXT_DIM if problem.is_empty() else Palette.WARN)


func _show_market(model: AiModel) -> void:
	var is_live: bool = model.id == _state.live_model_id
	_market.visible = is_live
	_show_step(model, is_live)
	if not is_live:
		return
	var paying: float = _state.paying_users()
	users_label.text = UiKit.count(floori(paying))
	UiKit.tip(users_label, "The users move toward the smaller of the two numbers below.\n"
			+ "Up: 5 percent of the gap each day. Down: 20 percent of the gap each day.")
	target_label.text = UiKit.count(floori(_state.target_users()))
	UiKit.tip(target_label, "Better models attract more users. A higher price attracts fewer users.")
	capacity_label.text = UiKit.count(floori(_state.capacity()))
	UiKit.tip(capacity_label, "The sum for all machines that serve:\n"
			+ "memory speed in GB/s / (2 x %s billion parameters) x 0.5" % UiKit.number(model.params_b))
	var income: float = _state.income_per_hour * 24.0
	income_label.text = "%s a day" % UiKit.money(income)
	UiKit.tip(income_label, "%s users x %s / 30 days = %s a day" % [
		UiKit.number(paying, 1), UiKit.money(_state.price), UiKit.money(income)])
	if not price_field.is_inside_tree() or not price_field.is_editing():
		_write_price()
	var hint: String = price_words(_state.price, _state.fair_price())
	if _state.capacity() > 0.0 and _state.target_users() > _state.capacity():
		hint += " More users want it than your machines can serve."
	elif paying < minf(_state.target_users(), _state.capacity()) * 0.9:
		hint += " More users arrive each day."
	price_hint.text = hint


## After a release, a machine must serve the model. This card says how.
func _show_step(model: AiModel, is_live: bool) -> void:
	var best: Machine = null
	var is_served: bool = false
	var can_hold: bool = false
	for machine: Machine in _state.machines:
		is_served = is_served or machine.job == Machine.Job.SERVE
		can_hold = can_hold or (
				machine.has_card() and machine.memory_gb >= ModelMath.serve_memory_gb(model.params_b))
		if _state.serve_problem(machine.id).is_empty() and (
				best == null or machine.bandwidth_gbs > best.bandwidth_gbs):
			best = machine
	step_card.visible = is_live and not is_served
	if not step_card.visible:
		return
	_step_machine = 0 if best == null else best.id
	serve_button.visible = best != null
	_step_room_button.visible = best == null
	var start: String = "%s is on sale, but nobody can use it yet. " % model.name
	if best != null:
		step_label.text = start + "A PC must serve it to your users."
		serve_button.text = "Serve it on %s" % best.name
		serve_button.tooltip_text = "This PC can serve %s users. While it serves, it cannot train." % \
				UiKit.count(floori(Market.capacity(best.bandwidth_gbs, model.params_b)))
	elif not _state.breaker_on:
		step_label.text = start + "The breaker is off. Reset it in the garage."
	elif can_hold:
		step_label.text = start + "A PC must serve it, but your PCs are busy with training. " \
				+ "Wait until a run ends, or build one more PC."
	else:
		step_label.text = start + "A PC with a graphics card must serve it. Build one first."


func _write_price() -> void:
	var text: String = "%.2f" % _state.price
	if price_field.text != text:
		price_field.text = text


# ---------------------------------------------------------------- the controls

func _make_list() -> Control:
	var panel: PanelContainer = UiKit.panel()
	panel.custom_minimum_size.x = LIST_WIDTH
	var body: VBoxContainer = UiKit.column(Palette.S12)
	panel.add_child(body)
	var head: HBoxContainer = UiKit.row()
	body.add_child(head)
	head.add_child(UiKit.icon("model", 20, Palette.AMBER))
	head.add_child(UiKit.label("Your models", "HeadLabel"))
	head.add_child(UiKit.spring())
	head.add_child(UiKit.label("Quality", "SmallLabel"))
	_list = UiKit.column(Palette.S8)
	body.add_child(UiKit.scroll(_list))
	return panel


func _make_middle() -> Control:
	var panel: PanelContainer = UiKit.panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = 1.25
	var body: VBoxContainer = UiKit.column(Palette.S12)
	panel.add_child(UiKit.scroll(body))

	var head: HBoxContainer = UiKit.row()
	body.add_child(head)
	_name_label = UiKit.label("", "HeadLabel")
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_name_label)
	_sale_label = UiKit.label("On sale", "CapsLabel")
	UiKit.tint(_sale_label, Palette.GOOD)
	_sale_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_sale_label)

	var score: HBoxContainer = UiKit.row(Palette.S16)
	body.add_child(score)
	var number: VBoxContainer = UiKit.column(0)
	number.custom_minimum_size.x = 84.0
	score.add_child(number)
	number.add_child(UiKit.label("Quality", "CapsLabel"))
	_quality_label = UiKit.label("", "BigNumberLabel")
	number.add_child(_quality_label)
	var facts: VBoxContainer = UiKit.column(Palette.S4)
	facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	score.add_child(facts)
	var size: HBoxContainer = UiKit.value_row("Size")
	facts.add_child(size)
	_size_label = size.get_child(-1) as Label
	var tokens: HBoxContainer = UiKit.value_row("Training text")
	facts.add_child(tokens)
	_tokens_label = tokens.get_child(-1) as Label
	_quality_bar = ProgressBar.new()
	_quality_bar.show_percentage = false
	_quality_bar.custom_minimum_size.y = 8.0
	body.add_child(_quality_bar)
	_words_label = UiKit.paragraph("", "DimLabel")
	body.add_child(_words_label)

	reason_label = UiKit.paragraph("", "")
	body.add_child(reason_label)
	release_button = UiKit.button("", "", "PrimaryButton")
	release_button.pressed.connect(func() -> void: _state.release(selected_id))
	body.add_child(release_button)
	body.add_child(_make_step())
	body.add_child(_make_market())
	return panel


func _make_step() -> Control:
	step_card = UiKit.panel("ToastStrong")
	var body: VBoxContainer = UiKit.column(Palette.S12)
	step_card.add_child(body)
	step_label = UiKit.paragraph("")
	body.add_child(step_label)
	serve_button = UiKit.button("", "", "PrimaryButton")
	serve_button.pressed.connect(func() -> void: _state.serve(_step_machine))
	body.add_child(serve_button)
	_step_room_button = UiKit.button("Go to the rack")
	_step_room_button.pressed.connect(func() -> void: rack_wanted.emit())
	body.add_child(_step_room_button)
	return step_card


func _make_market() -> Control:
	_market = UiKit.panel("Card")
	var body: VBoxContainer = UiKit.column(Palette.S8)
	_market.add_child(body)
	var labels: Array[Label] = []
	for name: String in [
			"Users who pay now", "Users who want it at this price", "Users that your PCs can serve",
			"Income"]:
		var line: HBoxContainer = UiKit.value_row(name)
		body.add_child(line)
		labels.append(line.get_child(-1) as Label)
	users_label = labels[0]
	target_label = labels[1]
	capacity_label = labels[2]
	income_label = labels[3]
	body.add_child(HSeparator.new())
	var price: HBoxContainer = UiKit.row()
	body.add_child(price)
	price.add_child(UiKit.label("Dollars each month", "DimLabel"))
	price.add_child(UiKit.spring())
	var less: Button = UiKit.button("", "minus")
	less.tooltip_text = "One dollar less"
	less.pressed.connect(_step_price.bind(-PRICE_STEP))
	price.add_child(less)
	price_field = LineEdit.new()
	price_field.custom_minimum_size.x = 88.0
	price_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_field.max_length = 10
	price_field.add_theme_font_override("font", ThemeBuilder.mono())
	price_field.tooltip_text = "The price in dollars that each user pays for one month"
	price_field.text_submitted.connect(enter_price)
	price_field.focus_exited.connect(func() -> void:
		# A click next to the field takes the new price.
		if price_field.text != "%.2f" % _state.price:
			enter_price(price_field.text))
	price.add_child(price_field)
	var more: Button = UiKit.button("", "plus")
	more.tooltip_text = "One dollar more"
	more.pressed.connect(_step_price.bind(PRICE_STEP))
	price.add_child(more)
	price_error = UiKit.paragraph("", "SmallLabel")
	UiKit.tint(price_error, Palette.BAD)
	price_error.visible = false
	body.add_child(price_error)
	price_hint = UiKit.paragraph("", "DimLabel")
	body.add_child(price_hint)
	return _market


func _step_price(change: float) -> void:
	enter_price(str(clampf(_state.price + change, GameState.PRICE_MIN, GameState.PRICE_MAX)))


func _make_empty() -> Control:
	var center: CenterContainer = CenterContainer.new()
	empty_card = center
	var body: VBoxContainer = UiKit.column(Palette.S16)
	body.custom_minimum_size.x = 380.0
	# The window behind this page is gray, so the text needs a dark panel.
	var panel: PanelContainer = UiKit.panel()
	panel.add_child(body)
	center.add_child(panel)
	var icon: Icon = UiKit.icon("model", 64, Palette.fade(Palette.AMBER, 0.8))
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(icon)
	var title: Label = UiKit.label("No model yet", "TitleLabel")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	empty_label = UiKit.paragraph("", "DimLabel")
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(empty_label)
	_empty_button = UiKit.button("Go to the rack", "pc")
	_empty_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_empty_button.pressed.connect(func() -> void: rack_wanted.emit())
	body.add_child(_empty_button)
	return center
