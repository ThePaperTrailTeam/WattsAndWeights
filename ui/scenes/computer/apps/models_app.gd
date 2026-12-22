class_name ModelsApp
extends OsApp
## The models as a program: the present model panel in a window. A topic is the id of a model.

var panel: ModelPanel


func _init() -> void:
	app_id = "models"
	title = "Models"
	first_size = Vector2(1060.0, 452.0)
	smallest = Vector2(900.0, 300.0)
	panel = ModelPanel.new()
	# The panel has the look of the first version until the new program takes its place.
	panel.theme = ThemeBuilder.build()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.rack_wanted.connect(func() -> void: go_wanted.emit("rack"))
	panel.machine_wanted.connect(func(id: int) -> void: go_wanted.emit("rack/%d" % id))
	add_child(panel)


func bind(state: GameState) -> void:
	panel.bind(state)


func refresh() -> void:
	panel.refresh()


func open(topic: String) -> void:
	if topic.is_valid_int():
		panel.select(topic.to_int())


func is_at(topic: String) -> bool:
	return topic == str(panel.selected_id)
