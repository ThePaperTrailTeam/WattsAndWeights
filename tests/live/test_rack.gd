extends LiveCase
## The rack in the 3D room, with a real pointer.


func test_a_player_rents_a_card_out() -> void:
	var main: Main = await start()
	var machine: Machine = main.state.machines[1]
	await press(KEY_S, "s")
	await press(KEY_W, "w")
	await arrive(main)
	var rack: RackScene = main.scenes["rack"]
	await click(rack.places[1])
	await arrive(main)
	equal(main.stage.shelf.near_id(), machine.id, "the camera is near the PC")
	check(rack.keys.visible, "its paper hangs there")
	machine.load_watts = 200.0
	await click(rack.keys.rent_key)
	equal(machine.job, Machine.Job.RENT, "the rental runs")
	await click(rack.keys.stop_key)
	equal(machine.job, Machine.Job.IDLE, "a click stops it")
	await press(KEY_ESCAPE)
	await arrive(main)
	equal(main.stage.shelf.near_id(), 0, "Esc shows the full rack")
	await click(rack.places[5])
	equal(main.scene_name, "workshop", "a free place leads to the workshop")
	await close(main)


func test_a_sale_brings_the_camera_back() -> void:
	var main: Main = await start()
	main.go("rack/%d" % main.state.machines[1].id)
	await arrive(main)
	var rack: RackScene = main.scenes["rack"]
	await click(rack.keys.sell_key)
	await click(rack.keys.ask.yes_button)
	equal(main.state.machines.size(), 1, "the PC is sold")
	await arrive(main)
	equal(main.stage.view_name(), "rack", "the full rack shows")
	check(rack.places[0].visible, "and the places take clicks")
	await close(main)


func test_the_paper_does_not_cover_the_pc() -> void:
	var main: Main = await start()
	main.go("rack/%d" % main.state.machines[0].id)
	await arrive(main)
	var rack: RackScene = main.scenes["rack"]
	var body: Rect2 = main.stage.shelf.near_rect()
	for open: RackScene.Open in [RackScene.Open.KEYS, RackScene.Open.FORM, RackScene.Open.RUN]:
		if open == RackScene.Open.FORM:
			await click(rack.keys.stop_key)
			await click(rack.keys.train_key)
		elif open == RackScene.Open.RUN:
			await click(rack.form.start_button)
			check(rack.run_paper.visible, "the paper of the training")
		await frames(3)
		for paper: PaperSheet in rack._papers():
			if paper.visible:
				var area: Rect2 = paper.get_global_rect()
				check(Rect2(0.0, 0.0, 1280.0, 720.0).encloses(area), "%s is in the view" % area)
				check(area.intersection(body).size.x < body.size.x * 0.05, "%s covers the PC %s" % [area, body])
	await close(main)
