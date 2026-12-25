class_name PartUse
extends RefCounted
## Which parts are the best buy, and on how many days. It looks at the shop and plays no game.

## For each part: the days on which it is in the cheapest PC for some card that nobody beats, with
## each processor that gives more speed, and with the memory and the drives of each run.
var days_used: Dictionary[String, int] = {}
## For each card: the days on sale, the days on which no other card beats it, and the days on which
## a PC with it gives the most rent, or serves the most users, for its price.
var days_on_sale: Dictionary[String, int] = {}
var days_unbeaten: Dictionary[String, int] = {}
var days_best_rent: Dictionary[String, int] = {}
var days_best_users: Dictionary[String, int] = {}
## For each card: the fewest days in which the rent of a new PC pays for it, and the first date of
## that. The room is cool, and the internet is not in the sum.
var payback: Dictionary[String, float] = {}
var payback_date: Dictionary[String, String] = {}
## One entry for each day on which the best PC for the rent changes: `date`, `id`, and `days`.
var changes: Array[Dictionary] = []


## Looks at each day from the first one of the game.
static func of(parts: Catalog, days: int) -> PartUse:
	var use: PartUse = PartUse.new()
	var last: PcSearch = null
	var found: Dictionary = {}
	for day: int in days:
		var date: String = GameState._iso_date(day * 24)
		var search: PcSearch = PcSearch.on(date, parts)
		if search != last:
			found = use._look(search, date)
			last = search
		for id: String in found["used"]:
			use.days_used[id] = use.days_used.get(id, 0) + 1
		for card: Part in search.shop.of_type("gpu"):
			use.days_on_sale[card.id] = use.days_on_sale.get(card.id, 0) + 1
		for card: Part in search.cards:
			use.days_unbeaten[card.id] = use.days_unbeaten.get(card.id, 0) + 1
		use.days_best_rent[found["rent"]] = use.days_best_rent.get(found["rent"], 0) + 1
		use.days_best_users[found["users"]] = use.days_best_users.get(found["users"], 0) + 1
	return use


func _look(search: PcSearch, date: String) -> Dictionary:
	var used: Dictionary[String, bool] = {}
	var best_rent: float = 0.0
	var best_users: float = 0.0
	var found: Dictionary = {"rent": "", "users": "", "cards": 0}
	for card: Part in search.shop.of_type("gpu"):
		for count: int in range(1, PcSearch.MOST_CARDS + 1):
			for ids: Array[String] in search.pcs_with(card, count):
				var machine: Machine = Machine.new()
				machine.build = GaragePlayer.build_of(ids, search.shop)
				if search.cards.has(card):
					for id: String in ids + _for_runs(search, machine):
						used[id] = true
				var price: float = machine.build.price()
				var gain: float = 24.0 * (Market.rent(machine.work_tflops()) - Market.electricity(machine.load_watts))
				if gain > 0.0 and price / gain < payback.get(card.id, INF):
					payback[card.id] = price / gain
					payback_date[card.id] = date
				if gain / price > best_rent:
					best_rent = gain / price
					found["rent"] = card.id
					found["cards"] = count
				if machine.bandwidth_gbs / price > best_users:
					best_users = machine.bandwidth_gbs / price
					found["users"] = card.id
	found["used"] = used.keys()
	if best_rent > 0.0:
		changes.append({"date": date, "id": found["rent"], "cards": found["cards"], "days": 1.0 / best_rent})
	return found


## The cheapest memory that uses all card memory of the PC, and the cheapest drives for each run.
static func _for_runs(search: PcSearch, machine: Machine) -> Array[String]:
	var found: Array[String] = search.with_size(
			machine.build, "memory", machine.memory_gb * ModelMath.PC_GB_FOR_CARD_GB, 1.0)
	for tokens: float in StylePlayer.TOKENS:
		found.append_array(search.with_size(
				machine.build, "storage", ModelMath.drive_gb_for(tokens), 1.0))
	return found
