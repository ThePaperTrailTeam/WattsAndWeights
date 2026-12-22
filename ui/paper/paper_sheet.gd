class_name PaperSheet
extends PanelContainer
## A sheet that lies on the rack, with a title and a key that closes it. The training form
## and the chart of a run use it.

signal close_pressed

const WIDTH: float = 432.0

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
	add_theme_stylebox_override("panel", Metal.sheet(Metal.PLATE, 16.0))
	body = UiKit.column(Palette.S8)
	add_child(body)
	var head: HBoxContainer = UiKit.row(Palette.S12)
	body.add_child(head)
	title_label = UiKit.label("", "HeadLabel")
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_label)
	close_button = UiKit.button("Close")
	close_button.tooltip_text = "Back to the keys (Esc)"
	close_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(func() -> void: close_pressed.emit())
	head.add_child(close_button)
	detail_label = UiKit.label("", "DimLabel")
	detail_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(detail_label)


func _draw() -> void:
	# One hard shadow, outside the paper.
	draw_rect(Rect2(size.x, 5.0, 5.0, size.y), Tone.NIGHT_0)
	draw_rect(Rect2(5.0, size.y, size.x - 5.0, 5.0), Tone.NIGHT_0)
