class_name AlertList
extends PanelContainer
## The list of the alerts above their number on the task bar. Each line has a button that
## leads to its place.

signal go_wanted(path: String)

const WIDTH: float = 430.0

var buttons: Array[Button] = []
var empty_label: Label

var _rows: VBoxContainer
var _labels: Array[Label] = []
## The alerts in the list. The lines are made again only after a change of this text, so that
## a new temperature does not remove a button below the pointer.
var _key: String = "-"


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size.x = WIDTH
	theme_type_variation = "Raised"
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	add_child(margin)
	var body: VBoxContainer = UiKit.column(Palette.S8)
	margin.add_child(body)
	body.add_child(UiKit.label("Needs attention", "HeadLabel"))
	minimum_size_changed.connect(reset_size)
	_rows = UiKit.column(Palette.S8)
	body.add_child(_rows)
	empty_label = UiKit.label("Nothing needs your attention.")
	body.add_child(empty_label)


func show_alerts(alerts: Array[Alerts.Alert]) -> void:
	var key: String = ""
	for alert: Alerts.Alert in alerts:
		key += "%s %d|" % [alert.kind, alert.machine_id]
	if key != _key:
		_key = key
		_make_rows(alerts)
	for index: int in alerts.size():
		if _labels[index].text != alerts[index].text:
			_labels[index].text = alerts[index].text
	reset_size()


func _make_rows(alerts: Array[Alerts.Alert]) -> void:
	UiKit.clear(_rows)
	buttons.clear()
	_labels.clear()
	empty_label.visible = alerts.is_empty()
	_rows.visible = not alerts.is_empty()
	for alert: Alerts.Alert in alerts:
		var line: HBoxContainer = UiKit.row(Palette.S12)
		_rows.add_child(line)
		var sign: OsDesktop.Picture = OsDesktop.Picture.new()
		sign.custom_minimum_size = Vector2(24.0, 24.0)
		sign.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sign.paint = func(ink: Ink) -> void:
			Shutters.warning(ink, Vector2(2.0, 2.0), 20.0, Tone.RED if alert.is_red else Tone.SPOT)
		line.add_child(sign)
		var label: Label = UiKit.label(alert.text)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 190.0
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(label)
		_labels.append(label)
		var button: Button = UiKit.button(alert.action)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(func() -> void: go_wanted.emit(alert.path))
		line.add_child(button)
		buttons.append(button)
