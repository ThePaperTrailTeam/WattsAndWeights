class_name DoorSheet
extends Control
## The ink on the two papers of the garage door: the sheet with the choices of the main
## menu, and the smaller note about the demo. The papers are shapes of the world. The ink
## draws in 2D above them and follows their corners, so the text is sharp at each size, and
## it goes up with the door.
##
## The owner gives the choices with `set_choices`, and it hears `chosen`. The player moves
## the stroke of the marker with the pointer or with the arrow keys, and selects with a
## click, with Enter, or with Space. One line always has the stroke.

## The player selected a choice.
signal chosen(id: String)

const INK: Shader = preload("res://ui/scenes/garage/note_ink.gdshader")
## Each choice that the sheet can show: its name for the code, and its text.
const CHOICES: Array[Array] = [
	["continue", "Continue"], ["new", "New game"], ["load", "Load"],
	["options", "Options"], ["records", "Records"], ["credits", "Credits"], ["quit", "Quit"],
]
## The choices that need a save.
const NEED_SAVE: Array[String] = ["continue", "load"]
## The size of the sheet in its own units. One unit is one millimeter of the paper.
const SHEET: Vector2 = Vector2(500.0, 680.0)
## The first line of the choices, the step to the next line, and the height of the letters.
const LINE_X: float = 80.0
const LINE_FIRST: float = 118.0
const LINE_STEP: float = 80.0
const LETTER: float = 60.0
## The note about the demo, in its own units.
const NOTE: Vector2 = Vector2(480.0, 370.0)
const NOTE_MARGIN: float = 34.0
const NOTE_HEAD: float = 70.0
const NOTE_LETTER: float = 44.0
const NOTE_HEAD_LINE: float = 92.0
const VERSION_LINE: float = 88.0
const VERSION_LETTER: float = 50.0
const NOTE_WORD: String = "DEMO"
const NOTE_TEXT: String = "Not complete. Saves of the demo can stop working in a later version."
const INK_COLOR: Color = Color(0.09, 0.09, 0.13)
## The largest letters in pixels, and the size of one unit of a paper for the pen while
## the camera moves.
const LARGEST_PX: int = 160
const MOVE_UNIT: float = 0.75
const RED_PEN: Color = Color(0.64, 0.16, 0.11)

## The room whose view the ink follows.
var room: GarageRoom
## The part of the door that is up, from 0 to 1.
var open: float = 0.0:
	set(value):
		if value != open:
			open = value
			repaint()
## True while the player can select a choice.
var active: bool = false:
	set(value):
		active = value
		mouse_filter = Control.MOUSE_FILTER_STOP if value else Control.MOUSE_FILTER_IGNORE

var _choices: Array[Array] = []
var _marked: int = 0
var _clip: Control
var _pen: Pen


## The ink. It makes the paper below it darker.
class Pen:
	extends Control
	var sheet: DoorSheet

	func _draw() -> void:
		sheet.paint(self)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip = Control.new()
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)
	_pen = Pen.new()
	_pen.sheet = self
	_pen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ink: ShaderMaterial = ShaderMaterial.new()
	ink.shader = INK
	_pen.material = ink
	_clip.add_child(_pen)
	set_choices(usual_choices(false))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		repaint()


## The choices of the sheet for a player with a save, or with no save. With no save,
## `Continue` and `Load` do not show, and `New game` is the first line.
static func usual_choices(has_save: bool) -> Array[Array]:
	var out: Array[Array] = []
	for choice: Array in CHOICES:
		if has_save or not NEED_SAVE.has(choice[0]):
			out.append(choice)
	return out


## Sets the choices: each one is its name for the code and its text. The first line gets
## the stroke of the marker.
func set_choices(choices: Array[Array]) -> void:
	_choices = choices.duplicate()
	_marked = 0
	repaint()


## The names of the choices that show, from the top.
func choice_ids() -> Array[String]:
	var out: Array[String] = []
	for choice: Array in _choices:
		out.append(choice[0])
	return out


## The name of the choice with the stroke of the marker, or an empty text.
func marked() -> String:
	return _choices[_marked][0] if _marked < _choices.size() else ""


## Puts the stroke of the marker on a choice.
func mark(id: String) -> void:
	var index: int = choice_ids().find(id)
	if index >= 0 and index != _marked:
		_marked = index
		repaint()


## Draws the ink again, after the view or the door changed.
func repaint() -> void:
	if room == null:
		return
	# The wall above the hole hides the papers when the door is up. The ink has the same limit.
	var top: float = 0.0
	var hole: PackedVector3Array = WorldDoor.opening_corners(1.0, true)
	if _shows(hole[0]) and _shows(hole[1]):
		top = clampf(minf(_see(hole[0]).y, _see(hole[1]).y), 0.0, size.y)
	_clip.position = Vector2(0.0, top)
	_clip.size = Vector2(size.x, size.y - top)
	_pen.position = Vector2(0.0, -top)
	_pen.size = size
	(_pen.material as ShaderMaterial).set_shader_parameter("grain",
			maxf(get_viewport().get_stretch_transform().get_scale().y, 0.5) if is_inside_tree() else 1.0)
	_pen.queue_redraw()


## The area of one line of the sheet in the units of the sheet. The stroke of the marker
## and the pointer use it.
static func line_rect(index: int) -> Rect2:
	return Rect2(40.0, LINE_FIRST + float(index) * LINE_STEP - 58.0, SHEET.x - 80.0, 76.0)


## The area of a choice on the screen, or an empty area if it does not show.
func choice_rect(id: String) -> Rect2:
	var index: int = choice_ids().find(id)
	if index < 0 or not _is_outside():
		return Rect2()
	var page: Transform2D = _page(_sheet_corners(), SHEET.x)
	var unit: float = page.get_scale().x
	var area: Rect2 = line_rect(index)
	var out: Rect2 = Rect2(page * area.position, Vector2.ZERO)
	for corner: Vector2 in [Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]:
		out = out.expand(page * corner)
	return out if unit > 0.0 else Rect2()


## The area of the note about the demo on the screen.
func note_rect() -> Rect2:
	if not _is_outside():
		return Rect2()
	var corners: PackedVector3Array = _note_corners()
	var out: Rect2 = Rect2(_see(corners[0]), Vector2.ZERO)
	for index: int in range(1, 4):
		out = out.expand(_see(corners[index]))
	return out


## The lines of the note: the word, the version of the game, and the text in lines that
## fit on the paper. `letter` is the height of the letters of the text in units of the note.
static func note_lines(letter: float) -> PackedStringArray:
	var font: Font = ArtFonts.head_tight()
	var room_wide: float = NOTE.x - 2.0 * NOTE_MARGIN
	var lines: PackedStringArray = PackedStringArray()
	var line: String = ""
	for word: String in Language.of(NOTE_TEXT).split(" ", false):
		var longer: String = word if line.is_empty() else line + " " + word
		if line.is_empty() or font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 100).x * letter / 100.0 <= room_wide:
			line = longer
		else:
			lines.append(line)
			line = word
	if not line.is_empty():
		lines.append(line)
	return lines


## The height of the letters of the note. With the setting for large text, it is larger.
static func note_letter() -> float:
	return NOTE_LETTER * float(TextSize.px(14)) / 14.0


## The version of the game, as the project has it.
static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


## The eye that sees the papers: the camera that moves, or the eye in front of the door.
func _eye() -> Transform3D:
	return room.still().eye() if room.still().is_live() else WorldDoor.eye()


func _fov() -> float:
	return room.still().fov() if room.still().is_live() else WorldDoor.FOV


func _see(point: Vector3) -> Vector2:
	return GarageLayout.project_from(_eye(), _fov(), point, size)


func _shows(point: Vector3) -> bool:
	return GarageLayout.in_view(_eye(), _fov(), size.x / maxf(size.y, 1.0), point, 40.0)


## True while the eye is in front of the door.
func _is_outside() -> bool:
	return room != null and size.x > 0.0 and _eye().origin.z > WorldDoor.WALL_Z


func _sheet_corners() -> PackedVector3Array:
	return WorldDoor.paper_corners(WorldDoor.SHEET_AT, WorldDoor.SHEET, WorldDoor.SHEET_TURN, open)


func _note_corners() -> PackedVector3Array:
	return WorldDoor.paper_corners(WorldDoor.NOTE_AT, WorldDoor.NOTE, WorldDoor.NOTE_TURN, open)


## The place of a paper on the screen: a turn and a size, with its top left corner at
## the origin. Its scale is the size of one unit of the paper.
func _page(corners: PackedVector3Array, wide: float) -> Transform2D:
	var a: Vector2 = _see(corners[0])
	var b: Vector2 = _see(corners[1])
	var d: Vector2 = _see(corners[3])
	var unit: float = a.distance_to(b) / wide
	return Transform2D((b - a).normalized() * unit, (d - a).normalized() * unit, a)


## The index of the line of the sheet at a point of the screen, or -1.
func _line_at(point: Vector2) -> int:
	if not _is_outside():
		return -1
	var page: Transform2D = _page(_sheet_corners(), SHEET.x)
	if is_zero_approx(page.determinant()):
		return -1
	var at: Vector2 = page.affine_inverse() * point
	for index: int in _choices.size():
		if line_rect(index).has_point(at):
			return index
	return -1


func _gui_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseMotion:
		var index: int = _line_at((event as InputEventMouseMotion).position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if index >= 0 else Control.CURSOR_ARROW
		if index >= 0 and index != _marked:
			_marked = index
			repaint()
	elif event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
			var index: int = _line_at(button.position)
			if index >= 0:
				_marked = index
				repaint()
				accept_event()
				chosen.emit(_choices[index][0])


## The keys come here before the game gets them, because the game has no use for them at
## the door.
func _input(event: InputEvent) -> void:
	if not active or not is_visible_in_tree() or not event is InputEventKey or _choices.is_empty():
		return
	if not event.is_pressed():
		return
	var step: int = 0
	if event.is_action("ui_down"):
		step = 1
	elif event.is_action("ui_up"):
		step = -1
	if step != 0:
		_marked = posmod(_marked + step, _choices.size())
		repaint()
		get_viewport().set_input_as_handled()
	elif event.is_action("ui_accept") and not event.is_echo():
		get_viewport().set_input_as_handled()
		chosen.emit(_choices[_marked][0])


func _text(item: CanvasItem, font: Font, at: Vector2, text: String, letter: float, unit: float, color: Color) -> void:
	item.draw_string(font, at * unit, Language.of(text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, clampi(roundi(letter * unit), 5, LARGEST_PX), color)
	if not room.still().is_live():
		# The letters of the size for a move are ready before the door moves: the pen
		# writes them one time with no ink.
		item.draw_string(font, at * unit, Language.of(text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, clampi(roundi(letter * MOVE_UNIT), 5, LARGEST_PX), Color(0.0, 0.0, 0.0, 0.0))


## Puts the pen on a paper, and returns the size of one unit of the paper for the pen.
## While nothing moves, each letter has its exact size in pixels, so the text is sharp.
## While the camera moves, the pen writes with one size and the picture of the text
## grows: each new size of a letter makes the engine draw the letter again, and many
## new sizes in one frame are slow.
func _put_pen(item: CanvasItem, page: Transform2D) -> float:
	var unit: float = page.get_scale().x
	var pen_unit: float = MOVE_UNIT if room.still().is_live() else unit
	item.draw_set_transform_matrix(Transform2D(page.x / pen_unit, page.y / pen_unit, page.origin))
	return pen_unit


## True if a paper shows below the top edge of the hole of the door. The wall hides a
## paper that is up with the door.
func _is_below_wall(corners: PackedVector3Array) -> bool:
	return minf(corners[2].y, corners[3].y) < WorldDoor.HIGH


## The width of a text in units of its paper.
static func _wide(font: Font, text: String, letter: float) -> float:
	return font.get_string_size(Language.of(text), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 100).x * letter / 100.0


## The stroke of the marker behind one line of the sheet, in units of the sheet.
static func _stroke(index: int, text: String) -> Rect2:
	return Rect2(LINE_X - 22.0, LINE_FIRST + float(index) * LINE_STEP - 56.0, 46.0 + _wide(ArtFonts.typed_bold(), text, LETTER), 74.0)


## The areas of the ink of a list of choices on the sheet, in units of the sheet.
static func sheet_ink(choices: Array[Array]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for index: int in choices.size():
		out.append(_stroke(index, choices[index][1]))
	return out


## The areas of the ink on the note about the demo, in units of the note.
static func note_ink() -> Array[Rect2]:
	var hand: Vector2 = ArtFonts.HAND_INK * NOTE_HEAD
	var typed: Vector2 = ArtFonts.TYPED_INK * VERSION_LETTER
	var word_wide: float = _wide(ArtFonts.hand(), NOTE_WORD, NOTE_HEAD)
	return [
		Rect2(NOTE_MARGIN, NOTE_HEAD_LINE - hand.x, word_wide, hand.x + hand.y),
		Rect2(NOTE_MARGIN + word_wide + 26.0, VERSION_LINE - typed.x, _wide(ArtFonts.typed_bold(), version(), VERSION_LETTER), typed.x + typed.y),
		Rect2(NOTE_MARGIN, 154.0 - note_letter(), NOTE.x - 2.0 * NOTE_MARGIN, NOTE.y - 154.0),
	]


func paint(item: CanvasItem) -> void:
	if not _is_outside():
		return
	if _is_below_wall(_sheet_corners()) and _shows(_sheet_corners()[0]):
		_paint_sheet(item)
	if _is_below_wall(_note_corners()) and _shows(_note_corners()[0]):
		_paint_note(item)
	item.draw_set_transform_matrix(Transform2D.IDENTITY)


func _paint_sheet(item: CanvasItem) -> void:
	var unit: float = _put_pen(item, _page(_sheet_corners(), SHEET.x))
	for index: int in _choices.size():
		var y: float = LINE_FIRST + float(index) * LINE_STEP
		var text: String = _choices[index][1]
		if index == _marked:
			var stroke: Rect2 = _stroke(index, text)
			PaperArt.marker(item.get_canvas_item(), Rect2(stroke.position * unit, stroke.size * unit), PaperTheme.MARKER)
		_text(item, ArtFonts.typed_bold(), Vector2(LINE_X, y), text, LETTER, unit, INK_COLOR)


func _paint_note(item: CanvasItem) -> void:
	var unit: float = _put_pen(item, _page(_note_corners(), NOTE.x))
	_text(item, ArtFonts.hand(), Vector2(NOTE_MARGIN, NOTE_HEAD_LINE), NOTE_WORD, NOTE_HEAD, unit, RED_PEN)
	_text(item, ArtFonts.typed_bold(), Vector2(NOTE_MARGIN + _wide(ArtFonts.hand(), NOTE_WORD, NOTE_HEAD) + 26.0, VERSION_LINE),
			version(), VERSION_LETTER, unit, INK_COLOR)
	var letter: float = note_letter()
	var lines: PackedStringArray = note_lines(letter)
	for index: int in lines.size():
		_text(item, ArtFonts.head_tight(), Vector2(NOTE_MARGIN, 154.0 + float(index) * letter * 1.24), lines[index], letter, unit, INK_COLOR)
