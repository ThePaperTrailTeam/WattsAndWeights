class_name PaperQuestion
extends VBoxContainer
## A question on a page, with the answer yes and the answer no. The answer no has the
## keyboard first, so a fast key changes nothing.

## The player gave the answer.
signal answered(is_yes: bool)

var text_label: Label
var yes: PaperChoice
var no: PaperChoice


func _init(text: String = "", yes_text: String = "Yes", no_text: String = "No") -> void:
	add_theme_constant_override("separation", 6)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_label = Label.new()
	text_label.text = text
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.theme_type_variation = "BadLabel"
	text_label.add_theme_font_size_override("font_size", TextSize.px(15))
	add_child(text_label)
	no = PaperChoice.new(no_text)
	no.pressed.connect(func() -> void: answered.emit(false))
	add_child(no)
	yes = PaperChoice.new(yes_text)
	yes.pressed.connect(func() -> void: answered.emit(true))
	add_child(yes)


## Gives the keyboard to the answer no.
func take_keyboard() -> void:
	if no.is_visible_in_tree():
		no.grab_focus()
