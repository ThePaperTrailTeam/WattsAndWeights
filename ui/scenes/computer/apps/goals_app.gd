class_name GoalsApp
extends OsApp
## The goals of the company: all of them with their progress, and a stamp on each one that is
## done. Below the list is the text of the selected goal.

## The player shows or hides the present goal on the note.
signal line_chosen(is_on: bool)

const STAMP: String = "DONE"
## The line of a challenge needs this height.
const CHALLENGE_LINE: float = 34.0

## The texts of each goal, by its id. `Main` reads them.
var texts: Dictionary = {}
## The text after the last goal. `Main` reads it.
var empty_text: String = ""

## The challenge of this game with its goal. A game with no challenge does not show it.
var challenge_label: Label
var list: OsList
var name_label: Label
var text_label: Label
var bar: ProgressBar
var progress_label: Label
var end_label: Label
var line_box: CheckBox

var _state: GameState
var _key: String = ""


func _init() -> void:
	app_id = "goals"
	title = "Goals"
	_set_sizes(0.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	challenge_label = UiKit.paragraph("", "HeadLabel")
	body.add_child(challenge_label)
	list = OsList.new()
	list.columns = [
		OsList.Column.make("Goal", 180.0, 1.0), OsList.Column.make("Progress", 166.0, 0.0, true),
		OsList.Column.make("", 72.0, 0.0),
	]
	list.columns[2].is_stamp = true
	list.custom_minimum_size.y = OsList.EDGE * 2.0 + OsList.HEAD \
			+ OsList.LINE * float(Goals.LIST.size())
	list.picked.connect(func(_id: String) -> void: _show_goal())
	body.add_child(list)
	var panel: PanelContainer = UiKit.panel()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(panel)
	var side: VBoxContainer = UiKit.column(6)
	panel.add_child(side)
	name_label = UiKit.paragraph("", "HeadLabel")
	text_label = UiKit.paragraph("")
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.custom_minimum_size.y = 18.0
	progress_label = UiKit.label("")
	end_label = UiKit.paragraph("", "DimLabel")
	for each: Control in [name_label, text_label, bar, progress_label, end_label]:
		side.add_child(each)
	line_box = CheckBox.new()
	line_box.text = "Show the present goal on the note on the monitor"
	line_box.set_pressed_no_signal(true)
	line_box.toggled.connect(func(is_on: bool) -> void: line_chosen.emit(is_on))
	body.add_child(line_box)


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	_set_sizes(0.0 if state.rules().challenge.is_empty() else CHALLENGE_LINE)
	list.selected = ""
	refresh()
	var id: String = GoalWords.next(state)
	list.select(Goals.of(state)[-1] if id.is_empty() else id)
	_show_goal()


func refresh() -> void:
	_show_challenge()
	var rows: Array[OsList.Row] = []
	var present: String = GoalWords.next(_state)
	var key: String = present
	for id: String in Goals.of(_state):
		var is_done: bool = _state.goals_done.has(id)
		# The number of a goal that is done can be small again, so it does not show.
		var row: OsList.Row = OsList.Row.make(id, PackedStringArray([
			_text(id, "name"), "" if is_done else GoalWords.progress(id, _state),
			STAMP if is_done else ""]))
		row.is_strong = id == present
		key += "|" + " ".join(row.cells)
		rows.append(row)
	if key == _key:
		return
	_key = key
	list.show_rows(rows)
	_show_goal()


func _set_sizes(more: float) -> void:
	first_size = Vector2(560.0, 470.0 + more)
	smallest = Vector2(440.0, 462.0 + more)


func _show_challenge() -> void:
	var rules: HouseRules = _state.rules()
	challenge_label.visible = not rules.challenge.is_empty()
	if not challenge_label.visible:
		return
	var name: String = NewGamePage.challenge_text(rules.challenge, "name")
	match rules.result:
		"won":
			challenge_label.text = "%s: you won this challenge." % name
		"lost":
			challenge_label.text = "%s: the date is over." % name
		_:
			challenge_label.text = "%s: %s of %s a day, %d days remain." % [name, "$%s" % Money.count(roundi(_state.daily_profit())),
					"$%s" % Money.count(roundi(rules.goal())), ceili((rules.until - _state.hour) / 24.0)]


## The list is longer than its window after the offer of the office or of the hall, so the present goal shows.
func open(_topic: String) -> void:
	var present: String = GoalWords.next(_state)
	if not present.is_empty():
		select(present)
	if is_inside_tree() and list.is_visible_in_tree():
		list.grab_focus()


func select(id: String) -> void:
	list.select(id)
	_show_goal()


func _show_goal() -> void:
	var id: String = list.selected
	if id.is_empty():
		return
	var is_done: bool = _state.goals_done.has(id)
	name_label.text = _text(id, "name")
	text_label.text = _text(id, "done" if is_done else "text")
	bar.visible = not is_done
	bar.value = GoalWords.share(id, _state)
	progress_label.visible = not is_done
	progress_label.text = "Now: %s" % GoalWords.progress(id, _state)
	end_label.text = empty_text
	end_label.visible = GoalWords.next(_state).is_empty()


func _text(id: String, field: String) -> String:
	return (texts.get(id, {}) as Dictionary).get(field, id)
