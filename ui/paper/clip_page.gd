class_name ClipPage
extends VBoxContainer
## One page on the clipboard of the menu. The owner builds the page from the parts of the
## paper style, one line after the other, and hears what the player does. A page calls no
## command of the game itself.
##
##     page.clear()
##     page.title("Pause")
##     page.choice("continue", "Continue")
##     page.focus_first()
##
## Each part has the name that the owner gives it. `chosen` tells the name of a choice,
## and `changed` tells the name of a line with its new value.

## The player selected a choice or a box.
signal chosen(id: String)
## The player changed a value: a line with values, a ruler, a box, or a text field.
signal changed(id: String, value: Variant)
## The player selected a page with the marks at the top.
signal mark_chosen(id: String)
## The player answered the question of `ask`.
signal answered(id: String, is_yes: bool)

var _question: PaperQuestion
var _question_id: String = ""


func _init() -> void:
	theme = PaperTheme.build()
	add_theme_constant_override("separation", 2)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Takes each part away.
func clear() -> void:
	_question = null
	_question_id = ""
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()


## The name of the page, in handwriting, with the line of a pen below it.
func title(text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = "TitleLabel"
	label.add_theme_font_size_override("font_size", 34)
	add_child(label)
	var line: Control = Stroke.new()
	line.custom_minimum_size = Vector2(0.0, 8.0)
	add_child(line)
	return label


## The marks of the pages at the top of the sheet.
func marks(ids: PackedStringArray, texts: PackedStringArray, selected: String) -> PaperMarks:
	var made: PaperMarks = PaperMarks.new()
	made.set_marks(ids, texts, selected)
	made.mark_chosen.connect(func(id: String) -> void: mark_chosen.emit(id))
	add_child(made)
	return made


## A choice in large typed letters. `detail` is a second, smaller line.
func choice(id: String, text: String, detail: String = "") -> PaperChoice:
	var made: PaperChoice = PaperChoice.new(text)
	made.detail = detail
	made.pressed.connect(func() -> void: chosen.emit(id))
	add_child(made)
	return made


## A choice in small letters, for a list with many lines.
func line(id: String, text: String, detail: String = "") -> PaperChoice:
	var made: PaperChoice = choice(id, text, detail)
	made.is_small = true
	return made


## A box with a cross: a setting that is on or off.
func tick(id: String, text: String, is_on: bool) -> PaperChoice:
	var made: PaperChoice = PaperChoice.new(text)
	made.tick = 1 if is_on else 0
	made.pressed.connect(func() -> void:
		made.tick = 1 - made.tick
		changed.emit(id, made.tick == 1))
	add_child(made)
	return made


## A line with a value from a short list. `texts` has the text of each value.
func value(id: String, text: String, values: Array, texts: PackedStringArray, now: Variant) -> PaperValue:
	var made: PaperValue = PaperValue.new(text)
	made.set_values(values, texts, now)
	made.value_chosen.connect(func(new_value: Variant) -> void: changed.emit(id, new_value))
	add_child(made)
	return made


## A ruler for a value from 0 to 1.
func ruler(id: String, text: String, now: float) -> PaperRuler:
	var made: PaperRuler = PaperRuler.new(text)
	made.set_value_no_signal(now)
	made.value_changed.connect(func(new_value: float) -> void: changed.emit(id, new_value))
	add_child(made)
	return made


## A line to write on. `changed` comes when the player ends the text with Enter.
func field(id: String, text: String, hint: String = "") -> LineEdit:
	var made: LineEdit = LineEdit.new()
	made.text = text
	made.placeholder_text = hint
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.text_submitted.connect(func(new_text: String) -> void: changed.emit(id, new_text))
	add_child(made)
	return made


## A text in plain letters. With `is_small`, the letters are small and pale.
func text(value_text: String, is_small: bool = false) -> Label:
	var label: Label = Label.new()
	label.text = value_text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.theme_type_variation = "SmallLabel" if is_small else ""
	add_child(label)
	return label


## A small head above a group of lines.
func head(value_text: String) -> Label:
	var label: Label = Label.new()
	label.text = value_text
	label.theme_type_variation = "TitleLabel"
	label.add_theme_font_size_override("font_size", 22)
	add_child(label)
	return label


## An empty space of some height.
func space(high: float = 10.0) -> Control:
	var made: Control = Control.new()
	made.custom_minimum_size = Vector2(0.0, high)
	add_child(made)
	return made


## Asks a question at the end of the page. The answer no has the keyboard. After the
## answer, the question goes away, and `answered` comes with `id`.
func ask(id: String, text: String, yes_text: String, no_text: String = "No") -> PaperQuestion:
	if _question != null:
		_drop_question()
	_question_id = id
	_question = PaperQuestion.new(text, yes_text, no_text)
	_question.answered.connect(_on_answer)
	add_child(_question)
	_question.take_keyboard.call_deferred()
	return _question


## True while a question waits for its answer.
func is_asking() -> bool:
	return _question != null


## Takes the question away with the answer no. False if there is no question.
func cancel_question() -> bool:
	if _question == null:
		return false
	_on_answer(false)
	return true


func _on_answer(is_yes: bool) -> void:
	var id: String = _question_id
	_drop_question()
	focus_first()
	answered.emit(id, is_yes)


func _drop_question() -> void:
	remove_child(_question)
	_question.queue_free()
	_question = null
	_question_id = ""


## Gives the keyboard to the first part that can take it.
func focus_first() -> void:
	if _question != null:
		_question.take_keyboard()
		return
	for child: Node in get_children():
		var control: Control = child as Control
		if control != null and control.focus_mode == Control.FOCUS_ALL and control.is_visible_in_tree() \
				and not (control is BaseButton and (control as BaseButton).disabled) and not control is PaperMarks:
			control.grab_focus()
			return


## The line of a pen below a title. It is not exactly level.
class Stroke:
	extends Control

	func _draw() -> void:
		draw_line(Vector2(0.0, 1.5), Vector2(size.x * 0.86, 3.4), PaperTheme.FOCUS, 1.6, true)
