extends TestCase
## The light of the garage, of the workbench, of the part pictures, and of the clipboard must be one light.


func _bench() -> WorldBench:
	var bench: WorldBench = WorldBench.new()
	bench.size = Vector2(1280.0, 720.0)
	bench._set_up()
	return bench


## A small world gives light values, and the shader of the room gives them their colors.
func _check_tone(name: String, view: SubViewport, env: Environment, picture: CanvasItem) -> void:
	check(view.use_hdr_2d, "%s: the picture keeps the light values" % name)
	equal(env.tonemap_mode, Environment.TONE_MAPPER_LINEAR, "%s: the engine adds no curve" % name)
	var mix: ShaderMaterial = picture.material as ShaderMaterial
	check(mix != null and mix.shader == StillView.SHADER, "%s: the curve of the room" % name)
	if mix != null:
		equal(mix.get_shader_parameter("cut"), 1.0, "%s: its background stays clear" % name)
		equal(mix.get_shader_parameter("packed"), 0.0, "%s: its light values are not packed" % name)


func test_the_bench_has_the_curve_of_the_room() -> void:
	var bench: WorldBench = _bench()
	_check_tone("bench", bench._view, bench._env, bench._show)
	bench.free()


func test_the_eye_at_the_bench_is_the_eye_in_the_room() -> void:
	var bench: WorldBench = _bench()
	var still: StillView = StillView.new()
	bench.light_source = still
	for exposure: float in [1.0, 0.72]:
		still.set_mix({"power": Color.WHITE}, exposure, true)
		bench._use_light()
		near((bench._show.material as ShaderMaterial).get_shader_parameter("exposure"), exposure, 0.0001, "the exposure of the room")
	bench.free()
	still.free()


func test_the_part_pictures_have_the_curve_of_the_room() -> void:
	var maker: PartPictures = PartPictures.new()
	maker._ready()
	_check_tone("part pictures", maker._view, maker._camera.environment, maker._print.get_child(0) as CanvasItem)
	maker.free()


## The view of the light values and the view of the colors have one size, or the picture gets soft.
func test_a_part_picture_gets_its_colors_at_its_full_size() -> void:
	PartPictures.clear()
	var maker: PartPictures = PartPictures.new()
	maker._ready()
	PartPictures.picture(TestParts.make("gpu", {}), Vector2i(64, 48))
	maker._process(0.01)
	equal([maker._print.size, (maker._print.get_child(0) as Control).size], [maker._view.size, Vector2(maker._view.size)], "the same size")
	equal(maker._print.render_target_update_mode, SubViewport.UPDATE_ONCE, "the colors draw in the same frame")
	PartPictures.clear()
	maker.free()


func test_the_clipboard_has_the_curve_of_the_room() -> void:
	var clipboard: ClipboardView = ClipboardView.new()
	clipboard._set_up()
	_check_tone("clipboard", clipboard._view, clipboard._env, clipboard._picture)
	clipboard.free()
