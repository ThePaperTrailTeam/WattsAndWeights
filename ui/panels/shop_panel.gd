class_name ShopPanel
extends PanelContainer
## The shop: a list of parts with a filter for the type, and a page with all details.

signal close_pressed

## The number of free parts with this id that are on the workbench. `Main` sets it.
var on_bench: Callable = func(_part_id: String) -> int: return 0

var close_button: Button
## The type that the list shows, or an empty text for all parts.
var type: String = ""
## The part on the page with all details, or an empty text while the list shows.
var details_id: String = ""
## The large card on the page with all details. Null while the list shows.
var details: ShopCard

var _state: GameState
var _cards: Dictionary[String, ShopCard] = {}
var _filters: Dictionary[String, Button] = {}
var _list_page: Control
var _list: VBoxContainer
var _scroll: ScrollContainer
var _details_page: VBoxContainer


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var body: VBoxContainer = UiKit.column(Palette.S12)
	add_child(body)
	var head: HBoxContainer = UiKit.row()
	body.add_child(head)
	head.add_child(UiKit.icon("shop", 22, Palette.AMBER))
	head.add_child(UiKit.label("Shop", "HeadLabel"))
	head.add_child(UiKit.spring())
	close_button = UiKit.button("", "close", "FlatButton")
	close_button.tooltip_text = "Close the shop (Esc)"
	close_button.pressed.connect(func() -> void: close_pressed.emit())
	head.add_child(close_button)

	_list_page = UiKit.column(Palette.S12)
	_list_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_list_page)
	_list_page.add_child(_make_filters())
	_list = UiKit.column(Palette.S8)
	_scroll = _make_scroll(_list)
	_list_page.add_child(_scroll)

	_details_page = UiKit.column(Palette.S12)
	_details_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details_page.visible = false
	body.add_child(_details_page)


func bind(state: GameState) -> void:
	_state = state
	close_details()
	_cards.clear()
	UiKit.clear(_list)
	for part: Part in _sorted(state.catalog):
		var card: ShopCard = ShopCard.make(part, false)
		_connect_card(card)
		card.details_pressed.connect(show_details)
		_cards[part.id] = card
		_list.add_child(card)
	show_type(type)


## Shows the cash, the reasons, and the numbers of parts again.
func refresh() -> void:
	if details != null:
		details.refresh(_state, on_bench.call(details_id))
	for id: String in _cards:
		if _cards[id].visible:
			_cards[id].refresh(_state, on_bench.call(id))


## Shows the parts of one type, or all parts for an empty text.
func show_type(new_type: String) -> void:
	type = new_type
	close_details()
	for name: String in _filters:
		_filters[name].set_pressed_no_signal(name == type)
	for card: ShopCard in _cards.values():
		card.visible = type.is_empty() or card.part.type == type
	_scroll.scroll_vertical = 0
	refresh()


func show_details(part_id: String) -> void:
	close_details()
	var part: Part = _state.catalog.find(part_id)
	if part == null:
		return
	details_id = part_id
	var back: Button = UiKit.button("Back to the list", "back", "FlatButton")
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(close_details)
	_details_page.add_child(back)
	var body: VBoxContainer = UiKit.column(Palette.S12)
	_details_page.add_child(_make_scroll(body))
	details = ShopCard.make(part, true)
	_connect_card(details)
	body.add_child(details)
	body.add_child(_make_table(part))
	_list_page.visible = false
	_details_page.visible = true
	refresh()


func close_details() -> void:
	details_id = ""
	details = null
	UiKit.clear(_details_page)
	_details_page.visible = false
	_list_page.visible = true


## The card of a part in the list, or null.
func card(part_id: String) -> ShopCard:
	return _cards.get(part_id)


## The ids of the parts in the list, from top to bottom.
func shown_ids() -> Array[String]:
	var ids: Array[String] = []
	for id: String in _cards:
		if _cards[id].visible:
			ids.append(id)
	return ids


func _connect_card(card: ShopCard) -> void:
	card.buy_pressed.connect(func(id: String) -> void: _state.buy(id))
	card.sell_pressed.connect(func(id: String) -> void: _state.sell_part(id))


## The parts in the order in which a person builds a PC, and the cheap parts first.
func _sorted(catalog: Catalog) -> Array[Part]:
	var parts: Array[Part] = []
	for slot: String in PcBuild.SLOTS:
		var group: Array[Part] = catalog.of_type(slot)
		group.sort_custom(func(a: Part, b: Part) -> bool:
			return a.price < b.price if a.price != b.price else a.id < b.id)
		parts.append_array(group)
	return parts


func _make_filters() -> Control:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", Palette.S4)
	flow.add_theme_constant_override("v_separation", Palette.S4)
	for name: String in [""] + PcBuild.SLOTS:
		var filter: Button = UiKit.button(
				"All" if name.is_empty() else PartFacts.PLURALS[name], "", "FlatButton")
		filter.toggle_mode = true
		filter.add_theme_font_size_override("font_size", Palette.FONT_SMALL)
		filter.pressed.connect(show_type.bind(name))
		flow.add_child(filter)
		_filters[name] = filter
	return flow


## Each value of a part, with a line between two values.
func _make_table(part: Part) -> Control:
	var well: PanelContainer = UiKit.panel("Well")
	var rows: VBoxContainer = UiKit.column(Palette.S4)
	well.add_child(rows)
	for fact: PartFacts.Fact in PartFacts.all(part):
		if rows.get_child_count() > 0:
			rows.add_child(HSeparator.new())
		var line: HBoxContainer = UiKit.row(Palette.S16)
		line.tooltip_text = fact.help
		rows.add_child(line)
		var name_label: Label = UiKit.label(fact.name, "DimLabel")
		name_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(name_label)
		var value: Label = UiKit.paragraph(fact.value, "NumberLabel")
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(value)
	return well


## The content keeps a distance from the scroll bar.
func _make_scroll(content: Control) -> ScrollContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", Palette.S8)
	margin.add_theme_constant_override("margin_bottom", Palette.S8)
	margin.add_child(content)
	scroll.add_child(margin)
	return scroll
