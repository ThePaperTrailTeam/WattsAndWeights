class_name ShopApp
extends OsApp
## The shop as a program: the present shop panel in a window. A topic is a type of part.

var panel: ShopPanel


func _init() -> void:
	app_id = "shop"
	title = "Parts Barn - Shop"
	short_name = "Shop"
	first_size = Vector2(1000.0, 452.0)
	smallest = Vector2(860.0, 300.0)
	panel = ShopPanel.new()
	# The panel has the look of the first version until the new shop takes its place.
	panel.theme = ThemeBuilder.build()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(panel)


func bind(state: GameState) -> void:
	panel.bind(state)
	panel.show_type("")


func refresh() -> void:
	panel.refresh()


func open(topic: String) -> void:
	panel.show_type(topic)


func is_at(topic: String) -> bool:
	return topic == panel.type


func go_back() -> bool:
	if panel.details_id.is_empty():
		return false
	panel.close_details()
	return true
