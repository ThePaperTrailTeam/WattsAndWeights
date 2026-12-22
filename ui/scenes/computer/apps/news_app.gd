class_name NewsApp
extends ReaderApp
## The news about the other companies and the parts. `NewsFeed` selects them.

## The list shows no more than this number of news.
const MOST: int = 60

## All news of the game. `Main` reads them.
var entries: Array[Dictionary] = []

var _feed: NewsFeed
var _count: int = -1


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
	_count = -1
	list.selected = ""
	refresh()


func refresh() -> void:
	if _feed.until(_state.hour).size() != _count:
		_show_list()


## With no topic, the newest news shows.
func open(_topic: String) -> void:
	refresh()
	if not list.rows.is_empty():
		list.select(list.rows[0].id)
		show_entry(list.selected)
	_focus_list()


func show_entry(id: String) -> void:
	var news: Dictionary = _feed.until(_state.hour)[id.to_int()]
	show_text(news["headline"], "%s, %s" % [news["source"], date_of(news["hour"])], news["text"])


## The id of a row is the number of the news from the first day on, so it never changes.
func _show_list() -> void:
	var news: Array[Dictionary] = _feed.until(_state.hour)
	_count = news.size()
	var rows: Array[OsList.Row] = []
	for index: int in range(_count - 1, maxi(_count - MOST, 0) - 1, -1):
		rows.append(OsList.Row.make(str(index), PackedStringArray([
			news[index]["headline"], news[index]["source"], date_of(news[index]["hour"])])))
	list.show_rows(rows)
	if list.selected.is_empty():
		if rows.is_empty():
			show_text("", "", "")
		else:
			list.select(rows[0].id)
			show_entry(list.selected)
