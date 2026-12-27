class_name StoreApp
extends OsApp
## The Shutters Store: things for the desk, the garage, and the work computer. A look can show on the
## desktop before the player pays. This is only a preview: the state of the game never has it.

## The player bought an item.
signal bought
## The preview started, or it ended.
signal preview_changed

## The tabs, and the kinds of items in each of them. An empty list has all kinds.
const TABS: Dictionary[String, Array] = {
	"All": [], "Looks": ["scheme", "wallpaper", "cursor", "saver"], "Desk": ["desk"],
	"Garage": ["garage"], "Programs": ["program", "joke"],
}
const SIDE: float = 280.0

## One dry line for each item. `Main` reads them.
var lines: Dictionary = {}
## The id of the look that shows on the desktop and that the player does not own, or an empty
## text.
var tried: String = ""

var tabs: TabBar
var list: OsList
var name_label: Label
var effect_label: Label
var line_label: Label
## What a garage item changes with the PCs of now.
var facts_label: Label
## The warning before a purchase that trips the breaker.
var trip_label: Label
var try_button: Button
## The way to the settings, for a look that the player owns.
var display_button: Button
var buy_button: Button
var reason_label: Label
var after_label: Label
var count_label: Label

var _state: GameState
var _list_key: String = ""
var _side_key: String = ""
var _picture: OsDesktop.Picture


func _init() -> void:
	app_id = "store"
	title = "Shutters Store"
	short_name = "Store"
	first_size = Vector2(730.0, 550.0)
	smallest = Vector2(640.0, 400.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	tabs = TabBar.new()
	for name: String in TABS:
		tabs.add_tab(name)
	tabs.tab_changed.connect(func(_tab: int) -> void: _show_list())
	body.add_child(tabs)
	var middle: HBoxContainer = UiKit.row(6)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(middle)
	list = OsList.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.columns = [
		OsList.Column.make("Item", 150.0, 1.0), OsList.Column.make("Kind", 104.0, 0.0),
		OsList.Column.make("Price", 76.0, 0.0, true),
	]
	list.picked.connect(func(_id: String) -> void: _show_side())
	list.activated.connect(_on_activated)
	middle.add_child(list)
	middle.add_child(_make_side())
	var status: PanelContainer = UiKit.panel("Status")
	count_label = UiKit.label("")
	status.add_child(count_label)
	body.add_child(status)


func bind(state: GameState) -> void:
	_state = state
	tried = ""
	_list_key = ""
	list.selected = ""
	_show_tab(0)
	refresh()


func refresh() -> void:
	if _find_list_key() != _list_key:
		_show_list()
	_show_side()


func open(_topic: String) -> void:
	_show_tab(0)
	if is_inside_tree() and list.is_visible_in_tree():
		list.grab_focus()


func leave_screen() -> void:
	stop_preview()


func select(id: String) -> void:
	list.select(id)
	_show_side()


## The selected item, or null.
func item() -> StoreItem:
	return null if _state == null else _state.item_catalog.find(list.selected)


## Shows the selected look on the desktop, or ends the preview if it shows.
func try_look() -> void:
	var each: StoreItem = item()
	if each == null or tried == each.id:
		stop_preview()
	elif ItemWords.is_look(each) and not _state.items.has(each.id):
		tried = each.id
		preview_changed.emit()
		_show_side()


## The desktop shows the looks of the player again.
func stop_preview() -> void:
	if tried.is_empty():
		return
	tried = ""
	preview_changed.emit()
	_show_side()


## Buys the selected item. A look is active at once.
func buy() -> void:
	var each: StoreItem = item()
	if each == null or not _state.buy_item(each.id).is_empty():
		return
	if ItemWords.is_look(each):
		_state.use_item(each.id)
	stop_preview()
	refresh()
	bought.emit()


## The button. Only a purchase that trips the breaker needs an answer.
func _on_buy_pressed() -> void:
	var each: StoreItem = item()
	if each != null and not trip_warning(each).is_empty():
		_ask_to_buy(each)
	else:
		buy()


## Return, or two clicks on a row. Nothing goes back to the store, so this needs an answer.
func _on_activated(id: String) -> void:
	select(id)
	var each: StoreItem = item()
	if each != null and _state.item_problem(id).is_empty():
		_ask_to_buy(each)


func _ask_to_buy(each: StoreItem) -> void:
	var text: String = "Buy %s for %s?" % [each.name, UiKit.money(each.price)]
	var warning: String = trip_warning(each)
	if not warning.is_empty():
		text = warning + "\n" + text
	ask(title, text, ["Buy it", "Cancel"], func(index: int) -> void:
		if index == 0:
			select(each.id)
			buy())


## Why the breaker trips with this item, or an empty text. The PCs keep their present jobs.
func trip_warning(each: StoreItem) -> String:
	if each.watts <= 0.0 or _state.items.has(each.id):
		return ""
	var then: Dictionary = _state.equipment_preview(each.id)
	if then["watts"] <= then["limit_w"]:
		return ""
	return "This trips the breaker: %s W, and the limit is %s W. Stop a PC first." % [
		UiKit.count(ceili(then["watts"])), UiKit.count(floori(then["limit_w"]))]


func _show_tab(index: int) -> void:
	if tabs.current_tab != index:
		tabs.current_tab = index


## Changes when an item gets possible or not possible, or after a purchase.
func _find_list_key() -> String:
	var count: int = 0
	for each: StoreItem in _state.item_catalog.all():
		if each.price <= maxf(_state.cash, 0.0):
			count += 1
	return "%d %d" % [count, _state.items.size()]


func _show_list() -> void:
	if _state == null:
		return
	_list_key = _find_list_key()
	var kinds: Array = TABS.values()[tabs.current_tab]
	var rows: Array[OsList.Row] = []
	for each: StoreItem in _state.item_catalog.all():
		if kinds.is_empty() or kinds.has(each.kind):
			rows.append(OsList.Row.make(each.id, PackedStringArray([
				each.name, ItemWords.KINDS[each.kind], _price(each)]),
					not _state.item_problem(each.id).is_empty()))
	list.show_rows(rows)
	if list.selected.is_empty() and not rows.is_empty():
		list.select(rows[0].id)
	count_label.text = "You own %d of %d items. An item stays for ever." % [
		_state.items.size(), _state.item_catalog.all().size()]
	_show_side()


func _price(each: StoreItem) -> String:
	if _state.items.has(each.id):
		return "Yours"
	return "Free" if each.price == 0.0 else UiKit.money(each.price).trim_suffix(".00")


func _show_side() -> void:
	var each: StoreItem = item()
	if each == null:
		return
	if not tried.is_empty() and tried != each.id:
		stop_preview()
	var facts: String = _garage_facts(each) if each.kind == "garage" else ""
	var key: String = "%s %d %d %s %s" % [
		each.id, floori(_state.cash * 100.0), _state.items.size(), tried, facts]
	if key == _side_key:
		return
	_side_key = key
	_picture.queue_redraw()
	name_label.text = each.name
	effect_label.text = ItemWords.effect(each)
	line_label.text = (lines.get(each.id, {}) as Dictionary).get("line", "")
	facts_label.text = facts
	facts_label.visible = not facts.is_empty()
	trip_label.text = trip_warning(each)
	trip_label.visible = not trip_label.text.is_empty()
	var is_owned: bool = _state.items.has(each.id)
	try_button.visible = ItemWords.is_look(each) and not is_owned
	display_button.visible = ItemWords.is_look(each) and is_owned
	try_button.text = "Stop the preview" if tried == each.id else "Show it before you buy"
	var problem: String = _state.item_problem(each.id)
	buy_button.text = "Get it for free" if each.price == 0.0 else "Buy for %s" % _price(each)
	if is_owned:
		buy_button.text = "You own it"
	buy_button.disabled = not problem.is_empty()
	reason_label.text = problem
	reason_label.theme_type_variation = "DimLabel" if is_owned else "BadLabel"
	reason_label.visible = not problem.is_empty()
	after_label.text = "Cash after: %s" % UiKit.cash(_state.cash - each.price)
	after_label.visible = problem.is_empty()


## The hottest PC, the power, and the limit of the breaker: now, and with this item.
func _garage_facts(each: StoreItem) -> String:
	var now: Dictionary = _state.equipment_preview("")
	var then: Dictionary = _state.equipment_preview(each.id)
	var texts: PackedStringArray = PackedStringArray()
	if not _state.machines.is_empty():
		texts.append(_change("Hottest PC", Units.number(now["hottest_c"]).to_float(), Units.number(then["hottest_c"]).to_float(), Units.symbol()))
	texts.append(_change("Power", now["watts"], then["watts"], "W"))
	texts.append(_change("Breaker limit", now["limit_w"], then["limit_w"], "W"))
	if each.ports > 0:
		texts.append(_change("Ports of the router", now["ports"], then["ports"], ""))
	return "\n".join(texts)


func _change(name: String, now: float, then: float, unit: String) -> String:
	var before: String = ("%s %s" % [UiKit.count(roundi(now)), unit]).strip_edges()
	var after: String = ("%s %s" % [UiKit.count(roundi(then)), unit]).strip_edges()
	return "%s: %s" % [name, before] if before == after \
			else "%s: %s now, %s with it" % [name, before, after]


func _make_side() -> Control:
	var frame: PanelContainer = UiKit.panel()
	frame.custom_minimum_size.x = SIDE
	var side: VBoxContainer = UiKit.column(6)
	frame.add_child(side)
	var well: PanelContainer = UiKit.panel("Well")
	side.add_child(well)
	_picture = OsDesktop.Picture.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.custom_minimum_size.y = 66.0
	_picture.paint = func(ink: Ink) -> void:
		if item() != null:
			OsIcons.draw(ink, item().id, Rect2((_picture.size - Vector2(64.0, 64.0)) / 2.0,
					Vector2(64.0, 64.0)), OsScheme.find(_scheme_id()))
	_picture.resized.connect(_picture.queue_redraw)
	well.add_child(_picture)
	name_label = UiKit.paragraph("", "HeadLabel")
	effect_label = UiKit.paragraph("")
	line_label = UiKit.paragraph("", "DimLabel")
	facts_label = UiKit.paragraph("")
	# In a small window the texts move, and the price and the button stay.
	var texts: VBoxContainer = UiKit.column(6)
	for label: Label in [name_label, effect_label, facts_label, line_label]:
		texts.add_child(label)
	var scroll: ScrollContainer = UiKit.scroll(texts)
	scroll.theme_type_variation = "PlainScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(scroll)
	trip_label = UiKit.paragraph("", "BadLabel")
	side.add_child(trip_label)
	reason_label = UiKit.paragraph("", "BadLabel")
	side.add_child(reason_label)
	try_button = UiKit.button("")
	try_button.pressed.connect(try_look)
	side.add_child(try_button)
	display_button = UiKit.button("Open the display settings")
	display_button.pressed.connect(func() -> void: go_wanted.emit("computer/display"))
	side.add_child(display_button)
	buy_button = UiKit.button("", "", "PrimaryButton")
	buy_button.pressed.connect(_on_buy_pressed)
	side.add_child(buy_button)
	after_label = UiKit.label("")
	after_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	side.add_child(after_label)
	return frame


## The colors that the player sees now.
func _scheme_id() -> String:
	return tried if tried.begins_with("scheme_") else str(_state.active["scheme"])
