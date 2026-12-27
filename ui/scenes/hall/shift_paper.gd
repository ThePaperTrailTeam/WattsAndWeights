class_name ShiftPaper
extends PaperSheet
## The paper beside one rack of the hall: its shift, and the model that it trains at night. `HallScene` shows it
## in the near view of the rack.

## The player wants to choose the model for the night.
signal night_wanted

var rack: int = 0
var ask: AskBox
var day_label: Label
var night_label: Label
var done_label: Label
var left_label: Label
var help_label: Label
var start_key: PaperButton
var night_key: PaperButton
## Ends the training of the night. The shift stays.
var drop_key: PaperButton
var end_key: PaperButton

var _state: GameState
var _card: PanelContainer
var _keys: VBoxContainer


func _init() -> void:
	super()
	close_button.tooltip_text = "Back to the full hall (Esc)"
	_card = UiKit.panel("Well")
	body.add_child(_card)
	var rows: VBoxContainer = UiKit.column(Palette.S4)
	_card.add_child(rows)
	day_label = _part(rows, "Day, %s to %s" % [_clock(ShiftPlan.night_end()), _clock(ShiftPlan.night_start())])
	night_label = _part(rows, "Night, %s to %s" % [_clock(ShiftPlan.night_start()), _clock(ShiftPlan.night_end())])
	done_label = _row(rows, "Done")
	left_label = _row(rows, "Time left")
	help_label = UiKit.paragraph("", "SmallLabel")
	body.add_child(help_label)
	ask = AskBox.new()
	body.add_child(ask)
	_keys = UiKit.column(6)
	_keys.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ask.actions.add_child(_keys)
	start_key = _key("Day and night", func() -> void: _state.start_shift(rack))
	night_key = _key("Train at night", func() -> void: night_wanted.emit())
	drop_key = _key("End the training", _on_drop)
	end_key = _key("No shift", _on_end)
	start_key.is_main = true
	night_key.is_main = true


func show_rack(state: GameState, number: int) -> void:
	if number != rack or state != _state:
		ask.close()
	_state = state
	rack = number
	refresh()


func refresh() -> void:
	var shift: ShiftPlan.Shift = _state.shift_plan.find(rack)
	var run: TrainingRun = null if shift == null else shift.run
	var live: AiModel = _state.live_model()
	if ask.is_asking() and run == null:
		# The training ended while the question was open, so there is nothing to lose.
		ask.close()
	title_label.text = "Rack %d" % rack
	detail_label.text = "No shift" if shift == null else "Day and night shift"
	var serve: String = "No model on sale" if live == null else "Serve %s" % live.name
	_card.visible = shift != null
	_write(day_label, serve)
	_write(night_label, serve if run == null else "Train %s" % run.model.name)
	for label: Label in [done_label, left_label]:
		(label.get_parent() as Control).visible = run != null
	if run != null:
		done_label.text = "%d percent" % floori(run.progress() * 100.0)
		var hours: float = _state.shift_plan.hours_left(_state, shift)
		left_label.text = UiKit.game_time(hours) if is_finite(hours) else "It waits"
		UiKit.tip(left_label, "The training goes on for %d hours each night. In the day, it waits and loses nothing." % ShiftPlan.night_hours())
	help_label.text = _help(shift, run)
	start_key.visible = shift == null
	start_key.reason = "" if _state.shift_problem(rack).is_empty() else "release a model first"
	start_key.tooltip_text = _state.shift_problem(rack)
	night_key.visible = shift != null and run == null
	var problem: String = _state.night_problem(rack, "Model", TrainForm.SIZE_MIN, TrainForm.TOKENS_MIN) if night_key.visible else ""
	night_key.reason = "" if problem.is_empty() else "no server can train"
	night_key.tooltip_text = problem
	drop_key.visible = run != null
	end_key.visible = shift != null
	end_key.tooltip_text = "The servers keep the work that they do in the day."


## The state of the rack in one or two sentences.
func _help(shift: ShiftPlan.Shift, run: TrainingRun) -> String:
	if shift == null:
		return "With a shift, the servers of this rack serve your model in the day. At night, when the customers sleep, they train a new one."
	var all: Array[Machine] = ShiftPlan.servers(_state, rack)
	if run == null:
		return "There is no model for the night, so the servers serve all night. Few people notice."
	var ids: Array[int] = _state.shift_plan.crew(_state, rack, run.model.params_b, run.model.tokens_b, run.model.recipe)
	var text: String = "%d of %d servers train at night." % [ids.size(), all.size()]
	if ids.size() < all.size():
		text += " The other ones have different work, or they are too small for this model."
	if not ShiftPlan.is_night(_state.hour):
		text += " The training waits until %s." % _clock(ShiftPlan.night_start())
	elif not is_finite(_state.shift_plan.hours_left(_state, shift)):
		text += " The training waits for a server that is on."
	return text


func _on_drop() -> void:
	var run: TrainingRun = _state.shift_plan.find(rack).run
	ask.ask("End the training of %s? You lose this model and its progress." % run.model.name,
			"End it", func() -> void: _state.end_night_training(rack))


## With no training, there is nothing to lose, so there is no question.
func _on_end() -> void:
	var run: TrainingRun = _state.shift_plan.find(rack).run
	if run == null:
		_state.end_shift(rack)
		return
	ask.ask("End the shift of rack %d? You lose %s and its progress." % [rack, run.model.name],
			"End it", func() -> void: _state.end_shift(rack))


static func _clock(hour: int) -> String:
	return "%02d:00" % hour


## A long name ends with three points, and the tooltip has all of it.
func _write(label: Label, text: String) -> void:
	label.text = text
	UiKit.tip(label, text)


## One part of the day: its hours, and the work below them, because the name of a model is long.
func _part(rows: Container, hours: String) -> Label:
	rows.add_child(UiKit.label(hours, "DimLabel"))
	var label: Label = UiKit.label("", "NumberLabel")
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rows.add_child(label)
	return label


func _row(rows: Container, name: String) -> Label:
	var line: HBoxContainer = UiKit.value_row(name)
	rows.add_child(line)
	return line.get_child(-1) as Label


func _key(caption: String, action: Callable) -> PaperButton:
	var made: PaperButton = PaperButton.new()
	made.caption = caption
	made.pressed.connect(action)
	_keys.add_child(made)
	return made
