class_name PartsList
extends Control
## The list of the parts of the PC, on the paper that lies beside the case. A click on a type
## that the player does not have opens the shop. The stamps tell the owner and the test.

signal shop_wanted(type: String)

const TOP: float = 27.0
const ROW: float = 19.0
## The end of a row, as a share of the width. The paper is narrow at its top.
const RIGHT: float = 0.68

var rows: Dictionary[String, StatusBar.Item] = {}

## True while the garage has no power. The paper is dark then, so the pen is light.
var is_dark: bool = false:
	set(value):
		if value != is_dark:
			is_dark = value
			queue_redraw()
			for type: String in rows:
				rows[type].queue_redraw()

var _names: Dictionary[String, String] = {}
var _states: Dictionary[String, String] = {}
var _title: String = ""
var owner_stamp: String = ""
var test_stamp: String = "":
	set(value):
		if value != test_stamp:
			test_stamp = value
			queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index: int in BuildDesk.ORDER.size():
		var type: String = BuildDesk.ORDER[index]
		var row: StatusBar.Item = StatusBar.Item.new()
		row.focus_mode = Control.FOCUS_NONE
		row.paint = _paint_row.bind(type)
		row.pressed.connect(func() -> void:
			if _states[type] == "buy":
				shop_wanted.emit(type))
		rows[type] = row
		_names[type] = ""
		_states[type] = ""
		add_child(row)
	resized.connect(func() -> void:
		for index: int in BuildDesk.ORDER.size():
			var row: Control = rows[BuildDesk.ORDER[index]]
			row.position = Vector2(0.0, TOP + float(index) * ROW)
			row.size = Vector2(size.x, ROW)
			row.queue_redraw())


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
	var ink: Ink = Ink.new(self)
	ink.text(ArtFonts.hand(), Vector2(_left(20.0), 20.0),
			Ink.cut(ArtFonts.hand(), _title, 20, size.x * 0.62), 20, _pen(PaperTheme.FOCUS))
	for text: String in [owner_stamp, test_stamp]:
		if text.is_empty():
			continue
		var is_owner: bool = text == owner_stamp
		var color: Color = _pen(PaperTheme.FOCUS if is_owner or text == "PASSED" else PaperTheme.BAD)
		var wide: float = Ink.width_of(ArtFonts.head(), text, 16) + 14.0
		var box: Rect2 = Rect2(_left(size.y - 22.0) + (0.0 if is_owner else size.x * 0.74 - wide),
				size.y - 27.0, wide, 23.0)
		ink.tilt(box.get_center(), -5.0 if is_owner else 4.0)
		ink.frame(box, color, 2.0)
		ink.text_center(ArtFonts.head(), box.get_center() + Vector2(0.0, 6.0), text, 16, color)
		ink.upright()


func _pen(color: Color) -> Color:
	return Color(Tone.BONE, 0.6 if color == PaperTheme.FAINT else 0.85) if is_dark else color


## The paper lies on the bench and leans, so its left side goes to the right further down.
func _left(y: float) -> float:
	return 14.0 + 40.0 * y / 210.0


func _paint_row(ink: Ink, me: Button, type: String) -> void:
	var left: float = _left(me.position.y)
	var state: String = _states[type]
	var color: Color = _pen(PaperTheme.INK if state != "keep" else PaperTheme.FAINT)
	if me.is_hovered() and state == "buy":
		ink.box(Rect2(left - 3.0, 1.0, size.x * 0.76, ROW - 1.0), PaperTheme.MARKER)
	ink.text(ArtFonts.sans_medium(), Vector2(left, 14.5), PartFacts.NAMES[type], 13, color)
	var end: float = left + size.x * RIGHT
	if state == "in place" or state == "keep":
		# A tick of the pen.
		ink.edge(PackedVector2Array([Vector2(end - 13.0, 9.0), Vector2(end - 9.0, 14.0),
			Vector2(end - 1.0, 3.0)]), color, 2.0, false)
		return
	var word: String = {"in hand": "in hand", "free": "here", "on the way": "ordered", "buy": "buy"}[state]
	ink.text_right(ArtFonts.sans_bold(), Vector2(end, 14.5), word, 13,
			_pen(PaperTheme.FOCUS if state == "buy" else PaperTheme.FAINT))
	if state == "buy":
		ink.box(Rect2(end - Ink.width_of(ArtFonts.sans_bold(), word, 13), 16.5,
				Ink.width_of(ArtFonts.sans_bold(), word, 13), 1.0), _pen(PaperTheme.FOCUS))
