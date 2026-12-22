class_name MachinePanel
extends PanelContainer
## One machine: what it is, what it does now, and all that the player can do with it.

signal close_pressed
signal models_wanted
## A short text that the player must see.
signal told(text: String)

var machine_id: int = 0

var title_label: Label
var form: TrainForm
var chart: LossChart
var run_card: Control
var serve_card: Control
var progress_label: Label
var left_label: Label
var stop_button: Button
var serve_button: Button
var apart_button: Button
var sell_button: Button
var ask: AskBox
var close_button: Button

var _state: GameState
var _status_icon: Icon
var _status_label: Label
var _facts: Dictionary[String, Label] = {}
var _note_label: Label
var _train_card: Control
var _run_title: Label
var _loss_label: Label
var _progress_bar: ProgressBar
var _serve_title: Label
var _serve_text: Label
var _serve_values: VBoxContainer
var _users_label: Label
var _capacity_label: Label
var _models_button: Button
var _parts: VBoxContainer
var _scroll: ScrollContainer
## The job that the panel showed last. After a change, the form gets new values.
var _shown_job: int = -1


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var body: VBoxContainer = UiKit.column(Palette.S12)
	add_child(body)
	var head: HBoxContainer = UiKit.row()
	body.add_child(head)
	head.add_child(UiKit.icon("pc", 22, Palette.AMBER))
	title_label = UiKit.label("", "HeadLabel")
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_label)
	_status_icon = UiKit.icon("pause", 16, Palette.TEXT_DIM)
	head.add_child(_status_icon)
	_status_label = UiKit.label("")
	head.add_child(_status_label)
	close_button = UiKit.button("", "close", "FlatButton")
	close_button.tooltip_text = "Close (Esc)"
	close_button.pressed.connect(func() -> void: close_pressed.emit())
	head.add_child(close_button)

	var list: VBoxContainer = UiKit.column(Palette.S12)
	_scroll = UiKit.scroll(list)
	body.add_child(_scroll)
	list.add_child(_make_facts())
	_note_label = UiKit.paragraph("")
	UiKit.tint(_note_label, Palette.WARN)
	list.add_child(_note_label)
	_make_serve(list)
	_make_run(list)
	_make_train(list)
	list.add_child(_make_parts())
	body.add_child(_make_actions())


func bind(state: GameState) -> void:
	_state = state
	machine_id = 0


func show_machine(id: int) -> void:
	machine_id = id
	_shown_job = -1
	ask.close()
	_scroll.scroll_vertical = 0
	var machine: Machine = _state.find_machine(id)
	if machine == null:
		return
	title_label.text = machine.name
	_show_facts(machine)
	_show_parts(machine)
	refresh()


## Shows the job again. The owner closes this panel if the machine is gone.
func refresh() -> void:
	var machine: Machine = _state.find_machine(machine_id)
	if machine == null:
		return
	var run: TrainingRun = _state.find_run(machine_id)
	var line: Dictionary = RoomView.job_line(machine, run, _state.breaker_on)
	_status_icon.kind = line["icon"]
	_status_icon.color = line["color"]
	_status_label.text = line["text"]
	UiKit.tint(_status_label, line["color"])
	_facts["Power"].text = "%d W" % roundi(machine.watts())
	UiKit.tip(_facts["Power"], "Now: %d W\nAt work: %d W\nWith no job: %d percent of this\nThe power supply gives %d W." % [
		roundi(machine.watts()), roundi(machine.load_watts), roundi(Machine.IDLE_SHARE * 100.0),
		roundi(machine.supply_watts)])
	_show_note(machine)
	var is_idle: bool = machine.job == Machine.Job.IDLE
	if is_idle and _shown_job != Machine.Job.IDLE and machine.has_card():
		form.show_machine(_state, machine_id)
	if int(machine.job) != _shown_job:
		ask.close()
	_shown_job = machine.job
	_train_card.visible = is_idle and machine.has_card()
	run_card.visible = run != null
	serve_card.visible = machine.has_card() and run == null and not _state.models.is_empty()
	if _train_card.visible:
		form.refresh()
	if run != null:
		_show_run(machine, run)
	if serve_card.visible:
		_show_serve(machine)
	stop_button.visible = not is_idle
	stop_button.text = "Stop training" if run != null else "Stop serving"
	var busy: String = "" if is_idle else "Stop the job of this PC first."
	apart_button.disabled = not is_idle
	apart_button.tooltip_text = busy if not is_idle else \
			"Move all parts back to your parts. You lose no money."
	sell_button.disabled = not is_idle
	sell_button.text = "Sell %s" % UiKit.money(_sale(machine))
	sell_button.tooltip_text = busy if not is_idle else "%d percent of %s = %s" % [
		roundi(GameState.SELL_SHARE * 100.0), UiKit.money(machine.build.price()),
		UiKit.money(_sale(machine))]


## What the panel says about serving.
func serve_text() -> String:
	return _serve_text.text


func _sale(machine: Machine) -> float:
	return machine.build.price() * GameState.SELL_SHARE


## Why the machine cannot work now, if there is a reason.
func _show_note(machine: Machine) -> void:
	var text: String = ""
	if not _state.breaker_on:
		text = "The breaker is off. Click the panel on the left wall of the garage to reset it."
	elif not machine.has_card():
		text = "This PC has no graphics card, so it cannot train or serve a model. " \
				+ "Take it apart, add a card, and build it again."
	elif not machine.is_on:
		text = "This PC turned off, because its power supply is too small. " \
				+ "Take it apart and use a stronger power supply."
	_note_label.text = text
	_note_label.visible = not text.is_empty()


func _show_run(machine: Machine, run: TrainingRun) -> void:
	_run_title.text = "Training %s" % run.model.name
	chart.show_run(run)
	_loss_label.text = "%.2f" % run.loss()
	UiKit.tip(_loss_label, "The error of the model. Lower is better. It starts at %d." % \
			roundi(ModelMath.START_LOSS))
	progress_label.text = "%d percent" % floori(run.progress() * 100.0)
	UiKit.tip(progress_label, "%d of %d hours of work = %d percent" % [
		roundi(run.done_hours), roundi(run.total_hours), floori(run.progress() * 100.0)])
	_progress_bar.value = run.progress() * 100.0
	var speed: float = RoomPower.speed_factor(machine.temperature(_state.temperature()))
	var hours: float = (run.total_hours - run.done_hours) / speed
	left_label.text = "%s, or %s at 1x" % [UiKit.game_time(hours), UiKit.real_time(hours)]
	UiKit.tip(left_label, "%d hours of work / %d percent speed of the cards = %s\nAt 10x you wait %s." % [
		roundi(run.total_hours - run.done_hours), roundi(speed * 100.0), UiKit.game_time(hours),
		UiKit.real_time(hours, 10.0)])


func _show_serve(machine: Machine) -> void:
	var model: AiModel = _state.live_model()
	var is_serving: bool = machine.job == Machine.Job.SERVE
	_serve_values.visible = is_serving
	serve_button.visible = not is_serving and model != null
	_models_button.visible = model == null or is_serving
	if model == null:
		_serve_title.text = "Serve a model"
		_serve_text.text = "Release a model on the Models screen. Then this PC can serve it."
		return
	var room: float = Market.capacity(machine.bandwidth_gbs, model.params_b)
	var help: String = "%s GB/s of card memory / (2 x %s billion parameters) x 0.5 = %s users" % [
		UiKit.number(machine.bandwidth_gbs), UiKit.number(model.params_b),
		UiKit.count(floori(room))]
	if is_serving:
		_serve_title.text = "Serving %s" % model.name
		_serve_text.text = "Your users talk to %s on this PC, and they pay for it." % model.name
		_users_label.text = UiKit.count(floori(_state.paying_users()))
		UiKit.tip(_users_label, "All users who pay now, on all of your machines.")
		_capacity_label.text = "%s users" % UiKit.count(floori(room))
		UiKit.tip(_capacity_label, help)
		return
	_serve_title.text = "Serve %s" % model.name
	var problem: String = _state.serve_problem(machine_id)
	_serve_text.text = problem if not problem.is_empty() else \
			"This PC can serve %s users. While it serves, it cannot train." % UiKit.count(floori(room))
	var is_enough: bool = _state.capacity() >= _state.target_users()
	if problem.is_empty() and is_enough:
		_serve_text.text = "Your PCs already serve all users who want %s. A better model brings more users." % \
				model.name
	serve_button.theme_type_variation = "" if is_enough else "PrimaryButton"
	serve_button.disabled = not problem.is_empty()
	serve_button.tooltip_text = problem if not problem.is_empty() else help


func _show_facts(machine: Machine) -> void:
	_facts["Speed"].text = "%s TFLOPS" % UiKit.number(machine.speed_tflops)
	UiKit.tip(_facts["Speed"], "The speed of all cards in training.")
	_facts["Memory"].text = "%s GB" % UiKit.number(machine.memory_gb)
	UiKit.tip(_facts["Memory"], "The memory of all cards. It limits the size of a model.")
	_facts["Largest model"].text = PartFacts.model_text(machine.memory_gb).replace(" billion", " B")
	UiKit.tip(_facts["Largest model"], PartFacts.model_help(machine.memory_gb))


func _show_parts(machine: Machine) -> void:
	UiKit.clear(_parts)
	for part: Part in machine.build.all_parts():
		var line: HBoxContainer = UiKit.row()
		line.add_child(UiKit.label(PartFacts.NAMES[part.type], "SmallLabel"))
		var name_label: Label = UiKit.label(part.name, "SmallLabel", part.name)
		UiKit.tint(name_label, Palette.TEXT)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.add_child(name_label)
		_parts.add_child(line)


func _on_stop() -> void:
	var machine: Machine = _state.find_machine(machine_id)
	if machine.job == Machine.Job.SERVE:
		_state.stop(machine_id)
		return
	var run: TrainingRun = _state.find_run(machine_id)
	ask.ask("Stop the training of %s? You lose this model and all of its progress." % \
			run.model.name, "Stop training", func() -> void: _state.stop(machine_id))


func _on_apart() -> void:
	var name: String = title_label.text
	ask.ask("Take %s apart? All parts go back to your parts." % name, "Take apart",
			func() -> void:
				if _state.take_apart(machine_id).is_empty():
					told.emit("%s is in pieces. The parts wait for you at the workbench." % name))


func _on_sell() -> void:
	var name: String = title_label.text
	var price: String = UiKit.money(_sale(_state.find_machine(machine_id)))
	ask.ask("Sell %s with all of its parts for %s?" % [name, price], "Sell",
			func() -> void:
				if _state.sell_machine(machine_id).is_empty():
					told.emit("You sold %s for %s." % [name, price]))


# ---------------------------------------------------------------- the controls

func _make_facts() -> Control:
	var well: PanelContainer = UiKit.panel("Well")
	var line: HBoxContainer = UiKit.row(Palette.S8)
	well.add_child(line)
	for name: String in ["Speed", "Memory", "Largest model", "Power"]:
		var pair: VBoxContainer = UiKit.column(0)
		pair.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.size_flags_stretch_ratio = 1.5 if name == "Speed" else (
				1.2 if name == "Largest model" else 0.8)
		pair.add_child(UiKit.label(name, "SmallLabel"))
		var value: Label = UiKit.label("", "NumberLabel")
		pair.add_child(value)
		line.add_child(pair)
		_facts[name] = value
	return well


func _card(parent: Container, title: String) -> Array[Control]:
	var card: PanelContainer = UiKit.panel("Card")
	parent.add_child(card)
	var body: VBoxContainer = UiKit.column(Palette.S8)
	card.add_child(body)
	var head: Label = UiKit.label(title, "HeadLabel")
	head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(head)
	return [card, body, head]


func _make_serve(list: Container) -> void:
	var made: Array[Control] = _card(list, "")
	serve_card = made[0]
	_serve_title = made[2] as Label
	var body: VBoxContainer = made[1] as VBoxContainer
	_serve_text = UiKit.paragraph("", "DimLabel")
	body.add_child(_serve_text)
	_serve_values = UiKit.column(Palette.S4)
	body.add_child(_serve_values)
	var users: HBoxContainer = UiKit.value_row("Users who pay")
	_serve_values.add_child(users)
	_users_label = users.get_child(-1) as Label
	var room: HBoxContainer = UiKit.value_row("This PC can serve")
	_serve_values.add_child(room)
	_capacity_label = room.get_child(-1) as Label
	serve_button = UiKit.button("Start serving", "", "PrimaryButton")
	serve_button.pressed.connect(func() -> void: _state.serve(machine_id))
	body.add_child(serve_button)
	_models_button = UiKit.button("Open the models")
	_models_button.pressed.connect(func() -> void: models_wanted.emit())
	body.add_child(_models_button)


func _make_run(list: Container) -> void:
	var made: Array[Control] = _card(list, "")
	run_card = made[0]
	_run_title = made[2] as Label
	var body: VBoxContainer = made[1] as VBoxContainer
	chart = LossChart.new()
	body.add_child(chart)
	_progress_bar = ProgressBar.new()
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size.y = 8.0
	body.add_child(_progress_bar)
	var rows: Array[HBoxContainer] = []
	for name: String in ["Loss now", "Done", "Time left"]:
		rows.append(UiKit.value_row(name))
		body.add_child(rows[-1])
	_loss_label = rows[0].get_child(-1) as Label
	progress_label = rows[1].get_child(-1) as Label
	left_label = rows[2].get_child(-1) as Label


func _make_train(list: Container) -> void:
	var made: Array[Control] = _card(list, "Train a new model")
	_train_card = made[0]
	form = TrainForm.new()
	made[1].add_child(form)


func _make_parts() -> Control:
	var well: PanelContainer = UiKit.panel("Well")
	_parts = UiKit.column(Palette.S4)
	well.add_child(_parts)
	return well


func _make_actions() -> Control:
	ask = AskBox.new()
	stop_button = UiKit.button("")
	stop_button.pressed.connect(_on_stop)
	apart_button = UiKit.button("Take apart")
	apart_button.pressed.connect(_on_apart)
	sell_button = UiKit.button("")
	sell_button.pressed.connect(_on_sell)
	for button: Button in [stop_button, apart_button, sell_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ask.actions.add_child(button)
	return ask
