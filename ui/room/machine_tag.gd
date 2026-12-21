class_name MachineTag
extends PanelContainer
## The tag of one machine on the front of its shelf: the name, the job, and the progress
## of a training run.

var _name: Label
var _icon: Icon
var _job: Label
## The share of the run that is done, or a negative number for no run.
var _progress: float = -1.0


func _init() -> void:
	theme_type_variation = "Tag"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override("separation", -2)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lines)
	_name = Label.new()
	_name.theme_type_variation = "TagLabel"
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lines.add_child(_name)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", Palette.S4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(row)
	_icon = Icon.new()
	_icon.side = 11
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_icon)
	_job = Label.new()
	_job.theme_type_variation = "TinyLabel"
	_job.clip_text = true
	_job.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_job)


## `progress` from 0 to 1 shows a bar. A negative number shows no bar.
func show_job(
		machine_name: String, job: String, icon: String, color: Color, progress: float) -> void:
	_name.text = machine_name
	_job.text = job
	_job.add_theme_color_override("font_color", color)
	_icon.kind = icon
	_icon.color = color
	_progress = progress
	queue_redraw()


func title() -> String:
	return _name.text


func job() -> String:
	return _job.text


func progress() -> float:
	return _progress


func _draw() -> void:
	if _progress < 0.0:
		return
	var track: Rect2 = Rect2(4.0, size.y - 4.0, size.x - 8.0, 2.0)
	draw_rect(track, Palette.LINE)
	draw_rect(
			Rect2(track.position, Vector2(track.size.x * clampf(_progress, 0.0, 1.0), 2.0)),
			Palette.AMBER)
