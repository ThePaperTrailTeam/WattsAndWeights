class_name GameMenu
extends Control
## The menu on top of the game: continue, new game, and quit. The game stops behind it.

signal continue_pressed
signal new_game_pressed
signal quit_pressed

var continue_button: Button
var new_button: Button
var quit_button: Button
var ask: AskBox

var _status: Label


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel: PanelContainer = UiKit.panel()
	panel.custom_minimum_size.x = 380.0
	center.add_child(panel)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, Palette.S16)
	panel.add_child(margin)
	var body: VBoxContainer = UiKit.column(Palette.S12)
	margin.add_child(body)
	var title: Label = UiKit.label("Watts & Weights", "TitleLabel")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(title)
	_status = UiKit.paragraph("", "DimLabel")
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(_status)
	body.add_child(HSeparator.new())

	ask = AskBox.new()
	body.add_child(ask)
	var buttons: VBoxContainer = UiKit.column(Palette.S8)
	buttons.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ask.actions.add_child(buttons)
	continue_button = _button(buttons, "Continue", "PrimaryButton")
	continue_button.pressed.connect(func() -> void: continue_pressed.emit())
	new_button = _button(buttons, "New game", "")
	new_button.pressed.connect(func() -> void:
		ask.ask("Start a new game? The garage, the models, and the money of this game go away.",
				"Start a new game", func() -> void: new_game_pressed.emit()))
	quit_button = _button(buttons, "Save and quit", "")
	quit_button.pressed.connect(func() -> void: quit_pressed.emit())


## `problem` says why the game cannot save, or is empty.
func open(problem: String) -> void:
	ask.close()
	_status.text = "The game is paused and saved." if problem.is_empty() else problem
	UiKit.tint(_status, Palette.TEXT_DIM if problem.is_empty() else Palette.WARN)
	visible = true
	if is_inside_tree():
		continue_button.grab_focus(true)


func close() -> void:
	ask.close()
	visible = false


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Palette.fade(Palette.NIGHT, 0.72))


func _button(parent: Container, text: String, look: String) -> Button:
	var made: Button = UiKit.button(text, "", look)
	made.custom_minimum_size.y = 40.0
	parent.add_child(made)
	return made
