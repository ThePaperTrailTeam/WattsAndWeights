class_name OsList
extends Control
## A list with column heads. It draws only the rows that show, so a long list costs the same
## as a short one. The arrows, Page Up, Page Down, Home, and End move the selection.
##
## Set `columns` one time, and give the rows with `show_rows`. The selection stays on its id.

## The player selected a row with the pointer or the keyboard.
signal picked(id: String)
## The player pushed Return, or clicked two times on a row.
signal activated(id: String)
signal head_pressed(column: int)

const HEAD: float = 23.0
## The smallest letters of a title that is too wide for its column.
const SMALLEST_HEAD: int = 11
const LINE: float = 21.0
const EDGE: float = 2.0
const BAR: float = 16.0
const SIZE: int = 14


class Column:
	var title: String
	## The smallest width, and the share of the free width that the column gets.
	var width: float
	var share: float
	## A number stands at the right side, in the type of the numbers.
	var is_number: bool
	## The text has a frame, as from a rubber stamp.
	var is_stamp: bool = false

	static func make(new_title: String, new_width: float, new_share: float,
			new_is_number: bool = false) -> Column:
		var made: Column = Column.new()
		made.title = new_title
		made.width = new_width
		made.share = new_share
		made.is_number = new_is_number
		return made


class Row:
	var id: String
	var cells: PackedStringArray
	## A quiet row has a weak color: the player cannot use it now.
	var is_quiet: bool = false
	## A strong row has bold text, such as a mail that nobody read.
	var is_strong: bool = false

	static func make(new_id: String, new_cells: PackedStringArray, new_quiet: bool = false) -> Row:
		var made: Row = Row.new()
		made.id = new_id
		made.cells = new_cells
		made.is_quiet = new_quiet
		return made


var columns: Array[Column] = []
var rows: Array[Row] = []
## The id of the selected row, or an empty text.
var selected: String = ""
## The column of the present order, or -1. Its head has an arrow.
var sort_column: int = -1
var is_reversed: bool = false
## The text of a list with no row.
var empty_text: String = ""

var _bar: VScrollBar
var _hovered: int = -1


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	_bar = VScrollBar.new()
	_bar.step = 1.0
	_bar.value_changed.connect(func(_value: float) -> void: queue_redraw())
	add_child(_bar)
	resized.connect(_layout)
	mouse_exited.connect(func() -> void: _hover(-1))
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func show_rows(new_rows: Array[Row]) -> void:
	rows = new_rows
	_hovered = -1
	if index_of(selected) < 0:
		selected = ""
	_layout()
	queue_redraw()


func index_of(id: String) -> int:
	for index: int in rows.size():
		if rows[index].id == id:
			return index
	return -1


func ids() -> Array[String]:
	var found: Array[String] = []
	for row: Row in rows:
		found.append(row.id)
	return found


## Selects a row and moves the list so that the row shows. It sends no signal.
func select(id: String) -> void:
	var index: int = index_of(id)
	selected = id if index >= 0 else ""
	if index >= 0:
		var count: int = visible_count()
		if index < first_index():
			_bar.value = index
		elif index >= first_index() + count:
			_bar.value = index - count + 1
	queue_redraw()


## The number of full rows that fit.
func visible_count() -> int:
	return maxi(floori((size.y - EDGE * 2.0 - HEAD) / LINE), 1)


func first_index() -> int:
	return int(_bar.value)


## The index of the row at a point of the list, or -1.
func row_at(point: Vector2) -> int:
	if point.y < EDGE + HEAD or point.x > _inside() or point.x < EDGE or point.y > size.y - EDGE:
		return -1
	var index: int = first_index() + floori((point.y - EDGE - HEAD) / LINE)
	return index if index < rows.size() else -1


## The column whose head is at a point of the list, or -1.
func head_at(point: Vector2) -> int:
	if point.y < EDGE or point.y >= EDGE + HEAD:
		return -1
	var places: PackedFloat32Array = _column_places()
	for index: int in columns.size():
		if point.x >= places[index] and point.x < places[index + 1]:
			return index
	return -1


## Moves the selection by some rows, as a key does.
func move(steps: int) -> void:
	if rows.is_empty():
		return
	var index: int = index_of(selected)
	var next: int = clampi(index + steps, 0, rows.size() - 1) if index >= 0 else 0
	if next != index:
		select(rows[next].id)
		picked.emit(selected)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover(row_at((event as InputEventMouseMotion).position))
	elif event is InputEventMouseButton and event.pressed:
		_push(event as InputEventMouseButton)
	elif event.is_action_pressed("ui_down", true):
		_use(1)
	elif event.is_action_pressed("ui_up", true):
		_use(-1)
	elif event.is_action_pressed("ui_page_down", true):
		_use(visible_count())
	elif event.is_action_pressed("ui_page_up", true):
		_use(-visible_count())
	elif event.is_action_pressed("ui_home"):
		_use(-rows.size())
	elif event.is_action_pressed("ui_end"):
		_use(rows.size())
	elif event.is_action_pressed("ui_accept"):
		if not selected.is_empty():
			activated.emit(selected)
		accept_event()


func _use(steps: int) -> void:
	move(steps)
	accept_event()


func _push(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_WHEEL_DOWN:
			_bar.value += 3.0
			accept_event()
		MOUSE_BUTTON_WHEEL_UP:
			_bar.value -= 3.0
			accept_event()
		MOUSE_BUTTON_LEFT:
			var head: int = head_at(event.position)
			if head >= 0:
				head_pressed.emit(head)
				return
			var index: int = row_at(event.position)
			if index < 0:
				return
			var id: String = rows[index].id
			if event.double_click:
				activated.emit(id)
			else:
				select(id)
				picked.emit(id)


func _hover(index: int) -> void:
	if index != _hovered:
		_hovered = index
		queue_redraw()


func _layout() -> void:
	_bar.position = Vector2(size.x - EDGE - BAR, EDGE)
	_bar.size = Vector2(BAR, maxf(size.y - EDGE * 2.0, 0.0))
	_bar.max_value = float(maxi(rows.size(), 1))
	_bar.page = float(mini(visible_count(), maxi(rows.size(), 1)))
	_bar.visible = rows.size() > visible_count()
	if not _bar.visible:
		_bar.value = 0.0
	queue_redraw()


## The right side of the rows.
func _inside() -> float:
	return size.x - EDGE - (BAR if _bar.visible else 0.0)


## The left side of each column, and the right side of the last one.
func _column_places() -> PackedFloat32Array:
	var widths: float = 0.0
	var shares: float = 0.0
	for column: Column in columns:
		widths += column.width
		shares += column.share
	var free: float = maxf(_inside() - EDGE - widths, 0.0)
	var x: float = EDGE
	var places: PackedFloat32Array = PackedFloat32Array([x])
	for column: Column in columns:
		x += column.width + (roundf(free * column.share / shares) if shares > 0.0 else 0.0)
		places.append(x)
	places[-1] = _inside()
	return places


func _draw() -> void:
	var to: RID = get_canvas_item()
	get_theme_stylebox("panel", "Tree").draw(to, Rect2(Vector2.ZERO, size))
	var places: PackedFloat32Array = _column_places()
	var text: Color = get_theme_color("font_color", "Tree")
	var quiet: Color = get_theme_color("font_disabled_color", "Tree")
	var last: int = mini(first_index() + visible_count() + 1, rows.size())
	for index: int in range(first_index(), last):
		_draw_row(to, index, places, quiet if rows[index].is_quiet else text)
	if rows.is_empty():
		draw_multiline_string(get_theme_font("font", "Tree"), Vector2(12.0, EDGE + HEAD + 24.0),
				Language.of(empty_text), HORIZONTAL_ALIGNMENT_LEFT, size.x - 24.0, 14, -1, quiet)
	for index: int in columns.size():
		_draw_head(to, index, places, text)


## The text that the list draws in a cell. It ends with three dots if it is wider than its
## column.
func cell_text(index: int, column: int) -> String:
	return _cell_text(index, column, _column_places())


func _cell_text(index: int, column: int, places: PackedFloat32Array) -> String:
	var text: String = Language.of(rows[index].cells[column])
	if columns[column].is_number:
		return text
	return OsWindow.short(_font_of(index), text, SIZE,
			places[column + 1] - places[column] - 14.0)


func _font_of(index: int) -> Font:
	return get_theme_font("font", "HeadLabel" if rows[index].is_strong else "Tree")


func _draw_row(to: RID, index: int, places: PackedFloat32Array, color: Color) -> void:
	var row: Row = rows[index]
	var y: float = EDGE + HEAD + float(index - first_index()) * LINE
	var line: Rect2 = Rect2(EDGE, y, _inside() - EDGE, LINE)
	if row.id == selected:
		get_theme_stylebox("selected", "Tree").draw(to, line)
		if has_focus(true):
			get_theme_stylebox("cursor", "Tree").draw(to, line.grow(2.0))
		color = get_theme_color("font_selected_color", "Tree")
	elif index == _hovered:
		get_theme_stylebox("hovered", "Tree").draw(to, line)
	for at: int in mini(columns.size(), row.cells.size()):
		if columns[at].is_stamp:
			_draw_stamp(row.cells[at], Vector2((places[at] + places[at + 1]) / 2.0, y), color)
			continue
		var is_number: bool = columns[at].is_number
		var font: Font = get_theme_font("font", "NumberLabel") if is_number else _font_of(index)
		draw_string(font, Vector2(places[at] + 7.0, y + 15.0), _cell_text(index, at, places),
				HORIZONTAL_ALIGNMENT_RIGHT if is_number else HORIZONTAL_ALIGNMENT_LEFT,
				places[at + 1] - places[at] - 14.0, TextSize.px(SIZE), color)


func _draw_stamp(text: String, top: Vector2, color: Color) -> void:
	if text.is_empty():
		return
	var font: Font = get_theme_font("font", "HeadLabel")
	var wide: float = Ink.width_of(font, text, 12)
	var frame: Rect2 = Rect2((top + Vector2(-wide / 2.0 - 6.0, 2.0)).round(),
			Vector2(roundf(wide) + 12.0, LINE - 4.0))
	Ink.new(self).frame(frame, color, 2.0)
	draw_string(font, frame.position + Vector2(6.0, 13.0), Language.of(text), HORIZONTAL_ALIGNMENT_LEFT, -1, TextSize.px(12),
			color)


func _draw_head(to: RID, index: int, places: PackedFloat32Array, color: Color) -> void:
	var box: Rect2 = Rect2(places[index], EDGE, places[index + 1] - places[index], HEAD)
	get_theme_stylebox("title_button_normal", "Tree").draw(to, box)
	var font: Font = get_theme_font("title_button_font", "Tree")
	var title: String = Language.of(columns[index].title)
	var size: int = 14
	while size > SMALLEST_HEAD and Ink.width_of(font, title, size) > box.size.x - 12.0:
		size -= 1
	draw_string(font, box.position + Vector2(7.0, 16.0), title, HORIZONTAL_ALIGNMENT_LEFT,
			box.size.x - 12.0, TextSize.px(size), color)
	if index == sort_column:
		var x: float = minf(box.position.x + 7.0 + Ink.width_of(font, title, size) + 9.0,
				box.end.x - 8.0)
		var y: float = box.get_center().y
		var way: float = 1.0 if is_reversed else -1.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 4.0, y - 2.0 * way), Vector2(x + 4.0, y - 2.0 * way), Vector2(x, y + 2.5 * way),
		]), color)
