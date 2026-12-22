class_name Metal
extends RefCounted
## The materials of the garage and the rack: steel plates, keys, label tape, and paper.
## All functions draw flat shapes with `Ink`.

const STEEL: Color = Color("2b3138")
const STEEL_LOW: Color = Color("14171b")
const STEEL_HIGH: Color = Color("4b535b")
## A label of an appliance.
const PLATE: Color = Color("ece5d0")
const MASKING: Color = Color("d9c690")
const PEN: Color = Color("1c2c5e")
const KEY: Color = Color("ddd6c2")
const KEY_HIGH: Color = Color("f4efe0")
const KEY_SIDE: Color = Color("8d8773")
const KEY_DOWN: Color = Color("bdb59d")
const TAPE_TEXT: Color = Color("f3efe4")


## A strip of label tape. The spot color is a printed label, with dark letters.
static func label_tape(ink: Ink, rect: Rect2, text: String, size: int, color: Color) -> void:
	var is_print: bool = color == Tone.SPOT
	# The two ends are cut by hand, so they are not square.
	ink.fill(PackedVector2Array([
		rect.position + Vector2(1.0, 0.0), Vector2(rect.end.x, rect.position.y),
		rect.end - Vector2(1.5, 0.0), Vector2(rect.position.x, rect.end.y),
	]), color)
	if not is_print:
		ink.box(Rect2(rect.position + Vector2(1.0, 1.0), Vector2(rect.size.x - 2.0, 1.0)),
				color.lightened(0.18))
	var font: Font = ArtFonts.head()
	var high: float = font.get_ascent(size) - font.get_descent(size)
	ink.text_center(font, Vector2(rect.get_center().x, rect.get_center().y + high / 2.0 - 0.5),
			text, size, Tone.NIGHT_0 if is_print else TAPE_TEXT)


## A key of a machine: a top side, and a side below it. Returns the place of the top side.
static func key(ink: Ink, rect: Rect2, is_down: bool, is_hovered: bool = false) -> Rect2:
	var face: Rect2 = rect
	if is_down:
		face.position.y += 4.0
		ink.box(face, KEY_DOWN)
	else:
		ink.box(Rect2(rect.position + Vector2(0.0, 4.0), rect.size), KEY_SIDE)
		ink.box(rect, KEY_HIGH if is_hovered else KEY)
		ink.box(Rect2(rect.position, Vector2(rect.size.x, 1.0)), KEY_HIGH)
	ink.box(Rect2(rect.position.x, rect.end.y + 4.0, rect.size.x, 2.0), STEEL_LOW)
	return face


static func screw(ink: Ink, at: Vector2, degrees: float) -> void:
	ink.disc(at, 4.5, STEEL_LOW)
	ink.disc(at, 3.5, STEEL_HIGH)
	var arm: Vector2 = Vector2.from_angle(deg_to_rad(degrees)) * 3.2
	ink.line(at - arm, at + arm, STEEL_LOW, 1.4)
