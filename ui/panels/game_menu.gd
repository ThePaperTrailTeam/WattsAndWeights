class_name GameMenu
extends Control
## The menu on top of the game: a sheet of paper with the ways out and the settings. The game
## stops behind it. The credits are a second sheet.

signal continue_pressed
signal new_game_pressed
signal quit_pressed
## The player changed the setting for the move between the scenes.
signal move_chosen(is_on: bool)
## The player selected the quality of the light in the 3D scenes: "high" or "low".
signal light_chosen(quality: String)
signal full_screen_chosen(is_on: bool)
## The player selected a volume from 0 to 1, for a key of `GameSettings.volumes`.
signal volume_chosen(kind: String, volume: float)
signal mute_chosen(is_on: bool)

var continue_button: PaperButton
var new_button: PaperButton
var credits_button: PaperButton
var quit_button: PaperButton
var ask: AskBox
## On if the view moves from one place to the next one.
var move_switch: TickLine
## On for the high quality of the light in the 3D scenes.
var light_switch: TickLine
var full_switch: TickLine
## The lines of the volumes, by the keys of `GameSettings.volumes`.
var volume_lines: Dictionary[String, VolumeLine] = {}
var mute_switch: TickLine
var sheet: PaperSheet
var credits: CreditsSheet


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	sheet = PaperSheet.new()
	sheet.visible = true
	sheet.title_label.text = "Watts & Weights"
	sheet.close_button.visible = false
	sheet.detail_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	sheet.detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	center.add_child(sheet)
	credits = CreditsSheet.new()
	credits.close_pressed.connect(_show_credits.bind(false))
	center.add_child(credits)

	ask = AskBox.new()
	sheet.body.add_child(ask)
	var lines: VBoxContainer = UiKit.column(Palette.S8)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ask.actions.add_child(lines)
	continue_button = _button(lines, "Continue")
	continue_button.is_main = true
	continue_button.pressed.connect(func() -> void: continue_pressed.emit())
	new_button = _button(lines, "New game")
	new_button.pressed.connect(func() -> void:
		ask.ask("Start a new game? The garage, the models, and the money of this game go away.",
				"Start a new game", func() -> void: new_game_pressed.emit())
		_focus(ask.no_button))
	var ticks: VBoxContainer = UiKit.column(0)
	lines.add_child(ticks)
	move_switch = _tick(ticks, "Motion of the view",
			"Off: the next place shows at once, and the view does not sway.")
	move_switch.toggled.connect(func(is_on: bool) -> void: move_chosen.emit(is_on))
	light_switch = _tick(ticks, "High light quality",
			"Off: the light in the rooms is plainer. Use this on a slow computer.")
	light_switch.toggled.connect(func(is_on: bool) -> void:
		light_chosen.emit("high" if is_on else "low"))
	full_switch = _tick(ticks, "Full screen", "Off: the game is in a window.")
	full_switch.toggled.connect(func(is_on: bool) -> void: full_screen_chosen.emit(is_on))
	_volume(ticks, "music", "Music", "The calm music of the garage.")
	_volume(ticks, "effects", "Effects", "Buttons, parts, purchases, and the breaker.")
	_volume(ticks, "machines", "Machines", "The fans of the PCs.")
	mute_switch = _tick(ticks, "Mute when the window is not in front",
			"On: the game makes no sound while you use a different program.")
	mute_switch.toggled.connect(func(is_on: bool) -> void: mute_chosen.emit(is_on))
	credits_button = _button(lines, "Credits")
	credits_button.visible = false
	credits_button.pressed.connect(_show_credits.bind(true))
	quit_button = _button(lines, "Save and quit")
	quit_button.pressed.connect(func() -> void: quit_pressed.emit())


## The content of the credits. With no content, the menu has no button for them.
func set_credits(sections: Array) -> void:
	credits_button.visible = credits.show_texts(sections)


## `problem` says why the game cannot save, or is empty.
func open(problem: String) -> void:
	ask.close()
	_show_credits(false)
	sheet.detail_label.text = "The game is paused and saved." if problem.is_empty() else problem
	sheet.detail_label.theme_type_variation = "" if problem.is_empty() else "BadLabel"
	visible = true
	_focus(continue_button)


func close() -> void:
	ask.close()
	_show_credits(false)
	visible = false


## Closes the question or the credits. False if the menu itself is on top.
func go_back() -> bool:
	if credits.visible:
		_show_credits(false)
	elif ask.is_asking():
		ask.close()
		_focus(continue_button)
	else:
		return false
	return true


func _show_credits(is_shown: bool) -> void:
	var was_shown: bool = credits.visible
	credits.visible = is_shown
	sheet.visible = not is_shown
	if is_shown:
		credits.scroll.scroll_vertical = 0
		_focus(credits.close_button)
	elif was_shown:
		_focus(credits_button)


func _focus(control: Control) -> void:
	if control.is_visible_in_tree():
		control.grab_focus(true)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Tone.NIGHT_0, 0.6))


func _tick(parent: Container, text: String, tip: String) -> TickLine:
	var made: TickLine = TickLine.new(text, tip)
	parent.add_child(made)
	return made


func _volume(parent: Container, kind: String, text: String, tip: String) -> void:
	var made: VolumeLine = VolumeLine.new(text, tip)
	made.chosen.connect(func(volume: float) -> void: volume_chosen.emit(kind, volume))
	volume_lines[kind] = made
	parent.add_child(made)


func _button(parent: Container, text: String) -> PaperButton:
	var made: PaperButton = PaperButton.new()
	made.caption = text
	made.focus_mode = Control.FOCUS_ALL
	parent.add_child(made)
	return made
