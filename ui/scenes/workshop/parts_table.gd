class_name PartsTable
extends Control
## The list of the parts of the PC, with the numbers of the drawing. A click on a type that
## the player does not have opens the shop.

signal shop_wanted(type: String)

const WIDTH: float = 420.0
const TOP: float = 27.0
const ROW: float = 24.0

var rows: Dictionary[String, StatusBar.Item] = {}

var _names: Dictionary[String, String] = {}
var _states: Dictionary[String, String] = {}
var _title: String = ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index: int in BuildDesk.ORDER.size():
		var type: String = BuildDesk.ORDER[index]
		var row: StatusBar.Item = StatusBar.Item.new()
		row.position = Vector2(0.0, TOP + float(index) * ROW)
		row.size = Vector2(WIDTH, ROW)
		row.focus_mode = Control.FOCUS_NONE
		row.paint = _paint_row.bind(type)
		row.pressed.connect(func() -> void:
			if _states[type] == "buy":
				shop_wanted.emit(type))
		rows[type] = row
		_names[type] = ""
		_states[type] = ""
		add_child(row)
	size = Vector2(WIDTH, TOP + ROW * float(BuildDesk.ORDER.size()))


## The state of a type: `in place`, `in hand`, `free`, `on the way`, or `buy`.
func state_of(type: String) -> String:
	return _states[type]


func show_desk(state: GameState, desk: BuildDesk, title: String) -> void:
	var free: Dictionary[String, String] = {}
	for id: String in desk.free_ids():
		var part: Part = state.catalog.find(id)
		if not free.has(part.type):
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
			now = "in place"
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
	var count: int = 0
	for type: String in _states:
		count += 1 if _states[type] == "in place" else 0
	ink.text(ArtFonts.head(), Vector2(0.0, 18.0),
			RackPlace.cut(ArtFonts.head(), "PARTS OF %s" % _title.to_upper(), 17, 290.0), 17, Tone.PAPER)
	ink.text_right(ArtFonts.typed(), Vector2(WIDTH, 17.0), "%d of %d in place" % [
		count, _states.size()], 12, Tone.PAPER)
	ink.box(Rect2(0.0, TOP - 2.2, WIDTH, 2.2), Tone.PAPER)


func _paint_row(ink: Ink, me: Button, type: String) -> void:
	var now: String = _states[type]
	var color: Color = Tone.PAPER
	if now == "in hand":
		# The part in the hand of the player: cream, with dark text.
		ink.box(Rect2(0.0, 1.0, WIDTH, ROW - 2.0), Tone.PAPER)
		color = Tone.PRINT
	elif me.is_hovered() and now == "buy":
		ink.box(Rect2(0.0, 1.0, WIDTH, ROW - 2.0), Tone.BLUE_HIGH)
	ink.text(ArtFonts.typed_bold(), Vector2(6.0, 17.0), str(BuildDesk.number_of(type)), 13, color)
	ink.text(ArtFonts.sans(), Vector2(28.0, 17.0), PartFacts.NAMES[type], 13, color)
	ink.text(ArtFonts.sans_bold(), Vector2(126.0, 17.0),
			RackPlace.cut(ArtFonts.sans_bold(), _names[type], 13, 192.0), 13, color)
	if now == "buy":
		var word: String = "buy" if type != "gpu" else "buy, to train"
		ink.icon("forward", Vector2(WIDTH - 20.0, 5.0), 14.0, Tone.SPOT)
		ink.text_right(ArtFonts.typed_bold(), Vector2(WIDTH - 22.0, 16.5), word, 12, Tone.SPOT)
	else:
		ink.text_right(ArtFonts.typed(), Vector2(WIDTH - 6.0, 16.5), now, 12, color)
	if now == "in place":
		ink.icon("check", Vector2(WIDTH - 88.0, 4.0), 14.0, color)
	ink.box(Rect2(0.0, ROW - 1.0, WIDTH, 1.0), Tone.BLUE_HIGH)
