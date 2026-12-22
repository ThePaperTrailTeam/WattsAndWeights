class_name FreeParts
extends Control
## The free parts at the left of the blueprint, in groups by type. A push on a part takes it.
## The parts on the way are at the end of the list.

signal picked(part_id: String)
signal shop_wanted

const HEAD: float = 40.0
const ROW: float = 74.0

## The lines of the parts on the way, or an empty text.
var orders_text: String = ""

var _list: VBoxContainer
var _scroll: ScrollContainer
var _rows: Dictionary[String, Control] = {}
var _empty: Control
var _count: int = 0
## The list is made again only after a change of this text.
var _key: String = "-"


func _init() -> void:
	theme = PaperTheme.blueprint()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list = UiKit.column(4)
	_scroll = UiKit.scroll(_list)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.offset_left = 12.0
	_scroll.offset_right = -6.0
	_scroll.offset_top = HEAD
	_scroll.offset_bottom = -12.0
	add_child(_scroll)
	resized.connect(queue_redraw)


func show_parts(state: GameState, desk: BuildDesk) -> void:
	var key: String = ""
	var ids: Array[String] = desk.free_ids()
	# The part in the hand keeps its row, so that the list does not move below the pointer.
	if desk.hand != null and not ids.has(desk.hand.id):
		ids.append(desk.hand.id)
		ids.sort_custom(func(a: String, b: String) -> bool:
			return BuildDesk.ORDER.find(state.catalog.find(a).type) \
					< BuildDesk.ORDER.find(state.catalog.find(b).type))
	for id: String in ids:
		key += "%s %d %s|" % [id, desk.free_count(id), desk.hand != null and desk.hand.id == id]
	for order: Dictionary in state.orders:
		key += "o %s|" % order["part_id"]
	if key == _key:
		return
	_key = key
	_count = 0
	UiKit.clear(_list)
	_rows.clear()
	var type: String = ""
	for id: String in ids:
		var part: Part = state.catalog.find(id)
		if part.type != type:
			type = part.type
			_list.add_child(UiKit.label("%d  %s" % [
				BuildDesk.number_of(type), PartFacts.PLURALS[type]], "CapsLabel"))
		_rows[id] = _make_row(part, desk.free_count(id))
		_list.add_child(_rows[id])
		_count += maxi(desk.free_count(id), 0)
	if ids.is_empty():
		_add_empty()
	_add_orders(state)
	queue_redraw()


## The place of a part on the screen. The top of the list if the part has no row.
func place_of(part_id: String) -> Rect2:
	var row: Control = _rows.get(part_id)
	if row == null:
		return Rect2(global_position + Vector2(20.0, HEAD), Vector2(size.x - 40.0, ROW))
	return row.get_global_rect().intersection(_scroll.get_global_rect()) \
			if row.get_global_rect().intersects(_scroll.get_global_rect()) else row.get_global_rect()


## Shows the row of a part, if the list is longer than the screen.
func scroll_to(type: String) -> void:
	for id: String in _rows:
		if (_rows[id] as FreeRow).part.type == type and is_inside_tree():
			_scroll.ensure_control_visible(_rows[id])
			return


func _make_row(part: Part, count: int) -> Control:
	var row: FreeRow = FreeRow.new()
	row.part = part
	row.count = count
	row.custom_minimum_size.y = ROW
	row.tooltip_text = "%s\n%s\nDrag it to its place, or click it and then click the place." % [
		part.name, PartFacts.PURPOSES[part.type]]
	row.modulate.a = 1.0 if count > 0 else 0.35
	row.button_down.connect(func() -> void: picked.emit(part.id))
	return row


func _add_empty() -> void:
	var text: Label = UiKit.paragraph("No free parts. Buy parts at the computer. They wait for you here.")
	_list.add_child(text)
	var shop: Button = UiKit.button("Go to the shop")
	shop.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	shop.pressed.connect(func() -> void: shop_wanted.emit())
	_list.add_child(shop)


## One line for each part that is on the way.
func _add_orders(state: GameState) -> void:
	var lines: PackedStringArray = PackedStringArray()
	var done: Array[String] = []
	for order: Dictionary in state.orders:
		var id: String = order["part_id"]
		if done.has(id):
			continue
		done.append(id)
		var count: int = state.ordered_count(id)
		var name: String = state.catalog.find(id).name
		lines.append(name if count == 1 else "%d x %s" % [count, name])
	orders_text = "\n".join(lines)
	if lines.is_empty():
		return
	_list.add_child(HSeparator.new())
	_list.add_child(UiKit.label("On the way, here at %02d:00" % GameState.DELIVERY_HOUR, "CapsLabel"))
	var label: Label = UiKit.paragraph(orders_text, "DimLabel")
	label.add_theme_font_size_override("font_size", 13)
	_list.add_child(label)


func _draw() -> void:
	var ink: Ink = Ink.new(self)
	var arm: float = 22.0
	for corner: Vector2 in [Vector2.ZERO, Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2.ONE]:
		var at: Vector2 = size * corner
		var way: Vector2 = Vector2.ONE - corner * 2.0
		ink.line(at, at + Vector2(way.x * arm, 0.0), Tone.PAPER, 1.6)
		ink.line(at, at + Vector2(0.0, way.y * arm), Tone.PAPER, 1.6)
	ink.text(ArtFonts.head(), Vector2(14.0, 26.0), "FREE PARTS", 17, Tone.PAPER)
	ink.text_right(ArtFonts.typed(), Vector2(size.x - 14.0, 25.0),
			"%d %s" % [_count, "part" if _count == 1 else "parts"], 12, Tone.PAPER)


## One type of part with its picture.
class FreeRow:
	extends StatusBar.Item
	var part: Part
	var count: int = 1
	var _picture: PartArt

	func _init() -> void:
		super()
		focus_mode = Control.FOCUS_NONE
		_picture = PartArt.new()
		_picture.position = Vector2(2.0, 2.0)
		_picture.size = Vector2(108.0, FreeParts.ROW - 4.0)
		add_child(_picture)
		paint = _paint

	func _ready() -> void:
		_picture.part = part

	func _paint(ink: Ink, _me: Button) -> void:
		if is_hovered():
			ink.box(Rect2(Vector2.ZERO, size), Tone.BLUE_HIGH)
			ink.frame(Rect2(Vector2.ZERO, size).grow(-0.5), Tone.PAPER, 1.0)
		var wide: float = size.x - 122.0
		var lines: int = mini(Ink.line_count(ArtFonts.sans_medium(), part.name, 13, wide), 3)
		var y: float = size.y / 2.0 - float(lines) * 8.0 + 12.0 - (8.0 if count > 1 else 0.0)
		y = ink.text_block(ArtFonts.sans_medium(), Vector2(116.0, y), part.name, 13, Tone.PAPER,
				wide, 16.0)
		if count > 1:
			ink.text(ArtFonts.typed_bold(), Vector2(116.0, y + 1.0), "x%d" % count, 14, Tone.SPOT)
