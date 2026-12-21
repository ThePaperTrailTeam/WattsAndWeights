class_name AskBox
extends VBoxContainer
## Buttons for actions that a person cannot take back. After a push, a question takes the
## place of the buttons. Only the answer "yes" does the action.

var yes_button: Button
var no_button: Button
## Put the buttons of the actions here.
var actions: HBoxContainer

var _question: PanelContainer
var _label: Label
var _action: Callable


func _init() -> void:
	actions = UiKit.row()
	add_child(actions)
	_question = UiKit.panel("Well")
	_question.visible = false
	add_child(_question)
	var body: VBoxContainer = UiKit.column(Palette.S12)
	_question.add_child(body)
	_label = UiKit.paragraph("")
	body.add_child(_label)
	var answers: HBoxContainer = UiKit.row()
	body.add_child(answers)
	yes_button = UiKit.button("", "", "DangerButton")
	yes_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes_button.pressed.connect(_on_yes)
	answers.add_child(yes_button)
	no_button = UiKit.button("Cancel")
	no_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no_button.pressed.connect(close)
	answers.add_child(no_button)


func ask(question: String, yes: String, action: Callable) -> void:
	_label.text = question
	yes_button.text = yes
	_action = action
	actions.visible = false
	_question.visible = true


func is_asking() -> bool:
	return _question.visible


func close() -> void:
	_question.visible = false
	actions.visible = true


func _on_yes() -> void:
	close()
	_action.call()
