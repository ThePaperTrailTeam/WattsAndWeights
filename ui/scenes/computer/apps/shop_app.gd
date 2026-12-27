class_name ShopApp
extends OsApp
## Parts Barn: the shop for parts. It has a list of the parts that are on sale with tabs, a search,
## and two filters, and a page with the basket for a full PC. A topic is a type of part.

signal bought

enum Page { LIST, BASKET, USED }

const SIDE: float = 226.0

## What the shop asks the workshop. `ComputerScene.join_workshop` sets them.
## The number of free parts with an id that are on the bench.
var on_bench: Callable = func(_part_id: String) -> int: return 0
## A copy of the PC on the bench, and its name.
var draft: Callable = func() -> PcBuild: return PcBuild.new()
var draft_name: Callable = func() -> String: return "Rig 1"

## The type that the list shows, or an empty text for all parts.
var type: String = ""
var page: Page = Page.LIST
var tabs: TabBar
var search: LineEdit
var fits_box: CheckBox
var pay_box: CheckBox
var basket_button: Button
## Why there is no place for one more PC. It stands where the basket is.
var full_label: Label
var list: OsList
## The side with the selected part.
var name_label: Label
var fit_label: Label
var reason_label: Label
var after_label: Label
## How the price of today differs from the first price.
var market_label: Label
var owned_label: Label
var buy_button: Button
var count_label: Label
var message_label: Label
var basket_page: BasketPage
var used_page: UsedPage
var used_button: Button

var _state: GameState
var _parts: Array[Part] = []
## The number of places of the company at the last look. A new place brings new parts.
var _places: int = 0
var _words: Dictionary[String, String] = {}
var _is_reversed: bool = false
var _sort: int = -1
var _order: Array[Part] = []
## True if the parts of the first PC are at the top of their type.
var _is_first_pc: bool = false
var _misfits: Dictionary[String, String] = {}
var _draft_key: String = "?"
## What the list shows, so that a frame with no change does no work.
var _list_key: String = ""
## The hour in which the parts of the last message arrive, or -1.
var _message_end: int = -1
var _side_key: String = ""
var _picture: PartView
var _facts: VBoxContainer
var _list_page: VBoxContainer
var _side: Control


func _init() -> void:
	app_id = "shop"
	title = "Parts Barn - Shop"
	short_name = "Shop"
	first_size = Vector2(764.0, 560.0)
	smallest = Vector2(660.0, 380.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	_list_page = UiKit.column(6)
	_list_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_list_page)
	_make_tabs()
	_make_filters()
	var middle: HBoxContainer = UiKit.row(6)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_page.add_child(middle)
	_make_list(middle)
	_make_side(middle)
	basket_page = BasketPage.new()
	basket_page.visible = false
	basket_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	basket_page.closed.connect(close_basket)
	basket_page.order_wanted.connect(_order_basket)
	body.add_child(basket_page)
	used_page = UsedPage.new()
	used_page.visible = false
	used_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	used_page.closed.connect(close_basket)
	used_page.buy_wanted.connect(_buy_used)
	body.add_child(used_page)
	_make_status(body)


func bind(state: GameState) -> void:
	_state = state
	used_page.bind(state)
	_read_parts()
	search.text = ""
	fits_box.set_pressed_no_signal(false)
	pay_box.set_pressed_no_signal(false)
	_draft_key = "?"
	_say_when()
	close_basket()
	_sort_parts(-1)
	show_type("")


## The shop has rack cases only for a company with an office, and server parts only for one with a hall.
func _read_parts() -> void:
	_places = _state.sites.size()
	_parts.clear()
	_words.clear()
	for slot: String in PcBuild.SLOTS:
		_parts.append_array(PartPicks.parts_of(_state, slot))
	for part: Part in _parts:
		_words[part.id] = PartPicks.words_of(part)


## Shows the cash, the reasons, and the numbers of parts again.
func refresh() -> void:
	if _state == null:
		return
	if _places != _state.sites.size():
		_read_parts()
		_draft_key = "?"
		_list_key = ""
		_sort_parts(-1)
	if _message_end >= 0 and _state.hour >= _message_end:
		_say_when()
	_look_at_draft()
	var used: int = _state.used().adverts.size()
	used_button.text = "Used parts" if used == 0 else "Used parts (%d)" % used
	if page == Page.BASKET:
		basket_page.refresh()
		return
	if page == Page.USED:
		used_page.refresh()
		count_label.text = "1 part" if used == 1 else "%d parts" % used
		return
	if _sort < 0 and _is_first_pc != _state.machines.is_empty():
		_sort_parts(-1)
		_show_list()
	elif _find_list_key() != _list_key:
		_show_list()
	_show_side()


func open(topic: String) -> void:
	search.text = ""
	close_basket()
	show_type(topic if PartPicks.TABS.has(topic) else "")
	if topic == "used":
		open_used()
	if is_inside_tree() and list.is_visible_in_tree():
		list.grab_focus()


func is_at(topic: String) -> bool:
	return page == Page.USED if topic == "used" else page == Page.LIST and topic == type


func use_key(event: InputEventKey) -> bool:
	if event.keycode != KEY_F or not (event.ctrl_pressed or event.meta_pressed):
		return false
	close_basket()
	if search.is_inside_tree():
		search.grab_focus()
		search.edit()
		search.select_all()
	return true


# ---------------------------------------------------------------- the list

## Shows the parts of one type, or all parts for an empty text.
func show_type(new_type: String) -> void:
	type = new_type
	var tab: int = PartPicks.TABS.keys().find(type)
	if tabs.current_tab != tab:
		tabs.set_block_signals(true)
		tabs.current_tab = tab
		tabs.set_block_signals(false)
	list.selected = ""
	_look_at_draft()
	_show_list()
	_show_side()


## The ids of the parts in the list, from top to bottom.
func shown_ids() -> Array[String]:
	return list.ids()


func select(part_id: String) -> void:
	list.select(part_id)
	_show_side()


## The selected part, or null.
func part() -> Part:
	return null if _state == null else _state.catalog.find(list.selected)


## Orders the parts by a column. The same column again turns the order.
func sort_by(column: int) -> void:
	_is_reversed = _sort == column and not _is_reversed
	_sort_parts(column)
	_show_list()
	list.select(list.selected)


func _sort_parts(column: int) -> void:
	if column < 0:
		_is_reversed = false
	_sort = column
	_order = _parts.duplicate()
	_order.sort_custom([PartPicks.by_type, PartPicks.by_name, PartPicks.by_value,
		PartPicks.by_price][column + 1])
	_is_first_pc = _state.machines.is_empty()
	if column < 0 and _is_first_pc:
		_order.sort_custom(PartPicks.by_starter)
	if _is_reversed:
		_order.reverse()
	list.sort_column = column
	list.is_reversed = _is_reversed


func _show_list() -> void:
	_list_key = _find_list_key()
	var wanted: PackedStringArray = search.text.to_lower().split(" ", false)
	var rows: Array[OsList.Row] = []
	var today: String = _state.iso_date()
	for each: Part in _order:
		if not type.is_empty() and each.type != type or not each.is_on_sale(today):
			continue
		if not wanted.is_empty() and not PartPicks.has_words(_words[each.id], wanted):
			continue
		var is_open: bool = each.price <= _state.cash
		if (pay_box.button_pressed and not is_open) \
				or (fits_box.button_pressed and _misfits.has(each.id)):
			continue
		rows.append(OsList.Row.make(each.id, PackedStringArray([
			each.name, PartPicks.short(each), PartPicks.price(each.price)]),
				not is_open or _misfits.has(each.id)))
	list.empty_text = "The shop has no part like this. Change the search, the tab, or the filters."
	list.show_rows(rows)
	if list.selected.is_empty() and not rows.is_empty():
		list.select(rows[0].id)
	count_label.text = "1 part" if rows.size() == 1 else "%d parts" % rows.size()


## Changes only when a part gets possible or not possible, or when the bench changes. The
## cash changes in each frame.
func _find_list_key() -> String:
	var count: int = 0
	for each: Part in _parts:
		if each.price <= _state.cash:
			count += 1
	return "%d %d %s" % [count, _state.hour / 24, _draft_key]


## Reads the PC on the bench. The player can change it only at the workshop.
func _look_at_draft() -> void:
	var build: PcBuild = draft.call()
	var name: String = draft_name.call()
	var full: String = _state.full_problem()
	var key: String = name + full
	for each: Part in build.all_parts():
		key += " " + each.id
	if key == _draft_key:
		return
	_draft_key = key
	_misfits = PartPicks.misfits(build, _parts)
	var short: String = OsWindow.short(ArtFonts.sans_medium(), name, 14, 110.0)
	var is_empty: bool = build.all_parts().is_empty()
	fits_box.text = "Fits %s" % short
	fits_box.disabled = is_empty
	fits_box.tooltip_text = "The bench in the workshop is empty, so each part fits." if is_empty \
			else "Only parts that fit the PC on the bench."
	# With no place for one more PC, there is no PC to buy parts for.
	full_label.text = full
	full_label.visible = not full.is_empty()
	fits_box.visible = full.is_empty()
	basket_button.visible = full.is_empty()
	if is_empty or not full.is_empty():
		fits_box.set_pressed_no_signal(false)
	var is_full: bool = PcBuild.SLOTS.all(
			func(slot: String) -> bool: return not build.parts_in(slot).is_empty())
	basket_button.text = "Order what %s still needs..." % short
	basket_button.disabled = is_full
	basket_button.tooltip_text = "%s has a part of each type." % name if is_full \
			else "Find the cheapest parts that fit together."
	if page == Page.BASKET:
		if full.is_empty():
			open_basket()
		else:
			close_basket()


# ---------------------------------------------------------------- the selected part

func _show_side() -> void:
	var each: Part = part()
	_side.visible = each != null
	if each == null:
		_side_key = ""
		return
	var owned: int = _state.inventory.count(each.id)
	var ordered: int = _state.ordered_count(each.id)
	var key: String = "%s %d %d %d %d %s" % [each.id, floori(_state.cash * 100.0), owned, ordered,
		_state.hour / 24, _draft_key]
	if key == _side_key:
		return
	if not _side_key.begins_with(each.id + " "):
		_show_part(each)
	_side_key = key
	var problem: String = _state.buy_problem(each.id)
	buy_button.text = "Buy for %s" % PartPicks.price(each.price)
	buy_button.disabled = not problem.is_empty()
	reason_label.text = problem
	reason_label.visible = not problem.is_empty()
	after_label.text = "Cash after: %s" % UiKit.cash(_state.cash - each.price)
	after_label.visible = problem.is_empty()
	market_label.text = PriceCurve.text(each)
	market_label.visible = not market_label.text.is_empty()
	fit_label.text = _misfits.get(each.id, "")
	fit_label.visible = not fit_label.text.is_empty()
	var notes: PackedStringArray = PackedStringArray()
	if owned > 0:
		notes.append("You own %d" % owned)
	if ordered > 0:
		notes.append("%d on the way" % ordered)
	owned_label.text = ", ".join(notes)
	owned_label.visible = not notes.is_empty()


## The picture, the name, and the values, with the important ones first.
func _show_part(each: Part) -> void:
	_picture.part = each
	name_label.text = each.name
	UiKit.clear(_facts)
	var seen: Array[String] = []
	for fact: PartFacts.Fact in PartFacts.main(each) + PartFacts.all(each):
		# The important values come one more time in the full list.
		var mark: String = fact.name if fact.key.is_empty() else fact.key
		if seen.has(mark):
			continue
		seen.append(mark)
		var line: HBoxContainer = UiKit.row(6)
		line.tooltip_text = fact.help
		var head: Label = UiKit.label(fact.name)
		head.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(head)
		var value: Label = UiKit.paragraph(fact.value)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(value)
		_facts.add_child(line)


## Buys the selected part.
func buy() -> void:
	var each: Part = part()
	if each == null:
		return
	var when: String = PartPicks.arrival(_state.hour)
	var problem: String = _state.buy(each.id)
	message_label.text = problem if not problem.is_empty() \
			else "You ordered %s. It arrives %s." % [each.name, when]
	if problem.is_empty():
		_message_end = _state.next_delivery_hour()
		bought.emit()
	refresh()


## Return, or two clicks on a row. A part that costs more than half of the cash needs an answer.
func _on_activated(id: String) -> void:
	select(id)
	var each: Part = part()
	var problem: String = _state.buy_problem(id)
	if not problem.is_empty():
		message_label.text = problem
	elif each.price > _state.cash / 2.0:
		ask("Parts Barn", "Buy %s for %s? You keep %s." % [each.name, PartPicks.price(each.price),
			UiKit.cash(_state.cash - each.price)], ["Buy it", "Cancel"], func(index: int) -> void:
				if index == 0 and list.index_of(id) >= 0:
					select(id)
					buy())
	else:
		buy()


# ---------------------------------------------------------------- the basket

func open_basket() -> void:
	var build: PcBuild = draft.call()
	page = Page.BASKET
	_list_page.visible = false
	basket_page.visible = true
	basket_page.show_basket(_state, PartBasket.new(_state, build, on_bench), draft_name.call())


func open_used() -> void:
	page = Page.USED
	_list_page.visible = false
	basket_page.visible = false
	used_page.visible = true
	refresh()


func _buy_used(part_id: String) -> void:
	var name: String = _state.catalog.find(part_id).name
	var when: String = PartPicks.arrival(_state.hour)
	var problem: String = _state.used().buy(_state, part_id)
	message_label.text = problem if not problem.is_empty() else "You ordered %s. It arrives %s." % [name, when]
	if problem.is_empty():
		_message_end = _state.next_delivery_hour()
		bought.emit()
	refresh()


## Closes the basket or the used parts, and shows the list again.
func close_basket() -> void:
	var was_open: bool = page != Page.LIST
	if page == Page.USED:
		# The line at the bottom has the number of the used parts.
		_list_key = ""
	page = Page.LIST
	basket_page.visible = false
	used_page.visible = false
	_list_page.visible = true
	if was_open and list.is_inside_tree() and list.is_visible_in_tree():
		list.grab_focus()
	if _state != null:
		refresh()


func _order_basket() -> void:
	var ids: Array[String] = basket_page.basket.ids_to_buy()
	var when: String = PartPicks.arrival(_state.hour)
	var problem: String = _state.buy_all(ids)
	message_label.text = problem if not problem.is_empty() else \
			"You ordered %s. They arrive %s." % [
				"1 part" if ids.size() == 1 else "%d parts" % ids.size(), when]
	if problem.is_empty():
		_message_end = _state.next_delivery_hour()
		bought.emit()
		close_basket()
	else:
		basket_page.refresh()


## The usual text of the line at the bottom.
func _say_when() -> void:
	_message_end = -1
	message_label.text = "Each part arrives at %02d:00 on the next morning." % GameState.DELIVERY_HOUR


# ---------------------------------------------------------------- the controls

func _make_tabs() -> void:
	tabs = TabBar.new()
	tabs.clip_tabs = true
	for key: String in PartPicks.TABS:
		tabs.add_tab(PartPicks.TABS[key])
	tabs.tab_changed.connect(func(index: int) -> void: show_type(PartPicks.TABS.keys()[index]))
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row: HBoxContainer = UiKit.row(6)
	_list_page.add_child(row)
	row.add_child(tabs)
	used_button = UiKit.button("Used parts", "Cheaper parts from other people, with a risk.")
	used_button.pressed.connect(open_used)
	row.add_child(used_button)


func _make_filters() -> void:
	var row: HBoxContainer = UiKit.row(8)
	_list_page.add_child(row)
	search = LineEdit.new()
	search.placeholder_text = "Search"
	search.tooltip_text = "A name, a maker, or a value, such as 1080 or DDR4 (Ctrl+F)"
	search.clear_button_enabled = true
	search.custom_minimum_size.x = 150.0
	search.text_changed.connect(func(_text: String) -> void:
		_show_list()
		_show_side())
	search.text_submitted.connect(func(_text: String) -> void:
		if list.is_inside_tree():
			list.grab_focus())
	row.add_child(search)
	fits_box = CheckBox.new()
	pay_box = CheckBox.new()
	pay_box.text = "I can pay"
	pay_box.tooltip_text = "Only parts that you can buy now."
	for box: CheckBox in [fits_box, pay_box]:
		box.toggled.connect(func(_is_on: bool) -> void:
			_show_list()
			_show_side())
		row.add_child(box)
	row.add_child(UiKit.spring())
	basket_button = Button.new()
	basket_button.pressed.connect(open_basket)
	row.add_child(basket_button)
	full_label = UiKit.label("", "DimLabel")
	row.add_child(full_label)


func _make_list(parent: Container) -> void:
	list = OsList.new()
	list.columns = [
		OsList.Column.make("Part", 150.0, 1.2), OsList.Column.make("Specification", 130.0, 1.0),
		OsList.Column.make("Price", 76.0, 0.0, true),
	]
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.picked.connect(func(_id: String) -> void: _show_side())
	list.activated.connect(_on_activated)
	list.head_pressed.connect(sort_by)
	parent.add_child(list)


func _make_side(parent: Container) -> void:
	var frame: PanelContainer = UiKit.panel()
	frame.custom_minimum_size.x = SIDE
	parent.add_child(frame)
	_side = UiKit.column(5)
	frame.add_child(_side)
	var well: PanelContainer = UiKit.panel("Picture")
	well.custom_minimum_size.y = 136.0
	_picture = PartView.new()
	well.add_child(_picture)
	_side.add_child(well)
	name_label = UiKit.paragraph("", "HeadLabel")
	_side.add_child(name_label)
	_facts = UiKit.column(2)
	var scroll: ScrollContainer = UiKit.scroll(_facts)
	scroll.theme_type_variation = "PlainScroll"
	_side.add_child(scroll)
	fit_label = UiKit.paragraph("", "BadLabel")
	reason_label = UiKit.paragraph("", "BadLabel")
	owned_label = UiKit.label("", "DimLabel")
	owned_label.tooltip_text = "Parts that are not in a finished PC. The inventory has all of them."
	owned_label.mouse_filter = Control.MOUSE_FILTER_PASS
	buy_button = UiKit.button("", "", "PrimaryButton")
	buy_button.pressed.connect(buy)
	after_label = UiKit.label("")
	market_label = UiKit.paragraph("", "DimLabel")
	for label: Label in [after_label, owned_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for item: Control in [fit_label, reason_label, buy_button, market_label, after_label, owned_label]:
		_side.add_child(item)


func _make_status(parent: Container) -> void:
	var row: HBoxContainer = UiKit.row(3)
	parent.add_child(row)
	count_label = UiKit.label("")
	message_label = UiKit.label("")
	message_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for label: Label in [count_label, message_label]:
		var field: PanelContainer = UiKit.panel("Status")
		field.add_child(label)
		row.add_child(field)
	count_label.custom_minimum_size.x = 80.0
	(message_label.get_parent() as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
