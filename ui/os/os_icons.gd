class_name OsIcons
extends RefCounted
## The small pictures of the programs. Each screen draws them with `draw` only.

const LINE: Color = Tone.NIGHT_0


## Draws the picture with this id in `rect`. An id with no picture shows a plain window.
static func draw(ink: Ink, id: String, rect: Rect2) -> void:
	var unit: float = minf(rect.size.x, rect.size.y) / 32.0
	var o: Vector2 = rect.position
	match id:
		"shop":
			_box(ink, Rect2(o + Vector2(2.0, 11.0) * unit, Vector2(24.0, 18.0) * unit),
					Color("dcc089"), unit)
			var lid: PackedVector2Array = PackedVector2Array([
				o + Vector2(2.0, 11.0) * unit, o + Vector2(7.0, 4.0) * unit,
				o + Vector2(21.0, 4.0) * unit, o + Vector2(26.0, 11.0) * unit,
			])
			ink.fill(lid, Metal.MASKING)
			ink.edge(lid, LINE, 2.0 * unit)
			_box(ink, Rect2(o + Vector2(17.0, 17.0) * unit, Vector2(13.0, 9.0) * unit), Tone.SPOT, unit)
		"models":
			var colors: Array[Color] = [Tone.BLUE, Tone.BONE, Tone.SPOT]
			for layer: int in 3:
				var middle: Vector2 = o + Vector2(16.0, 23.0 - float(layer) * 7.0) * unit
				var shape: PackedVector2Array = PackedVector2Array([
					middle + Vector2(-14.0, 0.0) * unit, middle + Vector2(0.0, -6.0) * unit,
					middle + Vector2(14.0, 0.0) * unit, middle + Vector2(0.0, 6.0) * unit,
				])
				ink.fill(shape, colors[layer])
				ink.edge(shape, LINE, 2.0 * unit)
		"shut_down":
			_box(ink, Rect2(o + Vector2(3.0, 4.0) * unit, Vector2(26.0, 19.0) * unit), Tone.NIGHT_2, unit)
			ink.box(Rect2(o + Vector2(12.0, 23.0) * unit, Vector2(8.0, 4.0) * unit), LINE)
			ink.box(Rect2(o + Vector2(8.0, 27.0) * unit, Vector2(16.0, 2.0) * unit), LINE)
			ink.arc(o + Vector2(16.0, 13.5) * unit, 5.0 * unit, -PI * 0.25, PI * 1.25, Tone.SPOT, 2.2 * unit)
			ink.line(o + Vector2(16.0, 7.0) * unit, o + Vector2(16.0, 13.0) * unit, Tone.SPOT, 2.2 * unit)
		_:
			_box(ink, Rect2(o + Vector2(3.0, 5.0) * unit, Vector2(26.0, 22.0) * unit), Tone.PAPER, unit)
			ink.box(Rect2(o + Vector2(4.0, 6.0) * unit, Vector2(24.0, 5.0) * unit), Tone.BLUE)


static func _box(ink: Ink, rect: Rect2, color: Color, unit: float) -> void:
	ink.box(rect, color)
	ink.frame(rect, LINE, 2.0 * unit)
