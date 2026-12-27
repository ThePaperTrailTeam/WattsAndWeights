class_name StillView
extends Control
## Shows a 3D world as still pictures. The world draws one time for each light layer, and
## only after its shapes change. In each frame, a shader mixes the layers with their
## weights. So a frame costs almost nothing, and a change of the light costs nothing at all.
##
## While the layers draw again, the view shows a copy of the last full picture. The new
## room comes with a short fade, and never in parts.
##
## The view has still pictures for each view of its world: a place where the player can be. A push
## shows a part of the picture of the full room. For a real turn of the camera, the world draws in each
## frame at half the size, and the owner gives the camera its place in each frame.

const SHADER: Shader = preload("res://ui/world/still_mix.gdshader")
const PACK: Shader = preload("res://ui/world/still_pack.gdshader")
## The bytes of one point of a store: 8 bits for each color, not 16.
const STORE_BYTES: int = 4
## The number of the light layers of a room.
const LAYER_COUNT: int = 4
## The shadow maps of the camera that moves, in pixels, and at the low quality. Each quarter has 16 places,
## and a lamp uses two. With fewer places than lamps need, the engine draws the shadows again in each frame.
const LIVE_SHADOWS: int = 4096
const LOW_LIVE_SHADOWS: int = 2048
## The weights go to their new values at this speed, in parts of the way in one second.
const FADE: float = 4.0
## The seconds in which a new room comes in, and the wait after the last change of the size.
const COVER_SECONDS: float = 0.3
const SIZE_WAIT: float = 0.2
## Each side of a 3D picture is a multiple of this number of pixels.
const SIZE_STEP: int = 4
## The places whose pictures are always ready: the full room, and the computer. The view makes the pictures of each other
## place when the player goes there, so that they use no video memory before.
const EAGER: Array[String] = ["garage", "computer"]
## The places that the player sees only for a short time. Such a place gives its pictures
## back when a different place shows, and not one place later.
const BRIEF: Array[String] = ["door"]

## The room that the view shows.
var world: StillWorld
## True for the low light quality: the pictures have half the size.
var is_low: bool = false
## The things that move with the picture are children of this control.
var live: Control
## The number of times that the view asked for new pictures, and the number of layers
## that it drew. A test reads them.
var requests: int = 0
var layers_drawn: int = 0

## The part of the picture of the full room that fills the view, from 0 to 1.
var window: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)
## The number of frames that the world drew for a camera that moves. A test reads it.
var live_frames: int = 0

var _view: SubViewport
## The stores of the layers, by `place/layer`.
var _stores: Dictionary[String, SubViewport] = {}
## The picture of each place, and its mix.
var _pictures: Dictionary[String, ColorRect] = {}
var _mix: ShaderMaterial
var _queue: Array[String] = []
## The place whose still picture shows, and how much of the picture of the computer shows.
var _shown: String = "garage"
## The place of the PC that the picture `near` shows. The world can look at a different PC already.
var _shown_near: int = -1
## The camera that moves: its viewport, its picture, and its place now.
var _live_view: SubViewport
var _live_camera: Camera3D
var _live_picture: ColorRect
var _is_live: bool = false
var _live_alpha: float = 0.0
var _eye: Transform3D = GarageLayout.camera()
var _fov: float = GarageLayout.FOV
## True if the lights of the world are those of the camera that moves, and its first frame is made.
var _is_warm: bool = false
var _warm_left: int = 0
## For each place, the key of the world that its pictures show. And the place that the
## owner wants next.
var _valid: Dictionary[String, String] = {}
var _wanted: String = ""
## The place that showed before the place that shows now.
var _last: String = ""
## True while a new place comes with a fade, and the 2D things come with it.
var _is_fading: bool = false
var _shown_key: String = ""
var _goal: Dictionary[String, Color] = {}
var _now: Dictionary[String, Color] = {}
var _goal_exposure: float = 1.0
var _exposure: float = 1.0
var _has_pictures: bool = false
## The copy of the last full picture, and the cover that shows it above the layers.
var _hold: SubViewport
var _cover: TextureRect
## The place whose picture the cover shows.
var _cover_from: String = "garage"
## The place of the PC of this picture, if it is a near view.
var _cover_near: int = -1
var _black: ImageTexture
## 0: the layers show. 1: the cover hides the layers while they draw. 2: the cover fades.
var _stage: int = 0
var _asked_size: Vector2i = Vector2i.ZERO
var _size_wait: float = 0.0
## The last step of the pictures, and the last copy in `_hold`. The next step waits for its frame.
var _step: DrawnFrame = DrawnFrame.new()
var _copy: DrawnFrame = DrawnFrame.new()
## The layer of the last step, as `place/layer`, until the engine drew it.
var _pending: String = ""
## True if old pictures must go, and the copy in `_hold` still needs them.
var _must_drop: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_black = ImageTexture.create_from_image(Image.create_empty(2, 2, false, Image.FORMAT_RGB8))
	_cover = TextureRect.new()
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cover.stretch_mode = TextureRect.STRETCH_SCALE
	_cover.texture = _black
	_cover.visible = false
	add_child(_cover)
	_live_picture = ColorRect.new()
	_live_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live_picture.color = Color.BLACK
	_live_picture.visible = false
	add_child(_live_picture)
	live = Control.new()
	live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(live)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_use_aspect()
		_place()


func _process(delta: float) -> void:
	advance(delta)
	if can_draw():
		_draw_next()


## True if the view is on a real screen. A test with no screen makes no picture.
func can_draw() -> bool:
	return is_inside_tree() and is_visible_in_tree() and DisplayServer.get_name() != "headless" and size.x > 8.0 and size.y > 8.0


## Gives the view its room, one time. The view shows the full room first.
func set_world(new_world: StillWorld) -> void:
	world = new_world
	_shown = world.main_view()
	_cover_from = _shown
	for place: String in world.views():
		var picture: ColorRect = ColorRect.new()
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.color = Color.BLACK
		picture.visible = place == _shown
		add_child(picture)
		move_child(picture, _pictures.size())
		_pictures[place] = picture


## The places whose pictures are always ready.
func _eager() -> Array[String]:
	return [world.main_view(), "computer"]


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


## The exposure as the picture shows it now.
func exposure() -> float:
	return _exposure


## Tells the view that the world can be different. The view makes new pictures only if
## the shapes of the world or the light quality are different.
func refresh() -> void:
	if world == null:
		return
	var key: String = "%s | %s" % [world.key(), is_low]
	if key != _shown_key:
		_shown_key = key
		requests += 1
		_is_warm = false
	_fill_queue()


## New pictures for all places, after a new size of the window.
func _request() -> void:
	requests += 1
	_valid.clear()
	_queue.clear()
	_is_warm = false
	_fill_queue()


## The key of the pictures that a place needs now.
func _place_key(place: String) -> String:
	return "%s | %s | %s" % [world.key(), is_low, world.view_key(place)]


## Puts the layers of each place that needs new pictures into the queue: the place that
## shows, the place that the owner wants, and the places that are always ready.
func _fill_queue() -> void:
	if world == null:
		return
	var places: Array[String] = [_shown, _wanted]
	places.append_array(_eager())
	for place: String in places:
		if place.is_empty() or not world.has_view(place) or _valid.get(place, "") == _place_key(place) or _queue.has("%s/%s" % [place, world.layers()[0]]):
			continue
		for layer: String in world.layers():
			if not _queue.has("%s/%s" % [place, layer]):
				_queue.append("%s/%s" % [place, layer])
	# The place that shows goes before a place that waited longer.
	var first: Array[String] = _queue.filter(func(entry: String) -> bool: return entry.get_slice("/", 0) == _shown)
	first.append_array(_queue.filter(func(entry: String) -> bool: return entry.get_slice("/", 0) != _shown))
	_queue = first


## Asks for the pictures of a place. The owner calls this when the player goes there.
func want_view(place: String) -> void:
	_wanted = place
	_fill_queue()


## The places that keep their pictures in the video memory now: the places that are
## always ready, the place that shows, the place before it, and the place that the owner
## wants. The pictures of each other place go when the player leaves it.
func kept_places() -> Array[String]:
	var out: Array[String] = []
	for place: String in world.views():
		if _eager().has(place) or place == _shown or place == _wanted or (place == _last and not BRIEF.has(place)):
			out.append(place)
	return out


## The largest number of places that keep their pictures at one time: the places that are
## always ready, the place that shows, the place before it, and the place that comes.
static func most_places() -> int:
	return EAGER.size() + 3


## The video memory that the pictures of one place need at a size, in bytes.
static func place_bytes(pixels: Vector2i) -> int:
	return pixels.x * pixels.y * STORE_BYTES * LAYER_COUNT


## Gives back the video memory of the places that do not keep their pictures.
func _drop_old() -> void:
	if world == null or _stores.is_empty():
		return
	_must_drop = not _copy.is_drawn()
	if _must_drop:
		return
	var kept: Array[String] = kept_places()
	for place: String in world.views():
		if kept.has(place) or (_stores["%s/%s" % [place, world.layers()[0]]] as SubViewport).size == DrawnFrame.IDLE_SIZE:
			continue
		for layer: String in world.layers():
			DrawnFrame.rest(_stores["%s/%s" % [place, layer]])
			_queue.erase("%s/%s" % [place, layer])
		_valid.erase(place)


## True if the picture that shows has the paper of the sticky note. The camera that
## moves shows the world as it is now. A still picture shows the world as it was at its time.
func has_note_paper() -> bool:
	if world == null or not world.has_note():
		return false
	return (_is_live and _live_alpha >= 1.0) or (has_view(_shown) and _stage != 1)


## True if the pictures of a place show the world as it is now.
func has_view(place: String) -> bool:
	return world != null and _valid.get(place, "") == _place_key(place)


## Stops the camera that moves, and keeps its last picture on the screen. Then the view
## can make still pictures behind it.
func pause_live() -> void:
	_is_live = false
	if _live_view != null:
		_live_view.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Gives all video memory back. The owner calls this when it takes the view out of the tree. The next pictures
## come from black, as at the first time.
func rest() -> void:
	set_live(false)
	_queue.clear()
	_valid.clear()
	_pending = ""
	_must_drop = false
	_wanted = ""
	_last = ""
	_has_pictures = false
	_is_warm = false
	_warm_left = 0
	_shown_key = ""
	_stage = 0
	_is_fading = false
	live.modulate.a = 1.0
	_cover.visible = false
	_cover.texture = _black
	_step = DrawnFrame.new()
	_copy = DrawnFrame.new()
	if _view != null:
		DrawnFrame.rest(_view)
		_view.positional_shadow_atlas_size = 0
		DrawnFrame.rest(_live_view)
		_live_view.positional_shadow_atlas_size = 0
		world.drop_mirrors()
	if _hold != null:
		DrawnFrame.rest(_hold)
	for store: SubViewport in _stores.values():
		DrawnFrame.rest(store)
	if world != null:
		world.near_index = -1
		_shown = world.main_view()
		_cover_from = _shown
		_shown_near = -1
		for place: String in _pictures:
			_pictures[place].visible = place == _shown


# ------------------------------------------------------------------- the places and the moves

## Shows the still picture of one place.
func show_place(place: String) -> void:
	if not _pictures.has(place):
		return
	if place != _shown:
		_last = _shown
	_shown = place
	if world != null:
		_shown_near = world.near_index
	for name: String in _pictures:
		_pictures[name].visible = name == place
	_drop_old()
	_fill_queue()
	_place()


## The place whose still picture shows.
func shown_place() -> String:
	return _shown


## Keeps a copy of the picture that shows now above the layers. The copy is ready in the
## next frame. Then the owner shows a different place and calls `fade_in`. False if the
## view cannot keep a copy now: then there is no fade.
func hold() -> bool:
	if not can_draw() or not _has_pictures or _stage != 0 or not _queue.is_empty():
		return false
	_cover_up()
	return true


## Lets the copy of `hold` go with a short fade. The things in 2D come with the same fade.
func fade_in() -> void:
	if _stage != 1:
		return
	_stage = 2
	_is_fading = true
	live.modulate.a = 0.0


## How much of the copy of the old picture shows, from 1 to 0.
func cover_alpha() -> float:
	return _cover.modulate.a if _stage != 0 else 0.0


## The place whose old picture the copy shows.
func cover_place() -> String:
	return _cover_from


## The camera of the old picture that the copy shows.
func cover_eye() -> Transform3D:
	return world.view_eye(_cover_from, _cover_near) if world != null else GarageLayout.view(_cover_from)


func cover_fov() -> float:
	return world.view_fov(_cover_from, _cover_near) if world != null else GarageLayout.view_fov(_cover_from, GarageLayout.aspect_of(size))


## True while layers wait for their pictures.
func is_busy() -> bool:
	return not _queue.is_empty()


## Starts or stops the camera that moves. While it is on, the world draws in each frame.
func set_live(is_on: bool) -> void:
	if not is_on:
		# After `pause_live`, the last picture still shows.
		set_live_alpha(0.0)
	if _is_live == is_on:
		return
	_is_live = is_on
	if is_on:
		_take_back()
	if _live_view != null:
		_live_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if is_on and can_draw() else SubViewport.UPDATE_DISABLED
		if is_on:
			world.show_live(_goal)
			_is_warm = true


## The camera that moves changes the lights of the world. A layer that waits for its frame would
## get the wrong light, so it goes back into the queue.
func _take_back() -> void:
	if _pending.is_empty() or _step.is_drawn():
		return
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_stores[_pending].render_target_update_mode = SubViewport.UPDATE_DISABLED
	_valid.erase(_pending.get_slice("/", 0))
	if not _queue.has(_pending):
		_queue.push_front(_pending)
	_pending = ""


func is_live() -> bool:
	return _is_live


## How much of the picture of the camera that moves shows above the still picture.
func set_live_alpha(alpha: float) -> void:
	_live_alpha = clampf(alpha, 0.0, 1.0)
	_live_picture.visible = _live_alpha > 0.0 and _live_view != null
	if _live_picture.material != null:
		(_live_picture.material as ShaderMaterial).set_shader_parameter("alpha", _live_alpha)


func live_alpha() -> float:
	return _live_alpha


## Gives the camera that moves its place and its angle.
func set_eye(eye: Transform3D, fov: float) -> void:
	_eye = eye
	_fov = fov
	if _live_camera != null:
		_live_camera.transform = eye
		_live_camera.fov = fov


## The camera of the picture that shows now: the camera that moves, or the camera of the
## still picture. The things that draw in 2D use it. At the start of a move, the camera that
## moves is at the place of the still picture.
func eye() -> Transform3D:
	if _is_live or _live_alpha > 0.0:
		return _eye
	return world.view_eye(_shown, _shown_near) if world != null else GarageLayout.view(_shown)


func fov() -> float:
	if _is_live or _live_alpha > 0.0:
		return _fov
	return world.view_fov(_shown, _shown_near) if world != null else GarageLayout.view_fov(_shown, GarageLayout.aspect_of(size))


## True if the 2D things must follow the part of the picture themselves:
## the still picture of the full room shows, and they are children of `live`.
func is_flat() -> bool:
	return not _is_live and _live_alpha <= 0.0 and world != null and _shown == world.main_view()


## True if the layers are complete and the cover is gone.
func is_ready() -> bool:
	return _has_pictures and _queue.is_empty() and _stage == 0


## True while a copy of the last picture, or black at the first time, hides the layers.
func is_covered() -> bool:
	return _stage != 0


## The 2D things of a room ask for the angle of the camera in the same frame as the new size.
func _use_aspect() -> void:
	if world != null and size.y > 0.0:
		world.view_aspect = size.x / size.y


## Moves the weights and the fades by some seconds.
func advance(delta: float) -> void:
	_use_aspect()
	if _is_live and _live_view != null and _live_view.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
		live_frames += 1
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
		if _is_fading:
			live.modulate.a = 1.0 - _cover.modulate.a
		if _cover.modulate.a <= 0.0:
			_stage = 0
			_cover.visible = false
			_is_fading = false
			live.modulate.a = 1.0
	# A new size of the window needs new pictures, after the size is still for a moment.
	if world != null and not _shown_key.is_empty() and picture_size() != _asked_size:
		_size_wait += delta
		if _asked_size == Vector2i.ZERO or _size_wait >= SIZE_WAIT:
			_asked_size = picture_size()
			_size_wait = 0.0
			if _has_pictures:
				_request()
	_place()


## The size of one picture in real pixels.
func picture_size() -> Vector2i:
	var scale_now: float = 1.0
	if is_inside_tree():
		scale_now = get_viewport().get_stretch_transform().get_scale().y
	return view_pixels(size * scale_now * (0.5 if is_low else 1.0))


## The size in pixels of a picture of a view of this size. It is a little wider than the view, and never
## narrower, so that `frame_of` leaves no side of the view empty.
static func view_pixels(pixels: Vector2) -> Vector2i:
	var step: float = float(SIZE_STEP)
	return Vector2i(maxi(ceili(pixels.x / step - 0.001) * SIZE_STEP, 8), maxi(floori(pixels.y / step + 0.001) * SIZE_STEP, 8))


## The place of a picture on a view. The picture keeps its shape: the angle of the camera goes from the top
## to the bottom, so the picture has the height of the view, and the ends of its sides are outside.
## A picture with a different shape comes from an old size of the window. It fills the view.
static func frame_of(pixels: Vector2i, view: Vector2) -> Rect2:
	var wide: float = view.y * float(pixels.x) / maxf(float(pixels.y), 1.0)
	if wide < view.x - 0.01 or wide > view.x * 1.03 + 1.0:
		return Rect2(Vector2.ZERO, view)
	return Rect2(Vector2((view.x - wide) / 2.0, 0.0), Vector2(wide, view.y))


## The size of a 3D picture in pixels for a size that can have a part of a pixel. Each
## side is a multiple of `SIZE_STEP`: with an odd height, the engine leaves the last rows
## of a 3D picture dark.
static func whole_size(pixels: Vector2) -> Vector2i:
	return Vector2i(maxi(roundi(pixels.x / float(SIZE_STEP)) * SIZE_STEP, 8), maxi(roundi(pixels.y / float(SIZE_STEP)) * SIZE_STEP, 8))


## The place of a point of the view of the full room on the screen, with the part that shows.
func window_scale() -> float:
	return 1.0 / maxf(window.size.y, 0.01)


func _place() -> void:
	# A push shows a part of the picture: the picture grows, and its part comes to the view.
	var grow: float = window_scale()
	var corner: Vector2 = -window.position * size * grow
	for place: String in _pictures:
		var frame: Rect2 = frame_of(_pixels_of(place), size)
		var is_pushed: bool = place == world.main_view()
		_pictures[place].scale = Vector2(grow, grow) if is_pushed else Vector2.ONE
		_pictures[place].position = corner + frame.position * grow if is_pushed else frame.position
		_pictures[place].size = frame.size
	var cover: Rect2 = frame_of(_hold.size if _hold != null else picture_size(), size)
	var is_main: bool = world != null and _cover_from == world.main_view()
	_cover.scale = Vector2(grow, grow) if is_main else Vector2.ONE
	_cover.position = corner + cover.position * grow if is_main else cover.position
	_cover.size = cover.size
	var moving: Rect2 = frame_of(_live_view.size if _live_view != null else picture_size(), size)
	_live_picture.position = moving.position
	_live_picture.size = moving.size
	if is_flat():
		live.scale = Vector2(grow, grow)
		live.position = corner
	else:
		live.scale = Vector2.ONE
		live.position = Vector2.ZERO
	live.size = size


## The size of the pictures of one place in pixels. A place with no pictures has the size of the next ones.
func _pixels_of(place: String) -> Vector2i:
	if _stores.is_empty():
		return picture_size()
	var pixels: Vector2i = _stores["%s/%s" % [place, world.layers()[0]]].size
	return pixels if pixels != DrawnFrame.IDLE_SIZE else picture_size()


func _show_mix() -> void:
	if _mix == null:
		return
	var names: Array[String] = ["a", "b", "c", "d"]
	for picture: ColorRect in _pictures.values():
		var mix: ShaderMaterial = picture.material
		for index: int in world.layers().size():
			var color: Color = _now.get(world.layers()[index], Color.BLACK)
			mix.set_shader_parameter("weight_" + names[index], Vector3(color.r, color.g, color.b))
		mix.set_shader_parameter("exposure", _exposure)
	(_live_picture.material as ShaderMaterial).set_shader_parameter("exposure", _exposure)
	if _is_live:
		world.show_live(_now)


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
		var names: Array[String] = ["a", "b", "c", "d"]
		for place: String in world.views():
			var mix: ShaderMaterial = ShaderMaterial.new()
			mix.shader = SHADER
			for index: int in world.layers().size():
				var store: SubViewport = SubViewport.new()
				store.size = DrawnFrame.IDLE_SIZE
				store.disable_3d = true
				store.render_target_update_mode = SubViewport.UPDATE_DISABLED
				# The store has 8 bits for each color. The copy packs the light values into them.
				var pack: ShaderMaterial = ShaderMaterial.new()
				pack.shader = PACK
				pack.set_shader_parameter("seed", float(index + 1))
				var copy: TextureRect = TextureRect.new()
				copy.material = pack
				copy.texture = _view.get_texture()
				copy.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				copy.stretch_mode = TextureRect.STRETCH_SCALE
				store.add_child(copy)
				add_child(store)
				_stores["%s/%s" % [place, world.layers()[index]]] = store
				mix.set_shader_parameter("layer_" + names[index], store.get_texture())
			mix.set_shader_parameter("packed", 1.0)
			_pictures[place].material = mix
		_mix = _pictures[world.main_view()].material
		# The camera that moves has its own small viewport in the same world, so that its
		# buffers and its shadows are ready before a move starts.
		_live_view = SubViewport.new()
		_live_view.world_3d = _view.find_world_3d()
		_live_view.use_hdr_2d = true
		_live_view.msaa_3d = Viewport.MSAA_DISABLED
		_live_view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
		for quarter: int in 4:
			_live_view.set_positional_shadow_atlas_quadrant_subdiv(quarter, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16)
		_live_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_live_view)
		_live_camera = Camera3D.new()
		_live_camera.near = 0.1
		_live_camera.far = 30.0
		_live_view.add_child(_live_camera)
		_live_camera.current = true
		set_eye(_eye, _fov)
		var live_mix: ShaderMaterial = ShaderMaterial.new()
		live_mix.shader = SHADER
		for name: String in names:
			live_mix.set_shader_parameter("layer_" + name, _live_view.get_texture())
		live_mix.set_shader_parameter("weight_a", Vector3.ONE)
		live_mix.set_shader_parameter("alpha", _live_alpha)
		_live_picture.material = live_mix
		_show_mix()
	world.is_low = is_low
	world.apply_quality()
	# A large picture has less need for smooth edges, and it must not cost a long frame.
	var is_large: bool = pixels.x * pixels.y > 2200000
	_view.msaa_3d = Viewport.MSAA_DISABLED if is_low else (Viewport.MSAA_2X if is_large else Viewport.MSAA_4X)
	_view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	_view.positional_shadow_atlas_size = 2048
	_live_view.positional_shadow_atlas_size = LOW_LIVE_SHADOWS if is_low else LIVE_SHADOWS
	_view.size = pixels
	_size_live()
	# A place that the player did not see yet has no pictures, and its stores stay small.
	for name: String in _stores:
		var store: SubViewport = _stores[name]
		if store.size != pixels and (_eager().has(name.get_slice("/", 0)) or store.size != DrawnFrame.IDLE_SIZE):
			store.size = pixels
			(store.get_child(0) as Control).size = Vector2(pixels)
			# The new size makes the store empty, so its place needs all its pictures again.
			_valid.erase(name.get_slice("/", 0))
	_fill_queue()


## The camera that moves draws at half the size of the view. A new size makes its picture black, so
## a picture that shows keeps its size. True if the size is different now.
func _size_live() -> bool:
	var pixels: Vector2i = view_pixels(size * get_viewport().get_stretch_transform().get_scale().y * 0.5)
	if _live_alpha > 0.0 or _live_view.size == pixels:
		return false
	_live_view.size = pixels
	return true


## Draws one layer in this frame, if a layer waits. Before the first layer, the cover
## takes a copy of the last full picture. Each step waits until the engine drew the step before it.
func _draw_next() -> void:
	if not _step.is_drawn():
		return
	_step.ask()
	_pending = ""
	if _must_drop:
		_drop_old()
	if _is_live:
		# The camera moves now. The still pictures wait.
		return
	if _queue.is_empty() or world == null:
		# The 3D viewport needs much video memory only while it draws. One frame after the
		# last layer, it gives the memory back.
		if _view != null and _view.size != DrawnFrame.IDLE_SIZE and _stage != 1:
			DrawnFrame.rest(_view)
			_view.positional_shadow_atlas_size = 0
		elif _view != null and _size_live():
			# The size changed during a move.
			_is_warm = false
		elif _view != null and not _is_warm and _has_pictures:
			# The first frame of the camera that moves is slow, because it makes each shadow.
			# So the view makes it now, and nobody sees it.
			_is_warm = true
			_warm_left = 2
			world.show_live(_now)
			_live_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		elif _warm_left > 0:
			_warm_left -= 1
			if _warm_left > 0:
				_live_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	var next: String = (_queue[0] as String).get_slice("/", 0)
	# Only new pictures of the place that shows need the cover. A new size makes its pictures empty,
	# also when a different place is the next one.
	var is_shown: bool = next == _shown or (_view != null and _has_pictures
			and _stores["%s/%s" % [_shown, world.layers()[0]]].size != picture_size())
	if _stage != 1 and is_shown and _live_alpha < 1.0:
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
	# The metal of the room needs its reflection before the first picture from the inside.
	if next != "door" and world.has_mirror_work():
		world.use_view(world.main_view())
		world.mirror_step()
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	var pixels: Vector2i = picture_size()
	if (_stores[_queue[0]] as SubViewport).size != pixels:
		# The first pictures of this place: its stores get their size now.
		for layer: String in world.layers():
			var store: SubViewport = _stores["%s/%s" % [next, layer]]
			store.size = pixels
			(store.get_child(0) as Control).size = Vector2(pixels)
		return
	var entry: String = _queue.pop_front()
	world.use_view(next)
	world.show_layer(entry.get_slice("/", 1))
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_stores[entry].render_target_update_mode = SubViewport.UPDATE_ONCE
	_pending = entry
	layers_drawn += 1
	_is_warm = false
	var is_last: bool = true
	var has_shown: bool = false
	for other: String in _queue:
		is_last = is_last and other.get_slice("/", 0) != next
		has_shown = has_shown or other.get_slice("/", 0) == _shown
	if is_last:
		_valid[next] = _place_key(next)
	if _stage == 1 and not has_shown:
		_stage = 2
	if _queue.is_empty() or (not _has_pictures and not has_shown):
		_has_pictures = true


## Hides the layers behind a copy of the picture that they show now. At the first time,
## the cover is black.
func _cover_up() -> void:
	_stage = 1
	_cover_from = _shown
	_cover_near = _shown_near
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
		_hold.add_child(copy)
		add_child(_hold)
	# The cover is a copy of the picture of the place that shows now.
	(_hold.get_child(0) as ColorRect).material = _pictures[_shown].material
	var pixels: Vector2i = (_stores["%s/%s" % [world.main_view(), world.layers()[0]]] as SubViewport).size
	_hold.size = pixels
	(_hold.get_child(0) as Control).size = Vector2(pixels)
	_hold.render_target_update_mode = SubViewport.UPDATE_ONCE
	_copy.ask()
	_cover.texture = _hold.get_texture()
