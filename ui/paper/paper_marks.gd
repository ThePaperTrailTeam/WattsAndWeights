class_name PaperMarks
extends Control
## The marks of the pages at the top of a sheet: a row of short names. A pen drew a box
## around the name of the page that shows. The left key and the right key go to the next
## page, and a click on a name opens its page. With many names, the row has two lines.

## The player selected a page.
signal mark_chosen(id: String)

const LETTER: int = 13
const GAP: float = 7.0
const ROW: float = 26.0

## The names for the code, and the texts.
var ids: PackedStringArray = PackedStringArray()
var texts: PackedStringArray = PackedStringArray()
var selected: String = "":
	set(value):
		selected = value
		queue_redraw()


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	resized.connect(_fit)


## Gives the pages: the name of each one for the code, its text, and the page that shows.
func set_marks(new_ids: PackedStringArray, new_texts: PackedStringArray, now: String) -> void:
	ids = new_ids.duplicate()
	texts = new_texts.duplicate()
	selected = now
	_fit()


## The area of each name, in the order of the names.
func rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	var px: int = TextSize.px(LETTER)
	var at: Vector2 = Vector2(2.0, 0.0)
	var room: float = size.x if size.x > 0.0 else 348.0
	for text: String in texts:
		var wide: float = ArtFonts.head().get_string_size(Language.of(text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px).x + 10.0
		if at.x + wide > room and at.x > 2.0:
			at = Vector2(2.0, at.y + ROW)
		out.append(Rect2(at, Vector2(wide, ROW - 4.0)))
		at.x += wide + GAP
	return out


func _fit() -> void:
	var areas: Array[Rect2] = rects()
	custom_minimum_size = Vector2(0.0, (areas[areas.size() - 1].end.y if not areas.is_empty() else ROW) + 8.0)
	queue_redraw()


## Goes to the next page (1) or to the page before (-1).
func step(way: int) -> void:
	if ids.is_empty():
		return
	var index: int = clampi(maxi(ids.find(selected), 0) + way, 0, ids.size() - 1)
	if ids[index] != selected:
		selected = ids[index]
		mark_chosen.emit(selected)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			var areas: Array[Rect2] = rects()
			for index: int in areas.size():
				if areas[index].grow(GAP / 2.0).has_point(button.position):
					if is_inside_tree():
						grab_focus()
					accept_event()
					if ids[index] != selected:
						selected = ids[index]
						mark_chosen.emit(selected)
					return
	elif event.is_action_pressed("ui_left", true):
		step(-1)
		accept_event()
	elif event.is_action_pressed("ui_right", true):
		step(1)
		accept_event()


func _draw() -> void:
	var item: RID = get_canvas_item()
	var px: int = TextSize.px(LETTER)
	var areas: Array[Rect2] = rects()
	for index: int in areas.size():
		var area: Rect2 = areas[index]
		var is_on: bool = ids[index] == selected
		if is_on and has_focus():
			PaperArt.marker(item, area.grow(1.0), PaperTheme.MARKER)
		if is_on:
			PaperArt.pen_frame(item, area, PaperTheme.FOCUS, 1.4)
		draw_string(ArtFonts.head(), Vector2(area.position.x + 5.0, area.position.y + float(px) * 1.2), Language.of(texts[index]),
				HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, PaperTheme.FOCUS if is_on else PaperTheme.INK)
	# The line below the marks is the top edge of the page.
	var low: float = (areas[areas.size() - 1].end.y if not areas.is_empty() else ROW) + 4.0
	draw_line(Vector2(0.0, low), Vector2(size.x, low + 1.0), PaperTheme.INK, 1.0, true)
