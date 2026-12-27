class_name CardEditor
extends PanelContainer
## The choices for the card of a model: its logo, its color, and its personality. Each click changes the card at once.

## One picture to click.
class Tile:
	extends Button
	var logo: int = 0
	var color: Color
	var is_on: bool = false:
		set(value):
			is_on = value
			queue_redraw()

	func _init(new_logo: int, new_color: Color) -> void:
		logo = new_logo
		color = new_color
		custom_minimum_size = Vector2(30.0, 30.0)
		focus_mode = Control.FOCUS_ALL
		for name: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(name, StyleBoxEmpty.new())

	func _draw() -> void:
		var area: Rect2 = Rect2(Vector2(3.0, 3.0), Vector2(24.0, 24.0))
		if is_on or has_focus():
			draw_rect(area.grow(3.0), Tone.NIGHT_0 if is_on else Tone.STEEL)
			draw_rect(area.grow(1.5), Tone.PAPER)
		if logo < 0:
			draw_rect(area, color)
		else:
			ModelLogo.paint(self, area, logo, color)


var logos: Array[Tile] = []
var colors: Array[Tile] = []
## The buttons of the personalities, by their ids.
var moods: Dictionary[String, Button] = {}

var _state: GameState
var _model: AiModel


func _init() -> void:
	theme_type_variation = "Well"
	var body: VBoxContainer = UiKit.column(4)
	add_child(body)
	body.add_child(UiKit.label("Logo", "CapsLabel"))
	var row: HFlowContainer = _flow(body)
	for index: int in ModelCard.LOGOS:
		logos.append(_tile(row, index, Tone.NIGHT_1, func() -> void: _change(index, _model.card.color, _model.card.mood)))
	body.add_child(UiKit.label("Color", "CapsLabel"))
	row = _flow(body)
	for index: int in ModelCard.COLORS.size():
		colors.append(_tile(row, -1, ModelCard.COLORS[index], func() -> void: _change(_model.card.logo, index, _model.card.mood)))
	body.add_child(UiKit.label("Personality", "CapsLabel"))
	row = _flow(body)
	for mood: String in ModelCard.MOODS:
		var button: Button = UiKit.button(ModelCard.MOODS[mood])
		button.toggle_mode = true
		button.pressed.connect(func() -> void: _change(_model.card.logo, _model.card.color, mood))
		moods[mood] = button
		row.add_child(button)


func show_model(state: GameState, model: AiModel) -> void:
	_state = state
	_model = model
	var color: int = model.card.color_of(model.id)
	for index: int in logos.size():
		logos[index].color = ModelCard.COLORS[color]
		logos[index].is_on = index == model.card.logo_of(model.id)
	for index: int in colors.size():
		colors[index].is_on = index == color
	for mood: String in moods:
		moods[mood].set_pressed_no_signal(mood == model.card.mood)


func _change(logo: int, color: int, mood: String) -> void:
	_state.set_card(_model.id, logo, color, mood)
	show_model(_state, _model)


func _flow(parent: Container) -> HFlowContainer:
	var made: HFlowContainer = HFlowContainer.new()
	made.add_theme_constant_override("h_separation", 3)
	made.add_theme_constant_override("v_separation", 3)
	parent.add_child(made)
	return made


func _tile(parent: Container, logo: int, color: Color, action: Callable) -> Tile:
	var made: Tile = Tile.new(logo, color)
	made.pressed.connect(action)
	parent.add_child(made)
	return made
