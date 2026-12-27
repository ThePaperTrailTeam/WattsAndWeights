class_name ModelsApp
extends OsApp
## All models of the player, the sale of the live model, and the runs that make new models.
## A topic is the id of a model. The chat has its own window: `ChatApp`.

## The player set a price, also if it is the same price.
signal price_chosen
## The program shows a different model now.
signal selected(model_id: int)

const PRICE_STEP: float = 1.0
## The text for a model of a quality below the key.
const QUALITY_WORDS: Dictionary[int, String] = {
	20: "It knows many words. The order of the words is still open.",
	40: "It writes full sentences with full confidence. Few of them are true.",
	60: "It is right about half of the time. It does not say which half.",
	80: "It is useful. People start to trust it, which is a new problem.",
	101: "It is very good. It knows this, and it tells people.",
}
const LIMITS: Dictionary[String, String] = {
	"demand": "The demand", "pcs": "Your PCs", "line": "The internet line",
}
const PRICE_NOTE: String = "This price is not set yet. Click the field, and push Return."

var selected_id: int = 0
## The model of a run that the player selected, or 0. When the run ends, this model shows.
var run_id: int = 0

var list: OsList
var empty_card: Control
var empty_label: Label
var run_card: Control
var run_label: Label
var run_button: Button
var release_button: Button
var reason_label: Label
var chat_button: Button
var step_card: PanelContainer
var step_label: Label
var serve_button: Button
var users_label: Label
var target_label: Label
var capacity_label: Label
var line_label: Label
## The number that stops more users from paying.
var limit_label: Label
## The way to a better line. It shows while the line is the limit.
var line_button: Button
var income_label: Label
var price_field: LineEdit
var price_hint: Label
var price_error: Label

var _state: GameState
## True while the field has a text that the player did not finish: the power went off, so the
## window went away. This text is not the price, and it stays until the player goes on.
var _has_draft: bool = false
var _columns: HBoxContainer
var _model_page: Control
var _name_label: Label
var _sale_label: Label
var _quality_label: Label
var _quality_bar: ProgressBar
var _words_label: Label
var _size_label: Label
var _tokens_label: Label
var _recipe_label: Label
## The number and the bar of each score, by its id.
var score_labels: Dictionary[String, Label] = {}
var score_bars: Dictionary[String, ProgressBar] = {}
var test_button: Button
var test_label: Label
var logo: ModelLogo
## Shows or hides the choices for the card.
var card_button: Button
var card_editor: CardEditor
var _market: Control
var _step_machine: int = 0
var _step_room_button: Button


func _init() -> void:
	app_id = "models"
	title = "Models"
	first_size = Vector2(622.0, 540.0)
	smallest = Vector2(540.0, 320.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	_columns = UiKit.row(6)
	margin.add_child(_columns)
	list = OsList.new()
	list.columns = [OsList.Column.make("Model", 58.0, 1.0),
		OsList.Column.make("State", 78.0, 0.0), OsList.Column.make("Quality", 56.0, 0.0, true)]
	list.custom_minimum_size.x = 196.0
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.size_flags_stretch_ratio = 0.75
	list.picked.connect(_on_picked)
	_columns.add_child(list)
	var page: PanelContainer = UiKit.panel()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columns.add_child(page)
	_model_page = _make_model()
	page.add_child(_model_page)
	run_card = _make_run()
	page.add_child(run_card)
	empty_card = _make_empty()
	margin.add_child(empty_card)


func bind(state: GameState) -> void:
	_state = state
	selected_id = 0
	run_id = 0
	_has_draft = false
	price_error.visible = false
	refresh()


func refresh() -> void:
	_select_a_model()
	var model: AiModel = _state.find_model(selected_id)
	var is_empty: bool = model == null and _runs().is_empty()
	_columns.visible = not is_empty
	empty_card.visible = is_empty
	if is_empty:
		_show_empty()
		return
	_show_list()
	var run: TrainingRun = _find_run()
	run_card.visible = run != null
	_model_page.visible = run == null
	if run != null:
		_show_run(run)
	else:
		_show_model(model)
		_show_market(model)


func open(topic: String) -> void:
	if topic.is_valid_int():
		select(topic.to_int())
	if is_inside_tree() and list.is_visible_in_tree():
		list.grab_focus()


func is_at(topic: String) -> bool:
	return run_id == 0 and topic == str(selected_id)


func select(model_id: int) -> void:
	run_id = 0
	selected_id = model_id
	refresh()


## Takes a price from the player. A price that is not possible changes nothing.
func enter_price(text: String) -> void:
	_has_draft = false
	var clean: String = text.strip_edges().trim_prefix("$").strip_edges()
	var value: float = clean.to_float() if clean.is_valid_float() else NAN
	var product: Products.Product = _product(_state.find_model(selected_id))
	var problem: String = _state.set_price(value) if product == null else _state.products().set_price(_state, product.type, value)
	price_error.text = problem
	price_error.visible = not problem.is_empty()
	_write_price()
	if problem.is_empty():
		price_chosen.emit()


## The product that this model is on sale as. Null for a chat model, and for a model that is not on sale.
func _product(model: AiModel) -> Products.Product:
	if model == null or model.recipe.type == ModelType.CHAT:
		return null
	var product: Products.Product = _state.products().find(model.recipe.type)
	return product if product != null and product.model_id == model.id else null


func _is_on_sale(model: AiModel) -> bool:
	return model.id == _state.live_model_id or _product(model) != null


func _price() -> float:
	var product: Products.Product = _product(_state.find_model(selected_id))
	return _state.price if product == null else product.price


## A larger model answers fewer users with the same PCs. The player reads it before the release. The count holds
## the users of the contracts and of the API too, because they use the same PCs.
static func room_words(state: GameState, model: AiModel) -> String:
	var bandwidth: float = 0.0
	for machine: Machine in state.machines:
		if machine.job == Machine.Job.SERVE:
			bandwidth += machine.bandwidth_gbs
	var now: int = floori(Market.capacity(bandwidth, state.live_model().work_b()))
	var then: int = floori(Market.capacity(bandwidth, model.work_b()))
	if then >= now:
		return ""
	return " It is larger, so your PCs can serve %s users with it, and not %s." % [UiKit.count(then), UiKit.count(now)]


## What users think of a price, with no number, so that the player looks for a good price.
static func price_words(price: float, fair: float) -> String:
	var share: float = price / fair if fair > 0.0 else INF
	if share < 0.5:
		return "Users find this price very low. They think that something is wrong."
	if Market.is_fair(price, fair):
		return "Users find this price fair."
	if share < 1.0:
		return "Users find this price low. You can ask for more."
	if share <= 2.0:
		return "Users find this price high. Some of them stay away."
	return "Users find this price very high. Most of them stay away."


static func quality_words(quality: float) -> String:
	for limit: int in QUALITY_WORDS:
		if quality < float(limit):
			return QUALITY_WORDS[limit]
	return ""


## The live model comes first, and then the newest model. With no model, the first run shows.
func _select_a_model() -> void:
	var before: int = selected_id
	if run_id != 0 and _find_run() == null:
		# The run ended, so its model is on the list now.
		if _state.find_model(run_id) != null:
			selected_id = run_id
		run_id = 0
	if _state.find_model(selected_id) == null:
		selected_id = _state.live_model_id
		if selected_id == 0 and not _state.models.is_empty():
			selected_id = _state.models[-1].id
	if selected_id == 0 and run_id == 0 and not _runs().is_empty():
		run_id = _runs()[0].model.id
	if selected_id != before and selected_id != 0:
		selected.emit(selected_id)


## The runs of now, and the ones that wait for the night.
func _runs() -> Array[TrainingRun]:
	return _state.runs + _state.shift_plan.waiting_runs(_state)


func _find_run() -> TrainingRun:
	for run: TrainingRun in _runs():
		if run.model.id == run_id:
			return run
	return null


func _on_picked(id: String) -> void:
	if id.begins_with("run/"):
		run_id = id.trim_prefix("run/").to_int()
		refresh()
	else:
		select(id.to_int())
		selected.emit(selected_id)


# ---------------------------------------------------------------- what the screen shows

func _show_empty() -> void:
	var text: String = "You have no model. Go to the rack and start a training run on a PC."
	if _state.machines.is_empty():
		text = "You have no model. Build a PC first, and then train a model on it."
	empty_label.text = text


func _show_list() -> void:
	var rows: Array[OsList.Row] = []
	for run: TrainingRun in _runs():
		rows.append(OsList.Row.make("run/%d" % run.model.id, PackedStringArray([
			run.model.name, "%d percent" % floori(run.progress() * 100.0), ""])))
	# The newest model is at the top.
	for index: int in range(_state.models.size() - 1, -1, -1):
		var model: AiModel = _state.models[index]
		rows.append(OsList.Row.make(str(model.id), PackedStringArray([
			model.name, "On sale" if _is_on_sale(model) else "Not on sale",
			"%d" % roundi(model.quality)])))
	var shown: String = "run/%d" % run_id if run_id != 0 else str(selected_id)
	if _has_same(rows) and list.selected == shown:
		return
	var is_new: bool = list.selected != shown
	list.show_rows(rows)
	list.selected = shown
	if is_new:
		list.select(shown)


func _has_same(rows: Array[OsList.Row]) -> bool:
	if rows.size() != list.rows.size():
		return false
	for index: int in rows.size():
		if rows[index].id != list.rows[index].id or rows[index].cells != list.rows[index].cells:
			return false
	return true


func _show_run(run: TrainingRun) -> void:
	var shift: ShiftPlan.Shift = _state.shift_plan.of_model(run.model.id)
	run_label.text = "%s is in training %s, %d percent. It comes to this screen when the run ends." % [run.model.name,
		"now" if shift == null else "at night in rack %d of the hall" % shift.rack, floori(run.progress() * 100.0)]
	run_button.text = "Show the PC that trains this model" if shift == null else "Show the rack that trains this model"


func _show_model(model: AiModel) -> void:
	var is_live: bool = _is_on_sale(model)
	_name_label.text = model.name
	logo.model = model
	card_editor.show_model(_state, model)
	_sale_label.visible = is_live
	_quality_label.text = "%d of 100" % roundi(model.quality)
	UiKit.tip(_quality_label, _quality_help(model))
	_quality_bar.value = model.quality
	_words_label.text = quality_words(model.quality)
	for score: String in Scores.ALL:
		score_bars[score].value = model.score(score)
		score_labels[score].text = str(roundi(model.score(score)))
	_recipe_label.text = recipe_words(_state, model)
	_show_test(model)
	_size_label.text = "%s billion parameters" % UiKit.number(model.params_b)
	_tokens_label.text = "%s billion tokens" % UiKit.number(model.tokens_b)
	chat_button.text = "Talk to %s" % OsWindow.short(ArtFonts.sans_medium(), model.name, 14, 150.0)
	var problem: String = _state.release_problem(model.id)
	release_button.visible = not is_live
	release_button.disabled = not problem.is_empty()
	release_button.text = "Release %s" % OsWindow.short(ArtFonts.sans_bold(), model.name, 14, 200.0)
	var live: AiModel = _state.live_model() if model.recipe.type == ModelType.CHAT else _state.products().model_of(_state, model.recipe.type)
	var more: String = room_words(_state, model) if problem.is_empty() and live != null and model.recipe.type == ModelType.CHAT else ""
	reason_label.visible = not is_live
	reason_label.text = problem
	if problem.is_empty():
		reason_label.text = "Then users can pay for it each month." if live == null else \
				"It takes the place of %s. Your users stay.%s" % [live.name, more]
	reason_label.theme_type_variation = "DimLabel" if problem.is_empty() else "BadLabel"


## How the quality comes out of the loss, or out of the scores.
static func _quality_help(model: AiModel) -> String:
	if model.recipe.is_usual():
		return "The loss at the end of the training was %.2f.\n100 x (1 - (loss - 1.5) / 2) = %d of 100" % [
			ModelMath.loss(model.params_b, model.tokens_b, model.text_quality), roundi(model.quality)]
	var parts: PackedStringArray = PackedStringArray()
	var weights: Dictionary[String, float] = ModelType.of(model.recipe.type).weights
	for score: String in weights:
		parts.append("%s: %d percent" % [Scores.NAMES[score], roundi(weights[score] * 100.0)])
	return "The scores count like this for the type %s.\n%s" % [ModelType.of(model.recipe.type).name, "\n".join(parts)]


## How the model was made, in two sentences.
static func recipe_words(state: GameState, model: AiModel) -> String:
	var recipe: Recipe = model.recipe
	var start: String = "from zero"
	if recipe.base_id > 0:
		var base: AiModel = state.find_model(recipe.base_id)
		start = "from %s" % (base.name if base != null else "an older model")
	elif not recipe.base_rival.is_empty():
		start = "from the open model of a rival"
		for rival: Rival in state.rivals().list:
			if rival.company.id == recipe.base_rival:
				start = "from the open model of %s" % rival.company.name
	var sources: PackedStringArray = PackedStringArray()
	for id: String in recipe.data:
		sources.append(DataSource.find(id).name)
	var build: String = "" if recipe.design == ModelDesign.PLAIN else ", build: %s" % ModelDesign.NAMES[recipe.design]
	return "Type: %s%s, %s, with %d bits.\nText: %s." % [ModelType.of(recipe.type).name, build, start, recipe.bits, ", ".join(sources)]


func _show_test(model: AiModel) -> void:
	var score: int = Claims.result_of(model)
	var problem: String = _state.claims().test_problem(_state, model.id)
	test_button.visible = problem.is_empty()
	test_label.text = problem
	if problem.is_empty():
		test_label.text = "%s gets %d of 100. The usual model of the market has about %d. A good result makes you famous." % [
			model.name, score, roundi(_state.rivals().usual)]
		if model.recipe.has_test:
			test_label.text += " It knows the questions already, and people may find out."


func _show_market(model: AiModel) -> void:
	var is_live: bool = _is_on_sale(model)
	_market.visible = is_live
	_show_step(model, is_live)
	if not is_live:
		return
	var product: Products.Product = _product(model)
	var all: Products = _state.products()
	var paying: float = _state.paying_users() if product == null else all.paying_users(_state, product)
	var target: float = _state.target_users() if product == null else all.target_users(_state, product)
	var capacity: float = _state.capacity() if product == null else all.capacity(_state, product)
	var line: float = _state.line_users() if product == null else all.line_room(_state, product)
	var price: float = _price()
	users_label.text = UiKit.count(floori(paying))
	UiKit.tip(users_label, "The users move toward the smallest of the three numbers below.\n"
			+ "Up: %s percent of the gap each day. Down: 20 percent of the gap each day." % \
			UiKit.number(5.0 * (1.0 + _state.user_growth()), 2))
	target_label.text = UiKit.count(floori(target))
	UiKit.tip(target_label, "Better models attract more users. A higher price attracts fewer users.")
	capacity_label.text = UiKit.count(floori(capacity))
	var work: float = model.work()
	var more: float = _state.effect("serve_users")
	UiKit.tip(capacity_label, "The sum for all machines that serve this model:\n"
			+ "memory speed in GB/s / (2 x %s billion parameters) x %s" % [
				UiKit.number(model.params_b), Market.SERVE_SHARE]
			+ ("" if work == 1.0 else "\n/ %s, the work for one user of this model" % UiKit.number(work))
			+ ("" if more == 1.0 else "\nx %s for the research, the free plan, and your partner" % UiKit.number(more)))
	line_label.text = UiKit.count(floori(line))
	UiKit.tip(line_label, InternetApp.state_text(_state) + " Each user needs a part of its speed.")
	var limit: String = _state.user_limit() if product == null else \
			("demand" if target <= minf(capacity, line) else ("pcs" if capacity <= line else "line"))
	limit_label.text = LIMITS[limit]
	line_button.visible = limit == "line"
	var income: float = (_state.income_per_hour if product == null else Market.income(paying, price)) * 24.0
	income_label.text = "%s a day" % UiKit.money(income)
	UiKit.tip(income_label, "%s users x %s / 30 days = %s a day" % [
		UiKit.number(paying, 1), UiKit.money(price), UiKit.money(income)])
	if not _has_draft and not _is_typing():
		_write_price()
	var hint: String = price_words(price, _state.fair_price() if product == null else Products.fair_price(model))
	if limit == "line" and _state.internet.is_out():
		hint += " The internet is out, so not all users can reach it."
	elif limit == "line":
		hint += " More users want it than your line carries. A better line helps."
	elif limit == "pcs" and capacity > 0.0:
		hint += " More users want it than your machines can serve."
	elif limit == "demand" and paying < target * 0.9:
		hint += " More users arrive each day."
	price_hint.text = hint


## After a release, a machine must serve the model. This card says how.
func _show_step(model: AiModel, is_live: bool) -> void:
	var best: Machine = null
	var is_served: bool = false
	var can_hold: bool = false
	var problem: String = ""
	# Why a PC that can hold the model has no power, if no PC with power can serve it.
	var dark: String = ""
	var product: Products.Product = _product(model)
	for machine: Machine in _state.machines:
		is_served = is_served or (machine.job == Machine.Job.SERVE if product == null
				else machine.job == Machine.Job.HOST and machine.product == product.type)
		can_hold = can_hold or (
				machine.has_card() and machine.usable_memory_gb() >= _state.serve_memory_gb(model))
		if dark.is_empty() and machine.has_card() and machine.job == Machine.Job.IDLE:
			dark = PowerWords.long(_state, machine)
		if machine.has_card() and machine.job == Machine.Job.IDLE:
			problem = _serve_problem(machine, product)
		if _serve_problem(machine, product).is_empty() and (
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
				UiKit.count(floori(Products.room_on(model, best)))
	elif not dark.is_empty():
		step_label.text = start + dark
	elif can_hold:
		step_label.text = start + "A PC must serve it, but your PCs are busy with training. " \
				+ "Wait until a run ends, or build one more PC."
	elif not problem.is_empty():
		step_label.text = start + problem
	else:
		step_label.text = start + "A PC with a graphics card must serve it. Build one first."


func _serve_problem(machine: Machine, product: Products.Product) -> String:
	return _state.serve_problem(machine.id) if product == null else _state.products().host_problem(_state, machine.id, product.type)


func _is_typing() -> bool:
	return price_field.is_inside_tree() and price_field.is_editing()


func _write_price() -> void:
	var text: String = "%.2f" % _price()
	if price_field.text != text:
		price_field.text = text


## A click next to the field takes the new price. But if the window went away, the player did
## not finish: then the text stays, and the price does not change.
func _on_price_left() -> void:
	if price_field.text == "%.2f" % _price():
		return
	if price_field.is_visible_in_tree():
		enter_price(price_field.text)
		return
	_has_draft = true
	price_error.text = PRICE_NOTE
	price_error.visible = true


func _step_price(change: float) -> void:
	enter_price(str(clampf(_price() + change, GameState.PRICE_MIN, GameState.PRICE_MAX)))


# ---------------------------------------------------------------- the controls

func _make_model() -> Control:
	var body: VBoxContainer = UiKit.column(6)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head: HBoxContainer = UiKit.row()
	body.add_child(head)
	logo = ModelLogo.new(30.0)
	head.add_child(logo)
	_name_label = UiKit.label("", "HeadLabel")
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_name_label)
	_sale_label = UiKit.label("On sale", "CapsLabel")
	head.add_child(_sale_label)
	var labels: Array[Label] = _add_values(body, ["Quality", "Size", "Training text"])
	_quality_label = labels[0]
	_size_label = labels[1]
	_tokens_label = labels[2]
	_quality_bar = ProgressBar.new()
	_quality_bar.show_percentage = false
	_quality_bar.custom_minimum_size.y = 16.0
	body.add_child(_quality_bar)
	_words_label = UiKit.paragraph("", "DimLabel")
	body.add_child(_words_label)
	# The price is a control of each day, so it is on the page with no scrolling.
	reason_label = UiKit.paragraph("", "DimLabel")
	body.add_child(reason_label)
	release_button = UiKit.button("", "", "PrimaryButton")
	release_button.pressed.connect(func() -> void: _state.release(selected_id))
	body.add_child(release_button)
	body.add_child(_make_step())
	body.add_child(_make_market())
	body.add_child(HSeparator.new())
	chat_button = UiKit.button("")
	chat_button.pressed.connect(func() -> void: go_wanted.emit("computer/chat/%d" % selected_id))
	body.add_child(chat_button)
	card_button = UiKit.button("Change the logo and the personality")
	card_button.pressed.connect(func() -> void:
		card_editor.visible = not card_editor.visible)
	body.add_child(card_button)
	card_editor = CardEditor.new()
	card_editor.visible = false
	body.add_child(card_editor)
	body.add_child(_make_scores())
	_recipe_label = UiKit.paragraph("", "DimLabel")
	body.add_child(_recipe_label)
	test_button = UiKit.button("Show the result of the public test")
	test_button.pressed.connect(func() -> void: _state.claims().publish_test(_state, selected_id))
	body.add_child(test_button)
	test_label = UiKit.paragraph("", "DimLabel")
	body.add_child(test_label)
	var scroll: ScrollContainer = UiKit.scroll(body)
	scroll.theme_type_variation = "PlainScroll"
	return scroll


func _add_values(parent: Container, names: Array[String]) -> Array[Label]:
	var labels: Array[Label] = []
	for name: String in names:
		var line: HBoxContainer = UiKit.row()
		line.add_child(UiKit.label(name))
		line.add_child(UiKit.spring())
		var value: Label = UiKit.label("", "NumberLabel")
		line.add_child(value)
		labels.append(value)
		parent.add_child(line)
	return labels


## One line for each score: its name, a bar, and the number.
func _make_scores() -> Control:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 3)
	for score: String in Scores.ALL:
		grid.add_child(UiKit.label(Scores.NAMES[score]))
		var bar: ProgressBar = ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size.y = 12.0
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(bar)
		var value: Label = UiKit.label("", "NumberLabel")
		value.custom_minimum_size.x = 26.0
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(value)
		score_bars[score] = bar
		score_labels[score] = value
	return grid


func _make_step() -> Control:
	step_card = UiKit.panel("Well")
	var body: VBoxContainer = UiKit.column(6)
	step_card.add_child(body)
	step_label = UiKit.paragraph("")
	body.add_child(step_label)
	serve_button = UiKit.button("", "", "PrimaryButton")
	serve_button.pressed.connect(func() -> void:
		var product: Products.Product = _product(_state.find_model(selected_id))
		if product == null:
			_state.serve(_step_machine)
		else:
			_state.products().host(_state, _step_machine, product.type))
	body.add_child(serve_button)
	_step_room_button = UiKit.button("Go to the rack")
	_step_room_button.pressed.connect(func() -> void: go_wanted.emit("rack"))
	body.add_child(_step_room_button)
	return step_card


func _make_market() -> Control:
	var body: VBoxContainer = UiKit.column(4)
	_market = body
	body.add_child(HSeparator.new())
	var labels: Array[Label] = _add_values(body, [
		"Users who pay now", "Users who want it at this price", "Users that your PCs can serve",
		"Users that your line carries", "The limit now", "Income"])
	users_label = labels[0]
	target_label = labels[1]
	capacity_label = labels[2]
	line_label = labels[3]
	limit_label = labels[4]
	limit_label.theme_type_variation = ""
	income_label = labels[5]
	line_button = UiKit.button("Show the internet lines")
	line_button.pressed.connect(func() -> void: go_wanted.emit("computer/internet"))
	body.add_child(line_button)
	body.add_child(HSeparator.new())
	var price: HBoxContainer = UiKit.row(4)
	body.add_child(price)
	price.add_child(UiKit.label("Dollars each month"))
	price.add_child(UiKit.spring())
	price.add_child(_make_step_button("-", "One dollar less", -PRICE_STEP))
	price_field = LineEdit.new()
	price_field.custom_minimum_size.x = 84.0
	price_field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_field.max_length = 10
	price_field.add_theme_font_override("font", ArtFonts.typed_bold())
	price_field.tooltip_text = "The price in dollars that each user pays for one month"
	price_field.text_submitted.connect(enter_price)
	price_field.focus_exited.connect(_on_price_left)
	price.add_child(price_field)
	price.add_child(_make_step_button("+", "One dollar more", PRICE_STEP))
	price_error = UiKit.paragraph("", "BadLabel")
	price_error.visible = false
	body.add_child(price_error)
	price_hint = UiKit.paragraph("", "DimLabel")
	body.add_child(price_hint)
	return _market


func _make_step_button(text: String, tip: String, change: float) -> Button:
	var made: Button = UiKit.button(text)
	made.custom_minimum_size.x = 30.0
	made.tooltip_text = tip
	made.pressed.connect(_step_price.bind(change))
	return made


func _make_run() -> Control:
	var body: VBoxContainer = UiKit.column(10)
	run_label = UiKit.paragraph("")
	body.add_child(run_label)
	run_button = UiKit.button("Show the PC that trains this model")
	run_button.pressed.connect(func() -> void:
		var run: TrainingRun = _find_run()
		if run != null:
			var shift: ShiftPlan.Shift = _state.shift_plan.of_model(run.model.id)
			go_wanted.emit("hall/hall_%d" % shift.rack if shift != null else PowerWords.path(_state.find_machine(run.machine_id))))
	body.add_child(run_button)
	return body


func _make_empty() -> Control:
	var center: CenterContainer = CenterContainer.new()
	var body: VBoxContainer = UiKit.column(12)
	body.custom_minimum_size.x = 420.0
	center.add_child(body)
	var head: Label = UiKit.label("No model yet", "HeadLabel")
	empty_label = UiKit.paragraph("")
	for label: Label in [head, empty_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(label)
	var button: Button = UiKit.button("Go to the rack")
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func() -> void: go_wanted.emit("rack"))
	body.add_child(button)
	return center
