class_name KeyBox
extends Control
## The box with the keys of one machine. It hangs on a cable from the machine.
## The rack does what the keys say.

signal train_wanted
signal run_wanted
signal models_wanted
## The player wants the machine in the workshop, and answered the question.
signal workshop_wanted

const SIZE: Vector2 = Vector2(262.0, 214.0)

var machine_id: int = 0
var train_key: KeyCap
var run_key: KeyCap
var serve_key: KeyCap
var stop_key: KeyCap
var models_key: KeyCap
var workshop_key: KeyCap
var sell_key: KeyCap
var ask: AskBox

var _state: GameState
var _label: RackLabel
var _keys: VBoxContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = PaperTheme.build()
	size = SIZE
	ask = AskBox.new()
	ask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ask.offset_left = 14.0
	ask.offset_right = -14.0
	ask.offset_top = 44.0
	ask.offset_bottom = -8.0
	add_child(ask)
	_keys = UiKit.column(5)
	_keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ask.actions.add_child(_keys)
	train_key = _key("Train a model", func() -> void: train_wanted.emit())
	run_key = _key("Show the run", func() -> void: run_wanted.emit())
	serve_key = _key("Serve", func() -> void: _state.serve(machine_id))
	stop_key = _key("Stop", _on_stop)
	models_key = _key("Go to the models", func() -> void: models_wanted.emit())
	workshop_key = _key("To the workshop", _on_workshop)
	sell_key = _key("Sell", _on_sell)
	train_key.is_main = true
	run_key.is_main = true


func bind(state: GameState) -> void:
	_state = state
	machine_id = 0


func show_machine(id: int) -> void:
	if id != machine_id:
		ask.close()
	machine_id = id
	refresh()


## Shows the job again. The rack closes this box if the machine is gone.
func refresh() -> void:
	var machine: Machine = _state.find_machine(machine_id)
	if machine == null:
		return
	var label: RackLabel = RackLabel.of(_state, machine)
	if _label == null or label.key() != _label.key():
		_label = label
		queue_redraw()
	var is_idle: bool = machine.job == Machine.Job.IDLE
	var run: TrainingRun = _state.find_run(machine_id)
	if ask.is_asking() and stop_key.visible == is_idle:
		# The run ended while the question was open, so the question makes no sense.
		ask.close()
	train_key.visible = is_idle
	serve_key.visible = is_idle
	stop_key.visible = not is_idle
	run_key.visible = run != null
	models_key.visible = not is_idle and run == null
	train_key.tape = short_reason(_state, machine, false)
	train_key.tooltip_text = _state.training_problem(
			machine_id, "Model", TrainForm.SIZE_MIN, TrainForm.TOKENS_MIN)
	_show_serve(machine)
	stop_key.caption = "Stop training" if run != null else "Stop serving"
	if models_key.visible and _state.live_model() != null:
		var paying: String = UiKit.count(floori(_state.paying_users()))
		models_key.detail = "%s users" % paying
		models_key.tooltip_text = "%s users pay now, on all of your PCs. This PC can serve %s users." % [
			paying, UiKit.count(floori(Market.capacity(
				machine.bandwidth_gbs, _state.live_model().params_b)))]
	run_key.detail = "" if run == null else "%d %%" % floori(run.progress() * 100.0)
	var busy: String = "" if is_idle else "stop the job first"
	var reason: String = "Stop the job of %s first." % machine.name
	workshop_key.tape = busy
	workshop_key.tooltip_text = reason if not is_idle else \
			"Take the PC apart. All parts go to the workshop, and you lose no money."
	var price: float = machine.build.price()
	sell_key.caption = "Sell %s" % UiKit.money(price * GameState.SELL_SHARE)
	sell_key.tape = busy
	sell_key.tooltip_text = reason if not is_idle else "%d percent of %s = %s" % [
		roundi(GameState.SELL_SHARE * 100.0), UiKit.money(price),
		UiKit.money(price * GameState.SELL_SHARE)]
	_join_keys()


## Up and down go around in the box, and never out of it.
func _join_keys() -> void:
	if not is_inside_tree():
		return
	var working: Array[KeyCap] = []
	for child: Node in _keys.get_children():
		var key: KeyCap = child as KeyCap
		if key.visible and not key.disabled:
			working.append(key)
	for index: int in working.size():
		var key: KeyCap = working[index]
		key.focus_neighbor_top = key.get_path_to(working[index - 1])
		key.focus_neighbor_bottom = key.get_path_to(working[(index + 1) % working.size()])


## Puts the keyboard on the first key that works. With the mouse, no frame shows.
func take_focus(is_hidden: bool) -> void:
	if not is_inside_tree():
		return
	for child: Node in _keys.get_children():
		var key: KeyCap = child as KeyCap
		if key.visible and not key.disabled:
			key.grab_focus(is_hidden)
			return


## Puts the keyboard on a key if it is not on one. True if it moved.
func catch_focus() -> bool:
	if not is_inside_tree():
		return false
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused):
		return false
	take_focus(false)
	return true


## Why a machine cannot train or serve, in a few words for the tape. An empty text if it can.
static func short_reason(state: GameState, machine: Machine, is_serve: bool) -> String:
	if machine.job != Machine.Job.IDLE:
		return "stop the job first"
	if not machine.has_card():
		return "no graphics card"
	if not state.breaker_on:
		return "no power"
	var need: float = ModelMath.train_memory_gb(TrainForm.SIZE_MIN)
	if is_serve:
		var model: AiModel = state.live_model()
		if model == null:
			return "release a model first"
		need = ModelMath.serve_memory_gb(model.params_b)
	return "not enough memory" if need > machine.memory_gb else ""


func _show_serve(machine: Machine) -> void:
	var model: AiModel = _state.live_model()
	serve_key.caption = "Serve a model" if model == null else "Serve %s" % model.name
	serve_key.tape = short_reason(_state, machine, true)
	var problem: String = _state.serve_problem(machine_id)
	serve_key.detail = ""
	serve_key.tooltip_text = problem
	if model == null or not problem.is_empty():
		return
	var room: float = Market.capacity(machine.bandwidth_gbs, model.params_b)
	var help: String = "%s GB/s of card memory / (2 x %s billion parameters) x 0.5 = %s users" % [
		UiKit.number(machine.bandwidth_gbs), UiKit.number(model.params_b), UiKit.count(floori(room))]
	serve_key.detail = "%s users" % UiKit.count(floori(room))
	if _state.capacity() >= _state.target_users():
		serve_key.detail = "not needed"
		help = "Your PCs already serve all users who want %s. A better model brings more users.\n" % \
				model.name + help
	if machine.load_watts > machine.supply_watts:
		serve_key.detail = "weak supply"
		help = "The power supply gives %d W, but this PC needs %d W at work. It turns off.\n" % [
			roundi(machine.supply_watts), roundi(machine.load_watts)] + help
	serve_key.tooltip_text = help


func _on_stop() -> void:
	var run: TrainingRun = _state.find_run(machine_id)
	if run == null:
		_state.stop(machine_id)
		return
	ask.ask("Stop the training of %s? You lose this model and its progress." % run.model.name,
			"Stop it", func() -> void: _state.stop(machine_id))


## The workshop cannot take a whole PC yet, so this takes it apart. This is the only place
## that does it.
func _on_workshop() -> void:
	ask.ask("Take %s apart? All parts go to the workshop. You lose no money." % \
			_state.find_machine(machine_id).name, "Take it apart", func() -> void:
				if _state.take_apart(machine_id).is_empty():
					workshop_wanted.emit())


func _on_sell() -> void:
	var machine: Machine = _state.find_machine(machine_id)
	ask.ask("Sell %s with all of its parts for %s?" % [
		machine.name, UiKit.money(machine.build.price() * GameState.SELL_SHARE)], "Sell it",
			func() -> void: _state.sell_machine(machine_id))


func _draw() -> void:
	var ink: Ink = Ink.new(self)
	var box: Rect2 = Rect2(Vector2.ZERO, size)
	ink.box(Rect2(Vector2(5.0, 5.0), size), Tone.NIGHT_0)
	ink.box(box, Metal.STEEL)
	ink.box(Rect2(0.0, 0.0, size.x, 2.0), Metal.STEEL_HIGH)
	ink.box(Rect2(0.0, 0.0, 2.0, size.y), Metal.STEEL_HIGH)
	Metal.screw(ink, Vector2(11.0, 11.0), 30.0)
	Metal.screw(ink, Vector2(size.x - 11.0, 11.0), -60.0)
	if _label == null:
		return
	var name: String = _label.name.to_upper()
	var size_px: int = StatusSkin.fit(ArtFonts.head(), name, 15, 104.0)
	var tape: Rect2 = Rect2(24.0, 12.0, Ink.width_of(ArtFonts.head(), name, size_px) + 16.0, 20.0)
	ink.tilt(tape.get_center(), -1.2)
	Metal.label_tape(ink, tape, name, size_px, Tone.SPOT)
	ink.upright()
	var job: String = _label.job.to_upper()
	var left: float = tape.end.x + 10.0
	ink.text(ArtFonts.typed_bold(), Vector2(left, 27.0),
			RackPlace.cut(ArtFonts.typed_bold(), job, 12, size.x - 24.0 - left), 12, Tone.BONE)


func _key(caption: String, action: Callable) -> KeyCap:
	var made: KeyCap = KeyCap.new()
	made.caption = caption
	made.pressed.connect(action)
	_keys.add_child(made)
	return made
