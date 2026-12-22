class_name PaperSheet
extends PanelContainer
## A sheet of paper with a handwritten title. Two strips of tape hold it. The papers at the
## rack use it, and each menu can use it.

signal close_pressed

const WIDTH: float = 356.0
const MARGIN: float = 18.0

var title_label: Label
var detail_label: Label
var close_button: Button
## Put the content here.
var body: VBoxContainer


func _init() -> void:
	theme = PaperTheme.build()
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	custom_minimum_size.x = WIDTH
	add_theme_stylebox_override("panel", PaperTheme.sheet(MARGIN))
	body = UiKit.column(Palette.S8)
	add_child(body)
	var head: HBoxContainer = UiKit.row(Palette.S12)
	body.add_child(head)
	title_label = UiKit.label("", "TitleLabel")
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_label)
	close_button = UiKit.button("Back")
	close_button.tooltip_text = "One step back (Esc)"
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(func() -> void: close_pressed.emit())
	head.add_child(close_button)
	detail_label = UiKit.label("")
	detail_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(detail_label)


func _draw() -> void:
	var ink: Ink = Ink.new(self)
	for side: float in [30.0, size.x - 88.0]:
		var strip: Rect2 = Rect2(side, -9.0, 58.0, 18.0)
		ink.tilt(strip.get_center(), -3.0 if side < 100.0 else 2.0)
		ink.box(strip, Color(Metal.MASKING, 0.92))
		ink.upright()
