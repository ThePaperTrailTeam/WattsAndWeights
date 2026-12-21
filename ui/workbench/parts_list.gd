class_name PartsList
extends PanelContainer
## The free parts of the player, next to the workbench. A push on a part takes it.

signal picked(part_id: String)
signal shop_wanted

var _list: VBoxContainer
var _empty: Control
var _scroll: ScrollContainer
var _rows: Dictionary[String, Button] = {}


func _init() -> void:
	var body: VBoxContainer = UiKit.column(Palette.S12)
	add_child(body)
	var head: HBoxContainer = UiKit.row()
	body.add_child(head)
	head.add_child(UiKit.icon("chip", 20, Palette.AMBER))
	head.add_child(UiKit.label("Your parts", "HeadLabel"))

	_empty = UiKit.column(Palette.S12)
	_empty.add_child(UiKit.paragraph(
			"You have no free parts. Buy parts in the shop, and they wait for you here.", "DimLabel"))
	var shop: Button = UiKit.button("Open the shop", "shop")
	shop.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	shop.pressed.connect(func() -> void: shop_wanted.emit())
	_empty.add_child(shop)
	body.add_child(_empty)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_scroll)
	_list = UiKit.column(Palette.S4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)


## Shows each part one time with its number. The part in the hand keeps its row, but dark.
func show_parts(parts: Array[Part], counts: Dictionary[String, int], in_hand: String) -> void:
	UiKit.clear(_list)
	_rows.clear()
	for part: Part in parts:
		var row: Button = _make_row(part, counts[part.id])
		row.modulate.a = 0.4 if part.id == in_hand and counts[part.id] == 0 else 1.0
		_rows[part.id] = row
		_list.add_child(row)
	_empty.visible = parts.is_empty()
	_scroll.visible = not parts.is_empty()


## The row of a part on the screen. The list if the part has no row.
func place_of(part_id: String) -> Rect2:
	var row: Button = _rows.get(part_id)
	return get_global_rect() if row == null else row.get_global_rect()


func _make_row(part: Part, count: int) -> Button:
	var row: Button = UiKit.button("")
	row.custom_minimum_size.y = 64.0
	row.tooltip_text = "%s\nDrag it to its place, or click it and then click the place." % \
			PartFacts.PURPOSES[part.type]
	row.button_down.connect(func() -> void: picked.emit(part.id))
	var line: HBoxContainer = UiKit.row()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var picture: PartView = PartView.new()
	picture.part = part
	picture.custom_minimum_size = Vector2(72.0, 0.0)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(picture)
	var texts: VBoxContainer = UiKit.column(0)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(texts)
	texts.add_child(UiKit.label(PartFacts.NAMES[part.type], "SmallLabel"))
	var name_label: Label = UiKit.paragraph(part.name, "HeadLabel")
	name_label.add_theme_font_size_override("font_size", Palette.FONT_SMALL + 1)
	name_label.max_lines_visible = 2
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(name_label)
	if count > 1:
		var number: Label = UiKit.label("x%d" % count, "NumberLabel")
		number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(number)
	return row
