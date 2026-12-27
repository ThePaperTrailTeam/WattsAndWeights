class_name FutureApp
extends OsApp
## The ends that the player can choose. Each one shows what it needs and how much of it is done.

const FILE: String = "res://data/text/endings.json"
## The words for each `Endings.Check`. A check with no number to show has no second word.
const WORDS: Dictionary[String, String] = {
	"top_days": "Days with the best model of all", "fame": "Fame", "trust": "Trust", "profit": "Profit each day",
	"part": "Your part of the company", "opened": "Models that you gave away", "quality": "Quality of the live model",
	"cash": "Cash", "no_debt": "No debt at the bank", "thinking": "Research: Reasoning models",
	"scaling": "Research: The scaling rules", "red_team": "Research: Red-team tests",
}
const YES_NO: Array[String] = ["no_debt", "thinking", "scaling", "red_team"]
const LINES: int = 6

var texts: Dictionary = {}
var list: OsList
var name_label: Label
var about_label: Label
var names: Array[Label] = []
var values: Array[Label] = []
var hint_label: Label
var do_button: Button

var _state: GameState
var _key: String = ""


func _init() -> void:
	app_id = "future"
	title = "Future"
	first_size = Vector2(600.0, 540.0)
	smallest = Vector2(540.0, 510.0)
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	texts = read if read is Dictionary else {}
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	body.add_child(UiKit.paragraph("Where does all of this go? You choose it here. There is no hurry."))
	list = OsList.new()
	list.columns = [OsList.Column.make("Way", 220.0, 1.0), OsList.Column.make("Done", 70.0, 0.0, true),
		OsList.Column.make("State", 150.0, 0.0)]
	list.custom_minimum_size.y = OsList.HEAD + OsList.LINE * Endings.LIST.size()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.picked.connect(func(_id: String) -> void: _show_way())
	body.add_child(list)
	var panel: PanelContainer = UiKit.panel()
	body.add_child(panel)
	var lines: VBoxContainer = UiKit.column(4)
	panel.add_child(lines)
	name_label = UiKit.paragraph("", "HeadLabel")
	about_label = UiKit.paragraph("")
	lines.add_child(name_label)
	lines.add_child(about_label)
	for index: int in LINES:
		var line: HBoxContainer = UiKit.row()
		names.append(UiKit.label(""))
		line.add_child(names[index])
		line.add_child(UiKit.spring())
		values.append(UiKit.label("", "NumberLabel"))
		line.add_child(values[index])
		lines.add_child(line)
	hint_label = UiKit.paragraph("", "DimLabel")
	lines.add_child(hint_label)
	var keys: HBoxContainer = UiKit.row(6)
	body.add_child(keys)
	do_button = UiKit.button("", "", "PrimaryButton")
	do_button.pressed.connect(_ask_to_do)
	keys.add_child(do_button)


func bind(state: GameState) -> void:
	_state = state
	list.selected = Endings.LIST[0]
	_key = ""
	refresh()


func refresh() -> void:
	var area: Endings = _state.endings()
	var key: String = "%d %.0f %d %s %d" % [_state.hour, _state.cash, area.run_until, area.ended, area.seen.size()]
	if key == _key:
		return
	_key = key
	var rows: Array[OsList.Row] = []
	for id: String in Endings.LIST:
		var checks: Array[Endings.Check] = area.checks(_state, id)
		var done: int = checks.filter(func(check: Endings.Check) -> bool: return check.is_done()).size()
		var row: OsList.Row = OsList.Row.make(id, PackedStringArray([_text(id, "name"), "%d of %d" % [done, checks.size()], _word(id)]))
		row.is_strong = area.problem(_state, id).is_empty()
		rows.append(row)
	list.show_rows(rows)
	_show_way()


## The text of one check, with the value now and the value that it needs.
static func value_text(check: Endings.Check) -> String:
	if YES_NO.has(check.key):
		return "done" if check.is_done() else "not yet"
	match check.key:
		"profit", "cash":
			return "%s of %s" % [SharesApp.whole(check.now), SharesApp.whole(check.need)]
		"part":
			return "%s of %s" % [SharesApp.percent(check.now), SharesApp.percent(check.need)]
	return "%d of %d" % [floori(check.now), roundi(check.need)]


func _word(id: String) -> String:
	var area: Endings = _state.endings()
	if area.seen.has(id) or (id == "run" and area.seen.has("safe")):
		return "Done"
	if id == "run" and area.run_until > 0:
		return "Until %s" % ReaderApp.date_of(area.run_until)
	return "Ready" if area.problem(_state, id).is_empty() else "Not yet"


func _show_way() -> void:
	var id: String = list.selected
	var area: Endings = _state.endings()
	var checks: Array[Endings.Check] = area.checks(_state, id)
	name_label.text = _text(id, "name")
	about_label.text = _text(id, "about")
	if id == "run":
		checks.append_array(Endings.safety(_state))
	for index: int in LINES:
		names[index].get_parent().visible = index < checks.size()
		if index < checks.size():
			names[index].text = WORDS.get(checks[index].key, checks[index].key)
			values[index].text = value_text(checks[index])
	hint_label.visible = id in ["run", "sale"]
	if id == "run":
		hint_label.text = "The last two lines are not needed for the start. On the last day, they decide if the machine is on your side."
	elif id == "sale":
		var price: float = Endings.sale_price(_state)
		hint_label.text = "Omnivast pays %s now. Your part of it is %s." % [
				SharesApp.whole(price), SharesApp.whole(price * _state.investors().own_part())]
	var problem: String = area.problem(_state, id)
	do_button.text = _text(id, "button")
	do_button.disabled = not problem.is_empty()
	do_button.tooltip_text = problem


func _ask_to_do() -> void:
	var id: String = list.selected
	ask(title, _text(id, "ask").format({"cost": SharesApp.whole(Endings.run_cost(_state))}), ["Yes", "Not today"], func(index: int) -> void:
		if index == 0 and _state.endings().choose(_state, id).is_empty():
			_key = ""
			refresh()
			changed.emit())


func _text(id: String, key: String) -> String:
	return str((texts.get(id, {}) as Dictionary).get(key, ""))
