extends SceneTree
## Optional source-based regional slice, source/route integrity, event choices,
## hostile JSON rejection, pending checkpoints, UI and legacy v5 isolation.
## Run: godot --headless --path . --script res://tests/test_historical.gd

const TEST_SAVE := "user://tests/marmara_historical_test.json"
const GAME_SCENE = preload("res://scenes/world_map/game_screen.tscn")
const MENU_SCENE = preload("res://scenes/main_menu/main_menu.tscn")
const MAIN_SCENE = preload("res://scenes/main.tscn")
var failures: int = 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    _test_scenario_and_atlas()
    _test_decisions_and_saves()
    await _test_screen_and_map()
    await _test_main_flow()
    print("GRAND DOMINION HISTORICAL FOUNDATION: ", "PASS" if failures == 0 else "%d FAILED" % failures)
    quit(0 if failures == 0 else 1)


func _load(country_id: String = "ottomans") -> WorldState:
    var state := WorldState.new()
    if not state.load_campaign(ScenarioCatalog.path_for(ScenarioCatalog.MARMARA_ID)):
        _check(false, "source-based scenario opens")
        return null
    _check(state.choose_country(country_id), "source-based country selection: " + country_id)
    return state


func _test_scenario_and_atlas() -> void:
    var old := WorldState.new()
    _check(old.load_campaign(), "original campaign still opens by default")
    _check(old.scenario["id"] == ScenarioCatalog.DEFAULT_ID, "default scenario ID unchanged")
    _check(old.countries.size() == 23 and old.provinces.size() == 50, "legacy 23/50 identities untouched")
    _check(
        SaveManager.slot_path(ScenarioCatalog.DEFAULT_ID) == SaveManager.SLOT_PATH,
        "legacy v5 continue slot is unchanged"
    )
    _check(
        SaveManager.slot_path(ScenarioCatalog.MARMARA_ID) != SaveManager.SLOT_PATH, "new campaign uses a separate slot"
    )
    _check(
        ScenarioCatalog.path_for("../../other") == "" and SaveManager.slot_path("other") == "",
        "unrecognized scenario paths cannot be loaded or saved"
    )
    var state: WorldState = _load()
    if state == null:
        return
    _check(
        state.atlas["schema_version"] == 2 and state.scenario["schema_version"] == 2,
        "independent atlas/scenario v2 pair"
    )
    _check(
        state.countries.size() == 2 and state.provinces.size() == 11 and state.cities.cities.size() == 22,
        "11 traced reference cells and 22 illustrative settlements"
    )
    _check(state.year == 1444 and state.month == 11 and state.day == 11, "independent start date is read from scenario")
    _check(
        (
            state.countries["ottomans"]["capital"] == "edirne_ot"
            and state.countries["byzantium"]["capital"] == "istanbul_byz"
        ),
        "scenario capitals refer to owned cells"
    )
    _check(
        state.armies.size() == 2 and state.strategy.relation("ottomans", "byzantium") == -15,
        "scenario army and diplomatic seeds are loaded"
    )
    var atlas: Dictionary = state.atlas
    _check(
        (
            atlas["sources"]["cliopatria"]["license"] == "CC BY 4.0"
            and atlas["sources"]["cliopatria"]["license_url"].contains("creativecommons.org")
        ),
        "derived geometry carries credit and license"
    )
    _check(
        (
            atlas["world_extent"].size() == 4
            and int(atlas["world_extent"][0]) == -180
            and int(atlas["world_extent"][2]) == 180
            and atlas["continents"].size() == 2
            and atlas["continents"].has("europe")
            and atlas["continents"].has("asia")
            and atlas["geo_extent"].size() == 4
        ),
        "global coordinate metadata and regional bounds are distinct"
    )
    _check(
        atlas["sea_zones"].size() == 5 and atlas["sea_links"].size() == 3,
        "physical sea zones and non-navigable sea graph are separate"
    )
    _check(
        atlas["land_edges"].size() == 10 and atlas["frontiers"].size() == 10,
        "land and shared-border geometry are derived from source intersections"
    )
    var valid: bool = true
    var edge_keys: Dictionary = {}
    for edge in atlas["land_edges"]:
        var a: String = edge["a"]
        var b: String = edge["b"]
        edge_keys[WarDirector.pair_key(a, b)] = true
        valid = valid and float(edge["shared_length_degrees"]) >= 0.005
        valid = valid and state.route_type(a, b) == "land" and state.route_type(b, a) == "land"
        valid = valid and state.neighbors_of(a).has(b) and state.neighbors_of(b).has(a)
        valid = valid and state.atlas_by_id[a]["continent"] == state.atlas_by_id[b]["continent"]
    for pair in state.scenario["land_routes"]:
        valid = valid and edge_keys.has(WarDirector.pair_key(pair[0], pair[1]))
    for link in atlas["sea_links"]:
        valid = valid and not link["navigable"]
        valid = valid and state.route_type(link["a"], link["b"]) == ""
        valid = valid and not edge_keys.has(WarDirector.pair_key(link["a"], link["b"]))
    _check(valid, "symmetric geometric land graph; no sea or cross-continent shortcut")
    _check(
        (
            state.route_type("istanbul_byz", "istanbul_as_ot") == ""
            and state.route_type("canakkale_eu_ot", "canakkale_as_ot") == ""
        ),
        "Bosporus and Dardanelles are not automatically land army routes"
    )
    _check(state.neighbors_of("canakkale_as_ot").is_empty(), "clipped isolated cells are not given invented edges")
    for entry in atlas["provinces"]:
        var source: Dictionary = entry["source"]
        var period: Array = source["period"]
        var anchor := Vector2(entry["anchor"][0], entry["anchor"][1])
        var found: bool = false
        for raw in entry["parts"]:
            var polygon := PackedVector2Array()
            for point in raw:
                polygon.append(Vector2(point[0], point[1]))
            found = found or Geometry2D.is_point_in_polygon(anchor, polygon)
        valid = valid and found and entry["overview_parts"].size() > 0
        valid = valid and int(period[0]) <= 1444 and int(period[1]) >= 1444
        valid = (
            valid and state.provinces[entry["id"]]["administrative_status"] == "modern_reference_cell_not_1444_province"
        )
        valid = valid and source["confidence"].contains("NOT a 1444")
    _check(valid, "all anchors, zoom LOD and dated uncertainty source metadata are valid")
    var forged: Dictionary = state.atlas_by_id["istanbul_byz"].duplicate(true)
    forged["source"]["period"] = [1400, 1410]
    _check(
        not ScenarioValidator.valid_source_cell(state, forged, state.provinces["istanbul_byz"]),
        "period polygon that does not cover scenario year is rejected"
    )
    _check(
        not ScenarioValidator.valid_start_date({"start_date": {"year": 1444, "month": 2, "day": 30}}),
        "invalid historical start calendar is rejected"
    )
    _check(
        (
            state.provinces["istanbul_byz"]["owner"] == "byzantium"
            and state.provinces["istanbul_as_ot"]["owner"] == "ottomans"
        ),
        "dated political extent is used, not a uniform modern Istanbul ownership"
    )


func _test_decisions_and_saves() -> void:
    var state: WorldState = _load()
    if state == null:
        return
    var offered: Array[String] = []
    state.events.offered.connect(func(id: String) -> void: offered.append(id))
    var initial_treasury: float = float(state.countries["ottomans"]["treasury"])
    var initial_production: int = int(state.provinces["tekirdag_ot"]["production"])
    var initial_stability: float = float(state.countries["ottomans"]["stability"])
    state.advance_days(2)
    _check(
        state.date_text() == "13 Kasım 1444" and state.events.pending_id == "strait_supply_example",
        "dated conditions offer the player's synthetic decision"
    )
    state.advance_days(3)
    _check(
        offered.size() == 1 and state.events.seen.size() == 1,
        "pending choice cannot be offered twice during time advance"
    )
    _check(not state.events.choose(state, "unknown"), "unknown option rejected without consuming event")
    _check(SaveManager.save_campaign(state, TEST_SAVE), "pending choice can be checkpointed")
    var text: String = FileAccess.get_file_as_string(TEST_SAVE)
    _check(
        not text.contains('"parts"') and not text.contains('"sea_zones"'),
        "static geographic data is not serialized into a save"
    )
    var restored: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(restored != null, "new scenario save resolves through registry")
    if restored == null:
        return
    _check(
        restored.events.pending_id == "strait_supply_example" and restored.events.seen.size() == 1,
        "unresolved decision survives a v5 checkpoint"
    )
    var malicious: Dictionary = restored.to_save_data()
    malicious["event_state"]["pending"] = "arbitrary_command"
    _check(
        not restored.apply_save_data(malicious) and restored.events.pending_id == "strait_supply_example",
        "unknown pending event rejected before any mutation"
    )
    malicious = restored.to_save_data()
    malicious["provinces"]["tekirdag_ot"]["production"] = -100
    _check(
        (
            not restored.apply_save_data(malicious)
            and int(restored.provinces["tekirdag_ot"]["production"]) == initial_production
        ),
        "invalid economic state rejected atomically"
    )
    malicious = restored.to_save_data()
    malicious["scenario_id"] = "unknown/path"
    _check(not restored.apply_save_data(malicious), "save cannot inject an unregistered scenario")
    var decoder := JSON.new()
    _check(decoder.parse("{bad event syntax") != OK, "malformed JSON text cannot be loaded as an event catalog")
    var invalid_events: Dictionary = WorldState._read_json("res://data/events/marmara_1444.json")
    invalid_events["events"][0]["options"][0]["effects"][0]["type"] = "execute_script"
    var director := EventDirector.new()
    _check(not director.load_catalog(restored, invalid_events), "unallowlisted JSON action is rejected")
    invalid_events = WorldState._read_json("res://data/events/marmara_1444.json")
    invalid_events["events"][0]["conditions"][0]["country"] = ["ottomans"]
    _check(not director.load_catalog(restored, invalid_events), "malformed condition type is rejected")
    invalid_events = WorldState._read_json("res://data/events/marmara_1444.json")
    invalid_events["events"][0]["date"]["day"] = 99
    _check(not director.load_catalog(restored, invalid_events), "bad dates cannot trigger")
    _check(restored.events.choose(restored, "fund"), "player option applies economy/state effects")
    _check(
        (
            float(restored.countries["ottomans"]["treasury"]) == initial_treasury - 20
            and int(restored.provinces["tekirdag_ot"]["production"]) == initial_production + 2
            and float(restored.countries["ottomans"]["stability"]) == initial_stability + 1
        ),
        "treasury, provincial production and stability change together"
    )
    _check(restored.events.pending_id == "" and restored.events.seen.size() == 1, "chosen event cannot repeat")
    _check(SaveManager.save_campaign(restored, TEST_SAVE), "resolved decision can be checkpointed")
    var economic: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(
        (
            economic != null
            and economic.events.pending_id == ""
            and int(economic.provinces["tekirdag_ot"]["production"]) == initial_production + 2
        ),
        "event production delta round-trips without saving the atlas"
    )

    var byzantine: WorldState = _load("byzantium")
    if byzantine == null:
        return
    byzantine.advance_days(9)
    _check(
        (
            byzantine.events.pending_id == "thracian_treaty_example"
            and byzantine.provinces["istanbul_eu_ot"]["owner"] == "ottomans"
        ),
        "alternative transfer is offered only to its eligible player"
    )
    var foreign_treasury: float = float(byzantine.countries["byzantium"]["treasury"])
    byzantine._create_army("ottomans", "istanbul_eu_ot", 1200)
    _check(
        (
            not byzantine.events.choose(byzantine, "offer")
            and float(byzantine.countries["byzantium"]["treasury"]) == foreign_treasury
            and byzantine.provinces["istanbul_eu_ot"]["owner"] == "ottomans"
            and byzantine.events.pending_id == "thracian_treaty_example"
        ),
        "a stationed army blocks transfer with no partial treasury loss"
    )
    _check(byzantine.events.choose(byzantine, "decline"), "safe decline resolves blocked choice")
    var peaceful: WorldState = _load("byzantium")
    if peaceful == null:
        return
    peaceful.advance_days(9)
    _check(peaceful.events.choose(peaceful, "offer"), "peaceful fictional territorial option succeeds")
    _check(
        (
            peaceful.provinces["istanbul_eu_ot"]["owner"] == "byzantium"
            and float(peaceful.countries["byzantium"]["treasury"]) == foreign_treasury - 10
            and peaceful.strategy.relation("ottomans", "byzantium") == -25
        ),
        "player choice changes province ownership, state economy and diplomacy"
    )
    _check(SaveManager.save_campaign(peaceful, TEST_SAVE), "new territorial state checkpoint")
    var after: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(
        (
            after != null
            and after.provinces["istanbul_eu_ot"]["owner"] == "byzantium"
            and after.strategy.relation("ottomans", "byzantium") == -25
        ),
        "territorial and relationship effects round-trip"
    )
    _remove_test_save()


func _test_screen_and_map() -> void:
    var state: WorldState = _load()
    if state == null:
        return
    root.content_scale_size = Vector2i(1280, 720)
    var menu: MainMenu = MENU_SCENE.instantiate() as MainMenu
    menu.configure(state)
    root.add_child(menu)
    await process_frame
    _check(
        menu._scenario_option.item_count == 3 and menu._scenario_option.selected == 1,
        "menu preserves the optional Boğazlar selection alongside the new pilot"
    )
    _check(
        menu._country_option.item_count == 2 and menu._country_info.text.contains("Başkent"),
        "country card displays new scenario data without a decorative button"
    )
    _check(
        menu.get_global_rect().encloses(menu._scenario_option.get_global_rect()),
        "1280x720 scenario selector remains fully on screen"
    )
    var choice_ids: Array[String] = []
    menu.scenario_requested.connect(func(id: String) -> void: choice_ids.append(id))
    menu._scenario_option.item_selected.emit(0)
    _check(choice_ids == [ScenarioCatalog.DEFAULT_ID], "scenario selector emits a real change request")
    menu.queue_free()
    await process_frame
    var screen: GameScreen = GAME_SCENE.instantiate() as GameScreen
    screen.configure(state)
    root.add_child(screen)
    await process_frame
    await process_frame
    var map: MapCanvas = screen._map
    _check_source_frame(screen, "1280x720")
    _check(
        map._on_physical_land(Vector2(200, 100)) and not map._on_physical_land(Vector2(100, 400)),
        "unassigned source land is labelled without mistaking open water for blank land"
    )
    _check(
        map._shapes.size() == 11 and map._sea_zones.size() == 5 and not map._shape_buckets.is_empty(),
        "one CanvasItem prepares sea, LOD and spatial selection"
    )
    var hit_valid: bool = true
    for entry in state.atlas["provinces"]:
        hit_valid = (
            hit_valid
            and map.province_at(map.world_to_screen(Vector2(entry["anchor"][0], entry["anchor"][1]))) == entry["id"]
        )
    _check(hit_valid, "R-tree-free bucket selection reaches every mapped reference cell")
    var missing_city := Vector2((28.9784 - 25.0) * 200.0, (42.5 - 41.0082) * 200.0)
    _check(
        map.province_at(map.world_to_screen(missing_city)) == "",
        "modern Istanbul city point outside source coverage remains unassigned"
    )
    var border: Dictionary = {}
    for frontier in map._frontiers:
        if WarDirector.pair_key(frontier["a"], frontier["b"]) == WarDirector.pair_key("istanbul_eu_ot", "istanbul_byz"):
            border = frontier
    _check(
        not border.is_empty() and map._is_country_frontier(border), "initial historical-polity frontier is drawn live"
    )
    state.choose_country("byzantium")
    state.advance_days(9)
    _check(
        screen._event_overlay.visible and screen.speed == 0 and screen._event_overlay.options.get_child_count() == 2,
        "dated event pauses play and presents two real choices"
    )
    await process_frame
    var event_card: Control = screen._event_overlay.get_child(1)
    _check(
        screen._event_overlay.get_global_rect().encloses(event_card.get_global_rect()),
        "1280x720 choice card remains inside the screen"
    )
    var offer_button: Button = screen._event_overlay.options.get_child(0) as Button
    _check(event_card.get_global_rect().encloses(offer_button.get_global_rect()), "action choice is inside its modal")
    offer_button.pressed.emit()
    _check(
        not screen._event_overlay.visible and not map._is_country_frontier(border),
        "live country frontier updates after an event rather than freezing at scenario start"
    )
    _check(
        (
            screen._province_card.source_note.visible
            and screen._province_card.source_note.tooltip_text.contains("1444 idari sınırı değildir")
        ),
        "province inspector exposes exact source/period and uncertainty"
    )
    screen.queue_free()
    await process_frame
    root.content_scale_size = Vector2i(1366, 768)
    var resumed: WorldState = _load("byzantium")
    if resumed == null:
        return
    var wide: GameScreen = GAME_SCENE.instantiate() as GameScreen
    wide.configure(resumed)
    root.add_child(wide)
    await process_frame
    await process_frame
    _check_source_frame(wide, "1366x768")
    _check(
        wide._map.size.x >= 1300 and wide._status_label != null,
        "1366x768 source campaign creates the responsive game screen"
    )
    wide._context_dock.select("cities")
    await process_frame
    _check(
        wide.get_global_rect().encloses(wide._city_panel.get_global_rect()),
        "1366x768 representative settlement detail stays on screen"
    )
    resumed.advance_days(9)
    await process_frame
    _check(
        wide._event_overlay.get_global_rect().encloses(wide._event_overlay.get_child(1).get_global_rect()),
        "1366x768 synthetic decision stays on screen"
    )
    wide.queue_free()
    await process_frame


func _check_source_frame(screen: GameScreen, resolution: String) -> void:
    var map: MapCanvas = screen._map
    var ottoman_capital: Vector2 = map.world_to_screen(map._shapes_by_id["edirne_ot"]["anchor"])
    var byzantine_capital: Vector2 = map.world_to_screen(map._shapes_by_id["istanbul_byz"]["anchor"])
    var byzantine_east: float = float(screen.world.atlas_by_id["istanbul_byz"]["bbox"][1][0])
    var inspector_left: float = screen._province_card.get_global_rect().position.x
    _check(
        (
            ottoman_capital.x > 30
            and byzantine_capital.x > ottoman_capital.x
            and map.world_to_screen(Vector2(byzantine_east, 0)).x < inspector_left - 10
            and ottoman_capital.y > 80
            and byzantine_capital.y > 80
            and byzantine_capital.y < map.size.y - 70
        ),
        resolution + " opening frames Edirne and Byzantine coverage outside the inspector/bars"
    )


func _test_main_flow() -> void:
    # Exercise the real menu signal, scenario switch, play button and return
    # through the entry scene without writing into either user's save slot.
    root.content_scale_size = Vector2i(1280, 720)
    var main: Control = MAIN_SCENE.instantiate()
    root.add_child(main)
    await process_frame
    var menu: MainMenu = main.get("active_screen") as MainMenu
    _check(
        menu != null and menu.preview_state.scenario["id"] == ScenarioCatalog.DEFAULT_ID,
        "entry scene still opens the original 1444 campaign"
    )
    if menu == null:
        return
    menu._scenario_option.item_selected.emit(1)
    await process_frame
    var source_menu: MainMenu = main.get("active_screen") as MainMenu
    _check(
        source_menu != null and source_menu.preview_state.scenario["id"] == ScenarioCatalog.MARMARA_ID,
        "menu selection loads the new atlas and scenario"
    )
    if source_menu == null:
        return
    source_menu._on_country_selected(1)
    _check(
        source_menu._play_button != null and source_menu._play_button.visible,
        "real play control exists in the scenario selector"
    )
    source_menu._play_button.pressed.emit()
    await process_frame
    var game: GameScreen = main.get("active_screen") as GameScreen
    _check(
        (
            game != null
            and game.world.scenario["id"] == ScenarioCatalog.MARMARA_ID
            and game.world.player_country_id == "byzantium"
        ),
        "real play control starts the selected country/scenario"
    )
    if game == null:
        return
    game.return_to_menu.emit()
    await process_frame
    var returned: MainMenu = main.get("active_screen") as MainMenu
    _check(
        returned != null and returned.preview_state.scenario["id"] == ScenarioCatalog.MARMARA_ID,
        "returning from optional campaign keeps its menu selection"
    )
    main.queue_free()
    await process_frame


func _remove_test_save() -> void:
    for path in [TEST_SAVE, TEST_SAVE.get_basename() + ".backup.json"]:
        if FileAccess.file_exists(path):
            DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _check(condition: bool, description: String) -> void:
    if not condition:
        failures += 1
        push_error("FAIL: " + description)
