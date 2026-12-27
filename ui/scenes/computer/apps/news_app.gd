class_name NewsApp
extends ReaderApp
## The news about the other companies and the parts. `NewsFeed` selects the general ones, and `Rivals` has
## the ones about things that a company really did.

## The list shows no more than this number of news.
const MOST: int = 60

## All news of the game. `Main` reads them.
var entries: Array[Dictionary] = []
## The texts for what a company did, by the kind, and by the kind and the id of the company.
var rival_texts: Dictionary = {}

var _feed: NewsFeed
var _key: String = ""
## The news of the list, by the id of the row.
var _shown: Dictionary[String, Dictionary] = {}


func _init() -> void:
	super()
	app_id = "news"
	title = "News"
	list.columns = [
		OsList.Column.make("Headline", 150.0, 1.0), OsList.Column.make("Source", 140.0, 0.0),
		OsList.Column.make("Date", 104.0, 0.0),
	]


func bind(state: GameState) -> void:
	_state = state
	_feed = NewsFeed.new(entries, state.rng.seed)
	_key = ""
	_shown.clear()
	list.selected = ""
	refresh()


func refresh() -> void:
	var own: Array[Dictionary] = _state.rivals().news
	var key: String = "%d %d %d" % [_feed.until(_state.hour).size(), own.size(), 0 if own.is_empty() else own[-1]["hour"]]
	if key != _key:
		_key = key
		_show_list()


## With no topic, the newest news shows.
func open(_topic: String) -> void:
	refresh()
	if not list.rows.is_empty():
		list.select(list.rows[0].id)
		show_entry(list.selected)
	_focus_list()


func show_entry(id: String) -> void:
	var news: Dictionary = _shown[id]
	show_text(PartNames.in_text(news["headline"]), "%s, %s" % [news["source"], date_of(news["hour"])], PartNames.in_text(news["text"]))


## The id of a row never changes: a general news has its number from the first day on, and one about a company
## has its hour and the company.
func _show_list() -> void:
	var news: Array[Dictionary] = []
	var general: Array[Dictionary] = _feed.until(_state.hour)
	for index: int in range(maxi(general.size() - MOST, 0), general.size()):
		if not _is_too_late(general[index]):
			news.append(general[index].merged({"id": str(index)}))
	for one: Dictionary in _state.rivals().news:
		var text: Dictionary = _rival_text(one)
		if not text.is_empty():
			news.append(text)
	# An equal hour keeps the order of the ids, so the list is the same after a load.
	news.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["hour"] > b["hour"] if a["hour"] != b["hour"] else a["id"] > b["id"])
	var rows: Array[OsList.Row] = []
	var old: Dictionary = _shown.get(list.selected, {})
	_shown.clear()
	for one: Dictionary in news.slice(0, MOST):
		_shown[one["id"]] = one
		rows.append(OsList.Row.make(one["id"], PackedStringArray([PartNames.in_text(one["headline"]), one["source"], date_of(one["hour"])])))
	list.show_rows(rows)
	if not _shown.has(list.selected):
		list.selected = ""
	if not list.selected.is_empty() and not old.is_empty():
		return
	if rows.is_empty():
		show_text("", "", "")
	else:
		list.select(rows[0].id)
		show_entry(list.selected)


## A company that is closed announces nothing more.
func _is_too_late(news: Dictionary) -> bool:
	for rival: Rival in _state.rivals().list:
		if rival.is_closed and news["hour"] >= rival.closed_hour and (news["headline"] as String).contains(rival.company.name):
			return true
	return false


## The news about one thing that a company did, or an empty dictionary if there is no text for it.
func _rival_text(news: Dictionary) -> Dictionary:
	var kind: String = news["kind"]
	var rival: Rival = _state.rivals().find(news["rival"])
	var texts: Array = (rival_texts.get(kind, []) as Array) + (rival_texts.get("%s_%s" % [kind, news["rival"]], []) as Array)
	if rival == null or texts.is_empty():
		return {}
	var id: String = "%s %s %d" % [kind, news["rival"], news["hour"]]
	var text: Dictionary = texts[hash(id) % texts.size()]
	var fields: Dictionary = {"company": rival.company.name, "model": news["name"], "quality": news["quality"]}
	return {
		"id": id, "hour": news["hour"], "source": text["source"],
		"headline": (text["headline"] as String).format(fields), "text": (text["text"] as String).format(fields),
	}
