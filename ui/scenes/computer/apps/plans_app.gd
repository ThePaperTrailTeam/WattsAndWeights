class_name PlansApp
extends OsApp
## The server plans of the hall. The player reads what one copy costs, draws, and earns, orders copies, and
## lets all of them work. The program is on the computer only for a company with a hall.

## The player ordered copies.
signal ordered

## The first number of copies on the order.
const FIRST_COUNT: int = 4

var list: OsList
var name_field: LineEdit
var rename_button: Button
var delete_button: Button
var price_label: Label
var power_label: Label
var memory_label: Label
var rent_label: Label
var serve_label: Label
var api_label: Label
## What limits the server, and why there is no number for its users.
var weak_label: Label
var less_button: Button
var more_button: Button
var count_label: Label
var order_button: Button
## The racks, the hall, and the day after the order.
var after_label: Label
var warning_label: Label
var reason_label: Label
var serve_button: Button
var stop_button: Button

## The number of copies on the order.
var count: int = FIRST_COUNT

var _state: GameState
var _key: String = ""
## The plan whose name is in the field.
var _named: int = 0
## All that needs a plan.
var _page: VBoxContainer


func _init() -> void:
	app_id = "plans"
	title = "Server plans"
	first_size = Vector2(640.0, 596.0)
	smallest = Vector2(600.0, 576.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	list = OsList.new()
	list.columns = [
		OsList.Column.make("Plan", 140.0, 1.0), OsList.Column.make("One copy", 112.0, 0.0, true),
		OsList.Column.make("Watts", 80.0, 0.0, true), OsList.Column.make("In the hall", 92.0, 0.0, true),
		OsList.Column.make("Work", 130.0, 0.0)]
	list.custom_minimum_size.y = OsList.EDGE * 2.0 + OsList.HEAD + OsList.LINE * 4.0
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.empty_text = "No plan yet. Save a server as a plan at the workbench or at its rack."
	list.picked.connect(func(_id: String) -> void: _show_plan())
	body.add_child(list)
	_page = UiKit.column(6)
	body.add_child(_page)
	_add_names()
	_add_facts()
	_add_order()
	var work: HBoxContainer = UiKit.row(6)
	_page.add_child(work)
	serve_button = _button(work, "", _on_serve)
	stop_button = _button(work, "Stop all copies", _on_stop)


func _add_names() -> void:
	var line: HBoxContainer = UiKit.row(6)
	_page.add_child(line)
	line.add_child(UiKit.label("Name"))
	name_field = LineEdit.new()
	name_field.max_length = ServerPlan.NAME_LENGTH
	name_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_field.text_changed.connect(func(_text: String) -> void: _show_name())
	name_field.text_submitted.connect(func(_text: String) -> void: _on_rename())
	line.add_child(name_field)
	rename_button = _button(line, "Rename", _on_rename)
	delete_button = _button(line, "Delete...", _ask_to_delete)


func _add_facts() -> void:
	var panel: PanelContainer = UiKit.panel()
	_page.add_child(panel)
	var values: VBoxContainer = UiKit.column(3)
	panel.add_child(values)
	price_label = _value(values, "One copy, with the builder")
	power_label = _value(values, "Power at work")
	memory_label = _value(values, "Memory of the cards")
	rent_label = _value(values, "Rented out, a day")
	serve_label = _value(values, "With users, a day")
	api_label = _value(values, "With the API, a day")
	weak_label = UiKit.paragraph("", "DimLabel")
	values.add_child(weak_label)


func _add_order() -> void:
	var panel: PanelContainer = UiKit.panel()
	_page.add_child(panel)
	var body: VBoxContainer = UiKit.column(4)
	panel.add_child(body)
	var line: HBoxContainer = UiKit.row(6)
	body.add_child(line)
	less_button = _button(line, "-", func() -> void: set_count(count - 1))
	count_label = UiKit.label("", "NumberLabel")
	count_label.custom_minimum_size.x = 28.0
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_child(count_label)
	more_button = _button(line, "+", func() -> void: set_count(count + 1))
	for key: Button in [less_button, more_button]:
		key.custom_minimum_size.x = 30.0
	order_button = UiKit.button("", "", "PrimaryButton")
	order_button.pressed.connect(_on_order)
	order_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(order_button)
	after_label = UiKit.paragraph("")
	body.add_child(after_label)
	warning_label = UiKit.paragraph("", "BadLabel")
	body.add_child(warning_label)
	reason_label = UiKit.paragraph("", "BadLabel")
	body.add_child(reason_label)


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	_named = 0
	count = FIRST_COUNT
	list.selected = ""
	refresh()


func refresh() -> void:
	var rows: Array[OsList.Row] = []
	for plan: ServerPlan in _state.plan_book.plans:
		rows.append(_row(plan))
	# The values of the page change with the clock, the money, and the hall.
	var key: String = "%d %d %d %d" % [_state.hour, floori(_state.cash), roundi(_state.power_watts(Site.HALL)), _state.plan_book.waiting()]
	for row: OsList.Row in rows:
		key += "|" + " ".join(row.cells)
	if key == _key:
		return
	_key = key
	list.show_rows(rows)
	if list.index_of(list.selected) < 0:
		list.selected = ""
		if not rows.is_empty():
			list.select(rows[0].id)
	_show_plan()


## Shows the plan with this number, or the one of now.
func open(topic: String) -> void:
	if _state != null and _state.plan_book.find(topic.to_int()) != null:
		refresh()
		list.select(topic)
		_show_plan()
	if is_inside_tree() and list.is_visible_in_tree():
		list.grab_focus()


func is_at(topic: String) -> bool:
	return topic.is_empty() or topic == list.selected


## Changes the number of copies on the order.
func set_count(value: int) -> void:
	count = clampi(value, 1, SiteKind.HALL_RACKS * SiteKind.HALL_RACK_PLACES)
	_show_order()


func _plan() -> ServerPlan:
	return _state.plan_book.find(list.selected.to_int())


func _row(plan: ServerPlan) -> OsList.Row:
	var sample: Machine = _state.sample_of(plan)
	var copies: Array[Machine] = _state.copies_of(plan)
	var coming: int = _state.plan_book.waiting_of(plan)
	return OsList.Row.make(str(plan.id), PackedStringArray([
		plan.name, UiKit.money(PlanBook.copy_price(sample.build)), "%s W" % UiKit.count(roundi(sample.load_watts)),
		str(copies.size()) + ("" if coming == 0 else " + %d" % coming), _work_text(copies, coming)]))


static func _work_text(copies: Array[Machine], coming: int) -> String:
	if copies.is_empty():
		return "On the way" if coming > 0 else ""
	var names: Dictionary[Machine.Job, String] = {
		Machine.Job.SERVE: "serve", Machine.Job.HOST: "special", Machine.Job.TRAIN: "train", Machine.Job.RENT: "rented", Machine.Job.IDLE: "free"}
	var words: PackedStringArray = PackedStringArray()
	for job: Machine.Job in names:
		var found: int = copies.filter(func(machine: Machine) -> bool: return machine.job == job).size()
		if found > 0:
			words.append("%d %s" % [found, names[job]])
	return ", ".join(words)


func _show_plan() -> void:
	var plan: ServerPlan = _plan()
	_page.visible = plan != null
	if plan == null:
		return
	if _named != plan.id:
		_named = plan.id
		name_field.text = plan.name
	_show_name()
	var facts: PlanFacts = PlanFacts.of(_state, plan)
	price_label.text = UiKit.money(facts.price)
	UiKit.tip(price_label, "The parts cost %s today. The builder gets %s." % [
		UiKit.money(facts.price - PlanBook.BUILD_FEE), UiKit.money(PlanBook.BUILD_FEE)])
	power_label.text = "%s W" % UiKit.count(roundi(facts.watts))
	memory_label.text = "%s GB" % UiKit.count(roundi(facts.memory_gb))
	rent_label.text = UiKit.money(facts.rent_day)
	UiKit.tip(rent_label, "A company rents it for the full day, in the hall as it is now. The electricity is paid.")
	serve_label.text = "No number" if not facts.serve_note.is_empty() \
			else "%s with %s users" % [UiKit.money(facts.serve_day), UiKit.count(floori(facts.serve_users))]
	var model: AiModel = _state.live_model()
	UiKit.tip(serve_label, facts.serve_note if model == null or not facts.serve_note.is_empty()
			else "One more server for %s at %s a month. It assumes that all these users come. This takes some weeks." % [
				model.name, UiKit.money(_state.price)])
	api_label.text = "No number" if not facts.api_note.is_empty() else UiKit.money(facts.api_day)
	UiKit.tip(api_label, facts.api_note if not facts.api_note.is_empty()
			else "One more server for the requests that get no answer now. The electricity is paid.")
	weak_label.text = "Weak point: %s" % (" ".join(facts.weak_points) if not facts.weak_points.is_empty() else "none.")
	if not facts.serve_note.is_empty():
		weak_label.text += "\nUsers: %s" % facts.serve_note
	_show_order()
	_show_work(plan)


func _show_name() -> void:
	var plan: ServerPlan = _plan()
	var is_new: bool = plan != null and ServerPlan.clean(name_field.text) != plan.name
	var problem: String = "" if not is_new else _state.plan_book.name_problem(name_field.text, plan)
	rename_button.disabled = not is_new or not problem.is_empty()
	rename_button.tooltip_text = problem


func _show_order() -> void:
	var plan: ServerPlan = _plan()
	if plan == null:
		return
	var after: PlanFacts.Outlook = PlanFacts.outlook(_state, plan, count)
	var problem: String = _state.order_copies_problem(plan.id, count)
	count_label.text = str(count)
	less_button.disabled = count <= 1
	more_button.disabled = count >= SiteKind.HALL_RACKS * SiteKind.HALL_RACK_PLACES
	order_button.text = "Order %s for %s" % ["1 copy" if count == 1 else "%d copies" % count, UiKit.money(after.price)]
	order_button.disabled = not problem.is_empty()
	reason_label.text = problem
	reason_label.visible = not problem.is_empty()
	warning_label.text = " ".join(after.warnings)
	warning_label.visible = problem.is_empty() and not after.warnings.is_empty()
	after_label.visible = problem.is_empty()
	var racks: PackedStringArray = PackedStringArray()
	for index: int in after.racks.size():
		racks.append("%d: %s W" % [after.racks[index], UiKit.count(roundi(after.rack_watts[index]))])
	after_label.text = "They come on day %d at %02d:00. When all servers work, the hall draws %s of %s W. Racks, each up to %s W: %s." % [
		after.hour / 24 + 1, after.hour % 24, UiKit.count(roundi(after.hall_watts)), UiKit.count(roundi(after.hall_limit_w)),
		UiKit.count(roundi(after.rack_limit_w)), ", ".join(racks)]


func _show_work(plan: ServerPlan) -> void:
	var model: AiModel = _state.live_model()
	serve_button.text = "Let all free copies serve %s" % ("a model" if model == null else model.name)
	var problem: String = _state.serve_copies_problem(plan.id)
	serve_button.disabled = not problem.is_empty()
	serve_button.tooltip_text = problem
	problem = _state.stop_copies_problem(plan.id)
	stop_button.disabled = not problem.is_empty()
	stop_button.tooltip_text = problem if not problem.is_empty() else "The copies that train, or that somebody rents, go on."


func _on_rename() -> void:
	if name_field.has_focus():
		name_field.release_focus()
	if _plan() != null and _state.rename_plan(_plan().id, name_field.text).is_empty():
		_named = 0
		_show_again()


func _ask_to_delete() -> void:
	var plan: ServerPlan = _plan()
	if plan == null:
		return
	ask(title, "Delete the plan %s? Its servers stay, and copies on the way still come." % plan.name,
			["Delete", "Cancel"], func(index: int) -> void:
				if index == 0 and _state.delete_plan(plan.id).is_empty():
					_show_again())


func _on_order() -> void:
	if _plan() != null and _state.order_copies(_plan().id, count).is_empty():
		_show_again()
		ordered.emit()


func _on_serve() -> void:
	if _plan() != null and _state.serve_copies(_plan().id).is_empty():
		_show_again()


func _on_stop() -> void:
	if _plan() != null and _state.stop_copies(_plan().id).is_empty():
		_show_again()


func _show_again() -> void:
	_key = ""
	refresh()
	changed.emit()


func _button(parent: Container, text: String, action: Callable) -> Button:
	var made: Button = UiKit.button(text)
	made.pressed.connect(action)
	parent.add_child(made)
	return made


func _value(parent: Container, text: String) -> Label:
	var line: HBoxContainer = UiKit.row()
	line.add_child(UiKit.label(text))
	line.add_child(UiKit.spring())
	var value: Label = UiKit.label("", "NumberLabel")
	line.add_child(value)
	parent.add_child(line)
	return value
