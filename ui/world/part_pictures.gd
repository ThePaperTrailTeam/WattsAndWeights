class_name PartPictures
extends Node
## Still pictures of the parts, for the shop and the inventory. They come from the same
## 3D shapes as the parts on the bench, so a part looks the same in each place.
##
## `picture` gives a texture at once. The texture is clear at first, and it gets its
## picture some frames later: the pictures draw one after the other, one in each frame,
## so that no frame is long. Each part and size draws only one time.

## The size of a picture if the caller gives none.
const USUAL_SIZE: Vector2i = Vector2i(256, 192)
## A picture is read after this number of drawn frames. One more than necessary, so that the
## graphics card has it ready.
const FRAMES: int = 2
## A picture draws at a larger size, and then it gets smaller: two times in each
## direction for each step. The thin plates of a cooler are smaller than a pixel of a
## small picture, and with no larger size they make a pattern that the part does not have.
const FINE_STEPS: int = 2
## The longest side of the larger size, in pixels.
const FINE_LIMIT: int = 1280

static var _made: Dictionary[String, ImageTexture] = {}
static var _queue: Array[Array] = []
static var _worker: PartPictures

## The 3D world gives light values, and `_print` changes them into the colors of the picture.
var _view: SubViewport
var _print: SubViewport
var _holder: Node3D
var _camera: Camera3D
var _shadow: MeshInstance3D
var _job: Array = []
var _frame: DrawnFrame = DrawnFrame.new()


## The picture of a free part, as it lies on a table, with a clear background.
static func picture(part: Part, size: Vector2i = USUAL_SIZE) -> Texture2D:
	var key: String = "%s|%dx%d" % [part.origin_id, size.x, size.y]
	if not _made.has(key):
		_made[key] = ImageTexture.create_from_image(Image.create_empty(maxi(size.x, 1), maxi(size.y, 1), false, Image.FORMAT_RGBA8))
		_queue.append([part, size, key])
		_start()
	return _made[key]


## The number of steps in which a picture of this size gets smaller after its draw.
static func fine_steps(size: Vector2i) -> int:
	var steps: int = FINE_STEPS
	while steps > 0 and maxi(size.x, size.y) << steps > FINE_LIMIT:
		steps -= 1
	return steps


## The number of pictures that still wait. A picture that waits is clear.
static func waiting() -> int:
	return _queue.size() + (1 if is_instance_valid(_worker) and not _worker._job.is_empty() else 0)


## Forgets all pictures. A test calls this.
static func clear() -> void:
	_made.clear()
	_queue.clear()


static func _start() -> void:
	if is_instance_valid(_worker) or DisplayServer.get_name() == "headless":
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	_worker = PartPictures.new()
	tree.root.add_child.call_deferred(_worker)


func _ready() -> void:
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	var world: Node3D = Node3D.new()
	_view.add_child(world)
	var env: Environment = WorldLook.environment(Color(0.75, 0.8, 0.9))
	env.ambient_light_energy = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 0.15
	_camera = Camera3D.new()
	_camera.environment = env
	_camera.fov = 26.0
	_camera.near = 0.02
	_camera.far = 10.0
	world.add_child(_camera)
	_camera.current = true
	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.95, 0.88)
	key.light_energy = 4.6
	key.shadow_enabled = true
	key.shadow_blur = 2.5
	world.add_child(key)
	key.look_at_from_position(Vector3.ZERO, Vector3(0.5, -1.0, -0.45), Vector3.UP)
	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.light_color = Color(0.7, 0.8, 1.0)
	fill.light_energy = 1.9
	world.add_child(fill)
	fill.look_at_from_position(Vector3.ZERO, Vector3(0.6, -0.4, 0.7), Vector3.UP)
	# A light from behind gives a black part light edges.
	var rim: DirectionalLight3D = DirectionalLight3D.new()
	rim.light_color = Color(0.85, 0.9, 1.0)
	rim.light_energy = 1.6
	rim.light_specular = 2.0
	world.add_child(rim)
	rim.look_at_from_position(Vector3.ZERO, Vector3(-0.8, -0.5, -0.3), Vector3.UP)
	# A soft shadow below the part, so that the part lies on the page and does not float.
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color(0.0, 0.0, 0.0, 0.5))
	fade.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	fade.add_point(0.6, Color(0.0, 0.0, 0.0, 0.4))
	var blot: GradientTexture2D = GradientTexture2D.new()
	blot.gradient = fade
	blot.fill = GradientTexture2D.FILL_RADIAL
	blot.fill_from = Vector2(0.5, 0.5)
	blot.fill_to = Vector2(0.5, 0.0)
	blot.width = 128
	blot.height = 128
	var dark: StandardMaterial3D = StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_texture = blot
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2.ONE
	plane.material = dark
	_shadow = MeshInstance3D.new()
	_shadow.mesh = plane
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(_shadow)
	_holder = Node3D.new()
	world.add_child(_holder)
	_print = SubViewport.new()
	_print.disable_3d = true
	_print.transparent_bg = true
	_print.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var sheet: ColorRect = ColorRect.new()
	sheet.material = WorldLook.show_light(_view)
	_print.add_child(sheet)
	add_child(_print)


func _process(_delta: float) -> void:
	if not _job.is_empty():
		if not _frame.is_drawn(FRAMES):
			return
		# The picture of the last job is ready.
		var texture: ImageTexture = _made.get(_job[2])
		if texture != null:
			var image: Image = _print.get_texture().get_image()
			for step: int in fine_steps(_job[1]):
				image.shrink_x2()
			texture.set_image(image)
		_job = []
		for child: Node in _holder.get_children():
			_holder.remove_child(child)
			child.queue_free()
	if _queue.is_empty():
		if _view.size != DrawnFrame.IDLE_SIZE:
			# The viewport gives its video memory back while no picture waits.
			DrawnFrame.rest(_view)
			DrawnFrame.rest(_print)
		return
	_job = _queue.pop_front()
	var part: Part = _job[0]
	var model: Node3D = PartModel.make(part, false)
	_holder.add_child(model)
	var size: Vector3 = model.get_meta("size")
	# The low light quality has no reflections. A picture that is ready stays as it is.
	var is_low: bool = GameSettings.active != null and GameSettings.active.light_quality == "low"
	WorldLook.reflect(_camera.environment, not is_low, 1.25)
	_view.size = (_job[1] as Vector2i) * (1 << fine_steps(_job[1]))
	_print.size = _view.size
	(_print.get_child(0) as Control).size = Vector2(_view.size)
	# The camera looks from the side of the person at the table, and the part fills the picture.
	# The shadow is a little larger than the part, and all of it is in the picture.
	var edge: float = minf(size.x, size.z) * 0.22 + 0.004
	_shadow.scale = Vector3(size.x * 1.2 + edge, 1.0, size.z * 1.2 + edge)
	_shadow.position = Vector3(edge * 0.25, 0.0005, edge * 0.2)
	var middle: Vector3 = Vector3(0.0, size.y / 2.0, 0.0)
	var radius: float = size.length() / 2.0
	var aspect: float = float(_view.size.x) / float(maxi(_view.size.y, 1))
	var half: float = deg_to_rad(_camera.fov) / 2.0
	var far: float = radius / sin(atan(tan(half) * minf(aspect, 1.0))) * 0.95
	_camera.look_at_from_position(middle + Vector3(-0.62, 0.78, 0.0).normalized() * far, middle, Vector3.UP)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_print.render_target_update_mode = SubViewport.UPDATE_ONCE
	_frame.ask()
