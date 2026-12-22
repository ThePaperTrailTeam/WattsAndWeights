class_name PaperButton
extends StatusBar.Item
## One key of the box at the rack. A key that does not work has a strip of tape with the
## reason in short words. The tooltip has the full reason.

const HIGH: float = 36.0

var caption: String = "":
	set(value):
		if value != caption:
			caption = value
			queue_redraw()
## A short value at the right end of the key.
var detail: String = "":
	set(value):
		if value != detail:
			detail = value
			queue_redraw()
## The reason on the tape. With a reason, the key does not work.
var tape: String = "":
	set(value):
		if value != tape or disabled == value.is_empty():
			tape = value
			disabled = not value.is_empty()
			queue_redraw()
## The usual action is yellow.
var is_main: bool = false


func _init() -> void:
	super()
	custom_minimum_size = Vector2(0.0, HIGH)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paint = _paint


func _paint(ink: Ink, _me: Button) -> void:
	var is_down: bool = get_draw_mode() in [DRAW_PRESSED, DRAW_HOVER_PRESSED]
	var rect: Rect2 = Rect2(0.0, 0.0, size.x, 30.0)
	var face: Rect2 = rect
	if is_main and not disabled and not is_down:
		ink.box(Rect2(0.0, 4.0, size.x, 30.0), Tone.SPOT_LOW)
		ink.box(rect, Tone.SPOT.lightened(0.25) if is_hovered() else Tone.SPOT)
		ink.box(Rect2(0.0, 34.0, size.x, 2.0), Metal.STEEL_LOW)
	else:
		face = Metal.key(ink, rect, is_down, is_hovered() and not disabled)
	var room: float = size.x - 24.0
	if not detail.is_empty() and tape.is_empty():
		var wide: float = Ink.width_of(ArtFonts.typed_bold(), detail, 12)
		ink.text(ArtFonts.typed_bold(), Vector2(size.x - 10.0 - wide, face.position.y + 19.5), detail,
				12, Tone.NIGHT_0)
		room -= wide + 8.0
	var text: String = caption.to_upper()
	var size_px: int = StatusSkin.fit(ArtFonts.head(), text, 15, room)
	if tape.is_empty():
		ink.text(ArtFonts.head(), Vector2(12.0, face.position.y + 20.5), text, size_px, Tone.NIGHT_0)
	else:
		ink.text(ArtFonts.head(), Vector2(12.0, 13.5), text, mini(size_px, 13), Tone.NIGHT_0)
		var strip: Rect2 = Rect2(-4.0, 15.5, size.x + 8.0, 16.0)
		ink.tilt(strip.get_center(), -0.8)
		ink.fill(PackedVector2Array([
			strip.position + Vector2(2.0, 0.0), Vector2(strip.end.x, strip.position.y),
			strip.end - Vector2(3.0, 0.0), Vector2(strip.position.x, strip.end.y),
		]), Metal.MASKING)
		ink.text_center(ArtFonts.hand(), Vector2(strip.get_center().x, strip.position.y + 13.0),
				tape, 15, Metal.PEN)
		ink.upright()
	if has_focus(true):
		ink.frame(face.grow(1.0), Tone.PEN if is_main else Tone.SPOT, 2.5)
