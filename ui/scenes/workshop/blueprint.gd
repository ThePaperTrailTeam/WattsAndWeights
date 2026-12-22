class_name Blueprint
extends Control
## The drawing of the workshop: the blue paper, the case from above with its parts, the empty
## places with their numbers, and the part in the hand. It fills the scene, so that the part
## in the hand can move over each other thing.

## The player pushed a place.
signal place_pushed(place: PlaceView)

## The paper and the area of the case in a window of 1280 x 720.
const SHEET_AT: Vector2 = Vector2(10.0, 10.0)
const CASE_AREA: Rect2 = Rect2(326.0, 60.0, 465.0, 546.0)
const BASE: Vector2 = Vector2(1280.0, 720.0)
## A part that the player lets go this near to its place goes in, in pixels.
const REACH: float = 44.0
const HAND_TURN: float = -5.0
const MESSAGE_SECONDS: float = 8.0
const MESSAGE_WIDTH: float = 240.0

var places: Array[PlaceView] = []
var message_box: PanelContainer
var message_label: Label
## The text above the case.
var title: String = "":
	set(value):
		if value != title:
			title = value
			_sheet.queue_redraw()

var _desk: BuildDesk
var _sheet: StatusBar.Value
var _parts: Control
var _spots: Control
var _notes: StatusBar.Value
var _over: Control
var _hand: PartArt
var _scale: float = 1.0
var _origin: Vector2 = CASE_AREA.position
## The picture of each part of the build, by its first place.
var _pictures: Dictionary[String, PartArt] = {}
var _powered: bool = false
var _message_tween: Tween
var _message_place: Rect2


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet = _layer(_paint_sheet)
	_parts = _plain()
	_spots = _plain()
	_notes = _layer(_paint_notes)
	_over = _plain()
	message_box = PanelContainer.new()
	message_box.theme = PaperTheme.build()
	message_box.add_theme_stylebox_override("panel", Metal.sheet(Tone.PAPER, 10.0))
	message_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	message_box.visible = false
	message_label = UiKit.paragraph("")
	message_box.add_child(message_label)
	_over.add_child(message_box)
	message_box.minimum_size_changed.connect(_place_message)


## Draws the desk again. Each part gets its place.
func show_desk(desk: BuildDesk) -> void:
	_desk = desk
	_find_scale()
	UiKit.clear(_parts)
	UiKit.clear(_spots)
	_pictures.clear()
	places.clear()
	_add_pictures()
	# A place that comes later is above, so the pointer finds it first.
	for slot: String in ["case", "psu", "storage", "motherboard"]:
		_add_places(slot)
	var has_cooler: bool = desk.part_at("cooler") != null
	for slot: String in (["cpu", "cooler"] if has_cooler else ["cooler", "cpu"]):
		_add_places(slot)
	_add_places("memory")
	_add_places("gpu")
	_sheet.queue_redraw()
	_notes.queue_redraw()


## The place for a part, or null.
func find_place(slot: String, index: int = 0) -> PlaceView:
	for place: PlaceView in places:
		if place.slot == slot and place.index == index:
			return place
	return null


## The place that gets the part of the hand at this point, or null.
func target_at(point: Vector2) -> PlaceView:
	var hand: Part = _desk.hand
	if hand == null:
		return null
	if hand.type == "case" and _desk.part_at("case") == null and case_area().has_point(point):
		return find_place("case")
	var best: PlaceView = null
	var best_distance: float = INF
	for place: PlaceView in places:
		if place.slot != hand.type:
			continue
		var distance: float = place.distance_to(point)
		if distance > REACH:
			continue
		# A place that takes the part is better than a place that is full.
		if not place.fits:
			distance += REACH * 2.0
		if distance < best_distance:
			best = place
			best_distance = distance
	return best


## The area in which the case can be.
func case_area() -> Rect2:
	return Rect2(CASE_AREA.position, CASE_AREA.size + (size - BASE).max(Vector2.ZERO))


## The outline of the case on the paper. A wide window has free paper at its two sides.
func case_box() -> Rect2:
	return _px(PlaceView.place_mm(_desk, "case", 0)) if _desk != null else CASE_AREA


## Moves the picture of the hand. The place below it shows that it takes the part.
func move_hand(point: Vector2) -> void:
	if _desk.hand == null:
		return
	if _hand == null:
		_hand = PartArt.new()
		_hand.part = _desk.hand
		_hand.px_per_mm = _scale
		_hand.lifted = true
		_hand.size = _hand.get_minimum_size()
		_hand.pivot_offset = _hand.size / 2.0
		_hand.rotation = deg_to_rad(HAND_TURN)
		_over.add_child(_hand)
		# A message stays on top of the part.
		_over.move_child(_hand, 0)
	_hand.position = (point - _hand.size / 2.0).round()
	var target: PlaceView = target_at(point)
	for place: PlaceView in places:
		var is_kit: bool = target != null and target.fits and place.slot == "memory" \
				and target.slot == "memory"
		place.is_target = place.fits and (place == target or is_kit)
	_notes.queue_redraw()


## Removes the picture of the hand, because the part is in its place.
func drop_hand() -> void:
	if _hand != null:
		_hand.queue_free()
		_hand = null
	_notes.queue_redraw()


## The picture goes to a point, such as the row of the part, and disappears. A refused part
## shakes first.
func send_hand(find_home: Callable, is_refused: bool) -> void:
	var flying: PartArt = _hand
	_hand = null
	_notes.queue_redraw()
	if flying == null:
		return
	if not is_inside_tree():
		flying.queue_free()
		return
	flying.refused = is_refused
	var tween: Tween = flying.create_tween()
	tween.tween_interval(0.37 if is_refused else 0.02)
	tween.tween_callback(func() -> void:
		var home: Vector2 = find_home.call()
		var move: Tween = flying.create_tween().set_parallel()
		move.tween_property(flying, "position", home - flying.size / 2.0, 0.24) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		move.tween_property(flying, "scale", Vector2(0.25, 0.25), 0.24)
		move.chain().tween_callback(flying.queue_free))


## A small bounce of a part that went into its place.
func bounce(slot: String, index: int) -> void:
	var picture: PartArt = _pictures.get("%s %d" % [slot, index])
	if picture == null or not is_inside_tree():
		return
	picture.pivot_offset = picture.size / 2.0
	picture.scale = Vector2(1.06, 1.06)
	picture.create_tween().tween_property(picture, "scale", Vector2.ONE, 0.18) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Turns the fans and the lights on or off, for the test bench.
func set_power(is_on: bool) -> void:
	_powered = is_on
	for picture: PartArt in _pictures.values():
		_give_power(picture)


## A text next to a place, or in the middle if `place` is null.
func show_message(text: String, place: PlaceView = null) -> void:
	message_label.text = text
	var wide: float = Ink.width_of(ArtFonts.sans_medium(), text, 14)
	message_label.custom_minimum_size.x = minf(ceilf(wide) + 2.0, MESSAGE_WIDTH)
	message_box.visible = true
	_message_place = Rect2(case_area().get_center(), Vector2.ZERO) if place == null \
			else Rect2(place.position, place.size)
	if place != null and place.slot == "case":
		_message_place = Rect2(_message_place.get_center() + Vector2(0.0, 60.0), Vector2.ZERO)
	_place_message()
	if _message_tween != null:
		_message_tween.kill()
	message_box.modulate.a = 1.0
	if not is_inside_tree():
		return
	_message_tween = create_tween()
	_message_tween.tween_interval(MESSAGE_SECONDS)
	_message_tween.tween_property(message_box, "modulate:a", 0.0, 0.3)
	_message_tween.tween_callback(hide_message)


func hide_message() -> void:
	message_box.visible = false


# ---------------------------------------------------------------- the parts and the places

func _find_scale() -> void:
	var real: Vector2 = PlaceView.place_mm(_desk, "case", 0).size
	var area: Rect2 = case_area()
	_scale = maxf(minf(area.size.x / real.x, area.size.y / real.y), 0.1)
	_origin = Vector2(area.get_center().x - real.x * _scale / 2.0, area.position.y).round()


func _px(place: Rect2) -> Rect2:
	return Rect2(_origin + place.position * _scale, place.size * _scale)


## The pictures from the back to the front, with the rules of `PartSizes`.
func _add_pictures() -> void:
	for slot: String in ["case", "psu", "storage", "motherboard", "cpu", "memory", "cooler", "gpu"]:
		var done: Array[int] = []
		for index: int in _desk.places(slot):
			var part: Part = _desk.part_at(slot, index)
			if part == null or done.has(index):
				continue
			var picture: PartArt = PartArt.new()
			picture.part = part
			picture.view = PartArt.View.INSTALLED if PcBuild.MANY.has(slot) else PartArt.View.FREE
			picture.px_per_mm = _scale
			var at: Vector2 = PlaceView.place_mm(_desk, slot, index).position
			if slot == "memory":
				# One picture shows all sticks of a kit. It starts at the first slot.
				picture.places = _desk.kit_places(index)
				done.assign(picture.places)
				var board: Part = _desk.part_at("motherboard")
				at = PartSizes.BOARD_AT + Vector2(PartSizes.memory_x(board), PartSizes.MEMORY_Y)
			picture.size = picture.get_minimum_size()
			picture.position = _origin + at * _scale - Vector2(PartArt.PAD, PartArt.PAD)
			_give_power(picture)
			_parts.add_child(picture)
			for used: int in (done if slot == "memory" else ([index] as Array[int])):
				_pictures["%s %d" % [slot, used]] = picture


func _give_power(picture: PartArt) -> void:
	picture.load = 0.9 if _powered else 0.0
	picture.fan_speed = MachineArt.FAN_FULL if _powered else 0.0
	picture.powered = _powered


func _add_places(slot: String) -> void:
	for index: int in _desk.places(slot):
		var place: PlaceView = PlaceView.new()
		place.slot = slot
		place.index = index
		place.part = _desk.part_at(slot, index)
		place.fits = _desk.fits(slot, index)
		var rect: Rect2 = _px(PlaceView.place_mm(_desk, slot, index))
		place.position = rect.position
		place.size = rect.size
		place.tooltip_text = "%d. %s: %s" % [BuildDesk.number_of(slot), PartFacts.NAMES[slot],
			BuildDesk.STEPS[slot] if place.part == null
			else "%s. Drag it out, or click it." % place.part.name]
		if _desk.hand != null and place.part == null and not place.fits:
			# The other places step back, so that the correct one is easy to find.
			place.modulate.a = 0.35
		place.button_down.connect(func() -> void: place_pushed.emit(place))
		places.append(place)
		_spots.add_child(place)


# ---------------------------------------------------------------- the drawing

func _paint_sheet(ink: Ink) -> void:
	var paper: Color = Tone.PAPER
	ink.box(Rect2(Vector2.ZERO, size), paper)
	var sheet: Rect2 = Rect2(SHEET_AT, size - SHEET_AT - Vector2(10.0, 8.0))
	# The blue plate of the print is not exactly on its place.
	ink.box(Rect2(sheet.position + Vector2(1.6, 1.1), sheet.size), Tone.BLUE)
	var x: float = sheet.position.x + 40.0
	while x < sheet.end.x:
		ink.box(Rect2(x, sheet.position.y + 1.0, 1.0, sheet.size.y), Tone.BLUE_HIGH)
		x += 40.0
	var y: float = sheet.position.y + 40.0
	while y < sheet.end.y:
		ink.box(Rect2(sheet.position.x + 2.0, y, sheet.size.x, 1.0), Tone.BLUE_HIGH)
		y += 40.0
	ink.frame(sheet.grow(-6.0), paper, 2.2)
	ink.frame(sheet.grow(-11.0), paper, 1.0)
	if _desk == null:
		return
	var box: Rect2 = _px(PlaceView.place_mm(_desk, "case", 0))
	if _desk.part_at("case") != null:
		ink.box(Rect2(box.position + Vector2(9.0, 9.0), box.size), Tone.PRINT)
	ink.text(ArtFonts.head(), box.position + Vector2(0.0, -9.0), title, 14, paper)
	_paint_size(ink, box)


## The width of the case, as on a technical drawing.
func _paint_size(ink: Ink, box: Rect2) -> void:
	var low: float = box.end.y + 28.0
	ink.line(Vector2(box.position.x, low), Vector2(box.end.x, low), Tone.PAPER, 1.0)
	for end: float in [box.position.x, box.end.x]:
		ink.line(Vector2(end, box.end.y + 12.0), Vector2(end, low + 7.0), Tone.PAPER, 1.0)
	_arrow(ink, Vector2(box.position.x, low), Vector2.RIGHT, 7.0)
	_arrow(ink, Vector2(box.end.x, low), Vector2.LEFT, 7.0)
	var text: String = "%d mm" % roundi(box.size.x / _scale)
	var wide: float = Ink.width_of(ArtFonts.typed_bold(), text, 13)
	ink.box(Rect2(box.get_center().x - wide / 2.0 - 8.0, low - 8.0, wide + 16.0, 16.0), Tone.BLUE)
	ink.text_center(ArtFonts.typed_bold(), Vector2(box.get_center().x, low + 4.5), text, 13, Tone.PAPER)


## The numbers of the empty places, and the lines from the hand to its place.
func _paint_notes(ink: Ink) -> void:
	if _desk == null:
		return
	if _desk.part_at("case") == null:
		var middle: Vector2 = _px(PlaceView.place_mm(_desk, "case", 0)).get_center()
		_balloon(ink, 1, middle + Vector2(0.0, -34.0), middle + Vector2(0.0, -34.0))
		ink.text_center(ArtFonts.head_tight(), middle + Vector2(0.0, 14.0), "CASE", 30, Tone.PAPER)
		ink.text_center(ArtFonts.sans_medium(), middle + Vector2(0.0, 38.0),
				"Each PC starts with a case. Put it here.", 14, Tone.PAPER)
	else:
		for slot: String in BuildDesk.ORDER:
			_paint_number(ink, slot)
	if _hand != null and _desk.hand != null:
		_paint_way(ink)


## The number of the first empty place of a type. A PC with one card, drive, or kit has what
## it needs, so its other places have no number.
func _paint_number(ink: Ink, slot: String) -> void:
	if slot == "case" or not _desk.build.parts_in(slot).is_empty():
		return
	var count: int = _desk.places(slot)
	if count == 0:
		return
	var place: Rect2 = _px(PlaceView.place_mm(_desk, slot, count - 1 if slot == "memory" else 0))
	var at: Vector2 = place.position
	var to: Vector2 = place.position
	match slot:
		"memory":
			at += Vector2(place.size.x + 30.0, -8.0)
			to += Vector2(place.size.x, 14.0)
		"storage":
			at += Vector2(place.size.x - 6.0, -30.0)
			to += Vector2(place.size.x - 22.0, 2.0)
		"gpu":
			at += Vector2(-22.0, place.size.y + 24.0)
			to += Vector2(8.0, place.size.y - 4.0)
		"psu":
			at += Vector2(-2.0, -22.0)
			to += Vector2(22.0, 6.0)
		"motherboard":
			at += Vector2(26.0, 34.0)
			to += Vector2(2.0, 14.0)
		"cpu":
			at += Vector2(-30.0, -18.0)
			to += Vector2(4.0, 6.0)
		"cooler":
			at += Vector2(-16.0, place.size.y - 8.0)
			to += Vector2(10.0, place.size.y - 22.0)
	_balloon(ink, BuildDesk.number_of(slot), at, to)


## Two dashed lines lead from the part in the hand to the nearest place that takes it.
func _paint_way(ink: Ink) -> void:
	var body: Rect2 = Rect2(_hand.position, _hand.size).grow(-PartArt.PAD)
	var goal: Rect2 = Rect2()
	var nearest: float = INF
	for place: PlaceView in places:
		if not place.fits:
			continue
		var area: Rect2 = Rect2(place.position, place.size)
		if place.slot == "memory":
			# A kit goes into all of its slots together.
			goal = area if not goal.has_area() else goal.merge(area)
			continue
		var distance: float = place.distance_to(body.get_center())
		if distance < nearest:
			nearest = distance
			goal = area
	if not goal.has_area() or goal.has_point(body.get_center()):
		return
	var way: Vector2 = (goal.get_center() - body.get_center()).normalized()
	var is_flat: bool = absf(way.x) > absf(way.y)
	for side: float in [0.0, 1.0]:
		# The lines join the two corners at the sides, so they do not cross the part.
		var corner: Vector2 = Vector2(side, 1.0 - side if way.x * way.y > 0.0 else side)
		if is_flat and absf(way.y) < 0.2:
			corner = Vector2(0.0 if way.x < 0.0 else 1.0, side)
		var from: Vector2 = body.position + body.size * corner
		var to: Vector2 = goal.position + goal.size * corner
		if is_flat and absf(way.y) < 0.2:
			to = goal.position + goal.size * Vector2(1.0 - corner.x, side)
		ink.dashes(PackedVector2Array([from, to]), Tone.PRINT, 3.4, 5.0, 4.0)
		ink.dashes(PackedVector2Array([from, to]), Tone.PAPER, 1.5, 5.0, 4.0)


func _balloon(ink: Ink, number: int, at: Vector2, to: Vector2) -> void:
	if at != to:
		ink.line(at, to, Tone.PRINT, 3.4)
		ink.line(at, to, Tone.PAPER, 1.3)
		ink.disc(to, 3.0, Tone.PAPER)
	ink.disc(at, 11.0, Tone.BLUE)
	ink.ring(at, 10.3, Tone.PAPER, 1.5)
	ink.text_center(ArtFonts.head_tight(), at + Vector2(0.0, 5.5), str(number), 15, Tone.PAPER)


func _arrow(ink: Ink, tip: Vector2, way: Vector2, long: float) -> void:
	var side: Vector2 = way.orthogonal() * long * 0.45
	ink.fill(PackedVector2Array([tip, tip + way * long + side, tip + way * long - side]), Tone.PAPER)


## Puts the message next to its place. Its height is known only after a layout, so this runs
## again when the box gets its height.
func _place_message() -> void:
	if not message_box.visible:
		return
	message_box.reset_size()
	var box: Vector2 = message_box.size
	var place: Rect2 = _message_place
	var area: Rect2 = case_area()
	var at: Vector2 = place.position - box / 2.0
	if place.has_area():
		at = Vector2(place.end.x + 16.0, place.get_center().y - box.y / 2.0)
		if at.x + box.x > area.end.x + 20.0:
			at = Vector2(place.get_center().x - box.x / 2.0, place.end.y + 14.0)
		if at.y + box.y > area.end.y:
			at.y = place.position.y - box.y - 14.0
	if _desk != null and _desk.part_at("case") == null:
		# The text of the empty case stands in the middle, so the message goes below it.
		at = Vector2(area.get_center().x - box.x / 2.0, area.get_center().y + 56.0)
	message_box.position = at.clamp(area.position, (area.end + Vector2(20.0, 0.0) - box).max(area.position)).round()


func _plain() -> Control:
	var made: Control = Control.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(made)
	return made


func _layer(paint: Callable) -> StatusBar.Value:
	var made: StatusBar.Value = StatusBar.Value.new()
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	made.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	made.paint = paint
	add_child(made)
	return made
