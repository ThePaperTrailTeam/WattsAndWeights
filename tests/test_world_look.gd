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


func test_the_small_picture_of_the_garage_has_light_things_and_a_dark_floor() -> void:
	var picture: Image = WorldLook.garage_picture()
	var brightest: float = 0.0
	for x: int in picture.get_width():
		brightest = maxf(brightest, picture.get_pixel(x, picture.get_height() / 4).get_luminance())
		check(picture.get_pixel(x, picture.get_height() - 1).get_luminance() < 0.1, "the floor is dark")
	check(brightest > 1.0, "a lamp or a window is brighter than white paper")
	check(WorldLook.garage_sky() == WorldLook.garage_sky(), "the program makes the picture one time")


func test_the_metal_on_the_bench_follows_the_light_of_the_room() -> void:
	var noon: float = WorldLook.reflection(1.0, 1.0, 0.0, 0.0)
	var night: float = WorldLook.reflection(1.0, 0.0, 0.0, 1.0)
	var dark: float = WorldLook.reflection(0.0, 0.0, 0.0, 1.0)
	check(noon > night, "the day adds its light: %f and %f" % [noon, night])
	check(dark < night * 0.05, "with no lamp at night, the metal is dark: %f and %f" % [dark, night])
	var bench: WorldBench = _bench()
	var still: StillView = StillView.new()
	bench.light_source = still
	for power: Color in [Color.WHITE, Color.BLACK]:
		still.set_mix({"power": power, "night": Color.WHITE}, 1.0, true)
		bench._light.clear()
		bench._use_light()
		equal(bench._env.reflected_light_source, Environment.REFLECTION_SOURCE_SKY, "the bench reflects the garage")
		near(bench._env.background_energy_multiplier, WorldLook.reflection(power.r, 0.0, 0.0, 1.0), 0.0001, "its strength")
	still.is_low = true
	bench._use_light()
	equal(bench._env.reflected_light_source, Environment.REFLECTION_SOURCE_DISABLED, "the low light quality has no reflections, also with the same light")
	bench.free()
	still.free()


func test_the_part_pictures_reflect_the_garage() -> void:
	var before: GameSettings = GameSettings.active
	var settings: GameSettings = GameSettings.new()
	GameSettings.active = settings
	PartPictures.clear()
	var maker: PartPictures = PartPictures.new()
	maker._ready()
	for quality: String in ["high", "low"]:
		settings.light_quality = quality
		maker._job = []
		PartPictures.picture(TestParts.make("gpu", {"id": "reflect_" + quality}), Vector2i(64, 48))
		maker._process(0.01)
		var want: Environment.ReflectionSource = Environment.REFLECTION_SOURCE_SKY if quality == "high" else Environment.REFLECTION_SOURCE_DISABLED
		equal(maker._camera.environment.reflected_light_source, want, "the light quality " + quality)
	PartPictures.clear()
	maker.free()
	GameSettings.active = before
