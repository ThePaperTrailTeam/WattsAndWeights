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


func _world() -> GarageWorld:
	var world: GarageWorld = GarageWorld.new()
	world.build()
	return world


## The steps of the reflection of the room, until it is complete.
func _make_mirror(world: GarageWorld) -> int:
	var steps: int = 0
	while world.has_mirror_work() and steps < 200:
		world.mirror_step()
		steps += 1
	return steps


func test_the_room_makes_its_reflection_one_time() -> void:
	var world: GarageWorld = _world()
	check(world.has_mirror_work(), "a new room has no reflection yet")
	world.mirror_step()
	near(world.light_part(GarageWorld.MIRRORS[0]), 1.0, 0.0001, "the first picture has one light only")
	equal(world.light_part(GarageWorld.MIRRORS[1]), 0.0, "and not the other light")
	check(_make_mirror(world) >= GarageWorld.MIRRORS.size() * 3, "each reflection waits for its frames")
	world.set_items(["garage_fan"] as Array[String])
	check(not world.has_mirror_work(), "a new thing needs no new reflection: it is too small to see")
	world.free()


func test_each_light_has_its_own_reflection() -> void:
	var world: GarageWorld = _world()
	_make_mirror(world)
	for layer: String in GarageWorld.LAYERS:
		world.show_layer(layer)
		for name: String in GarageWorld.MIRRORS:
			equal(world.mirror_level(name) > 0.0, name == layer, "%s in the light %s" % [name, layer])
	world.show_live(GarageLight.mix(1.0, true))
	check(world.mirror_level("power") > 0.0 and world.mirror_level("day") == 0.0, "the lamps at night")
	check(world.mirror_level("power") < GarageWorld.MIRROR_LEVEL["power"] * 0.5, "the night has more light from all sides than the lamps, so the level is lower than in the still layer")
	world.show_live(GarageLight.mix(1.0, false))
	equal(world.mirror_level("power") + world.mirror_level("day"), 0.0, "no reflection at night with no power")
	world.show_live(GarageLight.mix(12.0, false))
	check(world.mirror_level("day") > 0.0, "the window by day with no power")
	world.free()


func test_the_low_quality_has_no_reflection_in_the_room() -> void:
	var world: GarageWorld = _world()
	world.is_low = true
	world.apply_quality()
	check(not world.has_mirror_work(), "nothing to draw")
	world.show_layer("power")
	equal(world.mirror_level("power"), 0.0, "no reflection")
	world.is_low = false
	world.apply_quality()
	check(world.has_mirror_work(), "the high quality makes it")
	world.free()


## A move of the camera changes the light, so a reflection that is not complete starts again.
func test_a_move_starts_the_reflection_again() -> void:
	var world: GarageWorld = _world()
	var full: int = _make_mirror(world)
	world.free()
	world = _world()
	world.mirror_step()
	world.mirror_step()
	world.show_live(GarageLight.mix(12.0, true))
	equal(_make_mirror(world), full, "all steps come again")
	world.free()


## The engine draws each reflection that a camera can see. A reflection whose turn is not here yet must not
## be there, or it gets the light of a different one.
func test_only_the_reflection_of_this_turn_draws() -> void:
	var world: GarageWorld = _world()
	var first: ReflectionProbe = world._mirrors[GarageWorld.MIRRORS[0]]
	var second: ReflectionProbe = world._mirrors[GarageWorld.MIRRORS[1]]
	equal([first.layers, second.layers], [0, 0], "no turn yet")
	world.mirror_step()
	equal([first.layers, second.layers], [1, 0], "the first turn")
	var asked: Vector3 = first.size
	world.show_live(GarageLight.mix(12.0, true))
	equal(first.layers, 0, "a move of the camera has the wrong light")
	world.mirror_step()
	check(first.layers == 1 and first.size != asked, "the turn starts again, and the engine draws again")
	_make_mirror(world)
	equal([first.layers, second.layers], [1, 1], "both are complete")
	world.free()


func test_only_things_that_give_light_have_a_bloom() -> void:
	var world: GarageWorld = _world()
	for layer: String in GarageWorld.LAYERS:
		world.show_layer(layer)
		equal(world.blooms("power") > 0, layer == "power", "the lamps of the room in the light %s" % layer)
		equal(world.blooms("night") > 0, layer == "night", "the lamp at the door in the light %s" % layer)
	world.show_live(GarageLight.mix(23.0, true))
	check(world.blooms("power") >= 6, "the two small lamps, the lamp at the rack, two strips, and the monitor")
	world.show_live(GarageLight.mix(23.0, false))
	equal(world.blooms("power"), 0, "with no power, nothing has a bloom")
	world.is_low = true
	world.apply_quality()
	world.show_layer("power")
	equal(world.blooms("power"), 0, "the low quality has no bloom")
	world.free()


## The light of the monitor is around the glass. It must not be on the glass, where the text is.
func test_the_bloom_of_the_monitor_leaves_the_glass_free() -> void:
	var size: Vector2 = GarageLayout.GLASS + Vector2(0.2, 0.2)
	var picture: Image = WorldLook.frame_picture(size, GarageLayout.GLASS)
	var half: Vector2 = GarageLayout.GLASS / size / 2.0 * 0.96
	var last: Vector2i = picture.get_size() - Vector2i.ONE
	for x: float in [0.5 - half.x, 0.5, 0.5 + half.x]:
		for y: float in [0.5 - half.y, 0.5, 0.5 + half.y]:
			equal(picture.get_pixelv(Vector2i(Vector2(last) * Vector2(x, y))).r, 0.0, "no light on the glass at %f, %f" % [x, y])
	check(picture.get_pixel(last.x / 2, int(float(last.y) * (0.5 - half.y / 0.96) - 2.0)).r > 0.5, "light above the glass")
	for x: int in picture.get_width():
		near(picture.get_pixel(x, 0).r, 0.0, 0.01, "the picture ends in a soft way")


## The first print makes the letters, and that is a long step. So it comes with the shapes of the room, before
## the first picture.
func test_the_letters_of_the_prints_are_ready_with_the_room() -> void:
	PartModel._letters.clear()
	var world: GarageWorld = _world()
	check(PartModel._letters.has("A".unicode_at(0)) and PartModel._letters.has("0".unicode_at(0)), "the letters exist")
	world.free()


## The light that the lamps of the PCs give to a face that looks to `normal`, as the engine calculates it.
func _pc_light(world: GarageWorld, at: Vector3, normal: Vector3) -> float:
	var sum: float = 0.0
	for light: Light3D in world._lights["power"]:
		if light.light_cull_mask != GarageWorld.PC_LAYER:
			continue
		var way: Vector3 = light.basis.z
		var level: float = light.light_energy
		if light is OmniLight3D:
			var omni: OmniLight3D = light
			var far: float = omni.position.distance_to(at)
			way = at.direction_to(omni.position)
			level *= pow(maxf(1.0 - pow(far / omni.omni_range, 4.0), 0.0), 2.0) * pow(far, -omni.omni_attenuation)
		sum += level * maxf(way.dot(normal), 0.0)
	return sum


## The labels of the parts are dark, so the PCs have a light of their own. It does not change the room.
func test_the_light_of_the_pcs_reaches_only_the_pcs() -> void:
	var world: GarageWorld = GarageWorld.new()
	var build: PcBuild = PcBuild.new()
	for type: String in ["case", "motherboard", "psu"]:
		build.place(TestParts.make(type, {"id": "lamp_" + type}))
	world.set_machines([build] as Array[PcBuild])
	world.build()
	while world.has_work():
		world.do_work()
	var seen: int = 0
	for light: Light3D in world._lights["power"]:
		if light.light_cull_mask == GarageWorld.PC_LAYER:
			seen += 1
			equal(light.light_volumetric_fog_energy, 0.0, "no fog shows the light")
			check(not light.shadow_enabled, "it needs no shadow, so a frame costs almost the same")
	check(seen > 0, "the PCs have a light of their own")
	for mesh: Node in world.pcs[0].find_children("*", "MeshInstance3D", true, false):
		check((mesh as MeshInstance3D).layers & GarageWorld.PC_LAYER != 0, "the light reaches each shape of the PC")
		check((mesh as MeshInstance3D).layers & 1 != 0, "and the other lights reach it too")
	for mesh: Node in world.find_children("*", "MeshInstance3D", true, false):
		if not world.pcs[0].is_ancestor_of(mesh):
			equal((mesh as MeshInstance3D).layers & GarageWorld.PC_LAYER, 0, "the light does not reach the room")
	world.free()


## A lamp near the rack burns out the PC in front of it, and the PC at the end of the shelf stays dark.
func test_each_pc_of_a_shelf_gets_the_same_added_light() -> void:
	var world: GarageWorld = _world()
	world.show_layer("power")
	for shelf: int in GarageLayout.SHELVES.size():
		var levels: Array[float] = []
		for column: int in GarageLayout.COLUMNS:
			var place: Transform3D = GarageLayout.pc_place(shelf * GarageLayout.COLUMNS + column)
			# The face of the board, in the middle of the open side.
			levels.append(_pc_light(world, place * Vector3(0.0, 0.25, 0.05), place.basis.z.normalized()))
		check(levels.min() > 0.0, "the light reaches each place of the shelf %d: %s" % [shelf, levels])
		check(levels.max() < levels.min() * 1.1, "no place of the shelf %d gets much more light: %s" % [shelf, levels])
	world.free()
