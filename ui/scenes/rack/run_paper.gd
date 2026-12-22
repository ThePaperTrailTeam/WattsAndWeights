class_name RunPaper
extends RackPaper
## The live run of one machine: the chart, a punched tape for the progress, and three values.

const HOLES: int = 40

var chart: ChartPaper
var loss_label: Label
var done_label: Label
var left_label: Label

var _tape: StatusBar.Value
var _share: float = 0.0


func _init() -> void:
	super()
	# The recorder is a steel box, so that the torn end of its paper is easy to see.
	add_theme_stylebox_override("panel", Metal.sheet(Metal.STEEL, 16.0))
	for label: Label in [title_label, detail_label]:
		label.add_theme_color_override("font_color", Tone.BONE)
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


func show_run(state: GameState, machine: Machine, run: TrainingRun) -> void:
	title_label.text = "%s trains %s" % [machine.name, run.model.name]
	detail_label.text = "%s billion parameters, %s billion tokens" % [
		UiKit.number(run.model.params_b), UiKit.number(run.model.tokens_b)]
	chart.show_run(run)
	loss_label.text = "%.2f" % run.loss()
	UiKit.tip(loss_label, "The error of the model. Lower is better. It starts at %d." % \
			roundi(ModelMath.START_LOSS))
	var percent: int = floori(run.progress() * 100.0)
	done_label.text = "%d percent" % percent
	UiKit.tip(done_label, "%d of %d hours of work = %d percent" % [
		roundi(run.done_hours), roundi(run.total_hours), percent])
	var speed: float = RoomPower.speed_factor(machine.temperature(state.temperature()))
	var hours: float = (run.total_hours - run.done_hours) / speed
	left_label.text = "%s, or %s at 1x" % [UiKit.game_time(hours), UiKit.real_time(hours)]
	UiKit.tip(left_label,
			"%d hours of work / %d percent speed of the cards = %s\nAt 10x you wait %s." % [
				roundi(run.total_hours - run.done_hours), roundi(speed * 100.0),
				UiKit.game_time(hours), UiKit.real_time(hours, 10.0)])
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
