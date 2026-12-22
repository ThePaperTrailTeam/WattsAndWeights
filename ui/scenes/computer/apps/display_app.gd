class_name DisplayApp
extends OsApp
## The settings of the display: the colors, the wallpaper, the pointer, and the screen saver.
## The player selects only from the looks that they own. A choice is active at once.

## The player selected a look.
signal look_chosen
## The player wants to see the screen saver now.
signal saver_wanted

const NAMES: Dictionary[String, String] = {
	"scheme": "Colors", "wallpaper": "Wallpaper", "cursor": "Pointer", "saver": "Screen saver",
}

## One list for each kind of look.
var choices: Dictionary[String, OptionButton] = {}
var show_button: Button
var store_button: Button

var _state: GameState
var _key: String = ""


func _init() -> void:
	app_id = "display"
	title = "Display Settings"
	first_size = Vector2(430.0, 282.0)
	smallest = Vector2(380.0, 270.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(8)
	margin.add_child(body)
	for kind: String in NAMES:
		var row: HBoxContainer = UiKit.row(8)
		body.add_child(row)
		var name: Label = UiKit.label(NAMES[kind])
		name.custom_minimum_size.x = 100.0
		row.add_child(name)
		var choice: OptionButton = OptionButton.new()
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice.custom_minimum_size.y = 30.0
		choice.clip_text = true
		choice.item_selected.connect(func(index: int) -> void:
			_use(str(choice.get_item_metadata(index))))
		row.add_child(choice)
		choices[kind] = choice
	show_button = UiKit.button("Show")
	show_button.pressed.connect(func() -> void: saver_wanted.emit())
	choices["saver"].get_parent().add_child(show_button)
	body.add_child(UiKit.spring())
	var foot: HBoxContainer = UiKit.row(8)
	body.add_child(foot)
	var text: Label = UiKit.paragraph("These are the looks that you own.")
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(text)
	store_button = UiKit.button("Get more in the store")
	store_button.pressed.connect(func() -> void: go_wanted.emit("computer/store"))
	foot.add_child(store_button)


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	refresh()


func refresh() -> void:
	var key: String = "%s %s" % [_state.items, _state.active]
	if key == _key:
		return
	_key = key
	for kind: String in choices:
		_fill(kind)
	var has_saver: bool = _state.active["saver"] != ItemCatalog.STANDARD_LOOKS["saver"]
	show_button.disabled = not has_saver
	show_button.tooltip_text = "Show the screen saver now. Each input ends it." if has_saver \
			else "Select a screen saver first."


## The looks of one kind that the player owns, with the standard one first.
func ids_of(kind: String) -> Array[String]:
	var ids: Array[String] = [ItemCatalog.STANDARD_LOOKS[kind]]
	for item: StoreItem in _state.item_catalog.all():
		if item.kind == kind and _state.items.has(item.id):
			ids.append(item.id)
	return ids


func _fill(kind: String) -> void:
	var choice: OptionButton = choices[kind]
	choice.clear()
	for id: String in ids_of(kind):
		choice.add_item(ItemWords.look_name(_state.item_catalog, id))
		choice.set_item_metadata(choice.item_count - 1, id)
		if id == _state.active[kind]:
			choice.select(choice.item_count - 1)


func _use(id: String) -> void:
	_state.use_item(id)
	look_chosen.emit()
	refresh()
