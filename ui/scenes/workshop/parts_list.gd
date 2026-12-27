class_name PartsList
extends Control
## The list of the parts of the PC, on the paper that lies beside the case. A click on a type
## that the player does not have opens the shop. The stamps tell the owner and the test.
##
## The writing lies in the plane of the paper: each word has its place on the paper in millimeters, and
## `BenchLayout` says where the view shows it. The ink makes the paper darker, so it has the light of
## the room.

signal shop_wanted(type: String)

const INK: Shader = preload("res://ui/scenes/garage/note_ink.gdshader")
## The empty edge at the left and at the right of the paper, and the gap below the clip, in millimeters.
const MARGIN: float = 11.0
const CLIP_GAP: float = 3.0
## The height of the letters in millimeters: the name of the PC, a row, and a stamp. And a row with the
## setting for large text.
const TITLE: float = 21.0
const LETTER: float = 17.0
const LARGE_LETTER: float = 19.0
const STAMP: float = 17.0
## The empty space at the left and at the right of the word in a stamp, and the turns of the two stamps.
const STAMP_EDGE: float = 6.0
const STAMP_TURNS: Vector2 = Vector2(-5.0, 4.0)
## The step from one row to the next one, and the height of the space for the stamps.
const ROW: float = 25.0
const STAMPS: float = 38.0

var rows: Dictionary[String, Row] = {}

## True while the garage has no power. The paper is dark then, so the pen is light.
var is_dark: bool = false:
	set(value):
		if value != is_dark:
			is_dark = value
			# A dark paper takes light ink, and no ink can make a paper lighter.
			material = null if is_dark else _ink
			queue_redraw()
			for type: String in rows:
				rows[type].queue_redraw()

var _ink: ShaderMaterial = ShaderMaterial.new()
## The size of the view of the bench.
var _view: Vector2 = Vector2.ZERO
var _names: Dictionary[String, String] = {}
var _states: Dictionary[String, String] = {}
var _title: String = ""
var owner_stamp: String = ""
var test_stamp: String = "":
	set(value):
		if value != test_stamp:
			test_stamp = value
			queue_redraw()


## One row. It takes the pointer only on its own strip of the paper.
class Row:
	extends StatusBar.Item
	var strip: PackedVector2Array = PackedVector2Array()

	func _has_point(point: Vector2) -> bool:
		return Geometry2D.is_point_in_polygon(point, strip)


func _init() -> void:
	_ink.shader = INK
	material = _ink
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index: int in BuildDesk.ORDER.size():
		var type: String = BuildDesk.ORDER[index]
		var row: Row = Row.new()
		row.use_parent_material = true
		row.focus_mode = Control.FOCUS_NONE
		row.paint = _paint_row.bind(type)
		row.pressed.connect(func() -> void:
			if _states[type] == "buy":
				shop_wanted.emit(type))
		rows[type] = row
		_names[type] = ""
		_states[type] = ""
		add_child(row)


## Puts the list on its paper in a view of this size.
func lay(view: Vector2) -> void:
	_view = view
	var paper: Rect2 = BenchLayout.list_rect(view)
	position = paper.position
	size = paper.size
	for index: int in BuildDesk.ORDER.size():
		var row: Row = rows[BuildDesk.ORDER[index]]
		var strip: PackedVector2Array = _corners(row_area(index))
		var area: Rect2 = _bounds(strip)
		row.position = area.position - position
		row.size = area.size
		row.strip = Transform2D(0.0, -area.position) * strip
		row.queue_redraw()
	queue_redraw()


## The height of the base line of the name of the PC, below the clip.
static func title_line() -> float:
	return BenchLayout.list_clear() + CLIP_GAP + ArtFonts.HAND_INK.x * TITLE


## The strip of the paper for one row, in millimeters.
static func row_area(index: int) -> Rect2:
	return Rect2(MARGIN - 3.0, title_line() + 6.0 + float(index) * ROW, BenchLayout.LIST.x * 1000.0 - 2.0 * MARGIN + 6.0, ROW)


static func letter() -> float:
	return LARGE_LETTER if TextSize.is_large else LETTER


## The width of a word in millimeters, with letters of this height.
static func wide(font: Font, text: String, high: float) -> float:
	return font.get_string_size(Language.of(text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 100).x * high / 100.0


func _corners(area: Rect2) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for corner: Vector2 in Ink.corners(area):
		out.append(BenchLayout.project(BenchLayout.list_point(corner), _view))
	return out


static func _bounds(points: PackedVector2Array) -> Rect2:
	var out: Rect2 = Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		out = out.expand(point)
	return out


## The state of a type: `in place`, `in hand`, `free`, `on the way`,
## `buy`, or `keep` for a part that the customer wants to keep.
func state_of(type: String) -> String:
	return _states[type]


func show_desk(state: GameState, desk: BuildDesk, title: String) -> void:
	var free: Dictionary[String, String] = {}
	for id: String in desk.free_ids():
		var part: Part = desk.find(id)
		if not free.has(part.type) and not desk.known_dead.has(id):
			free[part.type] = part.name
	var ordered: Dictionary[String, String] = {}
	for order: Dictionary in state.orders:
		var part: Part = state.catalog.find(order["part_id"])
		ordered[part.type] = part.name
	for type: String in rows:
		var parts: Array[Part] = desk.build.parts_in(type)
		var name: String = ""
		var now: String = "buy"
		var tip: String = PartFacts.PURPOSES[type]
		if desk.hand != null and desk.hand.type == type:
			name = desk.hand.name
			now = "in hand"
		elif not parts.is_empty():
			name = _join(parts, type)
			now = "keep" if desk.is_closed(type) else "in place"
			tip = "\n".join(parts.map(func(part: Part) -> String: return part.name))
		elif free.has(type):
			name = free[type]
			now = "free"
		elif ordered.has(type):
			name = ordered[type]
			now = "on the way"
		else:
			tip += "\nClick to see %s in the shop." % PartFacts.PLURALS[type].to_lower()
		rows[type].mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if now == "buy" \
				else Control.CURSOR_ARROW
		rows[type].tooltip_text = tip
		if name != _names[type] or now != _states[type]:
			_names[type] = name
			_states[type] = now
			rows[type].queue_redraw()
	_title = title
	owner_stamp = "CUSTOMER" if desk.is_repair else ""
	queue_redraw()


## Two equal parts have one name and a number. Different parts have their number only.
func _join(parts: Array[Part], type: String) -> String:
	if parts.size() == 1:
		return parts[0].name
	if parts.all(func(part: Part) -> bool: return part.id == parts[0].id):
		return "%d x %s" % [parts.size(), parts[0].name]
	return "%d %s" % [parts.size(), PartFacts.PLURALS[type].to_lower()]


func _draw() -> void:
	if _view.x <= 0.0:
		return
	var blue: Color = _pen(PaperTheme.FOCUS)
	var room: float = BenchLayout.LIST.x * 1000.0 - 2.0 * MARGIN
	_write(self, ArtFonts.hand(), Vector2(MARGIN, title_line()), cut(_title, TITLE, room), TITLE, blue)
	for text: String in [owner_stamp, test_stamp]:
		if text.is_empty():
			continue
		var is_owner: bool = text == owner_stamp
		var color: Color = _pen(PaperTheme.FOCUS if is_owner or text == "PASSED" else PaperTheme.BAD)
		var box: Rect2 = stamp_area(text, is_owner)
		var middle: Vector2 = box.get_center()
		var page: Transform2D = _page(self, middle) * Transform2D(deg_to_rad(STAMP_TURNS.x if is_owner else STAMP_TURNS.y), middle)
		draw_set_transform_matrix(page)
		draw_rect(Rect2(-box.size / 2.0, box.size), color, false, 2.2)
		_write_with(self, page, ArtFonts.head_tight(), Vector2(STAMP_EDGE - box.size.x / 2.0, STAMP * 0.36), text, STAMP, color)
	draw_set_transform_matrix(Transform2D.IDENTITY)


## The area of a stamp at the low end of the paper, in millimeters, before its small turn.
static func stamp_area(text: String, is_owner: bool) -> Rect2:
	var paper: Vector2 = BenchLayout.LIST * 1000.0
	var long: float = wide(ArtFonts.head_tight(), text, STAMP) + 2.0 * STAMP_EDGE
	return Rect2(MARGIN if is_owner else paper.x - MARGIN - long, paper.y - STAMPS + 7.0, long, 23.0)


## The text with an end of three dots, if it is wider than `room` millimeters.
static func cut(text: String, high: float, room: float) -> String:
	if wide(ArtFonts.hand(), text, high) <= room:
		return text
	var short: String = text
	while not short.is_empty() and wide(ArtFonts.hand(), short + "...", high) > room:
		short = short.left(-1)
	return short.strip_edges(false) + "..."


func _pen(color: Color) -> Color:
	return Color(Tone.BONE, 0.6 if color == PaperTheme.FAINT else 0.85) if is_dark else color


## The way from the paper to a canvas item of this list, near a point of the paper.
func _page(item: Control, at: Vector2) -> Transform2D:
	var corner: Vector2 = position if item == self else position + item.position
	return Transform2D(0.0, -corner) * BenchLayout.list_page(at, _view)


## Writes a word with its base line on a point of the paper.
func _write(item: Control, font: Font, at: Vector2, text: String, high: float, color: Color) -> void:
	_write_with(item, _page(item, at), font, at, text, high, color)


## The letters have their size in pixels, and only the lean of the paper changes them. So they are sharp.
func _write_with(item: Control, page: Transform2D, font: Font, at: Vector2, text: String, high: float, color: Color) -> void:
	var px: int = maxi(roundi(high * page.x.length()), 5)
	var part: float = high / float(px)
	item.draw_set_transform_matrix(page * Transform2D(Vector2(part, 0.0), Vector2(0.0, part), at))
	item.draw_string(font, Vector2.ZERO, Language.of(text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, px, color)


## The word at the end of a row. An empty word is a tick.
static func word_of(state: String) -> String:
	return {"in hand": "in hand", "free": "here", "on the way": "ordered", "buy": "buy"}.get(state, "")


func _paint_row(_ink_now: Ink, me: Button, type: String) -> void:
	if _view.x <= 0.0:
		return
	var state: String = _states[type]
	var color: Color = _pen(PaperTheme.INK if state != "keep" else PaperTheme.FAINT)
	var area: Rect2 = row_area(BuildDesk.ORDER.find(type))
	var high: float = letter()
	var base: Vector2 = Vector2(MARGIN, area.position.y + ROW * 0.72)
	var end: float = BenchLayout.LIST.x * 1000.0 - MARGIN
	if me.is_hovered() and state == "buy":
		me.draw_set_transform_matrix(_page(me, area.get_center()))
		me.draw_rect(area.grow_individual(0.0, -2.0, 0.0, -2.0), PaperTheme.MARKER)
	_write(me, ArtFonts.hand(), base, PartFacts.NAMES[type], high, color)
	var word: String = word_of(state)
	if word.is_empty():
		# A tick of the pen.
		var tick: Vector2 = Vector2(end, base.y)
		me.draw_set_transform_matrix(_page(me, tick))
		me.draw_polyline(PackedVector2Array([tick + Vector2(-17.0, -6.0), tick + Vector2(-11.0, 1.0), tick + Vector2(0.0, -14.0)]), color, 2.4, true)
		return
	var long: float = wide(ArtFonts.hand(), word, high)
	var tone: Color = _pen(PaperTheme.FOCUS if state == "buy" else PaperTheme.FAINT)
	_write(me, ArtFonts.hand(), Vector2(end - long, base.y), word, high, tone)
	if state == "buy":
		me.draw_set_transform_matrix(_page(me, Vector2(end, base.y)))
		me.draw_line(Vector2(end - long, base.y + 3.0), Vector2(end, base.y + 2.0), tone, 1.4, true)
