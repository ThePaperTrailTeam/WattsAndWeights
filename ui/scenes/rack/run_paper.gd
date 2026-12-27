class_name RunPaper
extends PaperSheet
## The live run of one machine: the chart, a punched tape for the progress, and three values.

const HOLES: int = 40
const DEAD: String = "A part is dead."

var chart: ChartPaper
var loss_label: Label
var done_label: Label
var left_label: Label
var wait_label: Label

var _tape: StatusBar.Value
var _share: float = 0.0


func _init() -> void:
	super()
	chart = ChartPaper.new()
	body.add_child(chart)
	_tape = StatusBar.Value.new()
	_tape.custom_minimum_size.y = 15.0
	_tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tape.paint = _paint_tape
	body.add_child(_tape)
	var card: PanelContainer = UiKit.panel("Well")
	body.add_child(card)
	var rows: VBoxContainer = UiKit.column(Palette.S4)
	card.add_child(rows)
	loss_label = _row(rows, "LOSS NOW")
	done_label = _row(rows, "DONE")
	left_label = _row(rows, "TIME LEFT")
	wait_label = _row(rows, "YOU WAIT AT 1X")


func show_run(state: GameState, machine: Machine, run: TrainingRun) -> void:
	title_label.text = run.model.name
	var who: String = "%s trains it" % machine.name if run.machine_ids.size() == 1 \
			else "%d PCs train it" % run.machine_ids.size()
	detail_label.text = "%s: %s billion, %s billion tokens" % [who,
		UiKit.number(run.model.params_b), UiKit.number(run.model.tokens_b)]
	chart.show_run(run)
	loss_label.text = "%.2f" % run.loss()
	UiKit.tip(loss_label, "The error of the model. Lower is better. It starts at %d." % \
			roundi(ModelMath.START_LOSS))
	var percent: int = floori(run.progress() * 100.0)
	done_label.text = "%d percent" % percent
	UiKit.tip(done_label, "%d of %d hours of work = %d percent" % [
		roundi(run.done_hours), roundi(run.total_hours), percent])
	var speed: float = state.run_speed(run)
	if speed <= 0.0:
		var reason: String = _stop_reason(state, run)
		left_label.text = "It waits for a part" if reason == DEAD else "It waits for power"
		wait_label.text = left_label.text
		UiKit.tip(left_label, "%s The run keeps its progress." % reason)
		_show_tape(run)
		return
	var hours: float = (run.total_hours - run.done_hours) / speed
	var shift: ShiftPlan.Shift = state.shift_plan.of_model(run.model.id)
	if shift != null:
		# The run waits in the day, so the clock needs more hours than the work.
		hours = state.shift_plan.hours_left(state, shift)
	left_label.text = UiKit.game_time(hours)
	wait_label.text = UiKit.real_time(hours)
	UiKit.tip(left_label,
			"%d hours of work / %d percent speed of the cards%s = %s\nAt 10x you wait %s." % [
				roundi(run.total_hours - run.done_hours), roundi(speed * 100.0),
				"" if shift == null else ", %d hours each night" % ShiftPlan.night_hours(),
				UiKit.game_time(hours), UiKit.real_time(hours, 10.0)])
	_show_tape(run)


## The breaker, the power cut, or the dead part that stops all PCs of this run.
static func _stop_reason(state: GameState, run: TrainingRun) -> String:
	for id: int in run.machine_ids:
		var machine: Machine = state.find_machine(id)
		if machine != null and not PowerWords.long(state, machine).is_empty():
			return PowerWords.long(state, machine)
	var has_dead: bool = run.machine_ids.any(func(id: int) -> bool:
		return not state.find_machine(id).dead_part.is_empty())
	return DEAD if has_dead else "The PC is off."


func _show_tape(run: TrainingRun) -> void:
	if floori(run.progress() * float(HOLES)) != floori(_share * float(HOLES)):
		_tape.queue_redraw()
	_share = run.progress()


func _paint_tape(ink: Ink) -> void:
	var wide: float = _tape.size.x
	ink.fill(PackedVector2Array([
		Vector2.ZERO, Vector2(wide - 2.0, 0.0), Vector2(wide - 9.0, 15.0), Vector2(0.0, 15.0),
	]), Metal.MASKING)
	for hole: int in HOLES:
		var x: float = 8.0 + float(hole) * (wide - 24.0) / float(HOLES - 1)
		ink.disc(Vector2(x, 3.0), 0.9, Tone.NIGHT_0)
		if float(hole + 1) / float(HOLES) <= _share + 0.0001:
			ink.disc(Vector2(x, 9.0), 2.6, Tone.NIGHT_0)


func _row(rows: Container, name: String) -> Label:
	var line: HBoxContainer = UiKit.value_row(name)
	rows.add_child(line)
	return line.get_child(-1) as Label
