class_name ChartPaper
extends Control
## The live curve of a training run on the paper of a chart recorder. A pen writes the loss
## while the model reads its tokens. The curve comes from `ModelMath.loss_at`, so the chart
## shows the real values of the run.

const PAPER: Color = Color("e4ead9")
const LINE: Color = Color("86b294")
const PRINT: Color = Color("2f5a40")
const FLAG: Color = Color("f4f1e7")
const POINTS: int = 80
## The highest loss on the chart, and the step between two lines with a number.
const LOSS_MAX: float = 10.0
const LOSS_STEP: float = 2.5

## The part of the run that is done, from 0 to 1.
var progress: float = 0.0
## The loss at the end of the run. The chart does not show it before the end.
var final_loss: float = 2.0
var tokens_b: float = 1.0
var title: String = ""


func _init() -> void:
	custom_minimum_size = Vector2(396.0, 220.0)
	mouse_filter = Control.MOUSE_FILTER_PASS


func show_run(run: TrainingRun) -> void:
	var name: String = "LOSS OF %s" % run.model.name.to_upper()
	if progress == run.progress() and title == name:
		return
	title = name
	progress = run.progress()
	final_loss = run.final_loss()
	tokens_b = run.model.tokens_b
	tooltip_text = "The loss is the error of the model when it guesses the next word.\n" \
			+ "Now: %.2f after %s of %s billion tokens. Lower is better." % [
				run.loss(), UiKit.number(tokens_b * progress), UiKit.number(tokens_b)]
	queue_redraw()


func _draw() -> void:
	paint(Ink.new(self))


func paint(ink: Ink) -> void:
	# The left end of the paper is torn.
	var shape: PackedVector2Array = PackedVector2Array([Vector2(size.x, 0.0), size])
	for step: int in 15:
		shape.append(Vector2((0.0 if step % 2 == 0 else 3.5) + float(step * 7 % 3),
				size.y * (1.0 - float(step) / 14.0)))
	ink.fill(shape, PAPER)
	var x: float = 14.0
	while x < size.x - 6.0:
		ink.disc(Vector2(x, 6.0), 2.0, Metal.STEEL)
		ink.disc(Vector2(x, size.y - 6.0), 2.0, Metal.STEEL)
		x += 12.0
	var area: Rect2 = Rect2(42.0, 34.0, size.x - 58.0, size.y - 64.0)
	_grid(ink, area)
	ink.text(ArtFonts.typed_bold(), Vector2(area.position.x, 25.0),
			RackPlace.cut(ArtFonts.typed_bold(), title, 12, area.size.x), 12, PRINT)
	var step: float = 0.0
	while step <= LOSS_MAX:
		ink.text_right(ArtFonts.typed(), Vector2(area.position.x - 6.0, _point(area, 0.0, step).y + 4.0),
				UiKit.number(step, 1), 11, PRINT)
		step += LOSS_STEP
	ink.text(ArtFonts.typed(), Vector2(area.position.x, area.end.y + 14.0), "0", 11, PRINT)
	ink.text_right(ArtFonts.typed(), Vector2(area.end.x, area.end.y + 14.0),
			"%s BILLION TOKENS" % UiKit.number(tokens_b), 11, PRINT)
	var curve: PackedVector2Array = PackedVector2Array()
	for index: int in POINTS + 1:
		var at: float = progress * float(index) / float(POINTS)
		curve.append(_point(area, at, ModelMath.loss_at(at, final_loss)))
	var now: Vector2 = curve[-1]
	if now.x - area.position.x > 1.0:
		ink.edge(curve, Metal.PEN, 1.9, false)
	# The pen on its arm, and a flag with the value.
	ink.box(Rect2(now.x - 1.5, 30.0, 3.0, maxf(now.y - 38.0, 0.0)), Metal.STEEL_LOW)
	ink.fill(PackedVector2Array([now, now + Vector2(-5.0, -9.0), now + Vector2(5.0, -9.0)]),
			Metal.STEEL_LOW)
	var flag: Rect2 = Rect2(now.x + 8.0, maxf(now.y - 30.0, 32.0), 46.0, 19.0)
	if flag.end.x > area.end.x:
		flag.position.x = now.x - 54.0
	ink.box(Rect2(flag.position + Vector2(2.0, 2.0), flag.size), LINE)
	ink.box(flag, FLAG)
	ink.text_center(ArtFonts.typed_bold(), Vector2(flag.get_center().x, flag.position.y + 14.5),
			"%.2f" % ModelMath.loss_at(progress, final_loss), 14, Tone.NIGHT_0)


func _grid(ink: Ink, area: Rect2) -> void:
	var pale: Color = PAPER.lerp(LINE, 0.55)
	for bold: bool in [false, true]:
		for line: int in 21:
			if (line % 5 == 0) == bold:
				ink.box(Rect2(area.position.x, area.end.y - area.size.y * float(line) / 20.0,
						area.size.x, 1.6 if bold else 1.0), LINE if bold else pale)
		for line: int in 41:
			if (line % 5 == 0) == bold:
				ink.box(Rect2(area.position.x + area.size.x * float(line) / 40.0, area.position.y,
						1.6 if bold else 1.0, area.size.y), LINE if bold else pale)


func _point(area: Rect2, at: float, loss: float) -> Vector2:
	return Vector2(area.position.x + area.size.x * at,
			area.end.y - area.size.y * clampf(loss / LOSS_MAX, 0.0, 1.0))
