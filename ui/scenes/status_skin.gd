class_name StatusSkin
extends RefCounted
## The three looks of the status bar. It draws only. `StatusBar` owns the places and the
## values, so each thing is at the same place in each look.
##
## An item draws from its own top left corner. `Look` tells what the pointer does with it.

## METAL: a steel rail with keys and a rating plate, for the garage and the rack.
## PAPER: the head of a printed page, for the workshop.
## SHUTTERS: the gray bar of the work computer.
enum Kind { METAL, PAPER, SHUTTERS }

const K0: Color = Tone.NIGHT_0
const HIGH: float = 56.0
## The base lines of the head and of the number, from the top of a value.
const HEAD_Y: float = 15.0
const NUMBER_Y: float = 32.0
const NUMBER_X: float = 10.0
const NUMBER_SIZE: int = 15
## The gray bar on the screen of the computer: the distance from the sides and from the top.
const SCREEN_X: float = 34.0
const SCREEN_Y: float = 12.0
const BAR_HIGH: float = 37.0
## The glass of a dark screen shows only thin lines and pale text.
const OFF_TEXT: Color = Tone.TINT
const OFF_LINE: Color = Tone.NIGHT_2


## What an item shows about the pointer and the keyboard.
class Look:
	var kind: Kind = Kind.METAL
	## The computer has no power. Only the look SHUTTERS uses it.
	var dark: bool = false
	## The colors of the look SHUTTERS.
	var scheme: OsScheme = OsScheme.standard()
	var hovered: bool = false
	var pushed: bool = false
	var focused: bool = false


static func back(ink: Ink, look: Look, wide: float) -> void:
	match look.kind:
		Kind.METAL:
			ink.box(Rect2(0.0, 0.0, wide, HIGH), Metal.STEEL)
			ink.box(Rect2(0.0, 0.0, wide, 1.0), Metal.STEEL_HIGH)
			ink.box(Rect2(0.0, HIGH - 4.0, wide, 4.0), Metal.STEEL_LOW)
			Metal.screw(ink, Vector2(16.0, 26.0), 35.0)
			Metal.screw(ink, Vector2(wide - 16.0, 26.0), -70.0)
		Kind.PAPER:
			ink.box(Rect2(0.0, 0.0, wide, HIGH), Tone.PAPER)
			ink.box(Rect2(16.0, 47.0, wide - 32.0, 2.6), Tone.PRINT)
			ink.box(Rect2(16.0, 52.5, wide - 32.0, 1.0), Tone.PRINT)
		Kind.SHUTTERS:
			var bar: Rect2 = Rect2(SCREEN_X, SCREEN_Y, wide - SCREEN_X * 2.0, BAR_HIGH)
			if look.dark:
				ink.box(bar, Shutters.GLASS_OFF)
			else:
				Shutters.raised(ink, bar, look.scheme)


## The plate below all values.
static func plate(ink: Ink, look: Look, rect: Rect2) -> void:
	if look.kind != Kind.METAL:
		return
	ink.box(Rect2(rect.position + Vector2(2.0, 2.0), rect.size), Metal.STEEL_LOW)
	ink.box(rect, Metal.PLATE)
	ink.frame(rect.grow(-3.0), K0, 1.2)
	ink.box(Rect2(rect.end.x - 9.0, rect.position.y - 3.0, 12.0, 7.0), Metal.MASKING)


## One value: a small head and a number. `share` draws a scale beside the head, if it is
## zero or more. `is_bad` is for a warning only.
static func value(ink: Ink, look: Look, size: Vector2, head: String, number: String,
		is_first: bool, share: float, is_bad: bool) -> void:
	var color: Color = K0
	var bad: Color = Tone.RED_PRINT
	match look.kind:
		Kind.METAL:
			if not is_first:
				ink.box(Rect2(2.0, 3.0, 1.2, size.y - 6.0), K0)
		Kind.PAPER:
			color = Tone.PRINT
			ink.box(Rect2(1.0, 2.0, 1.0, 32.0), Tone.PRINT)
		Kind.SHUTTERS:
			color = OFF_TEXT if look.dark else look.scheme.text
			bad = Tone.RED if look.dark else look.scheme.bad
			var field: Rect2 = Rect2(4.0, 18.0, size.x - 5.0, 21.0)
			if look.dark:
				ink.frame(field, OFF_LINE, 1.0)
			else:
				Shutters.sunken(ink, field, look.scheme)
	ink.text(ArtFonts.head(), Vector2(NUMBER_X, HEAD_Y), head, 11, color)
	if share >= 0.0:
		var scale: Rect2 = Rect2(NUMBER_X + 49.0, 8.0, size.x - NUMBER_X - 59.0, 5.0)
		if look.kind == Kind.SHUTTERS and not look.dark:
			ink.box(scale, look.scheme.field)
		ink.frame(scale, color, 1.0)
		ink.box(Rect2(scale.end.x - 13.0, scale.position.y, 13.0, scale.size.y), bad)
		ink.box(Rect2(scale.position, Vector2(scale.size.x * clampf(share, 0.0, 1.0),
				scale.size.y)), bad if is_bad else color)
	ink.text(ArtFonts.typed_bold(), Vector2(NUMBER_X, NUMBER_Y), number,
			fit(ArtFonts.typed_bold(), number, NUMBER_SIZE, size.x - NUMBER_X - 3.0),
			bad if is_bad else color)


## The way to one scene: its key and its name.
static func scene(ink: Ink, look: Look, size: Vector2, letter: String, name: String,
		is_here: bool, turn: float) -> void:
	var is_down: bool = is_here or look.pushed
	match look.kind:
		Kind.METAL:
			var face: Rect2 = Metal.key(ink, Rect2(0.0, 3.0, 22.0, 22.0), is_down, look.hovered)
			ink.text_center(ArtFonts.typed_bold(),
					Vector2(face.get_center().x, face.position.y + 16.5), letter, 14, K0)
			var tape: Rect2 = Rect2(24.0, 5.0, size.x - 24.0, 22.0)
			ink.tilt(tape.get_center(), turn)
			Metal.label_tape(ink, tape, name.to_upper(), 14,
					Tone.SPOT if is_here else (Tone.NIGHT_2 if look.hovered else K0))
			if look.focused:
				ink.frame(tape.grow(2.0), Tone.SPOT, 2.0)
			ink.upright()
		Kind.PAPER:
			var tab: PackedVector2Array = PackedVector2Array([
				Vector2(0.0, 38.0), Vector2(0.0, 13.0), Vector2(7.0, 6.0),
				Vector2(size.x - 7.0, 6.0), Vector2(size.x, 13.0), Vector2(size.x, 38.0),
			])
			if is_down:
				ink.fill(tab, Tone.PRINT)
			else:
				if look.hovered:
					ink.fill(tab, Tone.PAPER_OLD)
				ink.edge(tab, Tone.PRINT, 1.2, false)
			var color: Color = Tone.PAPER if is_down else Tone.PRINT
			ink.text(ArtFonts.head(), Vector2(9.0, 28.0), letter, 14, color)
			ink.text(ArtFonts.head(), Vector2(25.0, 28.0), name.to_upper(), 14, color)
			if look.focused:
				ink.frame(Rect2(5.0, 11.0, size.x - 10.0, 23.0), Tone.PEN, 2.0)
		Kind.SHUTTERS:
			var key: Rect2 = Rect2(0.0, 7.0, size.x, 27.0)
			var text: Color = look.scheme.text
			var move: float = 1.0 if is_down else 0.0
			if look.dark:
				ink.frame(key, Tone.SPOT if look.hovered else OFF_LINE, 1.0)
				text = OFF_TEXT
				move = 0.0
			else:
				Shutters.button(ink, key, is_down, look.hovered, look.scheme)
			ink.text(ArtFonts.sans_bold(), Vector2(8.0 + move, 25.0 + move), letter, 13, text)
			ink.box(Rect2(8.0 + move, 27.0 + move,
					Ink.width_of(ArtFonts.sans_bold(), letter, 13), 1.0), text)
			ink.text(ArtFonts.sans_medium(), Vector2(24.0 + move, 25.0 + move), name, 13, text)
			_dots(ink, look, key)


static func speed(ink: Ink, look: Look, size: Vector2, name: String, is_on: bool) -> void:
	var middle: float = size.x / 2.0
	match look.kind:
		Kind.METAL:
			var is_down: bool = is_on or look.pushed
			var face: Rect2 = Metal.key(ink, Rect2(0.0, 2.0, size.x, 26.0), is_down, look.hovered)
			if name.is_empty():
				ink.icon("pause", Vector2(middle - 9.0, face.position.y + 4.0), 18.0, K0)
			else:
				ink.text_center(ArtFonts.typed_bold(), Vector2(middle, face.position.y + 18.0),
						name, 13, K0)
			if is_on:
				ink.box(Rect2(4.0, face.position.y + 2.0, size.x - 8.0, 3.0), Tone.SPOT)
			if look.focused:
				ink.frame(Rect2(-1.0, face.position.y - 1.0, size.x + 2.0, 28.0), Tone.SPOT, 2.0)
		Kind.PAPER:
			var box: Rect2 = Rect2(0.0, 17.0, 10.0, 11.0)
			if look.hovered:
				ink.box(Rect2(-2.0, 14.0, size.x + 1.0, 17.0), Tone.PAPER_OLD)
			ink.frame(box, Tone.PRINT, 1.2)
			ink.text(ArtFonts.typed_bold(), Vector2(12.0, 27.5), "II" if name.is_empty() else name,
					12, Tone.PRINT)
			if is_on:
				ink.edge(PackedVector2Array([
					box.position + Vector2(-2.5, 3.0), box.position + Vector2(4.0, 10.5),
					box.position + Vector2(14.0, -6.0),
				]), Tone.PEN, 2.2, false)
			if look.focused:
				ink.frame(Rect2(-3.0, 13.0, size.x + 3.0, 19.0), Tone.PEN, 1.5)
		Kind.SHUTTERS:
			var key: Rect2 = Rect2(0.0, 7.0, size.x, 27.0)
			var is_down: bool = is_on or look.pushed
			var move: float = 1.0 if is_down else 0.0
			var text: Color = look.scheme.text
			if look.dark:
				ink.frame(key, OFF_TEXT if is_on else OFF_LINE, 1.0)
				text = OFF_TEXT
				move = 0.0
			else:
				Shutters.button(ink, key, is_down, look.hovered, look.scheme)
			if name.is_empty():
				ink.icon("pause", Vector2(middle - 8.0 + move, 12.0 + move), 16.0, text)
			else:
				ink.text_center(ArtFonts.typed_bold(), Vector2(middle + move, 24.5 + move), name,
						12, text)
			_dots(ink, look, key)


## The head above the speeds. Only the printed page has one.
static func speed_head(ink: Ink, look: Look) -> void:
	if look.kind == Kind.PAPER:
		ink.box(Rect2(-8.0, -3.0, 1.0, 32.0), Tone.PRINT)
		ink.text(ArtFonts.head(), Vector2(0.0, 10.0), "SPEED  (MARK ONE BOX)", 11, Tone.PRINT)


## The number of alerts. It is red only if one of them is a warning.
static func alert(ink: Ink, look: Look, size: Vector2, count: int, is_red: bool) -> void:
	var middle: Vector2 = Vector2(size.x / 2.0, 14.0)
	var text: String = str(mini(count, 99))
	match look.kind:
		Kind.METAL:
			ink.tilt(middle, 8.0)
			var face: Color = Tone.RED if is_red else (
					Metal.KEY if count > 0 else Metal.STEEL_HIGH)
			if look.hovered:
				face = face.lightened(0.15)
			ink.disc(middle, 17.0, face)
			ink.ring(middle, 14.0, K0, 2.2 if look.pushed else 1.2)
			var color: Color = K0 if count > 0 else Tone.BONE
			ink.icon("warning", middle + Vector2(-13.0, -8.0), 14.0, color)
			ink.text(ArtFonts.typed_bold(), middle + Vector2(2.0, 5.5), text,
					fit(ArtFonts.typed_bold(), text, 15, 11.0), color)
			ink.upright()
			if look.focused:
				ink.ring(middle, 19.0, Tone.SPOT, 2.0)
		Kind.PAPER:
			var stamp: Rect2 = Rect2(0.0, 1.0, size.x, 26.0)
			ink.tilt(middle, -5.0)
			var color: Color = Tone.PRINT
			if is_red:
				ink.box(stamp, Tone.RED_PRINT)
				ink.frame(stamp.grow(-2.5), Tone.PAPER, 1.0)
				color = Tone.PAPER
			else:
				if look.hovered:
					ink.box(stamp, Tone.PAPER_OLD)
				ink.frame(stamp, Tone.PRINT, 1.6 if count > 0 else 1.0)
			ink.icon("warning", Vector2(4.0, 6.0), 16.0, color)
			ink.text(ArtFonts.typed_bold(), Vector2(22.0, 20.0), text,
					fit(ArtFonts.typed_bold(), text, 16, size.x - 25.0), color)
			if look.focused or (is_red and look.hovered):
				ink.frame(stamp.grow(2.0), Tone.PEN if look.focused else Tone.RED_PRINT, 1.5)
			ink.upright()
		Kind.SHUTTERS:
			var key: Rect2 = Rect2(0.0, 5.0, size.x, 27.0)
			var line: Color = look.scheme.text
			if look.dark:
				ink.frame(key, OFF_LINE, 1.0)
				line = OFF_TEXT
			else:
				Shutters.button(ink, key, look.pushed, look.hovered, look.scheme)
			if is_red or (count > 0 and not look.dark):
				Shutters.warning(ink, Vector2(6.0, 10.5), 16.0, Tone.RED if is_red else Tone.SPOT)
			else:
				ink.icon("warning", Vector2(5.0, 10.0), 17.0, line)
			ink.text(ArtFonts.sans_bold(), Vector2(27.0, 23.5), text,
					fit(ArtFonts.sans_bold(), text, 13, size.x - 29.0), line)
			_dots(ink, look, key)


static func gear(ink: Ink, look: Look, size: Vector2) -> void:
	var color: Color = Tone.BONE
	match look.kind:
		Kind.METAL:
			if look.hovered or look.pushed:
				color = Tone.SPOT
			if look.focused:
				ink.frame(Rect2(0.0, 1.0, size.x, 26.0), Tone.SPOT, 2.0)
		Kind.PAPER:
			color = Tone.PRINT
			if look.hovered:
				ink.box(Rect2(0.0, 1.0, size.x, 26.0), Tone.PAPER_OLD)
			if look.focused:
				ink.frame(Rect2(0.0, 1.0, size.x, 26.0), Tone.PEN, 1.5)
		Kind.SHUTTERS:
			var key: Rect2 = Rect2(0.0, 5.0, size.x, 27.0)
			color = OFF_TEXT if look.dark else look.scheme.text
			if look.dark:
				ink.frame(key, OFF_LINE, 1.0)
			else:
				Shutters.button(ink, key, look.pushed, look.hovered, look.scheme)
			ink.icon("settings", Vector2(size.x / 2.0 - 8.0, 10.5), 16.0, color)
			_dots(ink, look, key)
			return
	ink.icon("settings", Vector2(size.x / 2.0 - 10.0, 4.0), 20.0, color)


## The largest font size, up to `size`, at which the text is not wider than `room`.
static func fit(font: Font, text: String, size: int, room: float) -> int:
	var used: int = size
	while used > 7 and Ink.width_of(font, text, used) > room:
		used -= 1
	return used


## The dotted frame of the control that has the keyboard, as on an old PC.
static func _dots(ink: Ink, look: Look, key: Rect2) -> void:
	if not look.focused:
		return
	var frame: PackedVector2Array = Ink.corners(key.grow(-4.0))
	frame.append(frame[0])
	ink.dashes(frame, OFF_TEXT if look.dark else look.scheme.text, 1.0, 1.0, 1.0)
