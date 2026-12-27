class_name SoundCaption
extends Label
## The words for an important sound, at the foot of the screen. The player selects it in the options.

const WORDS: Dictionary[String, String] = {
	"breaker_trip": "A breaker clicks off", "breaker_reset": "A breaker clicks on, and the fans start",
	"training_done": "A bell: a training is done", "pc_start": "A PC starts", "part_refuse": "A dull knock: the part does not fit",
	"door_open": "The garage door goes up", "door_close": "The garage door comes down",
}
const SECONDS: float = 3.0

var left: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0.0, 0.0, 0.0, 0.78)
	box.set_corner_radius_all(4)
	box.content_margin_left = 14.0
	box.content_margin_right = 14.0
	box.content_margin_top = 5.0
	box.content_margin_bottom = 6.0
	add_theme_stylebox_override("normal", box)
	add_theme_color_override("font_color", Color.WHITE)
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_bottom = -8.0
	visible = false
	set_process(false)


func hear(effect: String) -> void:
	if GameSettings.active == null or not GameSettings.active.captions or not WORDS.has(effect):
		return
	text = "[%s]" % WORDS[effect]
	add_theme_font_size_override("font_size", TextSize.px(15))
	reset_size()
	left = SECONDS
	visible = true
	set_process(true)


func _process(delta: float) -> void:
	left -= delta
	if left <= 0.0:
		visible = false
		set_process(false)
