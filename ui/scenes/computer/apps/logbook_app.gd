class_name LogbookApp
extends OsApp
## The logbook of the company. The first page has the events of the world: the one that waits for an answer, the
## effects of now, and the old ones. The second page has the reports about the large failures.
## A topic is `events` or `reports`.

const PAGES: Array[String] = ["events", "reports"]
const TITLES: Array[String] = ["Events", "Reports"]
const KINDS: Dictionary[String, String] = {
	"hardware": "Hardware", "market": "Market", "world": "World", "company": "Company", "funny": "Odd",
}

var tabs: TabBar
var effects_label: Label
var list: OsList
var name_label: Label
var text_label: Label
var cause_label: Label
var note_label: Label
var answer_buttons: Array[Button] = []
var report_list: OsList
var report_name: Label
var report_text: Label

var _state: GameState
var _pages: Array[Control] = []
var _key: String = ""


func _init() -> void:
	app_id = "logbook"
	title = "Logbook"
	first_size = Vector2(640.0, 540.0)
	smallest = Vector2(560.0, 500.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	tabs = TabBar.new()
	for text: String in TITLES:
		tabs.add_tab(text)
	tabs.tab_changed.connect(func(_index: int) -> void: refresh())
	body.add_child(tabs)
	_pages = [_make_events(), _make_reports()]
	for page: Control in _pages:
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_child(page)


func bind(state: GameState) -> void:
	_state = state
	list.selected = ""
	report_list.selected = ""
	_key = ""
	refresh()


func refresh() -> void:
	var key: String = "%d %d %.2f %d %d" % [
			tabs.current_tab, _state.hour, _state.cash, _state.events().open().size(), _state.events().history.size()]
	if key == _key:
		return
	_key = key
	for index: int in _pages.size():
		_pages[index].visible = index == tabs.current_tab
	if tabs.current_tab == 0:
		_show_events()
	else:
		_show_reports()


func open(topic: String) -> void:
	if PAGES.has(topic):
		tabs.current_tab = PAGES.find(topic)
		list.selected = ""
		report_list.selected = ""
		_key = ""
		refresh()


func is_at(topic: String) -> bool:
	return topic.is_empty() or topic == PAGES[tabs.current_tab]


## The events that wait for an answer.
func badge() -> int:
	return 0 if _state == null else _state.events().open().size()


# ---------------------------------------------------------------- the events

func _make_events() -> Control:
	var page: VBoxContainer = UiKit.column(6)
	effects_label = UiKit.paragraph("")
	page.add_child(effects_label)
	list = OsList.new()
	list.columns = [
		OsList.Column.make("Event", 200.0, 1.0), OsList.Column.make("Kind", 76.0, 0.0),
		OsList.Column.make("State", 130.0, 0.0), OsList.Column.make("Date", 104.0, 0.0)]
	list.custom_minimum_size.y = OsList.HEAD + OsList.LINE * 5.0
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.empty_text = "Nothing happened yet. This is also an event, but a small one."
	list.picked.connect(func(_id: String) -> void: _show_event())
	page.add_child(list)
	var panel: PanelContainer = UiKit.panel()
	page.add_child(panel)
	var body: VBoxContainer = UiKit.column(4)
	panel.add_child(body)
	name_label = UiKit.paragraph("", "HeadLabel")
	text_label = UiKit.paragraph("")
	cause_label = UiKit.paragraph("")
	note_label = UiKit.paragraph("", "DimLabel")
	for each: Label in [name_label, text_label, cause_label, note_label]:
		body.add_child(each)
	for number: int in EventBook.MOST_ANSWERS:
		var button: Button = UiKit.button("")
		button.pressed.connect(func() -> void: _choose(number))
		answer_buttons.append(button)
		body.add_child(button)
	return page


func _show_events() -> void:
	var area: WorldEvents = _state.events()
	var words: PackedStringArray = PackedStringArray()
	for one: WorldEvents.Happened in area.active():
		var event: EventBook.Event = area.book.find(one.id)
		words.append("%s: %s until %s." % [
				area.text_of(one, event.name), ResearchApp.words_of(event.answers[one.answer].effects), GameState.date_of(one.ends)])
	effects_label.text = "Now nothing in the world changes your numbers." if words.is_empty() else "\n".join(words)
	var rows: Array[OsList.Row] = []
	for index: int in range(area.history.size() - 1, -1, -1):
		var one: WorldEvents.Happened = area.history[index]
		var event: EventBook.Event = area.book.find(one.id)
		var row: OsList.Row = OsList.Row.make(_id_of(one), PackedStringArray([
				area.text_of(one, event.name), KINDS[event.kind], _state_of(one), ReaderApp.date_of(one.hour)]))
		row.is_strong = one.until > 0
		rows.append(row)
	list.show_rows(rows)
	if list.index_of(list.selected) < 0:
		var waiting: Array[WorldEvents.Happened] = area.open()
		list.select("" if rows.is_empty() else _id_of(waiting[0]) if not waiting.is_empty() else rows[0].id)
	_show_event()


static func _state_of(one: WorldEvents.Happened) -> String:
	if one.until > 0:
		return "Your answer?"
	return "Has an effect" if one.ends > 0 else "Over"


static func _id_of(one: WorldEvents.Happened) -> String:
	return "%s %d" % [one.id, one.hour]


## The event of the selected row, or null.
func _selected() -> WorldEvents.Happened:
	for one: WorldEvents.Happened in _state.events().history:
		if _id_of(one) == list.selected:
			return one
	return null


func _show_event() -> void:
	var area: WorldEvents = _state.events()
	var one: WorldEvents.Happened = _selected()
	name_label.get_parent().get_parent().visible = one != null
	if one == null:
		return
	var event: EventBook.Event = area.book.find(one.id)
	name_label.text = area.text_of(one, event.name)
	text_label.text = area.text_of(one, event.text)
	cause_label.visible = one.by_cause
	cause_label.text = "The cause: %s" % event.cause_text
	if one.until > 0:
		note_label.text = "With no answer until %s, the last one counts." % GameState.date_of(one.until)
	else:
		var answer: EventBook.Answer = event.answers[one.answer]
		note_label.text = "%s. %s" % [area.text_of(one, answer.text), area.text_of(one, answer.note)]
		if one.money != 0.0:
			note_label.text += (" It brought %s." if one.money > 0.0 else " It cost %s.") % Money.text(absf(one.money))
	for number: int in answer_buttons.size():
		var button: Button = answer_buttons[number]
		button.visible = one.until > 0 and number < event.answers.size()
		if button.visible:
			var cost: float = area.cost_of(_state, event.answers[number])
			var problem: String = area.answer_problem(_state, one.id, number)
			button.text = area.text_of(one, event.answers[number].text) + (": %s" % Money.text(cost) if cost > 0.0 else "")
			button.disabled = not problem.is_empty()
			button.tooltip_text = problem


func _choose(number: int) -> void:
	var one: WorldEvents.Happened = _selected()
	if one != null and _state.events().answer(_state, one.id, number).is_empty():
		changed.emit()
	_key = ""
	refresh()


# ---------------------------------------------------------------- the reports

func _make_reports() -> Control:
	var page: VBoxContainer = UiKit.column(6)
	report_list = OsList.new()
	report_list.columns = [OsList.Column.make("What happened", 260.0, 1.0), OsList.Column.make("Date", 104.0, 0.0)]
	report_list.custom_minimum_size.y = OsList.HEAD + OsList.LINE * 5.0
	report_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	report_list.empty_text = "No large failure yet. The page is ready."
	report_list.picked.connect(func(_id: String) -> void: _show_report())
	page.add_child(report_list)
	var panel: PanelContainer = UiKit.panel()
	page.add_child(panel)
	var body: VBoxContainer = UiKit.column(4)
	panel.add_child(body)
	report_name = UiKit.paragraph("", "HeadLabel")
	report_text = UiKit.paragraph("")
	body.add_child(report_name)
	body.add_child(report_text)
	return page


func _show_reports() -> void:
	var reports: Array[Incidents.Report] = _state.incidents().reports
	var rows: Array[OsList.Row] = []
	for index: int in range(reports.size() - 1, -1, -1):
		rows.append(OsList.Row.make("%d %s" % [reports[index].hour, reports[index].title],
				PackedStringArray([reports[index].title, ReaderApp.date_of(reports[index].hour)])))
	report_list.show_rows(rows)
	if report_list.index_of(report_list.selected) < 0:
		report_list.select("" if rows.is_empty() else rows[0].id)
	_show_report()


func _show_report() -> void:
	var found: Incidents.Report = null
	for one: Incidents.Report in _state.incidents().reports:
		if "%d %s" % [one.hour, one.title] == report_list.selected:
			found = one
	report_name.get_parent().get_parent().visible = found != null
	if found == null:
		return
	report_name.text = found.title
	var lines: PackedStringArray = PackedStringArray()
	for number: int in found.lines.size():
		lines.append("%d. %s" % [number + 1, found.lines[number]])
	report_text.text = "\n".join(lines)
