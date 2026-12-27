class_name ItemRules
extends RefCounted
## The items of the store, and what they change: the looks, the buffs, and the equipment of the garage.


## Why the player cannot buy this item now, or an empty text.
static func item_problem(state: GameState, id: String) -> String:
	var item: StoreItem = state.item_catalog.find(id)
	if item == null:
		return "The store has no item with the id %s." % id
	if state.items.has(id):
		return "You already own %s." % item.name
	var rule: String = state.rules().item_problem(id)
	if not rule.is_empty():
		return rule
	# A free item is also there for a player with a debt.
	if item.price > maxf(state.cash, 0.0):
		return state._price_text(item.name, item.price)
	return ""


## The item is here at once and stays for ever. A look does not change before `use_item`.
static func buy_item(state: GameState, id: String) -> String:
	var problem: String = item_problem(state, id)
	if not problem.is_empty():
		return problem
	var item: StoreItem = state.item_catalog.find(id)
	state._pay("items", -item.price)
	state.items.append(id)
	state._receipts[id] = {"name": item.name, "price": item.price}
	_update_buffs(state)
	state.mailbox.add("item", {"item": item.name}, state.hour)
	return state._done()


## Changes the look of the computer to this scheme, wallpaper, cursor, or screen saver.
static func use_item(state: GameState, id: String) -> String:
	var kind: String = _look_kind(state, id)
	if not kind.is_empty():
		state.active[kind] = id
		return state._done()
	var item: StoreItem = state.item_catalog.find(id)
	if item == null:
		return "The store has no item with the id %s." % id
	if not state.items.has(id):
		return "You do not own %s." % item.name
	return "%s does not change the look of the computer." % item.name


## The part of the price that the player gets back.
static func sell_share(state: GameState) -> float:
	return GameState.SELL_SHARE * (1.0 + state.buff("sell_share"))


## The change of the heat that the watts of the PCs add to the room, from the items, the
## equipment, and the areas together. -0.325 is 32.5 percent less.
static func heat_change(state: GameState, site_id: String = Site.GARAGE) -> float:
	var kind: SiteKind = SiteKind.of(site_id)
	if kind.has_racks():
		return kind.c_per_watt / RoomPower.C_PER_WATT * state.effect("heat") - 1.0
	return (1.0 + state.buff("room_heat")) * (1.0 - state._equipment.room_cut) * state.effect("heat") - 1.0


## The share that the equipment, or a rack, takes from the heat of the watts of each PC.
static func machine_cut(state: GameState, site_id: String = Site.GARAGE) -> float:
	var kind: SiteKind = SiteKind.of(site_id)
	return kind.rack_cut if kind.has_racks() else state._equipment.machine_cut


## What the garage is like with one more piece of equipment, and with the breaker as it is now:
## `hottest_c` of the PCs (the room, if there is no PC), `watts` of all, and `limit_w`. An empty
## id gives the garage of now.
static func equipment_preview(state: GameState, id: String) -> Dictionary:
	var present: Equipment = state._equipment
	var item: StoreItem = state.item_catalog.find(id)
	if item != null and not state.items.has(id):
		_set_equipment(state, Equipment.of(_owned(state) + ([item] as Array[StoreItem])))
	var room_c: float = state.temperature()
	var hottest: float = room_c
	for machine: Machine in state.machines_in(Site.GARAGE):
		hottest = maxf(hottest, machine.temperature(room_c))
	var result: Dictionary = {
		"hottest_c": hottest, "watts": state.power_watts(), "limit_w": state.power_limit(), "ports": state.ports(),
	}
	_set_equipment(state, present)
	return result


static func _update_buffs(state: GameState) -> void:
	var owned: Array[StoreItem] = _owned(state)
	for value: String in Buffs.VALUES:
		state._buffs[value] = Buffs.total(owned, value)
	for machine: Machine in state.machines:
		machine.idle_buff = state.buff("idle_watts")
	_set_equipment(state, Equipment.of(owned))


static func _owned(state: GameState) -> Array[StoreItem]:
	var owned: Array[StoreItem] = []
	for id: String in state.items:
		owned.append(state.item_catalog.find(id))
	return owned


static func _set_equipment(state: GameState, all: Equipment) -> void:
	state._equipment = all
	for machine: Machine in state.machines:
		_set_heat_cut(state, machine)


static func _set_heat_cut(state: GameState, machine: Machine) -> void:
	machine.heat_cut = machine_cut(state, machine.site_id)


## The kind of a look that the player can use, or an empty text.
static func _look_kind(state: GameState, id: String) -> String:
	for kind: String in ItemCatalog.STANDARD_LOOKS:
		if ItemCatalog.STANDARD_LOOKS[kind] == id:
			return kind
	var item: StoreItem = state.item_catalog.find(id)
	if item != null and state.items.has(id) and ItemCatalog.STANDARD_LOOKS.has(item.kind):
		return item.kind
	return ""
