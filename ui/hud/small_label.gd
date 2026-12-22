class_name SmallLabel
extends RefCounted
## The small plain label of the room: the name of a thing and its state, on one dark plate.

const HIGH: float = 22.0


## Draws the label at a point, or as near to it as the view allows. It returns its place.
static func paint(ink: Ink, texts: PackedStringArray, at: Vector2, room: Vector2) -> Rect2:
	var name_wide: float = Ink.width_of(ArtFonts.typed_bold(), texts[0], 12)
	var wide: float = 20.0 + name_wide
	if not texts[1].is_empty():
		wide += 10.0 + Ink.width_of(ArtFonts.typed(), texts[1], 12)
	var plate: Rect2 = Rect2(at.clamp(Vector2(4.0, 4.0),
			(room - Vector2(wide + 4.0, HIGH + 4.0)).max(Vector2(4.0, 4.0))).round(), Vector2(wide, HIGH))
	ink.box(plate, Color(Tone.NIGHT_0, 0.9))
	ink.text(ArtFonts.typed_bold(), plate.position + Vector2(10.0, 15.5), texts[0], 12, Tone.BONE)
	ink.text(ArtFonts.typed(), plate.position + Vector2(20.0 + name_wide, 15.5), texts[1], 12, Tone.BONE)
	return plate
