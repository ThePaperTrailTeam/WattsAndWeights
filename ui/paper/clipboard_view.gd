class_name ClipboardView
extends Control
## The clipboard of the menu, in front of the game: the room behind it is out of focus,
## and the page of the menu is on its top sheet. The board, the clip, and the sheets are
## 3D shapes in a small world of their own, so the view needs no picture of the room. The
## board comes up from below, as a thing in a hand. With less motion, it comes with a fade.
##
## Put the view above each thing that the clipboard must cover. Build the page with
## `page`, and call `open` and `close`.

const BLUR: Shader = preload("res://ui/paper/clipboard_blur.gdshader")
## The angle of the camera, as in the garage.
const FOV: float = 38.0
## The seconds in which the board comes up or goes down.
const RISE_SECONDS: float = 0.26
const FADE_SECONDS: float = 0.14
## The free edge of the top sheet around the page, in units of a window of 720 lines:
## at the left and the right, at the top below the clip, and at the bottom.
const SIDE: float = 22.0
const TOP: float = 70.0
const LOW: float = 18.0
## The energy of the light on the board, and of the light from all sides.
const LAMP: float = 0.8
const AMBIENT: float = 0.16

## The way of one push of an arrow key on a page that scrolls.
const STEP: int = 48

## The page on the top sheet.
var page: ClipPage
## The area of the page that scrolls.
var scroll: ScrollContainer

var _view: SubViewport
var _board: WorldClipboard
var _lamp: OmniLight3D
var _env: Environment
var _blur: ColorRect
## The board and its page. It moves when the board comes up.
var _holder: Control
var _picture: TextureRect
var _sheet: Control
var _part: float = 0.0
var _goal: float = 0.0
var _light: Color = Color.WHITE
var _drawn_size: Vector2i = Vector2i.ZERO


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_blur = ColorRect.new()
	_blur.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var soft: ShaderMaterial = ShaderMaterial.new()
	soft.shader = BLUR
	_blur.material = soft
	add_child(_blur)
	_holder = Control.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	_picture = TextureRect.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_SCALE
	_holder.add_child(_picture)
	_sheet = Control.new()
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.theme = PaperTheme.build()
	_holder.add_child(_sheet)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	bar.custom_minimum_size.x = 8.0
	for look: Array in [["scroll", Color(PaperTheme.LINE, 0.35)], ["grabber", PaperTheme.FAINT],
			["grabber_highlight", PaperTheme.INK], ["grabber_pressed", PaperTheme.INK]]:
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = look[1]
		box.set_content_margin_all(4.0)
		bar.add_theme_stylebox_override(look[0], box)
	_sheet.add_child(scroll)
	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_right", 12)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(margin)
	page = ClipPage.new()
	margin.add_child(page)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		fit()


func _process(delta: float) -> void:
	advance(delta)


## An arrow key that no part of the page uses moves a long page.
func _unhandled_key_input(event: InputEvent) -> void:
	if not is_open() or not event.is_pressed():
		return
	var way: int = 1 if event.is_action("ui_down") else (-1 if event.is_action("ui_up") else 0)
	if way != 0:
		scroll.scroll_vertical += way * STEP
		get_viewport().set_input_as_handled()


## Shows the clipboard. `light` is the light of the room on the paper: see
## `PaperTheme.room_light`.
func open(light: Color = Color.WHITE) -> void:
	_light = light
	_goal = 1.0
	visible = true
	fit()
	_draw_board()
	if not is_inside_tree():
		_part = 1.0
	_show_part()


## Takes the clipboard away.
func close() -> void:
	_goal = 0.0
	if not is_inside_tree():
		_part = 0.0
		visible = false
	_show_part()


## True while the clipboard shows or comes up.
func is_open() -> bool:
	return visible and _goal > 0.0


## Moves the board by some seconds.
func advance(delta: float) -> void:
	if not visible:
		return
	if _part != _goal:
		_part = move_toward(_part, _goal, delta / (RISE_SECONDS if _has_motion() else FADE_SECONDS))
		_show_part()
	if _part <= 0.0 and _goal <= 0.0:
		visible = false
	elif can_draw() and _view != null and _pixels() != _drawn_size:
		_draw_board()


## True if the view is on a real screen. A test with no screen makes no picture.
func can_draw() -> bool:
	return is_inside_tree() and is_visible_in_tree() and DisplayServer.get_name() != "headless" and size.x > 8.0 and size.y > 8.0


## The area of the top sheet in the view, before its small turn: the top left corner of
## the paper, its width, and its height.
func sheet_rect() -> Rect2:
	var corners: PackedVector3Array = WorldClipboard.sheet_corners()
	var a: Vector2 = _see(corners[0])
	return Rect2(a, Vector2(a.distance_to(_see(corners[1])), a.distance_to(_see(corners[3]))))


## The area of the page on the top sheet, in the units of the sheet.
func page_rect() -> Rect2:
	var paper: Vector2 = sheet_rect().size
	var unit: float = paper.y / 554.0
	return Rect2(SIDE * unit, TOP * unit, paper.x - 2.0 * SIDE * unit, paper.y - (TOP + LOW) * unit)


func _has_motion() -> bool:
	return GameSettings.active == null or GameSettings.active.has_motion()


func _see(point: Vector3) -> Vector2:
	return GarageLayout.project_from(Transform3D.IDENTITY, FOV, point, size)


func _pixels() -> Vector2i:
	var scale_now: float = get_viewport().get_stretch_transform().get_scale().y if is_inside_tree() else 1.0
	return StillView.whole_size(size * scale_now)


## Puts the page on the top sheet for the size of the view. The engine tells nothing
## about a size that came before the view is in the tree, so `open` also calls this.
func fit() -> void:
	_blur.position = Vector2.ZERO
	_blur.size = size
	_holder.size = size
	_picture.position = Vector2.ZERO
	_picture.size = size
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var corners: PackedVector3Array = WorldClipboard.sheet_corners()
	var paper: Rect2 = sheet_rect()
	_sheet.position = paper.position
	_sheet.rotation = (_see(corners[1]) - paper.position).angle()
	_sheet.size = paper.size
	var area: Rect2 = page_rect()
	scroll.position = area.position
	scroll.size = area.size
	_show_part()


## Shows the board at its place for the part of the way that it came up.
func _show_part() -> void:
	var eased: float = smoothstep(0.0, 1.0, _part)
	(_blur.material as ShaderMaterial).set_shader_parameter("amount", eased)
	if _has_motion():
		_holder.position = Vector2(0.0, (1.0 - eased) * size.y * 0.92)
		_holder.modulate.a = 1.0
	else:
		_holder.position = Vector2.ZERO
		_holder.modulate.a = eased
	_sheet.modulate = _light


## Makes the small world, and draws the board one time. The picture stays until the size
## of the window or the light changes.
func _draw_board() -> void:
	if not can_draw():
		return
	if _view == null:
		_view = SubViewport.new()
		_view.own_world_3d = true
		_view.transparent_bg = true
		_view.msaa_3d = Viewport.MSAA_4X
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_view)
		_env = Environment.new()
		_env.background_mode = Environment.BG_CLEAR_COLOR
		_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		var holder: WorldEnvironment = WorldEnvironment.new()
		holder.environment = _env
		_view.add_child(holder)
		var camera: Camera3D = Camera3D.new()
		camera.fov = FOV
		camera.near = 0.05
		camera.far = 4.0
		_view.add_child(camera)
		camera.current = true
		_board = WorldClipboard.new()
		_board.build()
		_board.transform = WorldClipboard.HOLD
		_view.add_child(_board)
		# The light of the room comes from behind the player, above the left shoulder.
		_lamp = OmniLight3D.new()
		_lamp.omni_range = 2.5
		_lamp.omni_attenuation = 1.0
		_lamp.shadow_enabled = true
		_lamp.light_size = 0.04
		_lamp.light_specular = 0.25
		_lamp.position = WorldClipboard.HOLD * Vector3(-0.14, 0.24, 0.5)
		_view.add_child(_lamp)
		_picture.texture = _view.get_texture()
	_lamp.light_color = _light
	_lamp.light_energy = LAMP
	_env.ambient_light_color = _light
	_env.ambient_light_energy = AMBIENT
	_drawn_size = _pixels()
	_view.size = _drawn_size
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
