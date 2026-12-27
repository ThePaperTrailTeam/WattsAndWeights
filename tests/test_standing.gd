extends TestCase
## The fame and the trust of the company.


func test_a_new_company_is_not_famous() -> void:
	var s: GameState = _state()
	equal([s.standing().fame, s.standing().trust], [Standing.START_FAME, Standing.START_TRUST], "the start")
	s.standing().add_fame(s, 200.0, "A cat sat on the server.")
	s.standing().add_trust(s, -200.0, "The cat had the password.")
	equal([s.standing().fame, s.standing().trust], [100.0, 0.0], "the limits")
	equal([s.standing().reasons[0].amount, s.standing().reasons[1].amount], [90.0, -60.0], "the true change")
	s.standing().add_fame(s, 5.0, "One more cat.")
	equal(s.standing().reasons.size(), 2, "no change gives no reason")


func test_people_forget() -> void:
	var s: GameState = _state()
	s.standing().add_fame(s, 40.0, "News.")
	s.standing().add_trust(s, -40.0, "Bad news.")
	for i: int in 24:
		s.step_hour()
	near(s.standing().fame, 50.0 - 40.0 * Standing.FADE, 0.0001, "less famous")
	near(s.standing().trust, 20.0 + 40.0 * Standing.FADE, 0.0001, "a little more trust")


func test_users_talk() -> void:
	equal([Standing.resting_fame(0.0), Standing.resting_fame(Standing.TALK_USERS)], [Standing.START_FAME, Standing.START_FAME], "a small company")
	near(Standing.resting_fame(10.0 * Standing.TALK_USERS), Standing.START_FAME + Standing.TALK_FAME, 0.0001, "ten times as many")
	equal(Standing.resting_fame(1e12), Standing.MOST_TALK, "users alone are not enough for all")


func test_it_keeps_only_the_newest_reasons() -> void:
	var s: GameState = _state()
	for i: int in 30:
		s.standing().add_fame(s, 1.0, str(i))
	equal([s.standing().reasons.size(), s.standing().reasons[-1].text], [Standing.MAX_REASONS, "29"], "the newest")


func test_the_save_has_it() -> void:
	var s: GameState = _state()
	s.standing().add_trust(s, 12.5, "An honest page.")
	var d: Dictionary = _file(s)
	var loaded: GameState = GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)
	equal(loaded.standing().to_dict(), s.standing().to_dict(), "the same")
	d.erase("standing")
	loaded = GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)
	equal([loaded.standing().fame, loaded.standing().trust], [Standing.START_FAME, Standing.START_TRUST], "an old save")
	d["standing"] = {"fame": "big", "trust": NAN, "reasons": [3, {"hour": -1}]}
	loaded = GameState.from_dict(d, s.catalog, s.item_catalog, s.internet.plans)
	equal([loaded.standing().fame, loaded.standing().trust, loaded.standing().reasons.size()],
			[Standing.START_FAME, Standing.START_TRUST, 0], "a damaged save")


## The values of the save after a trip through the text of the file.
func _file(s: GameState) -> Dictionary:
	var store: SaveStore = SaveStore.new("")
	return store._decode(JSON.parse_string(JSON.stringify(store._encode(s.to_dict()))))


func _state() -> GameState:
	var parts: Catalog = Catalog.new()
	for type: String in PcBuild.SLOTS:
		parts.add(TestParts.make(type))
	var s: GameState = GameState.create(parts, 7, ItemCatalog.new(), TestLines.unlimited())
	var build: PcBuild = PcBuild.new()
	for id: String in TestParts.ids():
		build.place(s.catalog.find(id))
		s.inventory.append(id)
	equal(s.assemble(build, "PC"), "", "a PC")
	return s
