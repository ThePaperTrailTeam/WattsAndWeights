class_name BalanceReport
extends RefCounted
## Makes the tables of many games. Each number has the games that it comes from.

## A line, a card, or an item that this share of the games needs is always the answer.
const ALWAYS: float = 0.95

## The `log` of each `StylePlayer`.
var games: Array[Dictionary] = []
var parts: Catalog
var lines: LineCatalog
var shop: ItemCatalog
var days: int = 0
var styles: Array[String] = []

var _text: PackedStringArray = PackedStringArray()


static func of(logs: Array[Dictionary], catalog: Catalog, plans: LineCatalog,
		items: ItemCatalog) -> BalanceReport:
	var report: BalanceReport = BalanceReport.new()
	report.games = logs
	report.parts = catalog
	report.lines = plans
	report.shop = items
	for game: Dictionary in logs:
		report.days = maxi(report.days, int(game["days"]))
		if not report.styles.has(game["style"]):
			report.styles.append(game["style"])
	return report


## The median, or -1 with no value. With an even number, it is the lower one of the middle two.
static func median(values: Array[float]) -> float:
	if values.is_empty():
		return -1.0
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	return sorted[(sorted.size() - 1) / 2]


func of_style(style: String) -> Array[Dictionary]:
	return games.filter(func(game: Dictionary) -> bool: return game["style"] == style)


## The values of one key, from the games in which it is not below zero.
static func values(list: Array[Dictionary], key: String) -> Array[float]:
	var found: Array[float] = []
	for game: Dictionary in list:
		if float(game[key]) >= 0.0:
			found.append(float(game[key]))
	return found


## The values of `game[key][name]`, from the games that have it.
static func inner(list: Array[Dictionary], key: String, name: String) -> Array[float]:
	var found: Array[float] = []
	for game: Dictionary in list:
		if (game[key] as Dictionary).has(name):
			found.append(float(game[key][name]))
	return found


static func total(list: Array[float]) -> float:
	return list.reduce(func(sum: float, value: float) -> float: return sum + value, 0.0)


func text() -> String:
	_text.clear()
	_line("# Balance: %d games of %d days" % [games.size(), days])
	_line("")
	_line("Games of each style: %s. Parts in the shop files: %d." % [
		", ".join(PackedStringArray(styles.map(func(style: String) -> String:
			return "%s %d" % [style, of_style(style).size()]))), _part_count()])
	_line("A cell such as `12/40, 63 (50 to 90)` says: 12 of 40 games, median 63, from 50 to 90.")
	_goals()
	_pace()
	_money()
	_lines()
	_equipment()
	_models()
	_repairs()
	_cards()
	_other_parts()
	_problems()
	return "\n".join(_text) + "\n"


func _line(new_text: String) -> void:
	_text.append(new_text)


func _head(title: String, columns: Array[String]) -> void:
	_line("")
	_line("## " + title)
	_line("")
	_line("| " + " | ".join(PackedStringArray(columns)) + " |")
	_line("|" + "---|".repeat(columns.size()))


func _row(cells: Array[String]) -> void:
	_line("| " + " | ".join(PackedStringArray(cells)) + " |")


## Such as "12/40, 63 (50 to 90)".
static func spread(found: Array[float], of_games: int) -> String:
	if found.is_empty():
		return "0/%d" % of_games
	return "%d/%d, %.0f (%.0f to %.0f)" % [found.size(), of_games, median(found), found.min(), found.max()]


func _by_style(first: String, cell: Callable) -> void:
	var cells: Array[String] = [first]
	for style: String in styles:
		cells.append(cell.call(of_style(style)))
	_row(cells)


func _style_head(title: String, first: String) -> void:
	_head(title, ([first] as Array[String]) + styles)


func _goals() -> void:
	_style_head("Day of each goal", "Goal")
	for goal: String in Goals.LIST:
		_by_style(goal, func(list: Array[Dictionary]) -> String:
			return spread(inner(list, "goals", goal), list.size()))


func _pace() -> void:
	_style_head("Pace, in days of one game", "Value")
	for entry: Array in [
			["The first PC, day", "first_pc"],
			["Cash for a second PC, day", "second_pc"],
			["Days with nothing useful to buy", "nothing"],
			["Longest row of such days", "longest_nothing"],
			["Longest row before the garage is full", "longest_early"],
			["Days of saving for a useful thing", "waiting"],
			["Days with less than $50", "no_cash"],
			["Days in debt", "debt"],
			["Days with no cash for the parts of a repair", "stuck"],
			["Dead end, day", "dead_end"]]:
		_by_style(entry[0], func(list: Array[Dictionary]) -> String:
			return spread(values(list, entry[1]), list.size()))
	_line("")
	_line("A thing is useful if it pays for itself in %d days at the best price of the model. The parts for a better run also count. The style decides which income counts, so a player with repairs only has nothing useful to buy." \
			% StylePlayer.USEFUL_DAYS)


func _money() -> void:
	_style_head("Dollars", "Value")
	for day: int in StylePlayer.MONEY_DAYS:
		if games.any(func(game: Dictionary) -> bool: return (game["profit"] as Dictionary).has(str(day))):
			_by_style("Profit each day, day %d" % day, func(list: Array[Dictionary]) -> String:
				return spread(inner(list, "profit", str(day)), list.size()))
			_by_style("Cash, day %d" % day, func(list: Array[Dictionary]) -> String:
				return spread(inner(list, "cash", str(day)), list.size()))
	for entry: Array in [["users", "income"], ["rent", "rent"]]:
		_by_style("Last %d days: %s" % [StylePlayer.LAST_DAYS, entry[0]], func(list: Array[Dictionary]) -> String:
			return spread(inner(list, "last_money", entry[1]), list.size()))
	for kind: String in Ledger.KINDS:
		_by_style("Mean of the game: %s" % kind, func(list: Array[Dictionary]) -> String:
			return "%.0f" % (total(inner(list, "money", kind)) / list.size()))


func _lines() -> void:
	_style_head("Internet: games that order it, and the first day", "Line")
	for plan: LinePlan in lines.all():
		_by_style(plan.name, func(list: Array[Dictionary]) -> String:
			return spread(inner(list, "lines", plan.id), list.size()))
	_by_style(lines.second().name + " (second)", func(list: Array[Dictionary]) -> String:
		return spread(values(list, "second_line"), list.size()))
	_by_style("Network switch", func(list: Array[Dictionary]) -> String:
		return spread(inner(list, "items", StylePlayer.SWITCH), list.size()))
	_by_style("Most PCs that serve", func(list: Array[Dictionary]) -> String:
		return spread(values(list, "most_serving"), list.size()))
	_style_head("Internet: share of the days with a model on which it is the best", "Line")
	for plan: LinePlan in lines.all():
		_by_style(plan.name, func(list: Array[Dictionary]) -> String:
			return _share(total(inner(list, "best_line_days", plan.id)), _model_days(list)))
	_by_style("The second line pays", func(list: Array[Dictionary]) -> String:
		return _share(total(values(list, "second_line_best_days")), _model_days(list)))
	_by_style("The switch pays", func(list: Array[Dictionary]) -> String:
		return _share(total(values(list, "switch_best_days")), _model_days(list)))
	for limit: String in ["demand", "pcs", "line"]:
		_by_style("The limit of the users is: " + limit, func(list: Array[Dictionary]) -> String:
			return _share(total(inner(list, "limit_days", limit)), _model_days(list)))


static func _model_days(list: Array[Dictionary]) -> float:
	var sum: float = 0.0
	for game: Dictionary in list:
		for limit: String in game["limit_days"]:
			sum += game["limit_days"][limit]
	return sum


static func _share(part: float, all: float) -> String:
	return "no day" if all == 0.0 else "%.0f%% of %.0f" % [100.0 * part / all, all]


func _equipment() -> void:
	_style_head("Equipment: games that buy it, and the day", "Item")
	for item: StoreItem in shop.all():
		if item.kind == "garage":
			_by_style(item.name, func(list: Array[Dictionary]) -> String:
				return spread(inner(list, "items", item.id), list.size()))


func _models() -> void:
	_style_head("Models", "Value")
	_by_style("Models in one game", func(list: Array[Dictionary]) -> String:
		var found: Array[float] = []
		for game: Dictionary in list:
			found.append((game["models"] as Array).size())
		return spread(found, list.size()))
	_by_style("PCs that change for a run", func(list: Array[Dictionary]) -> String:
		return spread(values(list, "grown"), list.size()))
	for field: String in ["quality", "tokens"]:
		_by_style("Best %s" % field, func(list: Array[Dictionary]) -> String:
			var found: Array[float] = []
			for game: Dictionary in list:
				if not (game["models"] as Array).is_empty():
					found.append((game["models"] as Array).map(
							func(model: Dictionary) -> float: return model[field]).max())
			return spread(found, list.size()))


func _repairs() -> void:
	_head("Repairs of all games", ["Repair", "Done", "Mean profit", "Given back as a loss"])
	var ids: Dictionary[String, bool] = {}
	for game: Dictionary in games:
		for id: String in game["repairs"]:
			ids[id] = true
	var sorted: Array[String] = ids.keys()
	sorted.sort()
	for id: String in sorted:
		var done: float = 0.0
		var profit: float = 0.0
		var bad: float = 0.0
		for game: Dictionary in games:
			var note: Dictionary = (game["repairs"] as Dictionary).get(id, {})
			done += note.get("done", 0)
			profit += note.get("profit", 0.0)
			bad += note.get("bad", 0)
		_row([id, "%.0f" % done, "$%.0f" % (profit / maxf(done, 1.0)), "%.0f" % bad])


func _part_count() -> int:
	return PcBuild.SLOTS.reduce(func(sum: int, type: String) -> int:
		return sum + parts.of_type(type).size(), 0)


## The games that buy this part, and the number of pieces.
func _bought(id: String) -> Vector2i:
	var found: Array[float] = inner(games, "parts", id)
	return Vector2i(found.size(), roundi(total(found)))


func _cards() -> void:
	var use: PartUse = PartUse.of(parts, days)
	_head("Best PC for the rent, for each dollar", ["From", "Cards", "Days to pay back"])
	var last: String = ""
	for change: Dictionary in use.changes:
		var row: String = "%d x %s" % [change["cards"], parts.find(change["id"]).name]
		if row != last:
			_row([change["date"], row, "%.0f" % change["days"]])
		last = row
	_head("Graphics cards that a game of %d days sees" % days, [
		"Card", "Price", "Days on sale", "Days that no card beats it", "Days best for the rent",
		"Days best for users", "Fewest days to pay back", "Games that buy it", "Pieces"])
	for card: Part in parts.of_type("gpu"):
		if not use.days_on_sale.has(card.id):
			continue
		var bought: Vector2i = _bought(card.id)
		_row([card.name, "$%.0f" % card.price, str(use.days_on_sale[card.id]),
			str(use.days_unbeaten.get(card.id, 0)), str(use.days_best_rent.get(card.id, 0)),
			str(use.days_best_users.get(card.id, 0)),
			"%.0f" % use.payback[card.id] if use.payback.has(card.id) else "never",
			"%d/%d" % [bought.x, games.size()], str(bought.y)])


## `PartUse` tells which PCs count.
func _other_parts() -> void:
	var use: PartUse = PartUse.of(parts, days)
	_head("Other parts: days in a good PC", ["Part", "Type", "Price", "Days", "Games that buy it", "Pieces"])
	var never: Dictionary[String, PackedStringArray] = {}
	var later: int = 0
	for type: String in PcBuild.SLOTS:
		if type == "gpu":
			continue
		for part: Part in parts.of_type(type):
			var bought: Vector2i = _bought(part.id)
			if not part.is_on_sale(GameState._iso_date((days - 1) * 24)):
				later += 1
			elif use.days_used.has(part.id):
				_row([part.name, type, "$%.0f" % part.price, str(use.days_used[part.id]),
					"%d/%d" % [bought.x, games.size()], str(bought.y)])
			else:
				if not never.has(type):
					never[type] = PackedStringArray()
				never[type].append("%s ($%.0f, %d games)" % [part.name, part.price, bought.x])
	_line("")
	_line("Not one day in a good PC (the games are those in which a new player takes it by chance):")
	_line("")
	for type: String in never:
		_line("- %s: %d. %s." % [type, never[type].size(), ", ".join(never[type])])
	_line("- %d parts come after the last day of the game." % later)


func _problems() -> void:
	_line("")
	_line("## Problems of the strategies")
	_line("")
	var count: int = 0
	for game: Dictionary in games:
		for problem: String in game["problems"]:
			count += 1
			if count <= 20:
				_line("- %s, seed %d: %s" % [game["style"], game["seed"], problem])
	_line("%d refused commands in %d games. The breaker or a supply tripped %.0f times." % [
		count, games.size(), total(values(games, "trips"))])
