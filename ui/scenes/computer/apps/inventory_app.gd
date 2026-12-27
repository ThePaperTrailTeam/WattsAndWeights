class_name InventoryApp
extends OsApp
## All parts of the player in one list: free parts, parts on the way, and the parts of each PC.
## The player sells a free part here.

## The state of a line.
enum Kind { FREE, BENCH, WAY, MACHINE }

## What the program asks the workshop. `ComputerScene.join_workshop` sets them.
var on_bench: Callable = func(_part_id: String) -> int: return 0
var draft_name: Callable = func() -> String: return "Rig 1"

var list: OsList
var picture: PartView
var name_label: Label
var note_label: Label
var action_button: Button
## For a used part: the test, and then the return to the seller.
var test_button: Button
var sum_label: Label

var _state: GameState
var _lines: Dictionary[String, Line] = {}
var _key: String = ""
var _sort: int = -1
var _is_reversed: bool = false


## The same parts in the same state.
class Line:
	var part: Part
	var kind: Kind
	var count: int = 1
	var machine_id: int = 0
	var place: String


func _init() -> void:
	app_id = "inventory"
	title = "Inventory"
	first_size = Vector2(640.0, 400.0)
	smallest = Vector2(480.0, 280.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	list = OsList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.columns = [
		OsList.Column.make("Part", 170.0, 1.0), OsList.Column.make("State", 150.0, 0.7),
		OsList.Column.make("New price", 90.0, 0.0, true),
	]
	list.empty_text = "You own no part yet. The shop sells them."
	list.picked.connect(func(_id: String) -> void: _show_side())
	list.activated.connect(func(_id: String) -> void:
		if not action_button.disabled and action_button.visible:
			act())
	list.head_pressed.connect(sort_by)
	body.add_child(list)
	var frame: PanelContainer = UiKit.panel()
	body.add_child(frame)
	var row: HBoxContainer = UiKit.row(10)
	row.custom_minimum_size.y = 72.0
	frame.add_child(row)
	var well: PanelContainer = UiKit.panel("Picture")
	well.custom_minimum_size.x = 104.0
	picture = PartView.new()
	well.add_child(picture)
	row.add_child(well)
	var texts: VBoxContainer = UiKit.column(0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	name_label = UiKit.label("", "CapsLabel")
	name_label.uppercase = false
	note_label = UiKit.paragraph("")
	texts.add_child(name_label)
	texts.add_child(note_label)
	action_button = UiKit.button("")
	action_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action_button.pressed.connect(act)
	var keys: VBoxContainer = UiKit.column(4)
	keys.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(keys)
	test_button = UiKit.button("")
	test_button.pressed.connect(_on_test)
	keys.add_child(test_button)
	keys.add_child(action_button)
	var status: PanelContainer = UiKit.panel("Status")
	sum_label = UiKit.label("")
	sum_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status.add_child(sum_label)
	body.add_child(status)


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	_sort = -1
	_is_reversed = false
	list.selected = ""
	refresh()


func refresh() -> void:
	var key: String = _find_key()
	if key != _key:
		_key = key
		_show_list()
	_show_side()


func open(_topic: String) -> void:
	if is_inside_tree() and list.is_visible_in_tree():
		list.grab_focus()


## The lines of the list, from top to bottom.
func shown() -> Array[Line]:
	var found: Array[Line] = []
	for id: String in list.ids():
		found.append(_lines[id])
	return found


func select(id: String) -> void:
	list.select(id)
	_show_side()


func sort_by(column: int) -> void:
	_is_reversed = _sort == column and not _is_reversed
	_sort = column
	_show_list()
	list.select(list.selected)


## Does the action of the selected line: a sale, or the way to the PC.
func act() -> void:
	var line: Line = _lines.get(list.selected)
	if line == null:
		return
	match line.kind:
		Kind.MACHINE:
			go_wanted.emit("workshop/%d" % line.machine_id)
		Kind.BENCH:
			go_wanted.emit("workshop")
		Kind.FREE:
			_ask_sale(line.part)


## Tests a used part, or gives it back to the seller after the test.
func _on_test() -> void:
	var line: Line = _lines.get(list.selected)
	if line == null or line.kind != Kind.FREE:
		return
	var id: String = line.part.id
	if _state.used().test_problem(_state, id).is_empty():
		_state.used().test(_state, id)
	elif _free(id) > 0:
		_state.used().give_back(_state, id)
	refresh()


## What the player knows about a used part.
func _used_text(part: Part) -> String:
	var hours: String = "%s hours for somebody else. " % UiKit.count(roundi(part.used_hours))
	if not _state.used().tested.has(part.id):
		return hours + "Nobody tested it here yet."
	return hours + ("The test found errors. This part dies soon." if part.is_bad else "The test found no error.")


func _ask_sale(part: Part) -> void:
	ask(title, "Sell one %s for %s? A new one costs %s." % [
		part.name, UiKit.money(_state.used().value(_state, part)), PartPicks.price(_state.catalog.find(part.origin_id).price)],
			["Sell it", "Keep it"], func(index: int) -> void:
				# The time runs while the question is open, so the part can be on the bench now.
				if index == 0 and _free(part.id) > 0:
					_state.sell_part(part.id)
					refresh())


func _free(part_id: String) -> int:
	return _state.inventory.count(part_id) - int(on_bench.call(part_id))


## The parts, their places, and the names of the machines.
func _find_key() -> String:
	var key: String = draft_name.call() + " " + " ".join(_state.inventory)
	for id: String in _state.inventory:
		key += str(on_bench.call(id))
	for order: Dictionary in _state.orders:
		key += " +" + str(order["part_id"])
	for machine: Machine in _state.machines:
		key += " %d %s %d" % [machine.id, machine.name, machine.build.get_instance_id()]
	return key


func _collect() -> void:
	_lines.clear()
	for id: String in _state.inventory:
		if not _lines.has("free/" + id) and not _lines.has("bench/" + id):
			var used: int = int(on_bench.call(id))
			var free: int = _state.inventory.count(id) - used
			if free > 0:
				_add("free/" + id, id, Kind.FREE, "Not used", free)
			if used > 0:
				_add("bench/" + id, id, Kind.BENCH, "On the bench", used)
	for order: Dictionary in _state.orders:
		var id: String = order["part_id"]
		_add("way/" + id, id, Kind.WAY, "On the way", 1)
	for machine: Machine in _state.machines:
		for part: Part in machine.build.all_parts():
			_add("%d/%s" % [machine.id, part.id], part.id, Kind.MACHINE, "In %s" % machine.name, 1)
			_lines["%d/%s" % [machine.id, part.id]].machine_id = machine.id


func _add(key: String, part_id: String, kind: Kind, place: String, count: int) -> void:
	if _lines.has(key):
		_lines[key].count += count
		return
	var line: Line = Line.new()
	line.part = _state.catalog.find(part_id)
	line.kind = kind
	line.place = place
	line.count = count
	_lines[key] = line


func _show_list() -> void:
	_collect()
	var keys: Array[String] = _lines.keys()
	keys.sort_custom(_is_before)
	if _is_reversed:
		keys.reverse()
	var rows: Array[OsList.Row] = []
	var count: int = 0
	var new_price: float = 0.0
	var value: float = 0.0
	for key: String in keys:
		var line: Line = _lines[key]
		count += line.count
		var of_new: float = _state.catalog.find(line.part.origin_id).price
		new_price += of_new * float(line.count)
		value += _state.used().value(_state, line.part) * float(line.count)
		rows.append(OsList.Row.make(key, PackedStringArray([
			line.part.name if line.count == 1 else "%d x %s" % [line.count, line.part.name],
			line.place, PartPicks.price(of_new)])))
	list.sort_column = _sort
	list.is_reversed = _is_reversed
	list.show_rows(rows)
	if list.selected.is_empty() and not rows.is_empty():
		list.select(rows[0].id)
	sum_label.text = "%s. New, they cost %s together. A sale of all brings %s." % [
		"1 part" if count == 1 else "%d parts" % count, PartPicks.price(new_price),
		UiKit.money(value)]


func _is_before(a: String, b: String) -> bool:
	var first: Line = _lines[a]
	var second: Line = _lines[b]
	match _sort:
		0:
			if first.part != second.part:
				return PartPicks.by_name(first.part, second.part)
		2:
			if first.part.price != second.part.price:
				return first.part.price < second.part.price
	if first.kind != second.kind:
		return first.kind < second.kind
	if first.machine_id != second.machine_id:
		return first.machine_id < second.machine_id
	return PartPicks.by_type(first.part, second.part)


func _show_side() -> void:
	var line: Line = _lines.get(list.selected)
	action_button.visible = line != null and line.kind != Kind.WAY
	action_button.disabled = false
	test_button.visible = false
	action_button.tooltip_text = ""
	picture.part = null if line == null else line.part
	(picture.get_parent() as Control).visible = line != null
	if line == null:
		name_label.text = ""
		note_label.text = "The list shows each part that you buy."
		return
	name_label.text = line.part.name
	match line.kind:
		Kind.FREE:
			note_label.text = "%s. %s percent of the new price comes back." % [
				PartPicks.short(line.part), UiKit.number(_state.sell_share() * 100.0, 1)]
			action_button.text = "Sell one for %s..." % UiKit.money(
					_state.used().value(_state, line.part))
			if line.part.is_used():
				note_label.text = _used_text(line.part)
				var can_test: bool = _state.used().test_problem(_state, line.part.id).is_empty()
				test_button.visible = can_test or _state.used().returns.has(line.part.id)
				test_button.text = "Test it" if can_test else "Give it back for %s" % UiKit.money(line.part.price)
		Kind.BENCH:
			note_label.text = "It is in the PC that you build: %s." % draft_name.call()
			action_button.text = "Go to the workshop"
		Kind.WAY:
			note_label.text = "It arrives %s." % PartPicks.arrival(_state.hour)
		Kind.MACHINE:
			var machine: Machine = _state.find_machine(line.machine_id)
			note_label.text = "It is in %s. Take it out in the workshop." % machine.name
			action_button.text = "Change %s" % OsWindow.short(
					ArtFonts.sans_medium(), machine.name, 14, 120.0)
			if machine.job != Machine.Job.IDLE:
				action_button.disabled = true
				note_label.text = "It is in %s, which works now. Stop its job first." % machine.name
