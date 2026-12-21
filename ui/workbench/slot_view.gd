class_name SlotView
extends Control
## One place for a part in the cutaway. An empty place is an outline with a name.
## It glows while the part in the hand of the player fits here.

signal pressed(slot: SlotView)

## A slot of `PcBuild`, and the number of this place in the slot.
var slot: String
var index: int
var title: String
## The part in this place, or null.
var part: Part
## The place on the case, in millimeters from the top left of the case.
var place: Rect2
## The boxes that belong to this place, from its top left. Memory has one box for each stick.
var boxes: Array[Rect2] = []
## The picture of the part: a `PartView`, or an `EdgeView` for a card or memory.
var picture: Control
## True if the name goes along the long side of a narrow place.
var is_upright: bool = false
## False for a second free place, which needs no name.
var has_name: bool = true

## The part in the hand fits here.
var fits: bool = false:
	set(value):
		fits = value
		set_process(value)
		queue_redraw()
		_light.queue_redraw()
## The part in the hand goes here if the player lets it go now.
var is_target: bool = false:
	set(value):
		if value != is_target:
			is_target = value
			_light.queue_redraw()

var _scale: float = 1.0
## Draws the glow on top of the picture.
var _light: Control
var _time: float = 0.0
## The light of a part that clicks into its place, from 1 to 0.
var _spark: float = 0.0


func _init() -> void:
	_light = Control.new()
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_light.draw.connect(_draw_light)
	add_child(_light, false, Node.INTERNAL_MODE_BACK)
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_process(false)


## The engine turns `_process` on when the node enters the tree. Only a glow needs it.
func _ready() -> void:
	set_process(fits)


static func make(new_slot: String, new_index: int, new_place: Rect2, new_part: Part) -> SlotView:
	var view: SlotView = SlotView.new()
	view.slot = new_slot
	view.index = new_index
	view.place = new_place
	view.part = new_part
	view.title = PartFacts.NAMES[new_slot]
	view.boxes = [Rect2(Vector2.ZERO, new_place.size)]
	return view


## Adds the picture of the part. `sticks` is only for memory.
func show_picture(sticks: Array[int] = []) -> void:
	if slot == "gpu" or slot == "memory":
		var edge: EdgeView = EdgeView.new()
		edge.part = part
		edge.sticks = sticks
		picture = edge
	else:
		var flat: PartView = PartView.new()
		flat.part = part
		flat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture = flat
	add_child(picture)


## Puts the place on the screen. `origin` is the pixel of the top left of the case.
func set_scale_px(px_per_mm: float, origin: Vector2) -> void:
	_scale = px_per_mm
	position = (origin + place.position * px_per_mm).round()
	size = place.size * px_per_mm
	if picture != null:
		picture.set("px_per_mm", px_per_mm)
		picture.position = -Vector2(PartView.PAD, PartView.PAD)
		picture.size = size + Vector2(PartView.PAD, PartView.PAD) * 2.0
		picture.pivot_offset = picture.size / 2.0
	queue_redraw()
	_light.queue_redraw()


## The distance in pixels from a point of the parent to the nearest box.
func distance_to(point: Vector2) -> float:
	var best: float = INF
	for box: Rect2 in boxes:
		var real: Rect2 = Rect2(position + box.position * _scale, box.size * _scale)
		best = minf(best, point.distance_to(point.clamp(real.position, real.end)))
	return best


## The part clicks into its place: a small bounce and a short light.
func bounce() -> void:
	if not is_inside_tree() or picture == null:
		return
	picture.scale = Vector2(1.14, 1.14) if slot != "case" else Vector2(1.03, 1.03)
	_spark = 1.0
	var tween: Tween = create_tween().set_parallel()
	tween.tween_property(picture, "scale", Vector2.ONE, 0.45) \
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_spark, 1.0, 0.0, 0.5)


func _set_spark(value: float) -> void:
	_spark = value
	_light.queue_redraw()


func _set_hovered(is_hovered: bool) -> void:
	if picture != null:
		picture.set("hovered", is_hovered)
	else:
		queue_redraw()


func _has_point(point: Vector2) -> bool:
	return boxes.any(func(box: Rect2) -> bool:
		return Rect2(box.position * _scale, box.size * _scale).has_point(point))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit(self)


func _process(delta: float) -> void:
	_time += delta
	_light.queue_redraw()


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if part != null:
		return
	var is_near: bool = get_global_rect().has_point(get_global_mouse_position()) \
			if is_inside_tree() else false
	var color: Color = Palette.fade(Palette.TEXT if is_near else Palette.TEXT_DIM, 0.75)
	for box: Rect2 in boxes:
		var real: Rect2 = Rect2(box.position * _scale, box.size * _scale)
		draw_style_box(_box(Palette.fade(Palette.BG, 0.35), Palette.fade(color, 0.0), 0), real)
		if not fits:
			_dashes(real, color)
	if slot == "case":
		_draw_first_step()
	elif has_name:
		_draw_name()


func _dashes(box: Rect2, color: Color) -> void:
	var corners: PackedVector2Array = PackedVector2Array([
		box.position, Vector2(box.end.x, box.position.y), box.end,
		Vector2(box.position.x, box.end.y), box.position])
	for corner: int in 4:
		draw_dashed_line(corners[corner], corners[corner + 1], color, 1.5, 6.0)


## The outline of the case is the first thing that a new player sees, so it is large.
func _draw_first_step() -> void:
	var middle: Vector2 = (size / 2.0).round()
	var side: Vector2 = Vector2(64.0, 64.0)
	draw_texture_rect(Icon.texture("pc", 64), Rect2(middle - Vector2(32.0, 76.0), side), false,
			Palette.fade(Palette.AMBER, 0.8))
	var width: float = size.x - Palette.S32
	draw_string(ThemeBuilder.semibold(), Vector2(Palette.S16, middle.y + 20.0), title,
			HORIZONTAL_ALIGNMENT_CENTER, width, Palette.FONT_TITLE, Palette.TEXT)
	draw_string(ThemeBuilder.regular(), Vector2(Palette.S16, middle.y + 46.0),
			"Each PC starts with a case. Put it here.", HORIZONTAL_ALIGNMENT_CENTER, width,
			Palette.FONT_BODY, Palette.TEXT_DIM)


## The name on a small dark plate, so that it is clear on the drawing of the board.
func _draw_name() -> void:
	var font: Font = ThemeBuilder.semibold()
	var extent: Vector2 = font.get_string_size(
			title, HORIZONTAL_ALIGNMENT_LEFT, -1.0, Palette.FONT_SMALL)
	var plate: Vector2 = extent + Vector2(Palette.S12, Palette.S4)
	var middle: Vector2 = size / 2.0
	if slot == "cpu":
		middle.y = size.y + plate.y / 2.0 + Palette.S4
	elif slot == "cooler":
		middle.y = plate.y / 2.0 + Palette.S8
	draw_set_transform(middle.round(), -PI / 2.0 if is_upright else 0.0)
	draw_style_box(_box(Palette.PANEL, Palette.LINE_HIGH, 1), Rect2(-plate / 2.0, plate))
	var down: float = (font.get_ascent(Palette.FONT_SMALL) - font.get_descent(Palette.FONT_SMALL)) / 2.0
	draw_string(font, Vector2(-extent.x / 2.0, down).round(), title, HORIZONTAL_ALIGNMENT_LEFT, -1.0,
			Palette.FONT_SMALL, Palette.TEXT)
	draw_set_transform(Vector2.ZERO)


func _draw_light() -> void:
	for box: Rect2 in boxes:
		var real: Rect2 = Rect2(box.position * _scale, box.size * _scale)
		if fits:
			var pulse: float = 1.0 if is_target else 0.7 + 0.3 * sin(_time * 5.0)
			for step: int in 5:
				_light.draw_style_box(
						_box(Palette.fade(Palette.AMBER, 0.0),
							Palette.fade(Palette.AMBER, (0.34 - 0.06 * float(step)) * pulse), 3),
						real.grow(4.0 + float(step) * 3.0))
			_light.draw_style_box(
					_box(Palette.fade(Palette.AMBER, 0.4 if is_target else 0.2 * pulse),
						Palette.fade(Palette.AMBER_HIGH, 0.5 + 0.5 * pulse), 2), real.grow(2.0))
		if _spark > 0.0:
			var far: float = (1.0 - _spark) * 22.0
			_light.draw_style_box(
					_box(Palette.fade(Palette.AMBER_HIGH, 0.28 * _spark),
						Palette.fade(Palette.AMBER_HIGH, 0.9 * _spark), 2), real.grow(far))


func _box(fill: Color, line: Color, width: int) -> StyleBoxFlat:
	var made: StyleBoxFlat = StyleBoxFlat.new()
	made.bg_color = fill
	made.draw_center = fill.a > 0.0
	made.border_color = line
	made.set_border_width_all(width)
	made.set_corner_radius_all(Palette.CORNER_SMALL)
	return made
