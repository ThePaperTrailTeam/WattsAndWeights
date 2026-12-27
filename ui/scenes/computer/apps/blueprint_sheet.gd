class_name BlueprintSheet
extends Control
## The blue paper that shows a `BlueprintPlan`. The player selects a box with the pointer or with the arrow keys.

signal picked(id: String)

const PAPER: Color = Color("16407a")
const GRID: Color = Color("2a5592")
const INK: Color = Color("eaf2ff")
const NEAR_INK: Color = Color("ffd257")
const BAD_INK: Color = Color("ff9d8a")
const WIRES: Dictionary[BlueprintPlan.Layer, Color] = {
	BlueprintPlan.Layer.POWER: Color("ffb347"), BlueprintPlan.Layer.COOLING: Color("7fdcff"),
	BlueprintPlan.Layer.NETWORK: Color("9ff0a5"),
}
const GRID_STEP: float = 20.0
## The part of its color that a thing of a different layer keeps.
const DIM: float = 0.2
const ALL: int = -1
const WAYS: Dictionary[String, Vector2] = {
	"ui_left": Vector2.LEFT, "ui_right": Vector2.RIGHT, "ui_up": Vector2.UP, "ui_down": Vector2.DOWN,
}

var plan: BlueprintPlan = BlueprintPlan.new()
var selected: String = ""
## The layer that the player looks at, or `ALL`.
var layer: int = ALL


func _init() -> void:
	custom_minimum_size = Vector2(560.0, 290.0)
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	resized.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func show_plan(new_plan: BlueprintPlan) -> void:
	plan = new_plan
	queue_redraw()


func id_at(place: Vector2) -> String:
	for point: BlueprintPlan.Point in plan.points:
		if _box(point).has_point(place):
			return point.id
	return ""


func pick(id: String) -> void:
	if plan.find(id) == null:
		return
	selected = id
	queue_redraw()
	picked.emit(id)


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		pick(id_at(click.position))
		return
	for action: String in WAYS:
		if event.is_action_pressed(action, true):
			_move(WAYS[action])
			accept_event()


## Selects the nearest box in this direction.
func _move(way: Vector2) -> void:
	var now: BlueprintPlan.Point = plan.find(selected)
	if now == null:
		pick("street")
		return
	var best: String = ""
	var least: float = INF
	for point: BlueprintPlan.Point in plan.points:
		var step: Vector2 = point.box.get_center() - now.box.get_center()
		var ahead: float = step.dot(way)
		var aside: float = absf(step.dot(way.orthogonal()))
		if ahead > 1.0 and (way.y != 0.0 or aside < 30.0) and ahead * 4.0 + aside < least:
			least = ahead * 4.0 + aside
			best = point.id
	pick(best)


func _get_cursor_shape(at: Vector2) -> Control.CursorShape:
	return Control.CURSOR_ARROW if id_at(at).is_empty() else Control.CURSOR_POINTING_HAND


func _scale() -> Vector2:
	return size / BlueprintPlan.SIZE


func _box(point: BlueprintPlan.Point) -> Rect2:
	return Rect2(point.box.position * _scale(), point.box.size * _scale())


func _is_dim(of: BlueprintPlan.Layer) -> bool:
	return layer != ALL and of != layer and of != BlueprintPlan.Layer.RACK


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	for x: int in range(1, ceili(size.x / GRID_STEP)):
		draw_rect(Rect2(float(x) * GRID_STEP, 0.0, 1.0, size.y), GRID)
	for y: int in range(1, ceili(size.y / GRID_STEP)):
		draw_rect(Rect2(0.0, float(y) * GRID_STEP, size.x, 1.0), GRID)
	# A wire with no load comes first, so that it does not hide one that works.
	for is_live: bool in [false, true]:
		for wire: BlueprintPlan.Wire in plan.wires:
			if wire.is_live == is_live:
				_draw_wire(wire)
	for point: BlueprintPlan.Point in plan.points:
		_draw_point(point)
	if has_focus():
		draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2.0), INK, false, 1.0)


func _draw_wire(wire: BlueprintPlan.Wire) -> void:
	# Wires share parts of their way. A color with no alpha looks the same below one wire and below eight.
	var part: float = (DIM if _is_dim(wire.layer) else 1.0) * (1.0 if wire.is_live else 0.5)
	var color: Color = PAPER.lerp(WIRES[wire.layer], part)
	for index: int in wire.points.size() - 1:
		var from: Vector2 = (wire.points[index] * _scale()).round()
		var to: Vector2 = (wire.points[index + 1] * _scale()).round()
		if wire.is_live:
			draw_line(from, to, color, 2.0)
		else:
			draw_dashed_line(from, to, color, 1.0, 4.0)


func _draw_point(point: BlueprintPlan.Point) -> void:
	var box: Rect2 = _box(point)
	var ink: Color = INK
	if point.state == BlueprintPlan.State.BAD:
		ink = BAD_INK
	elif point.state == BlueprintPlan.State.NEAR:
		ink = NEAR_INK
	elif point.state == BlueprintPlan.State.NONE:
		ink = Color(INK, 0.6)
	if _is_dim(point.layer):
		ink.a = DIM
	var is_selected: bool = point.id == selected
	draw_rect(box, PAPER.lightened(0.18) if is_selected else PAPER)
	if point.state == BlueprintPlan.State.NONE:
		_draw_dashes(box, ink)
	else:
		draw_rect(box, ink, false, 3.0 if is_selected else 1.5)
	if is_selected and point.state == BlueprintPlan.State.NONE:
		draw_rect(box, ink, false, 1.0)
	var head: Font = get_theme_font("font", "HeadLabel")
	var font: Font = get_theme_font("font", "Label")
	var px: int = TextSize.px(13)
	var lines: PackedStringArray = [point.title, point.line]
	if not point.note.is_empty():
		lines.append(point.note)
	for index: int in lines.size():
		lines[index] = Language.of(lines[index])
	var step: float = box.size.y / float(lines.size())
	for index: int in lines.size():
		var used: Font = head if index == 0 else font
		var small: int = px
		while small > 9 and used.get_string_size(lines[index], HORIZONTAL_ALIGNMENT_LEFT, -1.0, small).x > box.size.x - 6.0:
			small -= 1
		var y: float = box.position.y + step * (float(index) + 0.5) + (used.get_ascent(small) - used.get_descent(small)) / 2.0
		draw_string(used, Vector2(box.position.x + 3.0, roundf(y)), lines[index], HORIZONTAL_ALIGNMENT_CENTER, box.size.x - 6.0, small, ink)


func _draw_dashes(box: Rect2, color: Color) -> void:
	var corners: PackedVector2Array = [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y), box.position]
	for index: int in 4:
		draw_dashed_line(corners[index], corners[index + 1], color, 1.0, 5.0)
