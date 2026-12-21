extends SceneTree
## Takes a screenshot of one scene, with the theme of the game.
##
## Use: godot --path . --script res://tools/shot.gd -- <scene> <width> <height> <file>
## More arguments of the form `name=value` set properties of the root node of the scene.
## Example: res://ui/parts/gallery.tscn 1280 720 /tmp/icons.png page=icons
## The argument `seconds=3.5` waits that time, and not 60 frames, before the picture.
## Do not use `--headless`, because it draws nothing.

const FRAMES: int = 60


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 4 or not args[1].is_valid_int() or not args[2].is_valid_int():
		_stop("use: -- <scene> <width> <height> <file> [name=value ...]")
		return
	var size: Vector2i = Vector2i(args[1].to_int(), args[2].to_int())
	var packed: PackedScene = load(args[0]) as PackedScene
	if packed == null or size.x <= 0 or size.y <= 0:
		_stop("there is no scene %s, or the size is not possible" % args[0])
		return
	# The scene draws into a viewport of the size that the caller wants. Thus the size of
	# the display does not limit the picture. The viewport scales as the game window does.
	var base: Vector2 = Vector2(
			ProjectSettings.get_setting("display/window/size/viewport_width"),
			ProjectSettings.get_setting("display/window/size/viewport_height"))
	var zoom: float = minf(float(size.x) / base.x, float(size.y) / base.y)
	var view: SubViewport = SubViewport.new()
	view.size = size
	view.size_2d_override = Vector2i((Vector2(size) / zoom).round())
	view.size_2d_override_stretch = true
	view.oversampling_override = zoom
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	# A control in a viewport does not get the theme of the root window, so a frame gives it.
	var frame: Control = Control.new()
	frame.theme = ThemeBuilder.build()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.add_child(frame)
	var scene: Node = packed.instantiate()
	var seconds: float = 0.0
	for index: int in range(4, args.size()):
		var pair: PackedStringArray = args[index].split("=", true, 1)
		if pair.size() == 2 and pair[0] == "seconds" and pair[1].is_valid_float():
			seconds = pair[1].to_float()
			continue
		if pair.size() != 2 or not pair[0] in scene:
			_stop("the scene has no property for %s" % args[index])
			return
		var value: Variant = str_to_var(pair[1])
		scene.set(pair[0], pair[1] if value == null else value)
	frame.add_child(scene)
	_shoot(view, args[3], seconds)


func _shoot(view: SubViewport, file: String, seconds: float) -> void:
	var start: int = Time.get_ticks_msec()
	for frame: int in FRAMES:
		await process_frame
	while float(Time.get_ticks_msec() - start) < seconds * 1000.0:
		await process_frame
	await RenderingServer.frame_post_draw
	var error: Error = view.get_texture().get_image().save_png(file)
	if error != OK:
		_stop("cannot write %s: %s" % [file, error_string(error)])
		return
	print("shot: wrote %s" % file)
	quit(0)


func _stop(reason: String) -> void:
	print("shot: " + reason)
	quit(1)
