class_name SiteRules
extends RefCounted
## The office and the hall: their offers, the move, their rent, and the things that they can buy.
## Its events are `office_offer`: the mail with the offer of the office is there. It has no values.
## `hall_offer` is the same for the hall.


## Opens the office with one empty rack. `rent_office` takes the money for it.
static func open_office(state: GameState) -> String:
	if state.has_office():
		return "You have an office already."
	state.sites.append(Site.office(state.hour))
	state._next_offer = ShopRules._next_morning(state) + (ContractBook.FIRST_DAYS - 1) * 24
	return state._done()


## Opens the hall with one empty rack. `rent_hall` takes the money for it. The hall comes after the office.
static func open_hall(state: GameState) -> String:
	if state.has_hall():
		return "You have a hall already."
	if not state.has_office():
		return state._no_site(Site.OFFICE)
	state.sites.append(Site.hall(state.hour))
	return state._done()


## Why the player cannot buy one more rack, or an empty text.
static func rack_problem(state: GameState, site_id: String = Site.OFFICE) -> String:
	var site: Site = state.find_site(site_id)
	if site == null:
		return state._no_site(site_id)
	if site.racks.size() >= site.kind.max_racks:
		return "The %s has space for %d racks." % [site.kind.title, site.kind.max_racks]
	return ShopRules._price_problem(state, "A rack", site.rack_price())


static func buy_rack(state: GameState, site_id: String = Site.OFFICE) -> String:
	var problem: String = rack_problem(state, site_id)
	if not problem.is_empty():
		return problem
	var site: Site = state.find_site(site_id)
	state._pay("items", -site.rack_price())
	site.racks.append(Site.Rack.new())
	return state._done()


## Why this rack cannot get a cooling unit, or an empty text.
static func cooling_problem(state: GameState, rack: int, site_id: String = Site.OFFICE) -> String:
	var site: Site = state.find_site(site_id)
	if site == null:
		return state._no_site(site_id)
	if site.rack(rack) == null:
		return "The %s has no rack with the number %d." % [site.kind.title, rack]
	if site.rack(rack).has_cooling:
		return "Rack %d has a cooling unit." % rack
	return ShopRules._price_problem(state, "A cooling unit", Site.COOLING_PRICE)


static func buy_cooling(state: GameState, rack: int, site_id: String = Site.OFFICE) -> String:
	var problem: String = cooling_problem(state, rack, site_id)
	if not problem.is_empty():
		return problem
	state._pay("items", -Site.COOLING_PRICE)
	state.find_site(site_id).rack(rack).has_cooling = true
	return state._done()


## Why the player cannot buy a UPS for this rack, or an empty text.
static func ups_problem(state: GameState, rack: int, site_id: String = Site.OFFICE) -> String:
	var site: Site = state.find_site(site_id)
	if site == null:
		return state._no_site(site_id)
	if site.rack(rack) == null:
		return "The %s has no rack with the number %d." % [site.kind.title, rack]
	if site.rack(rack).has_ups:
		return "Rack %d has a UPS already." % rack
	return ShopRules._price_problem(state, "A UPS", Site.UPS_PRICE)


## Buys a UPS for one rack. In a power cut, it is empty.
static func buy_ups(state: GameState, rack: int, site_id: String = Site.OFFICE) -> String:
	var problem: String = ups_problem(state, rack, site_id)
	if not problem.is_empty():
		return problem
	var one: Site.Rack = state.find_site(site_id).rack(rack)
	one.has_ups = true
	one.ups_wh = 0.0 if state.find_site(site_id).is_cut() else Site.UPS_WH
	state._pay("items", -Site.UPS_PRICE)
	return state._done()


## Why this place cannot get a switch of this speed, or an empty text.
static func switch_problem(state: GameState, gb: int, site_id: String = Site.OFFICE) -> String:
	var site: Site = state.find_site(site_id)
	if site == null:
		return state._no_site(site_id)
	if not Site.SWITCH_SPEEDS.has(gb):
		return "There is no switch with %d Gbit/s." % gb
	if gb == site.switch_gb:
		return "The %s has this switch." % site.kind.title
	if gb < site.switch_gb:
		return "The %s has a faster switch." % site.kind.title
	return ShopRules._price_problem(state, "The switch", site.switch_price(gb))


static func buy_switch(state: GameState, gb: int, site_id: String = Site.OFFICE) -> String:
	var problem: String = switch_problem(state, gb, site_id)
	if not problem.is_empty():
		return problem
	var site: Site = state.find_site(site_id)
	state._pay("items", -site.switch_price(gb))
	site.switch_gb = gb
	for run: TrainingRun in state.runs:
		if run.machine_ids.size() > 1:
			TrainingRules._read_run(state, run)
	return state._done()


## Why the player cannot rent the office, or an empty text.
static func move_problem(state: GameState) -> String:
	if state.has_office():
		return "You have an office already."
	if not state.is_office_offered:
		return "Nobody offers you an office yet."
	if not state.rules().move_problem().is_empty():
		return state.rules().move_problem()
	return ShopRules._price_problem(state, "The move", Site.MOVE_PRICE)


## Pays for the move and opens the office. All that is in the garage stays there.
static func rent_office(state: GameState) -> String:
	var problem: String = move_problem(state)
	if not problem.is_empty():
		return problem
	state._pay("items", -Site.MOVE_PRICE)
	state.mailbox.add("office_open", {}, state.hour)
	return open_office(state)


## The offer comes on the morning after the last goal of the garage. An old save gets it too.
static func _offer_office(state: GameState) -> void:
	if state.is_office_offered or not state.goals_done.has("day_200"):
		return
	state.is_office_offered = true
	state.mailbox.add(Mailbox.OFFICE_OFFER, {
		"price": roundi(Site.MOVE_PRICE), "rent": roundi(Site.OFFICE_RENT_PER_DAY * 30.0)}, state.hour)
	state._events.append({"type": "office_offer"})


## Why the player cannot rent the hall, or an empty text.
static func hall_problem(state: GameState) -> String:
	if state.has_hall():
		return "You have a hall already."
	if not state.is_hall_offered:
		return "Nobody offers you a hall yet."
	return ShopRules._price_problem(state, "The hall", SiteKind.HALL_MOVE_PRICE)


## Pays for the hall and opens it. The garage and the office stay as they are.
static func rent_hall(state: GameState) -> String:
	var problem: String = hall_problem(state)
	if not problem.is_empty():
		return problem
	state._pay("items", -SiteKind.HALL_MOVE_PRICE)
	state.mailbox.add("hall_open", {}, state.hour)
	return open_hall(state)


## The offer comes on the morning after the last goal of the office. An old save gets it too.
static func _offer_hall(state: GameState) -> void:
	if state.is_hall_offered or not state.has_office() or not state.goals_done.has("day_2000"):
		return
	state.is_hall_offered = true
	state.mailbox.add(Mailbox.HALL_OFFER, {"price": roundi(SiteKind.HALL_MOVE_PRICE)}, state.hour)
	state._events.append({"type": "hall_offer"})


## The rent of the office and of the hall. Both are in the kind `office` of the ledger.
static func office_rent_per_hour(state: GameState) -> float:
	var total: float = 0.0
	for site: Site in state.sites:
		total += site.rent_per_hour()
	return total
