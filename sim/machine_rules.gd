class_name MachineRules
extends RefCounted
## The PCs: how they are made, changed, and sold, and the place where each one stands.


## Why these parts do not make a machine in this place, or an empty text. With no `site_id`, it is the
## place of `place_of`.
static func assemble_problem(state: GameState, build: PcBuild, site_id: String = "") -> String:
	var goal: String = place_of(build) if site_id.is_empty() else site_id
	if SiteKind.of(goal) == null:
		return state._no_site(goal)
	if goal != Site.GARAGE and not needs_rack(build):
		return "The PC needs a rack case for the %s." % SiteKind.of(goal).title
	if goal == Site.GARAGE and needs_rack(build):
		return "A rack case needs a rack."
	if goal != Site.HALL and needs_hall(build):
		return "A server case is too long for the racks of the %s." % SiteKind.of(goal).title
	var problem: String = full_garage_problem(state) if goal == Site.GARAGE else full_racks_problem(state, goal)
	return problem if not problem.is_empty() else _parts_problem(state, build, state.inventory)


## The place where a PC with these parts goes. The case decides it: a server case goes to the hall, and
## a rack case goes to the office.
static func place_of(build: PcBuild) -> String:
	if needs_hall(build):
		return Site.HALL
	return Site.OFFICE if needs_rack(build) else Site.GARAGE


## True for a PC in a rack case. It can stand in each place that has racks.
static func needs_rack(build: PcBuild) -> bool:
	return build.parts_in("case").any(func(part: Part) -> bool: return part.is_rack())


## True for a PC in a server case. Only the racks of the hall are deep enough for it.
static func needs_hall(build: PcBuild) -> bool:
	return build.parts_in("case").any(func(part: Part) -> bool: return part.is_server())


## Why no place of the company has space for one more PC, or an empty text.
static func full_problem(state: GameState) -> String:
	var garage: String = full_garage_problem(state)
	if garage.is_empty() or not state.has_office():
		return garage
	for site: Site in state.sites:
		if site.has_racks() and full_racks_problem(state, site.id).is_empty():
			return ""
	return "The garage and each rack are full."


## Why there is no place for one more machine in the garage, or an empty text.
static func full_garage_problem(state: GameState) -> String:
	if _count_in(state, Site.GARAGE) < GameState.MAX_MACHINES:
		return ""
	return "The garage is full. It has places for %d machines." % GameState.MAX_MACHINES


## Why the racks of this place have no space for one more machine, or an empty text.
static func full_racks_problem(state: GameState, site_id: String = Site.OFFICE) -> String:
	var site: Site = state.find_site(site_id)
	if site == null:
		return state._no_site(site_id)
	if free_place(state, site_id).x > 0:
		return ""
	var held: int = state.plan_book.waiting() if site_id == Site.HALL else 0
	return "Each rack is full. The %s has places for %d machines%s." % [site.kind.title, site.racks.size() * site.kind.rack_places,
			"" if held == 0 else ", and your order holds %d of them" % held]


## Why a PC cannot be made from these ids, or an empty text.
static func _parts_problem(state: GameState, build: PcBuild, ids: Array[String]) -> String:
	for issue: BuildIssue in build.issues():
		if issue.blocks:
			return issue.message
	var left: Array[String] = ids.duplicate()
	for part: Part in build.all_parts():
		if not left.has(part.id):
			if state.ordered_count(part.id) > 0:
				return ShopRules._way_text(state, part)
			return "You do not own enough of this part: %s." % part.name
		left.erase(part.id)
	return ""


## The machine gets its own copy of `build`. A PC in a rack case goes to the first free place in the
## racks. With no `site_id`, the PC goes to the place of `place_of`.
static func assemble(state: GameState, build: PcBuild, name: String, site_id: String = "") -> String:
	var clean_name: String = name.strip_edges()
	if clean_name.is_empty():
		return "Give the PC a name."
	var problem: String = assemble_problem(state, build, site_id)
	if not problem.is_empty():
		return problem
	var ids: Array[String] = []
	for part: Part in build.all_parts():
		ids.append(part.id)
	var own_build: PcBuild = _build_from(ids, state.catalog)
	if own_build == null:
		return "The parts do not fit together."
	for id: String in ids:
		state.inventory.erase(id)
	var machine: Machine = Machine.new()
	machine.id = state._take_id()
	machine.name = clean_name
	machine.build = own_build
	machine.site_id = place_of(own_build) if site_id.is_empty() else site_id
	if machine.site_id != Site.GARAGE:
		var place: Vector2i = free_place(state, machine.site_id)
		machine.rack = place.x
		machine.slot = place.y
	machine.is_on = state.has_power(machine)
	machine.idle_buff = state.buff("idle_watts")
	ItemRules._set_heat_cut(state, machine)
	state.machines.append(machine)
	return state._done()


## Why this machine cannot get these parts, or an empty text. The parts can come from the
## inventory and from the machine itself.
static func rebuild_problem(state: GameState, machine_id: int, build: PcBuild) -> String:
	var machine: Machine = state.find_machine(machine_id)
	if machine == null:
		return _no_machine(state, machine_id)
	if machine.job != Machine.Job.IDLE:
		return "%s is busy. You must stop it before you change it." % machine.name
	var is_in_rack: bool = machine.site_id != Site.GARAGE
	if needs_rack(build) != is_in_rack and not build.parts_in("case").is_empty():
		return "%s stands in a rack, so it needs a rack case." % machine.name if is_in_rack \
				else "%s stands on the shelf of the garage. A rack case needs a rack." % machine.name
	if needs_hall(build) and machine.site_id != Site.HALL:
		return "%s stands in the office. A server case is too long for its racks." % machine.name
	return _parts_problem(state, build, _parts_for(state, machine))


## Changes the parts and the name of a machine in one step. It keeps its id. The parts that
## it does not use any more go to the inventory. The machine gets its own copy of `build`.
static func rebuild(state: GameState, machine_id: int, build: PcBuild, name: String) -> String:
	var problem: String = rebuild_problem(state, machine_id, build)
	if not problem.is_empty():
		return problem
	var clean_name: String = name.strip_edges()
	if clean_name.is_empty():
		return "Give the PC a name."
	var ids: Array[String] = []
	for part: Part in build.all_parts():
		ids.append(part.id)
	var own_build: PcBuild = _build_from(ids, state.catalog)
	if own_build == null:
		return "The parts do not fit together."
	var machine: Machine = state.find_machine(machine_id)
	var left: Array[String] = _parts_for(state, machine)
	for id: String in ids:
		left.erase(id)
	state.inventory = left
	machine.name = clean_name
	machine.build = own_build
	machine.dead_part = ""
	machine.is_on = state.has_power(machine)
	return state._done()


## The ids of the free parts, and then the ids of the parts in this machine. A dead part is waste.
static func _parts_for(state: GameState, machine: Machine) -> Array[String]:
	var ids: Array[String] = state.inventory.duplicate()
	ids.append_array(_good_parts(state, machine))
	return ids


## The ids of the parts of this machine that work.
static func _good_parts(state: GameState, machine: Machine) -> Array[String]:
	var ids: Array[String] = []
	for part: Part in machine.build.all_parts():
		ids.append(part.id)
	ids.erase(machine.dead_part)
	return ids


## Why the player cannot put a new part of the same kind in the place of the dead one, or an empty text.
static func swap_problem(state: GameState, machine_id: int) -> String:
	var machine: Machine = state.find_machine(machine_id)
	if machine == null:
		return _no_machine(state, machine_id)
	if machine.dead_part.is_empty():
		return "%s has no dead part." % machine.name
	if state.inventory.has(machine.dead_part):
		return ""
	var part: Part = state.catalog.find(machine.dead_part)
	return ShopRules._way_text(state, part) if state.ordered_count(part.id) > 0 else "You have no spare %s." % part.name


## Puts a spare part in the place of the dead one. The PC goes on with the job that it had. For a
## part of another kind, the player uses `rebuild`.
static func swap_part(state: GameState, machine_id: int) -> String:
	var problem: String = swap_problem(state, machine_id)
	if not problem.is_empty():
		return problem
	_swap(state, state.find_machine(machine_id))
	return state._done()


static func _swap(state: GameState, machine: Machine) -> void:
	state.inventory.erase(machine.dead_part)
	machine.dead_part = ""
	machine.is_on = state.has_power(machine)


## The money for a machine with all of its parts. A dead part brings nothing.
static func machine_value(state: GameState, machine: Machine) -> float:
	var dead: Part = state.catalog.find(machine.dead_part)
	return (machine.build.price() - (0.0 if dead == null else dead.price)) * state.sell_share()


static func sell_machine(state: GameState, machine_id: int) -> String:
	var machine: Machine = state.find_machine(machine_id)
	if machine == null:
		return _no_machine(state, machine_id)
	if machine.job != Machine.Job.IDLE:
		return "%s is busy. You must stop it before you sell it." % machine.name
	state.machines.erase(machine)
	state._pay("sales", machine_value(state, machine))
	return state._done()


## Why this machine cannot come apart, or an empty text.
static func take_apart_problem(state: GameState, machine_id: int) -> String:
	var machine: Machine = state.find_machine(machine_id)
	if machine == null:
		return _no_machine(state, machine_id)
	if machine.job != Machine.Job.IDLE:
		return "%s is busy. You must stop it before you take it apart." % machine.name
	return ""


## Moves all parts of a machine back to the inventory. A dead part goes away.
static func take_apart(state: GameState, machine_id: int) -> String:
	var problem: String = take_apart_problem(state, machine_id)
	if not problem.is_empty():
		return problem
	var machine: Machine = state.find_machine(machine_id)
	state.machines.erase(machine)
	state.inventory.append_array(_good_parts(state, machine))
	return state._done()


## The first free place in the racks: the rack, then the slot, both from 1. (0, 0) if there is none.
static func free_place(state: GameState, site_id: String = Site.OFFICE) -> Vector2i:
	var site: Site = state.find_site(site_id)
	for rack: int in (0 if site == null else site.racks.size()):
		for slot: int in site.kind.rack_places:
			if state.machine_at(rack + 1, slot + 1, site_id) == null \
					and not (site_id == Site.HALL and state.plan_book.holds(rack + 1, slot + 1)):
				return Vector2i(rack + 1, slot + 1)
	return Vector2i.ZERO


static func _count_in(state: GameState, site_id: String) -> int:
	var count: int = 0
	for machine: Machine in state.machines:
		count += int(machine.site_id == site_id)
	return count


static func _no_machine(state: GameState, machine_id: int) -> String:
	return "There is no machine with the number %d." % machine_id


## A build of parts from the catalog. Null if a part is unknown or does not fit.
static func _build_from(ids: Array[String], parts: Catalog) -> PcBuild:
	var build: PcBuild = PcBuild.new()
	for id: String in ids:
		var part: Part = parts.find(id)
		if part == null or build.place(part) != null:
			return null
	# A second part in a slot that holds one part replaces the first one.
	return build if build.all_parts().size() == ids.size() else null
