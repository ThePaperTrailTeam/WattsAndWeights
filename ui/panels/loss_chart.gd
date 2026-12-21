class_name LossChart
extends Control
## The live curve of a training run. The loss falls while the model reads its tokens.
## The curve comes from `ModelMath.loss_at`, so the chart shows the real values of the run.

const POINTS: int = 80
const LEFT: float = 30.0
const BOTTOM: float = 20.0
const TOP: float = 8.0
## The highest loss on the chart, and the step between two lines.
const LOSS_MAX: float = 10.0
const LOSS_STEP: float = 2.5

## The part of the run that is done, from 0 to 1.
var progress: float = 0.0
## The loss at the end of the run. The chart does not show it before the end.
var final_loss: float = 2.0
var tokens_b: float = 1.0

var _time: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(0.0, 170.0)
	mouse_filter = Control.MOUSE_FILTER_PASS


func show_run(run: TrainingRun) -> void:
	progress = run.progress()
	final_loss = run.final_loss()
	tokens_b = run.model.tokens_b
	tooltip_text = "The loss is the error of the model when it guesses the next word.\n" \
			+ "Now: %.2f after %s of %s billion tokens. Lower is better." % [
				run.loss(), UiKit.number(tokens_b * progress), UiKit.number(tokens_b)]
	queue_redraw()


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time += delta
		queue_redraw()


func _draw() -> void:
	var area: Rect2 = Rect2(LEFT, TOP, size.x - LEFT - 8.0, size.y - TOP - BOTTOM)
	if area.size.x <= 0.0 or area.size.y <= 0.0:
		return
	var font: Font = ThemeBuilder.mono()
	var small: int = Palette.FONT_SMALL - 1
	var step: float = 0.0
	while step <= LOSS_MAX:
		var y: float = roundf(_point(area, 0.0, step).y)
		draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y),
				Palette.LINE_HIGH if step == 0.0 else Palette.LINE)
		draw_string(font, Vector2(0.0, y + 4.0), UiKit.number(step, 1),
				HORIZONTAL_ALIGNMENT_RIGHT, LEFT - 8.0, small, Palette.TEXT_DIM)
		step += LOSS_STEP
	draw_string(font, Vector2(area.position.x, size.y - 4.0), "0", HORIZONTAL_ALIGNMENT_LEFT,
			-1.0, small, Palette.TEXT_DIM)
	draw_string(font, Vector2(area.position.x, size.y - 4.0),
			"%s billion tokens" % UiKit.number(tokens_b), HORIZONTAL_ALIGNMENT_RIGHT,
			area.size.x, small, Palette.TEXT_DIM)

	var line: PackedVector2Array = PackedVector2Array()
	for index: int in POINTS + 1:
		var at: float = progress * float(index) / float(POINTS)
		line.append(_point(area, at, ModelMath.loss_at(at, final_loss)))
	var tip: Vector2 = line[-1]
	if tip.x - area.position.x > 1.0:
		# The light below the curve becomes weaker to the bottom.
		for index: int in POINTS:
			var from: Vector2 = line[index]
			var to: Vector2 = line[index + 1]
			draw_polygon(
					PackedVector2Array([from, to, Vector2(to.x, area.end.y), Vector2(from.x, area.end.y)]),
					PackedColorArray([
						Palette.fade(Palette.AMBER, 0.32), Palette.fade(Palette.AMBER, 0.32),
						Palette.fade(Palette.AMBER, 0.02), Palette.fade(Palette.AMBER, 0.02)]))
		draw_polyline(line, Palette.AMBER, 2.0, true)
	var pulse: float = 0.6 + 0.4 * sin(_time * 4.0)
	draw_line(Vector2(tip.x, tip.y), Vector2(tip.x, area.end.y), Palette.fade(Palette.AMBER, 0.35))
	draw_circle(tip, 7.0, Palette.fade(Palette.AMBER, 0.25 * pulse), true, -1.0, true)
	draw_circle(tip, 3.5, Palette.AMBER_HIGH, true, -1.0, true)
	var text: String = "%.2f" % ModelMath.loss_at(progress, final_loss)
	var width: float = font.get_string_size(
			text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, Palette.FONT_BODY).x
	var place: Vector2 = tip + Vector2(10.0, -6.0)
	if place.x + width > area.end.x:
		place = tip + Vector2(-width - 8.0, -10.0)
	draw_string(font, place.max(Vector2(area.position.x, area.position.y + 12.0)), text,
			HORIZONTAL_ALIGNMENT_LEFT, -1.0, Palette.FONT_BODY, Palette.AMBER_HIGH)


func _point(area: Rect2, at: float, loss: float) -> Vector2:
	return Vector2(
			area.position.x + area.size.x * at,
			area.end.y - area.size.y * clampf(loss / LOSS_MAX, 0.0, 1.0))
