class_name AlertList
extends PanelContainer
## The list of the alerts below their number on the status bar. Each line has a key that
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
	add_theme_stylebox_override("panel", Metal.sheet(Metal.PLATE, 12.0))
	var body: VBoxContainer = UiKit.column(Palette.S8)
	add_child(body)
	var head: Label = _text("NEEDS ATTENTION", ArtFonts.head(), 14)
	body.add_child(head)
	minimum_size_changed.connect(reset_size)
	_rows = UiKit.column(Palette.S8)
	body.add_child(_rows)
	empty_label = _text("Nothing needs your attention.", ArtFonts.sans_medium(), 15)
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
	for alert: Alerts.Alert in alerts:
		var line: HBoxContainer = UiKit.row(Palette.S12)
		_rows.add_child(line)
		var sign: PanelContainer = PanelContainer.new()
		sign.add_theme_stylebox_override("panel",
				Metal.sheet(Tone.RED if alert.is_red else Metal.MASKING, 5.0))
		sign.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sign.add_child(UiKit.icon("warning" if alert.is_red else "info", 18, Tone.NIGHT_0))
		line.add_child(sign)
		var label: Label = _text(alert.text, ArtFonts.sans_medium(), 14)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 190.0
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(label)
		_labels.append(label)
		var button: Button = UiKit.button(alert.action)
		Metal.style_key(button, alert.is_red)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.pressed.connect(func() -> void: go_wanted.emit(alert.path))
		line.add_child(button)
		buttons.append(button)


func _draw() -> void:
	# One hard shadow. The panel draws its paper before this, so the shadow is only outside.
	draw_rect(Rect2(size.x, 5.0, 5.0, size.y), Tone.SHADE)
	draw_rect(Rect2(5.0, size.y, size.x - 5.0, 5.0), Tone.SHADE)


func _text(value: String, font: Font, size_px: int) -> Label:
	var made: Label = UiKit.label(value)
	made.add_theme_font_override("font", font)
	made.add_theme_font_size_override("font_size", size_px)
	made.add_theme_color_override("font_color", Tone.NIGHT_0)
	return made
