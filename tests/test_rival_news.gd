extends TestCase
## Tests of the news about the acts of the rivals.

const NEWS: Dictionary = {
	"release": [{"source": "A paper", "headline": "{company} has {model}", "text": "It has {quality} points."}],
	"war": [{"source": "A paper", "headline": "{company} is cheap", "text": "Very."}],
}


func test_the_news_tells_what_a_company_did() -> void:
	var s: GameState = GameState.create(Catalog.new(), 1)
	s.hour = 30 * 24
	var news: NewsApp = NewsApp.new()
	news.rival_texts = NEWS
	news.entries = [{"id": "a", "from": "2020-01", "to": "", "source": "B", "headline": "Quickdraw does a thing", "text": "C"}]
	news.bind(s)
	equal(news.list.rows.size(), 10, "only the general news")
	s.rivals().news = [
		{"hour": 170, "kind": "release", "rival": "everdawn", "name": "Dawn 2", "quality": 33},
		{"hour": 180, "kind": "partner", "rival": "everdawn", "name": "Dawn 2", "quality": 33},
	]
	news.refresh()
	equal(news.list.rows.size(), 11, "a kind with no text does not show")
	var id: String = "release everdawn 170"
	equal(news.list.rows[news.list.index_of(id)].cells[0], "Everdawn has Dawn 2", "the headline")
	news.show_entry(id)
	equal(news.body_label.text, "It has 33 points.", "the text")
	var rival: Rival = s.rivals().find("quickdraw")
	rival.is_closed = true
	rival.closed_hour = 10 * 24
	news.bind(s)
	equal(news.list.rows.size(), 4, "a closed company announces nothing more")
	news.free()
