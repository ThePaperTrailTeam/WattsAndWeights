class_name ReaderApp
extends OsApp
## The base of a program with a list at the top and one text below it, such as the mail.

## The texts of the file of the program. `Main` reads them.
var empty_text: String = "":
	set(value):
		empty_text = value
		list.empty_text = value

var list: OsList
var head_label: Label
var from_label: Label
var body_label: Label

var _state: GameState
var _page: ScrollContainer


func _init() -> void:
	first_size = Vector2(640.0, 486.0)
	smallest = Vector2(440.0, 320.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	list = OsList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.size_flags_stretch_ratio = 0.8
	list.picked.connect(show_entry)
	body.add_child(list)
	var text: VBoxContainer = UiKit.column(4)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_label = UiKit.paragraph("", "HeadLabel")
	from_label = UiKit.paragraph("", "DimLabel")
	body_label = UiKit.paragraph("")
	for label: Label in [head_label, from_label, body_label]:
		text.add_child(label)
	_page = UiKit.scroll(text)
	var inside: MarginContainer = text.get_parent() as MarginContainer
	inside.add_theme_constant_override("margin_left", 8)
	inside.add_theme_constant_override("margin_top", 6)
	body.add_child(_page)


## Shows the text of a row. A program gives the texts to `show_text`.
func show_entry(_id: String) -> void:
	pass


func show_text(head: String, from: String, text: String) -> void:
	head_label.text = head
	from_label.text = from
	body_label.text = text
	for label: Label in [head_label, from_label, body_label]:
		label.visible = not label.text.is_empty()
	_page.scroll_vertical = 0


## A date for a list, such as `1 Jan 2020`.
static func date_of(hour: int) -> String:
	var date: Dictionary = Time.get_datetime_dict_from_unix_time(GameState.START_UNIX + hour * 3600)
	return "%d %s %d" % [date["day"], GameState.MONTHS[int(date["month"]) - 1].left(3), date["year"]]


func _focus_list() -> void:
	if is_inside_tree() and list.is_visible_in_tree():
		list.grab_focus()
