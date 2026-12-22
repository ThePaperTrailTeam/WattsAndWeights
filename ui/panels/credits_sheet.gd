class_name CreditsSheet
extends PaperSheet
## The names of the people and of the work that the game uses, on a sheet that scrolls. The
## content is data, see `data/text/credits.json`:
## `{"sections": [{"title": "", "lines": [{"name": "", "note": ""}]}]}`. A line can have only one
## of its two texts.

const WIDE: float = 560.0
const HIGH: float = 520.0
## The way of one push of an arrow key.
const STEP: int = 48

var scroll: ScrollContainer

var _lines: VBoxContainer


func _init() -> void:
	super()
	custom_minimum_size.x = WIDE
	title_label.text = "Credits"
	detail_label.visible = false
	scroll = ScrollContainer.new()
	scroll.custom_minimum_size.y = HIGH
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	bar.custom_minimum_size.x = 12.0
	for look: Array in [["scroll", PaperTheme.SHEET_HIGH], ["grabber", PaperTheme.FAINT],
			["grabber_highlight", PaperTheme.INK], ["grabber_pressed", PaperTheme.INK]]:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = look[1]
		box.set_content_margin_all(6.0)
		bar.add_theme_stylebox_override(look[0], box)
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_right", 14)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	_lines = UiKit.column(2)
	margin.add_child(_lines)
	close_button.gui_input.connect(_on_key)


## Shows the sections in the order of the data. False if there is nothing to show.
func show_texts(texts: Dictionary) -> bool:
	for child: Node in _lines.get_children():
		_lines.remove_child(child)
		child.queue_free()
	var sections: Variant = texts.get("sections")
	if not sections is Array:
		return false
	for section: Variant in sections:
		if section is Dictionary:
			_add_section(section)
	return _lines.get_child_count() > 0


func _add_section(section: Dictionary) -> void:
	var title: String = str(section.get("title", ""))
	if not title.is_empty():
		if _lines.get_child_count() > 0:
			var space: Control = Control.new()
			space.custom_minimum_size.y = 12.0
			_lines.add_child(space)
		var head: Label = UiKit.paragraph(title, "TitleLabel")
		head.add_theme_font_size_override("font_size", 22)
		_lines.add_child(head)
	var lines: Variant = section.get("lines")
	if not lines is Array:
		return
	for line: Variant in lines:
		if not line is Dictionary:
			continue
		var name: String = str(line.get("name", ""))
		var note: String = str(line.get("note", ""))
		if not name.is_empty():
			var label: Label = UiKit.paragraph(name)
			label.add_theme_font_override("font", ArtFonts.sans_bold())
			_lines.add_child(label)
		if not note.is_empty():
			_lines.add_child(UiKit.paragraph(note, "SmallLabel" if not name.is_empty() else ""))


## All texts on the sheet, in their order.
func texts_shown() -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for child: Node in _lines.get_children():
		if child is Label:
			found.append((child as Label).text)
	return found


func _on_key(event: InputEvent) -> void:
	var way: int = 0
	if event.is_action_pressed("ui_down", true):
		way = STEP
	elif event.is_action_pressed("ui_up", true):
		way = -STEP
	elif event.is_action_pressed("ui_page_down", true):
		way = int(HIGH) - STEP
	elif event.is_action_pressed("ui_page_up", true):
		way = STEP - int(HIGH)
	if way != 0:
		scroll.scroll_vertical += way
		close_button.accept_event()
