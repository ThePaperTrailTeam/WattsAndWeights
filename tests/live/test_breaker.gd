extends LiveCase
## The breaker of the garage with a real pointer.


func test_a_click_on_the_panel_resets_the_breaker() -> void:
	var main: Main = await start()
	main.go("computer/shop")
	await trip(main)
	await click(computer(main).garage_button)
	await arrive(main)
	var spot: GarageSpot = (main.scenes["garage"] as GarageScene).room.spot("breaker")
	main.state.stop(main.state.machines[1].id)
	await click(spot)
	await frames(3)
	check(main.state.breaker_on, "the power is back")
	await click((main.scenes["garage"] as GarageScene).room.machine_spot(main.state.machines[0].id))
	await arrive(main)
	check(main.is_at("rack/%d" % main.state.machines[0].id), "a click on a PC opens it in the rack")
	await close(main)
