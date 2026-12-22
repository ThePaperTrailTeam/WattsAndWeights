class_name StillView
extends Control
## Shows a 3D world as still pictures. The world draws one time for each light layer, and
## only after its shapes change. In each frame, a shader mixes the layers with their
## weights, and the picture moves a little for the sway of the camera. So a frame costs
## almost nothing, and a change of the light costs nothing at all.
##
## While the layers draw again, the view shows a copy of the last full picture. The new
## room comes with a short fade, and never in parts.

const SHADER: Shader = preload("res://ui/world/still_mix.gdshader")
## The weights go to their new values at this speed, in parts of the way in one second.
const FADE: float = 4.0
## The seconds in which a new room comes in, and the wait after the last change of the size.
const COVER_SECONDS: float = 0.3
const SIZE_WAIT: float = 0.2
## The size of the 3D viewport while it does not draw.
const IDLE_SIZE: Vector2i = Vector2i(2, 2)

## The world with `LAYERS`, `key()`, `build()` and `show_layer()`.
var world: GarageWorld
## False with the setting for less motion: the camera has no sway.
var motion: bool = true
## True for the low light quality: the pictures have half the size.
var is_low: bool = false
## The turn of the camera now, in degrees.
var turn: Vector2 = Vector2.ZERO
## The things that move with the picture are children of this control.
var live: Control
## The number of times that the view asked for new pictures, and the number of layers
## that it drew. A test reads them.
var requests: int = 0
var layers_drawn: int = 0

var _view: SubViewport
var _stores: Dictionary[String, SubViewport] = {}
var _picture: ColorRect
var _mix: ShaderMaterial
var _queue: Array[String] = []
var _shown_key: String = ""
var _goal: Dictionary[String, Color] = {}
var _now: Dictionary[String, Color] = {}
var _goal_exposure: float = 1.0
var _exposure: float = 1.0
var _clock: float = 0.0
var _has_pictures: bool = false
## The copy of the last full picture, and the cover that shows it above the layers.
var _hold: SubViewport
var _cover: TextureRect
var _black: ImageTexture
## 0: the layers show. 1: the cover hides the layers while they draw. 2: the cover fades.
var _stage: int = 0
var _asked_size: Vector2i = Vector2i.ZERO
var _size_wait: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_picture = ColorRect.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.color = Color.BLACK
	add_child(_picture)
	_black = ImageTexture.create_from_image(Image.create_empty(2, 2, false, Image.FORMAT_RGB8))
	_cover = TextureRect.new()
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cover.stretch_mode = TextureRect.STRETCH_SCALE
	_cover.texture = _black
	_cover.visible = false
	add_child(_cover)
	live = Control.new()
	live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(live)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_place()


func _process(delta: float) -> void:
	advance(delta)
	if can_draw():
		_draw_next()


## True if the view is on a real screen. A test with no screen makes no picture.
func can_draw() -> bool:
	return is_inside_tree() and is_visible_in_tree() and DisplayServer.get_name() != "headless" and size.x > 8.0 and size.y > 8.0


func set_world(new_world: GarageWorld) -> void:
	world = new_world


## Sets the weights of the layers and the exposure. With `at_once`, there is no soft change.
func set_mix(weights: Dictionary[String, Color], new_exposure: float, at_once: bool = false) -> void:
	_goal = weights.duplicate()
	_goal_exposure = new_exposure
	if at_once or _now.is_empty():
		_now = _goal.duplicate()
		_exposure = _goal_exposure
	_show_mix()


## The weight of one layer as the picture shows it now.
func weight(layer: String) -> Color:
	return _now.get(layer, Color.BLACK)


## Tells the view that the world can be different. The view makes new pictures only if
## the shapes of the world or the light quality are different.
func refresh() -> void:
	if world == null:
		return
	var key: String = "%s | %s" % [world.key(), is_low]
	if key == _shown_key:
		return
	_shown_key = key
	_request()


func _request() -> void:
	requests += 1
	_queue.assign(world.LAYERS)


## True if the layers are complete and the cover is gone.
func is_ready() -> bool:
	return _has_pictures and _queue.is_empty() and _stage == 0


## True while a copy of the last picture, or black at the first time, hides the layers.
func is_covered() -> bool:
	return _stage != 0


## Moves the sway and the weights by some seconds.
func advance(delta: float) -> void:
	_clock += delta
	turn = Vector2.ZERO
	if motion:
		turn = Vector2(sin(_clock * 0.5) * GarageLayout.SWAY.x, sin(_clock * 0.37 + 1.0) * GarageLayout.SWAY.y)
	var step: float = clampf(delta * FADE, 0.0, 1.0)
	var is_moving: bool = false
	for layer: String in _goal:
		var before: Color = _now.get(layer, Color.BLACK)
		if before != _goal[layer]:
			_now[layer] = before.lerp(_goal[layer], step) if absf(before.r - _goal[layer].r) + absf(before.g - _goal[layer].g) > 0.002 else _goal[layer]
			is_moving = true
	if _exposure != _goal_exposure:
		_exposure = lerpf(_exposure, _goal_exposure, step) if absf(_exposure - _goal_exposure) > 0.002 else _goal_exposure
		is_moving = true
	if is_moving:
		_show_mix()
	if _stage == 2:
		_cover.modulate.a = maxf(_cover.modulate.a - delta / COVER_SECONDS, 0.0)
		if _cover.modulate.a <= 0.0:
			_stage = 0
			_cover.visible = false
	# A new size of the window needs new pictures, after the size is still for a moment.
	if world != null and not _shown_key.is_empty() and picture_size() != _asked_size:
		_size_wait += delta
		if _asked_size == Vector2i.ZERO or _size_wait >= SIZE_WAIT:
			_asked_size = picture_size()
			_size_wait = 0.0
			if _has_pictures:
				_request()
	_place()


## The move of the picture now, in the units of this control.
func shift() -> Vector2:
	return GarageLayout.sway_shift(size, turn)


## The size of one picture in real pixels.
func picture_size() -> Vector2i:
	var scale_now: float = 1.0
	if is_inside_tree():
		scale_now = get_viewport().get_stretch_transform().get_scale().y
	var full: Vector2 = size * (1.0 + 2.0 * GarageLayout.MARGIN) * scale_now * (0.5 if is_low else 1.0)
	return Vector2i(maxi(roundi(full.x), 8), maxi(roundi(full.y), 8))


func _place() -> void:
	var more: Vector2 = size * GarageLayout.MARGIN
	var move: Vector2 = shift()
	_picture.position = -more + move
	_picture.size = size + more * 2.0
	_cover.position = _picture.position
	_cover.size = _picture.size
	live.position = move
	live.size = size


func _show_mix() -> void:
	if _mix == null:
		return
	var names: Array[String] = ["a", "b", "c", "d"]
	for index: int in world.LAYERS.size():
		var color: Color = _now.get(world.LAYERS[index], Color.BLACK)
		_mix.set_shader_parameter("weight_" + names[index], Vector3(color.r, color.g, color.b))
	_mix.set_shader_parameter("exposure", _exposure)


## Makes the viewports, or gives them a new size.
func _set_up() -> void:
	var pixels: Vector2i = picture_size()
	if _view == null:
		_view = SubViewport.new()
		_view.own_world_3d = true
		_view.use_hdr_2d = true
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_view)
		world.build()
		_view.add_child(world)
		_mix = ShaderMaterial.new()
		_mix.shader = SHADER
		var names: Array[String] = ["a", "b", "c", "d"]
		for index: int in world.LAYERS.size():
			var store: SubViewport = SubViewport.new()
			store.disable_3d = true
			store.use_hdr_2d = true
			store.render_target_update_mode = SubViewport.UPDATE_DISABLED
			var copy: TextureRect = TextureRect.new()
			copy.texture = _view.get_texture()
			copy.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			copy.stretch_mode = TextureRect.STRETCH_SCALE
			store.add_child(copy)
			add_child(store)
			_stores[world.LAYERS[index]] = store
			_mix.set_shader_parameter("layer_" + names[index], store.get_texture())
		_picture.material = _mix
		_show_mix()
	world.is_low = is_low
	world.apply_quality()
	# A large picture has less need for smooth edges, and it must not cost a long frame.
	var is_large: bool = pixels.x * pixels.y > 2200000
	_view.msaa_3d = Viewport.MSAA_DISABLED if is_low else (Viewport.MSAA_2X if is_large else Viewport.MSAA_4X)
	_view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_view.positional_shadow_atlas_size = 2048
	_view.size = pixels
	for store: SubViewport in _stores.values():
		if store.size != pixels:
			store.size = pixels
			(store.get_child(0) as Control).size = Vector2(pixels)


## Draws one layer in this frame, if a layer waits. Before the first layer, the cover
## takes a copy of the last full picture.
func _draw_next() -> void:
	if _queue.is_empty() or world == null:
		# The 3D viewport needs much video memory only while it draws. One frame after the
		# last layer, it gives the memory back.
		if _view != null and _view.size != IDLE_SIZE and _stage != 1:
			_view.size = IDLE_SIZE
			_view.positional_shadow_atlas_size = 0
		return
	if _stage != 1:
		_cover_up()
		if _has_pictures:
			return
	if _view == null or _view.size != picture_size():
		_asked_size = picture_size()
		_set_up()
		# The buffers of a new size are ready in the next frame.
		return
	# The shapes come first: one thing in each frame.
	if world.has_work():
		world.do_work()
		return
	var layer: String = _queue.pop_front()
	world.show_layer(layer)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_stores[layer].render_target_update_mode = SubViewport.UPDATE_ONCE
	layers_drawn += 1
	if _queue.is_empty():
		_has_pictures = true
		_stage = 2


## Hides the layers behind a copy of the picture that they show now. At the first time,
## the cover is black.
func _cover_up() -> void:
	_stage = 1
	_cover.visible = true
	_cover.modulate.a = 1.0
	if not _has_pictures:
		_cover.texture = _black
		return
	if _hold == null:
		_hold = SubViewport.new()
		_hold.disable_3d = true
		_hold.render_target_update_mode = SubViewport.UPDATE_DISABLED
		var copy: ColorRect = ColorRect.new()
		copy.material = _mix
		_hold.add_child(copy)
		add_child(_hold)
	var pixels: Vector2i = (_stores[world.LAYERS[0]] as SubViewport).size
	_hold.size = pixels
	(_hold.get_child(0) as Control).size = Vector2(pixels)
	_hold.render_target_update_mode = SubViewport.UPDATE_ONCE
	_cover.texture = _hold.get_texture()
