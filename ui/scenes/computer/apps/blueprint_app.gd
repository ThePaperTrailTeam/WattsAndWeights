class_name BlueprintApp
extends OsApp
## The power, the cooling, and the network of one place as boxes and wires on blue paper. A box shows what
## it does now and what stops when it fails. The program comes with the hall.

const LAYERS: Dictionary[int, String] = {
	BlueprintSheet.ALL: "Everything", BlueprintPlan.Layer.POWER: "Power",
	BlueprintPlan.Layer.COOLING: "Cooling", BlueprintPlan.Layer.NETWORK: "Network",
}

var site_id: String = Site.HALL
var tabs: TabBar
var sheet: BlueprintSheet
var layer_buttons: Dictionary[int, Button] = {}
var name_label: Label
var about_label: Label
var fails_label: Label
var button: Button

var _state: GameState
var _key: String = ""


func _init() -> void:
	app_id = "blueprint"
	title = "Blueprint"
	first_size = Vector2(880.0, 580.0)
	smallest = Vector2(640.0, 540.0)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(6)
	margin.add_child(body)
	var top: HBoxContainer = UiKit.row()
	body.add_child(top)
	tabs = TabBar.new()
	for id: String in NetworkApp.PLACES:
		tabs.add_tab("The %s" % SiteKind.of(id).title)
	tabs.tab_changed.connect(func(index: int) -> void: show_place(NetworkApp.PLACES[index]))
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tabs)
	var group: ButtonGroup = ButtonGroup.new()
	for layer: int in LAYERS:
		var one: Button = UiKit.button(LAYERS[layer])
		one.toggle_mode = true
		one.button_group = group
		one.button_pressed = layer == BlueprintSheet.ALL
		one.pressed.connect(show_layer.bind(layer))
		top.add_child(one)
		layer_buttons[layer] = one
	sheet = BlueprintSheet.new()
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.picked.connect(func(_id: String) -> void: _show_point())
	body.add_child(sheet)
	var panel: PanelContainer = UiKit.panel()
	body.add_child(panel)
	var line: HBoxContainer = UiKit.row()
	panel.add_child(line)
	var words: VBoxContainer = UiKit.column(4)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	name_label = UiKit.label("", "HeadLabel")
	words.add_child(name_label)
	about_label = UiKit.paragraph("")
	words.add_child(about_label)
	fails_label = UiKit.paragraph("")
	words.add_child(fails_label)
	button = UiKit.button("")
	button.size_flags_vertical = Control.SIZE_SHRINK_END
	button.pressed.connect(func() -> void: go_wanted.emit(sheet.plan.find(sheet.selected).path))
	line.add_child(button)


func bind(state: GameState) -> void:
	_state = state
	_key = ""
	site_id = Site.HALL
	sheet.selected = "street"
	refresh()


## A place that the company does not have changes nothing.
func show_place(id: String) -> void:
	if id == site_id or _state == null or not NetworkApp.PLACES.has(id) or _state.find_site(id) == null:
		return
	site_id = id
	refresh()


func show_layer(layer: int) -> void:
	sheet.layer = layer
	layer_buttons[layer].button_pressed = true
	sheet.queue_redraw()


func open(topic: String) -> void:
	if NetworkApp.PLACES.has(topic):
		show_place(topic)
	if is_inside_tree() and sheet.is_visible_in_tree():
		sheet.grab_focus()


func refresh() -> void:
	if _state == null or _state.find_site(site_id) == null:
		return
	if tabs.current_tab != NetworkApp.PLACES.find(site_id):
		tabs.set_block_signals(true)
		tabs.current_tab = NetworkApp.PLACES.find(site_id)
		tabs.set_block_signals(false)
	var plan: BlueprintPlan = BlueprintPlan.of(_state, site_id)
	var key: String = site_id
	for point: BlueprintPlan.Point in plan.points:
		key += "|%s %d %s %s %s %s" % [point.id, point.state, point.line, point.note, point.about, point.fails]
	for wire: BlueprintPlan.Wire in plan.wires:
		key += "1" if wire.is_live else "0"
	if key == _key:
		return
	_key = key
	sheet.show_plan(plan)
	# The office has no second power line, no generator, and no water.
	if plan.find(sheet.selected) == null:
		sheet.selected = "street"
	_show_point()


func _show_point() -> void:
	var point: BlueprintPlan.Point = sheet.plan.find(sheet.selected)
	if point == null:
		return
	name_label.text = "%s: %s" % [point.title, point.line]
	about_label.text = point.about
	fails_label.text = "If it fails: " + point.fails
	fails_label.visible = not point.fails.is_empty()
	button.visible = not point.path.is_empty()
	button.text = point.button
