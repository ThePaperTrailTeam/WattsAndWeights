extends LiveCase
## The store with a real pointer: a purchase, and a preview when the breaker trips.


func test_a_click_buys_an_item_one_time() -> void:
	var main: Main = await start()
	main.go("computer/store")
	await frames(3)
	var store: StoreApp = computer(main).store
	var cash: float = main.state.cash
	await click_row(store.list, "wall_brick")
	equal(store.item().id, "wall_brick", "the row under the pointer")
	await click(store.buy_button)
	equal(main.state.items, ["wall_brick"] as Array[String], "the player owns it")
	equal(main.state.cash, cash - 5.0, "the price")
	equal(main.state.active["wallpaper"], "wall_brick", "the look is active")
	equal(computer(main).desktop.wallpaper.id, "wall_brick", "and it shows")
	await click(store.buy_button)
	equal(main.state.cash, cash - 5.0, "a second click pays nothing")
	equal(main.state.items.size(), 1, "and it gives nothing")
	check(store.reason_label.is_visible_in_tree(), "the store says why")
	await close(main)


## The texts are the longest for equipment that trips the breaker.
func test_the_button_shows_in_the_smallest_window() -> void:
	var main: Main = await start()
	main.state.cash = 1000.0
	main.state.machines[0].load_watts = 3500.0
	main.go("computer/store")
	var screen: ComputerScene = computer(main)
	var window: OsWindow = screen.desktop.windows["store"]
	screen.store.select("garage_ac")
	await frames(3)
	check(screen.store.trip_label.visible, "the warning shows")
	window.size = screen.store.smallest
	await frames(3)
	var area: Rect2 = window.get_global_rect()
	for control: Control in [screen.store.trip_label, screen.store.buy_button,
			screen.store.after_label, screen.store.count_label]:
		check(area.encloses(control.get_global_rect()), "%s is in the window" % control)
	await close(main)


func test_a_trip_ends_a_preview() -> void:
	var main: Main = await start()
	main.go("computer/store")
	await frames(3)
	var screen: ComputerScene = computer(main)
	await click_row(screen.store.list, "scheme_condiment")
	await click(screen.store.try_button)
	equal(screen.desktop.scheme.id, "scheme_condiment", "the preview shows")
	equal(main.state.active["scheme"], "scheme_slat", "the state does not have it")
	await trip(main)
	equal(screen.desktop.scheme.id, "scheme_slat", "the old colors are back")
	await restart(main)
	equal(screen.desktop.scheme.id, "scheme_slat", "also after the restart")
	equal(screen.store.tried, "", "there is no preview")
	equal(screen.store.item().id, "scheme_condiment", "the item is still selected")
	equal(main.state.items.size(), 0, "nothing was bought")
	await close(main)


## A message can lie above the thing that the player wants.
func test_a_message_is_never_in_the_way() -> void:
	var main: Main = await start()
	main.go("computer/shop")
	await arrive(main)
	var desk: OsDesktop = computer(main).desktop
	desk.notices.clear()
	desk.notices.show_event("A message.\nA joke.", false)
	await frames(3)
	var buy: Rect2 = computer(main).shop.buy_button.get_global_rect()
	check(not desk.notices.card(0).get_global_rect().intersects(buy), "it does not cover the button of the shop")
	await click(desk.begin_button)
	await click(desk.begin_menu.items["goals"])
	equal(desk.front(), "goals", "the menu is above the message")
	equal(desk.notices.card_count(), 1, "the message is still there")
	await click(desk.notices.card(0))
	equal(desk.notices.card_count(), 0, "a click takes it away")
	await close(main)
