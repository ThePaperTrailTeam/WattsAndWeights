class_name EndingPage
extends Control
## The front page of The Street Gazette at an end of the story. It lies over the game, with a photo of the room of
## the player, the numbers of the company, and a line of Robin. The page only reads the state.

signal go_on_pressed
signal door_pressed

const FILE: String = "res://data/text/endings.json"
const WIDTH: float = 860.0
const MARGIN: float = 28.0
const PHOTO: Vector2 = Vector2(384.0, 216.0)
const PAPER: Color = Color("ded6c2")
const INK: Color = Color("222021")
const SHADE: Color = Color(0.03, 0.03, 0.04, 0.78)
## The room needs these drawn frames before the photo.
const PHOTO_FRAMES: int = 12
## The page does not wait longer than this for the room.
const MOST_WAIT: float = 6.0
const FADE: float = 0.5
const CAPTIONS: Dictionary[String, String] = {
	"garage": "The garage, photographed through the window.", "office": "The office, after the photographer moved a chair.",
	"hall": "The cold store. The photographer wore a coat.",
}

var texts: Dictionary = {}
var headline: Label
var sub: Label
var story: Label
var robin: Label
var numbers: Label
var date_line: Label
var caption: Label
var photo: TextureRect
var go_button: Button
var door_button: Button
var scroll: ScrollContainer

## The end that the page shows, or an empty text.
var shown: String = ""
var _frames: int = 0
var _waited: float = 0.0


func _init() -> void:
	theme = PaperTheme.build()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var read: Variant = JSON.parse_string(DataFiles.text(FILE))
	texts = read if read is Dictionary else {}
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var middle: CenterContainer = CenterContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(middle)
	var sheet: PanelContainer = PanelContainer.new()
	sheet.custom_minimum_size.x = WIDTH
	sheet.add_theme_stylebox_override("panel", PaperBox.make(PaperBox.Kind.SHEET, PAPER, INK, MARGIN))
	middle.add_child(sheet)
	_fill(sheet)


func _fill(sheet: PanelContainer) -> void:
	var body: VBoxContainer = UiKit.column(8)
	sheet.add_child(body)
	var top: Label = _line("THE STREET GAZETTE", ArtFonts.head_tight(), 52)
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(top)
	body.add_child(_rule(3.0))
	date_line = _line("", ArtFonts.typed(), 13)
	date_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(date_line)
	body.add_child(_rule(1.0))
	headline = _paragraph(ArtFonts.head_tight(), 38)
	headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(headline)
	sub = _paragraph(ArtFonts.sans_medium(), 17)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(sub)
	var columns: HBoxContainer = UiKit.row(22)
	body.add_child(columns)
	var left: VBoxContainer = UiKit.column(6)
	columns.add_child(left)
	photo = TextureRect.new()
	photo.custom_minimum_size = PHOTO
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var print_look: ShaderMaterial = ShaderMaterial.new()
	print_look.shader = preload("res://ui/front/news_print.gdshader")
	print_look.set_shader_parameter("ink", INK)
	print_look.set_shader_parameter("paper", PAPER)
	print_look.set_shader_parameter("place", PHOTO)
	photo.material = print_look
	left.add_child(photo)
	caption = _paragraph(ArtFonts.sans(), 13)
	left.add_child(caption)
	left.add_child(_rule(1.0))
	left.add_child(_line("THE COMPANY IN NUMBERS", ArtFonts.head(), 16))
	numbers = _paragraph(ArtFonts.typed(), 13)
	left.add_child(numbers)
	var right: VBoxContainer = UiKit.column(10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(right)
	story = _paragraph(ArtFonts.sans(), 15)
	right.add_child(story)
	right.add_child(_rule(1.0))
	right.add_child(_line("FROM THE SAME STREET", ArtFonts.head(), 16))
	robin = _paragraph(ArtFonts.sans_medium(), 15)
	right.add_child(robin)
	right.add_child(UiKit.spring())
	var keys: HBoxContainer = UiKit.row(12)
	keys.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(keys)
	go_button = UiKit.button("Continue this company", "", "PrimaryButton")
	go_button.pressed.connect(func() -> void: go_on_pressed.emit())
	door_button = UiKit.button("Save and go to the door")
	door_button.pressed.connect(func() -> void: door_pressed.emit())
	keys.add_child(go_button)
	keys.add_child(door_button)


static func _line(text: String, font: Font, size_of_type: int) -> Label:
	var made: Label = UiKit.label(text)
	made.add_theme_font_override("font", font)
	made.add_theme_font_size_override("font_size", size_of_type)
	made.add_theme_color_override("font_color", INK)
	return made


static func _paragraph(font: Font, size_of_type: int) -> Label:
	var made: Label = _line("", font, size_of_type)
	made.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return made


static func _rule(height: float) -> ColorRect:
	var made: ColorRect = ColorRect.new()
	made.color = INK
	made.custom_minimum_size.y = height
	return made


func is_open() -> bool:
	return not shown.is_empty()


## Shows the end of the state. `room` is the place of the photo. With no window, there is no photo.
func open(state: GameState, room: String) -> void:
	var area: Endings = state.endings()
	shown = area.ended
	var text: Dictionary = texts.get(shown, {})
	headline.text = str(text.get("headline", ""))
	sub.text = str(text.get("sub", ""))
	story.text = str(text.get("story", ""))
	# With no answer yet, Robin is still across the street.
	var way: String = state.story().choice if not state.story().choice.is_empty() else "rival"
	robin.text = str((text.get("robin", {}) as Dictionary).get(way, ""))
	date_line.text = "%s     No. %d     Price: one light bulb" % [GameState.date_of(area.ended_hour), state.rules().day_of(area.ended_hour)]
	caption.text = CAPTIONS.get(room, "")
	numbers.text = "\n".join(numbers_of(state))
	go_button.visible = not area.is_final()
	photo.texture = null
	_waited = 0.0
	_frames = 0 if _can_draw() else PHOTO_FRAMES
	modulate.a = 0.0 if _frames == 0 else 1.0
	visible = true
	scroll.scroll_vertical = 0


func close() -> void:
	shown = ""
	visible = false


## The facts of the company for its last page.
static func numbers_of(state: GameState) -> PackedStringArray:
	return PackedStringArray([
		"Day %s" % UiKit.count(state.rules().day_of(state.endings().ended_hour)),
		"%s from subscribers" % SharesApp.whole(state.earned),
		"%s in cash" % SharesApp.whole(state.cash),
		"Models: %d, best quality: %d" % [state.models.size(), roundi(Rivals.best_quality(state))],
		"Computers: %d" % state.machines.size(),
		"%s of it belongs to the founder" % SharesApp.percent(state.investors().own_part()),
	])


func _can_draw() -> bool:
	return DisplayServer.get_name() != "headless" and is_inside_tree()


## The first frames show the room, then the photo is taken, and then the page comes.
func advance(delta: float, is_room_ready: bool) -> void:
	if not is_open():
		return
	if _frames < PHOTO_FRAMES:
		_waited += delta
		if not is_room_ready and _waited < MOST_WAIT:
			return
		_frames += 1
		if _frames == PHOTO_FRAMES:
			_take_photo()
		return
	modulate.a = minf(modulate.a + delta / FADE, 1.0)


func _take_photo() -> void:
	var image: Image = get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return
	var wide: int = mini(image.get_width(), int(image.get_height() * PHOTO.x / PHOTO.y))
	var high: int = int(wide * PHOTO.y / PHOTO.x)
	var cut: Image = image.get_region(Rect2i((image.get_width() - wide) / 2, (image.get_height() - high) / 2, wide, high))
	cut.resize(int(PHOTO.x) * 2, int(PHOTO.y) * 2, Image.INTERPOLATE_LANCZOS)
	(photo.material as ShaderMaterial).set_shader_parameter("gain", _flash(cut))
	photo.texture = ImageTexture.create_from_image(cut)


## The photographer has a flash: a dark room gets this many times its light, so that its bright parts are nearly white.
static func _flash(image: Image) -> float:
	var small: Image = image.duplicate()
	small.resize(48, 27, Image.INTERPOLATE_BILINEAR)
	var levels: PackedFloat32Array = PackedFloat32Array()
	for y: int in small.get_height():
		for x: int in small.get_width():
			levels.append(small.get_pixel(x, y).get_luminance())
	levels.sort()
	return clampf(0.85 / maxf(levels[int(levels.size() * 0.96)], 0.01), 1.0, 14.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), SHADE)
