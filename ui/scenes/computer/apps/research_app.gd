class_name ResearchApp
extends OsApp
## The research of the company: a board with five branches of five steps. The player selects a step, and the points of
## the researcher and of each better model go into it. The program is on the computer after the move to the office.
## A topic is the id of a step.

const COLUMN: float = 126.0
const LINE: float = 42.0
## What each effect means, for a factor above 1.0 and for one below it.
const WORDS: Dictionary[String, String] = {
	"train_speed": "speed of a run", "serve_users": "users for each PC", "user_growth": "new users",
	"users_wanted": "users who want the model", "fair_price": "fair price", "contract_pay": "pay of contracts",
	"power_price": "bill for electricity", "api_demand": "customers of the API", "data_quality": "quality of the text",
	"quality": "quality of new models", "train_memory": "memory for a run", "serve_memory": "memory to serve a model",
	"heat": "heat in the rooms", "network": "speed of the network", "case_risk": "risk of a case about text",
	"fault_rate": "dead parts",
	"part_price": "prices of parts", "card_price": "prices of graphics cards", "memory_price": "prices of memory and drives",
	"attack_risk": "risk of an attack",
}
## What a rule opens.
const OPENED: Dictionary[String, String] = {
	"copies": "Text that a model wrote loses less with each copy.",
	"red_team": "Each new model gets more points for safety.",
	"experts": "The training paper has the build 'Experts'.",
	"tuning": "The second fine-tune of a model, and each later one, does more.",
	"thinking": "The training paper has the build 'Thinking'.",
}

var points_label: Label
var bar: ProgressBar
var name_label: Label
var about_label: Label
var effect_label: Label
var reason_label: Label
var start_button: Button
## The key of each step on the board, by its id.
var steps: Dictionary[String, Button] = {}
var selected: String = ""

var _state: GameState
var _key: String = ""


func _init() -> void:
	app_id = "research"
	title = "Research"
	first_size = Vector2(690.0, 540.0)
	smallest = Vector2(680.0, 500.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	var top: PanelContainer = UiKit.panel()
	body.add_child(top)
	var now: VBoxContainer = UiKit.column(4)
	top.add_child(now)
	points_label = UiKit.paragraph("")
	now.add_child(points_label)
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 14.0
	now.add_child(bar)
	body.add_child(_make_board())
	var page: PanelContainer = UiKit.panel()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(page)
	var line: HBoxContainer = UiKit.row()
	page.add_child(line)
	var side_body: VBoxContainer = UiKit.column(4)
	side_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(side_body)
	name_label = UiKit.paragraph("", "HeadLabel")
	about_label = UiKit.paragraph("")
	effect_label = UiKit.paragraph("")
	reason_label = UiKit.paragraph("", "DimLabel")
	for each: Label in [name_label, about_label, effect_label, reason_label]:
		side_body.add_child(each)
	start_button = UiKit.button("Start", "", "PrimaryButton")
	start_button.size_flags_vertical = Control.SIZE_SHRINK_END
	start_button.pressed.connect(_on_started)
	line.add_child(start_button)


## One column for each branch, with its first step at the top.
func _make_board() -> Control:
	var board: HBoxContainer = UiKit.row(6)
	for branch: String in ResearchBook.BRANCHES:
		var column: VBoxContainer = UiKit.column(4)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		board.add_child(column)
		var head: Label = UiKit.label(ResearchBook.BRANCHES[branch][0], "HeadLabel", ResearchBook.BRANCHES[branch][1])
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(head)
		for step: ResearchBook.Step in ResearchBook.standard().of_branch(branch):
			var key: Button = UiKit.button("")
			key.toggle_mode = true
			key.clip_text = true
			key.custom_minimum_size = Vector2(COLUMN, LINE)
			key.add_theme_font_size_override("font_size", 12)
			key.pressed.connect(_select.bind(step.id))
			column.add_child(key)
			steps[step.id] = key
	return board


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	selected = _first()
	refresh()


## The step in work, or the first one that can start.
func _first() -> String:
	if not _state.lab().topic.is_empty():
		return _state.lab().topic
	for step: ResearchBook.Step in _state.lab().book.all():
		if _state.lab().topic_problem(_state, step.id).is_empty():
			return step.id
	return _state.lab().book.all()[0].id


func refresh() -> void:
	var lab: Lab = _state.lab()
	var key: String = "%.2f %s %d %s %s %s" % [
			lab.points, lab.topic, lab.done.size(), selected, _state.has_office(), _state.has_hall()]
	if key == _key:
		return
	_key = key
	var now: ResearchBook.Step = lab.book.find(lab.topic)
	var rate: float = _rate()
	if now == null:
		points_label.text = "You have %s, and no research is in work. Select a step." % _points(lab.points)
		bar.max_value = 1.0
		bar.value = 0.0
	else:
		points_label.text = "%s: %.1f of %s." % [now.name, minf(lab.points, now.cost), _points(now.cost)]
		if rate > 0.0:
			points_label.text += " It is ready in about %s." % _days(ceili(maxf(now.cost - lab.points, 0.0) / rate))
		bar.max_value = now.cost
		bar.value = lab.points
	points_label.text += " The researcher brings %.1f points a day." % rate if rate > 0.0 \
			else " Without a researcher, only a model that is better than all before it brings points."
	for id: String in steps:
		_show_step(id)
	_show_page()


func open(topic: String) -> void:
	if steps.has(topic):
		_select(topic)


func is_at(topic: String) -> bool:
	return topic.is_empty() or topic == selected


## The points wait for a step.
func badge() -> int:
	return 1 if _state != null and _state.has_office() and _state.lab().is_waiting(_state) else 0


func _select(id: String) -> void:
	selected = id
	_key = ""
	refresh()


func _show_step(id: String) -> void:
	var lab: Lab = _state.lab()
	var step: ResearchBook.Step = lab.book.find(id)
	var word: String = _points(step.cost)
	if lab.done.has(id):
		word = "Ready"
	elif lab.topic == id:
		word = "In work"
	var key: Button = steps[id]
	key.text = "%s\n%s" % [step.name, word]
	key.set_pressed_no_signal(id == selected)
	key.modulate.a = 1.0 if lab.done.has(id) or lab.topic_problem(_state, id).is_empty() else 0.55


func _show_page() -> void:
	var lab: Lab = _state.lab()
	var step: ResearchBook.Step = lab.book.find(selected)
	name_label.text = "%s, %s" % [step.name, _points(step.cost)]
	about_label.text = step.about
	effect_label.text = effects_text(step)
	var problem: String = lab.topic_problem(_state, selected)
	var is_now: bool = lab.topic == selected
	reason_label.text = "This step is in work." if is_now else problem
	reason_label.visible = not reason_label.text.is_empty() and not lab.done.has(selected)
	start_button.visible = not lab.done.has(selected)
	start_button.disabled = is_now or not problem.is_empty()


## What a step does, for the player.
static func effects_text(step: ResearchBook.Step) -> String:
	var text: String = words_of(step.effects)
	if not text.is_empty():
		text = text.left(1).to_upper() + text.substr(1) + "."
	if not step.opens.is_empty():
		text = ("%s %s" % [OPENED[step.opens], text]).strip_edges()
	return text


## Each effect with its change in percent.
static func words_of(effects: Dictionary[String, float]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for name: String in effects:
		parts.append("%s %+d %%" % [WORDS[name], roundi((effects[name] - 1.0) * 100.0)])
	return ", ".join(parts)


## The points of one day.
func _rate() -> float:
	var one: Staff.Person = _state.person(Staff.RESEARCHER)
	return 0.0 if one == null else Crew.POINTS * one.work()


static func _points(count: float) -> String:
	return "1 point" if is_equal_approx(count, 1.0) else "%s points" % String.num(count, 1).trim_suffix(".0")


static func _days(count: int) -> String:
	return "a day" if count <= 1 else "%d days" % count


func _on_started() -> void:
	if _state.lab().start(_state, selected).is_empty():
		changed.emit()
	_key = ""
	refresh()
