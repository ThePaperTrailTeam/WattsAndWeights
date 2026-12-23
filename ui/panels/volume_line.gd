class_name VolumeLine
extends HBoxContainer
## One line of a printed form on a paper: a name, a ruler with a mark, and the volume in percent.

signal chosen(volume: float)

const HIGH: float = 30.0

var slider: HSlider
var value_label: Label


func _init(text: String, tip: String) -> void:
	add_theme_constant_override("separation", 10)
	custom_minimum_size.y = HIGH
	var space: Control = Control.new()
	space.custom_minimum_size.x = 2.0
	add_child(space)
	var name_label: Label = UiKit.label(text)
	name_label.custom_minimum_size.x = 72.0
	add_child(name_label)
	slider = HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.1
	slider.tooltip_text = tip
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.y = 20.0
	slider.value_changed.connect(func(volume: float) -> void:
		_show(volume)
		chosen.emit(volume))
	add_child(slider)
	value_label = UiKit.label("", "NumberLabel")
	value_label.custom_minimum_size.x = 48.0
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(value_label)
	_show(0.0)


func show_volume(volume: float) -> void:
	slider.set_value_no_signal(volume)
	_show(volume)


func _show(volume: float) -> void:
	value_label.text = "Off" if volume <= 0.0 else "%d %%" % roundi(volume * 100.0)
