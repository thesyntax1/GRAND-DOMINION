extends SceneTree
## Historical Campaign Expansion v1: playable 1444 Great Britain mainland pilot.
## Run: godot --headless --path . --script res://tests/test_britain.gd

const TEST_SAVE := "user://tests/britain_historical_test.json"
const GAME_SCENE = preload("res://scenes/world_map/game_screen.tscn")
const MENU_SCENE = preload("res://scenes/main_menu/main_menu.tscn")
const MAIN_SCENE = preload("res://scenes/main.tscn")
var failures: int = 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    _test_source_scenario()
    _test_economy_ai_and_diplomacy()
    _test_land_and_naval()
    _test_saves_and_legacy()
    await _test_screen_and_map()
    await _test_menu_flow()
    for file in [TEST_SAVE, TEST_SAVE.get_basename() + ".backup.json"]:
        DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
    print("GRAND DOMINION BRITAIN POLITY PILOT: ", "PASS" if failures == 0 else "%d FAILED" % failures)
    quit(0 if failures == 0 else 1)


func _world(country: String = "england") -> WorldState:
    var state := WorldState.new()
    if not state.load_campaign(ScenarioCatalog.path_for(ScenarioCatalog.BRITAIN_ID)):
        _check(false, "1444 Britain political scenario opens")
        return null
    _check(state.choose_country(country), "select country " + country)
    return state


func _test_source_scenario() -> void:
    var state: WorldState = _world()
    if state == null:
        return
    _check(state.scenario["id"] == ScenarioCatalog.BRITAIN_ID and state.atlas["id"] == ScenarioCatalog.BRITAIN_ID,
        "scenario and atlas IDs are coherent")
    _check(state.year == 1444 and state.month == 1 and state.day == 1,
        "independently registered 1444 start date is used, not a global 11 November constant")
    _check(state.countries.size() == 2 and state.provinces.size() == 2 and state.cities.cities.size() == 4,
        "two playable polity footprints and four named, sourced settlement points")
    _check(state.countries["england"]["capital_city"] == "Londra"
        and state.countries["scotland"]["capital_city"] == "Edinburgh"
        and state.provinces["england_main"]["owner"] == "england"
        and state.provinces["scotland_main"]["owner"] == "scotland",
        "opening ownership and historically supported capital roles")
    _check(state.scenario["starting_relations"].is_empty() and state.strategy.relation("england", "scotland") == 0,
        "no fabricated historical English–Scottish relation score is seeded")
    _check(state.atlas["sources"]["cliopatria"]["license"] == "CC BY 4.0"
        and state.atlas["sources"]["cliopatria"]["license_url"].contains("creativecommons.org")
        and state.atlas["sources"]["natural_earth"]["license"] == "public domain",
        "source credit, attribution and compatible licenses ship with the atlas")
    _check(state.atlas["sources"]["coverage"]["unowned_area_deg2"] > 0.37
        and state.atlas["sources"]["excluded_polities"].size() == 1,
        "unowned gaps and the overlapping parent record are tracked, not assigned")
    _check(state.atlas["land_edges"].size() == 1 and state.atlas["frontiers"].size() == 1
        and state.route_type("england_main", "scotland_main") == "land"
        and state.route_type("scotland_main", "england_main") == "land"
        and state.scenario["strait_routes"].is_empty() and state.atlas["sea_links"].is_empty(),
        "period polity frontier becomes exactly one symmetric land route")
    _check(state.naval.zones.size() == 2 and state.naval.links["english_channel"] == ["north_sea"]
        and state.naval.links["north_sea"] == ["english_channel"]
        and state.naval.ports.size() == 2 and state.provinces["england_main"]["port"] == 1
        and state.provinces["scotland_main"]["port"] == 1,
        "historically attested ports and adjacent physical seas are on the real naval graph")
    _check(state.armies.size() == 2 and state.army_at("england_main") != ""
        and state.army_at("scotland_main") != ""
        and state.events.catalog.is_empty(),
        "game-balance armies load into the real command system; no invented event")
    _check(ScenarioValidator.valid_city_points(state), "all four sourced city markers sit inside their own polity")
    var forged: Dictionary = state.atlas_by_id["england_main"].duplicate(true)
    forged["source"]["period"] = [1400, 1410]
    _check(not ScenarioValidator.valid_source_cell(state, forged, state.provinces["england_main"]),
        "an out-of-period political record is rejected")
    var wrong_points: Array = state.atlas["city_points"].duplicate(true)
    wrong_points[0]["point"] = [0.0, 0.0]
    state.atlas["city_points"] = wrong_points
    _check(not ScenarioValidator.valid_city_points(state), "a displaced capital outside its footprint is rejected")
    var source: Dictionary = state.scenario.duplicate(true)
    source["start_date"]["year"] = 1066
    _check(not ScenarioValidator.valid_historical_snapshot(source), "1066 is not unlocked by changing a date")
    source = state.scenario.duplicate(true)
    source["provinces"][0]["owner"] = "scotland"
    _check(not ScenarioValidator.valid_historical_snapshot(source), "source-less opening ownership cannot be substituted")
    source = state.scenario.duplicate(true)
    source["countries"][0]["capital"] = "scotland_main"
    _check(not ScenarioValidator.valid_historical_snapshot(source), "source-less opening capital cannot be substituted")
    _check(ScenarioCatalog.path_for("britain_polity_1914") == ""
        and ScenarioCatalog.path_for("../../other") == ""
        and SaveManager.slot_path("britain_polity_1914") == "",
        "unvalidated dates and arbitrary paths are never registered")


func _test_economy_ai_and_diplomacy() -> void:
    var state: WorldState = _world()
    if state == null:
        return
    var starting_balance: Dictionary = state.monthly_balance("england")
    _check(float(starting_balance["tax"]) > 0.0 and float(starting_balance["trade"]) > 0.0
        and float(state.monthly_balance("scotland")["tax"]) > 0.0,
        "both political regions produce real monthly tax and city trade")
    var money: float = float(state.countries["england"]["treasury"])
    _check(state.cities.build_market(state, "england_main:1"),
        "source-linked Southampton market can be bought with actual treasury")
    _check(float(state.countries["england"]["treasury"]) < money
        and float(state.monthly_balance("england")["trade"]) > float(starting_balance["trade"]),
        "market expense and recurring trade gain use the live economy")
    _check(state.strategy.is_neighbor(state, "england", "scotland")
        and state.living_ai._border_map(state)["scotland"] == ["england"]
        and state.living_ai.profiles["england"].size() == 6
        and state.living_ai.profiles["scotland"].size() == 6,
        "both AI profiles and diplomatic targets follow the actual land frontier")
    var target: Dictionary = state.living_ai.war_option(state, "scotland", "england")
    var army_id: String = state.army_at("scotland_main")
    state.armies[army_id]["soldiers"] = 11000  # isolated, supplied counterfactual AI fixture
    MilitaryDirector.initial_formation(state.armies[army_id], 11000)
    target = state.living_ai.war_option(state, "scotland", "england")
    _check(target["target"] == "england" and target["province"] == "england_main"
        and float(target["score"]) > -100.0,
        "AI evaluates the sourced English province as a viable military target")
    var diplomacy: WorldState = _world()
    if diplomacy == null:
        return
    _check(not diplomacy.strategy.trade_preview(diplomacy, "scotland")["allowed"],
        "no fabricated initial friendship silently enables trade")
    _check(diplomacy.strategy.send_gift(diplomacy, "scotland")
        and diplomacy.strategy.relation("england", "scotland") >= 15
        and diplomacy.strategy.trade_preview(diplomacy, "scotland")["allowed"],
        "existing gift/diplomacy rules open a real land-border trade agreement")
    _check(diplomacy.strategy.sign_trade(diplomacy, "scotland")
        and diplomacy.strategy.trade_pacts.has(WarDirector.pair_key("england", "scotland")),
        "real diplomatic contract modifies both countries and is saved by existing system")
    var before: float = float(state.countries["england"]["treasury"])
    state.advance_days(31)
    _check(state.month == 2 and state.day == 1 and state.countries["england"]["treasury"] != before,
        "1444 Britain advances through a paid monthly transition")


func _test_land_and_naval() -> void:
    var battle: WorldState = _world("scotland")
    if battle == null:
        return
    var army: String = battle.army_at("scotland_main")
    _check(not battle.order_preview(army, "england_main")["allowed"]
        and battle.diplomacy.war_preview(battle, "england")["route"] == "land",
        "actual frontier permits war but not an undeclared army attack")
    # Controlled counterfactual strength, never shipped as a historical army.
    battle.armies[army]["soldiers"] = 11000
    MilitaryDirector.initial_formation(battle.armies[army], 11000)
    _check(battle.diplomacy.declare_war(battle, "england")
        and battle.diplomacy.is_at_war("scotland", "england"),
        "the existing diplomacy layer declares a sourced border war")
    var travel: int = int(battle.order_preview(army, "england_main")["days"])
    _check(battle.issue_order(army, "england_main") and travel >= 2,
        "army receives a real timed land order, not a painted border")
    battle.advance_days(travel)
    _check(battle.provinces["england_main"]["owner"] == "scotland"
        and battle.last_military_report["target"] == "england_main",
        "field battle changes ownership of the new playable region")
    _check(battle.get_country_provinces("scotland").size() == 2
        and battle.strategy.is_neighbor(battle, "england", "scotland") == false
        and battle.naval.has_access(battle, "england_main", "english_channel", "scotland")
        and float(battle.monthly_balance("scotland")["tax"]) > 0.0,
        "conquest updates state, budget, diplomacy and captured port together")
    _check(SaveManager.save_campaign(battle, TEST_SAVE), "captured political region is disk-saveable")
    var loaded: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(loaded != null, "captured political region reloads through scenario registry")
    if loaded != null:
        _check(loaded.to_save_data() == battle.to_save_data()
            and loaded.provinces["england_main"]["owner"] == "scotland",
            "post-conquest owners and costs survive disk roundtrip")

    var naval: WorldState = _world()
    if naval == null:
        return
    var costs: float = float(naval.monthly_balance("england")["expenses"])
    var money: float = float(naval.player_country()["treasury"])
    _check(naval.naval.build_ship(naval, "england", "england_main", "galleys"),
        "Southampton port can build an actual paid fleet")
    var fleet: String = naval.naval.fleet_for_port(naval, "england_main", "england")
    _check(fleet != "" and float(naval.player_country()["treasury"]) < money
        and float(naval.monthly_balance("england")["expenses"]) > costs,
        "new ship has purchase and recurring naval upkeep")
    _check(naval.naval.can_sail(naval, fleet, "north_sea")
        and not naval.naval.can_sail(naval, fleet, "black_sea")
        and not naval.naval.can_approach(naval, fleet, "scotland_main"),
        "physical adjacent North Sea route exists; unregistered sea and neutral port are denied")
    _check(naval.naval.order_sail(naval, fleet, "north_sea"), "Channel-to-North-Sea voyage is ordered")
    naval.advance_days(NavalDirector.VOYAGE_DAYS)
    _check(naval.naval.fleets.has(fleet) and naval.naval.fleets[fleet]["zone"] == "north_sea"
        and naval.naval.fleets[fleet]["berth"] == ""
        and naval.route_type("england_main", "scotland_main") == "land",
        "five-day voyage resolves without creating an artificial sea/land crossing")
    _check(SaveManager.save_campaign(naval, TEST_SAVE), "at-sea fleet is disk-saveable")
    loaded = SaveManager.load_campaign(TEST_SAVE)
    _check(loaded != null and loaded.naval.fleets.has(fleet)
        and loaded.naval.fleets[fleet]["zone"] == "north_sea",
        "at-sea fleet persists in the new scenario")


func _test_saves_and_legacy() -> void:
    var state: WorldState = _world()
    if state == null:
        return
    _check(SaveManager.slot_path(ScenarioCatalog.DEFAULT_ID) == SaveManager.SLOT_PATH
        and SaveManager.slot_path(ScenarioCatalog.MARMARA_ID) == SaveManager.MARMARA_SLOT_PATH
        and SaveManager.slot_path(ScenarioCatalog.BRITAIN_ID) == SaveManager.BRITAIN_SLOT_PATH
        and SaveManager.BRITAIN_SLOT_PATH not in [SaveManager.SLOT_PATH, SaveManager.MARMARA_SLOT_PATH],
        "legacy/default and Boğazlar save slots stay untouched; pilot gets a third slot")
    var west := WorldState.new()
    var marmara := WorldState.new()
    _check(west.load_campaign() and marmara.load_campaign(ScenarioCatalog.path_for(ScenarioCatalog.MARMARA_ID)),
        "both earlier campaigns continue to open independently")
    _check(west.countries.size() == 23 and west.provinces.size() == 50
        and marmara.provinces.size() == 11 and marmara.cities.cities.size() == 22,
        "old political identities and Boğazlar reference cells remain unchanged")
    var old_v6: Dictionary = marmara.to_save_data()
    old_v6["save_version"] = 6
    old_v6.erase("treaties")
    old_v6.erase("ai_goals")
    var old_restored := WorldState.new()
    _check(old_restored.load_campaign(ScenarioCatalog.path_for(ScenarioCatalog.MARMARA_ID))
        and old_restored.apply_save_data(old_v6)
        and old_restored.to_save_data()["save_version"] == 7,
        "an existing source-based v6 save still migrates to v7")

    state.cities.build_market(state, "england_main:1")
    state.advance_days(91)
    _check(state.living_ai.goals.has("scotland")
        and state.living_ai.goals["scotland"]["target"] in ["england", "scotland", "scotland_main"],
        "the existing quarterly AI stores a real country/province target in the pilot")
    _check(SaveManager.save_campaign(state, TEST_SAVE), "new pilot disk checkpoint")
    var saved: String = FileAccess.get_file_as_string(TEST_SAVE)
    _check(not saved.contains("city_points") and not saved.contains("land_edges")
        and not saved.contains("parts") and not saved.contains("sea_zones"),
        "static provenance and geometry never inflate the save")
    var loaded: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(loaded != null, "pilot disk continuation resolves through allowlisted scenario")
    if loaded != null:
        _check(loaded.to_save_data() == state.to_save_data()
            and loaded.atlas["city_points"].size() == 4,
            "pilot state restored exactly and static atlas reloaded from disk")
        state.advance_days(60)
        loaded.advance_days(60)
        _check(loaded.to_save_data() == state.to_save_data(),
            "two identical resumed 60-day AI/economy timelines remain deterministic")

    var unchanged: Dictionary = state.to_save_data()
    var forged: Dictionary = unchanged.duplicate(true)
    forged["scenario_id"] = "britain_polity_1914"
    _check(not state.apply_save_data(forged) and state.to_save_data() == unchanged,
        "a forged future scenario ID cannot change a running campaign")
    forged = unchanged.duplicate(true)
    forged["date"]["year"] = 1066
    _check(not state.apply_save_data(forged) and state.to_save_data() == unchanged,
        "a save cannot travel before the indexed starting year")
    forged = unchanged.duplicate(true)
    forged["provinces"]["england_main"]["production"] = -1
    _check(not state.apply_save_data(forged) and state.to_save_data() == unchanged,
        "invalid province economy is rejected before mutating live state")
    var bad_marmara: Dictionary = marmara.to_save_data()
    bad_marmara["date"]["month"] = 1
    _check(not marmara.apply_save_data(bad_marmara),
        "a save earlier than the existing Boğazlar opening date is not accepted")


func _test_screen_and_map() -> void:
    var state: WorldState = _world()
    if state == null:
        return
    root.content_scale_size = Vector2i(1280, 720)
    var menu: MainMenu = MENU_SCENE.instantiate() as MainMenu
    menu.configure(state)
    root.add_child(menu)
    await process_frame
    _check(menu._scenario_option.item_count == 3 and menu._scenario_option.selected == 2
        and menu._scenario_option.get_item_text(2).contains("Britanya"),
        "third campaign is actually selectable beside the original two")
    _check(menu._country_info.text.contains("Londra")
        and menu._country_option.item_count == 2,
        "opening England selection presents its supported capital")
    menu._on_country_selected(1)
    _check(menu._country_info.text.contains("Edinburgh"),
        "Scotland selection presents the supported capital")
    _check(menu.get_global_rect().encloses(menu._scenario_option.get_global_rect()),
        "1280x720 third scenario selector remains accessible")
    menu.queue_free()
    await process_frame

    var game: GameScreen = GAME_SCENE.instantiate() as GameScreen
    game.configure(state)
    root.add_child(game)
    await process_frame
    await process_frame
    var map: MapCanvas = game._map
    _check(game._country_card.capital.text == "Başkent: Londra"
        and game._province_card.source_note.visible
        and game._province_card.source_note.text.contains("1440–1449")
        and game._province_card.source_note.text.contains("county değil")
        and game._province_card.source_note.tooltip_text.contains("CC BY 4.0"),
        "game panels display actual capital and uncertainty without ADM1 mislabelling")
    _check(map._shapes.size() == 2 and map._sea_zones.size() == 2
        and not map._shape_buckets.is_empty() and not map._city_buckets.is_empty(),
        "one culled CanvasItem handles 2 provinces and 4 sourced city points")
    _check_source_frame(game, "1280x720")
    for entry in state.atlas["provinces"]:
        var anchor := Vector2(float(entry["anchor"][0]), float(entry["anchor"][1]))
        _check(map.province_at(map.world_to_screen(anchor)) == str(entry["id"]),
            "pointer can select the genuine political polygon: " + str(entry["id"]))
    var gap := Vector2(923, 628)
    _check(map._on_physical_land(gap) and map.province_at(map.world_to_screen(gap)) == "",
        "unclaimed main-island land is visible but unclickable, never assigned by proximity")
    map.zoom = 1.35
    for point in state.atlas["city_points"]:
        var city: Vector2 = Vector2(float(point["point"][0]), float(point["point"][1]))
        _check(map.city_at(map.world_to_screen(city)) == str(point["city_id"]),
            "named source point is clickable: " + str(point["modern_place"]))
    game._context_dock.select("cities")
    await process_frame
    _check(game._city_panel._share.tooltip_text.contains("Natural Earth")
        and game.get_global_rect().encloses(game._city_panel.get_global_rect()),
        "1280x720 city card distinguishes modern point from game-balance population")
    var frontier: Dictionary = map._frontiers[0]
    _check(map._is_country_frontier(frontier), "opening England–Scotland political border is live")
    state.provinces["scotland_main"]["owner"] = "england"
    _check(not map._is_country_frontier(frontier), "a conquest removes the obsolete international border")
    state.provinces["scotland_main"]["owner"] = "scotland"
    game.queue_free()
    await process_frame

    root.content_scale_size = Vector2i(1366, 768)
    var wide_state: WorldState = _world("scotland")
    if wide_state == null:
        return
    var wide: GameScreen = GAME_SCENE.instantiate() as GameScreen
    wide.configure(wide_state)
    root.add_child(wide)
    await process_frame
    await process_frame
    _check_source_frame(wide, "1366x768")
    _check(wide._country_card.capital.text == "Başkent: Edinburgh"
        and wide._province_card.source_note.text.contains("1344–1474"),
        "Scottish historical role and wide source period are visible in the real UI")
    wide.queue_free()
    await process_frame


func _check_source_frame(game: GameScreen, resolution: String) -> void:
    var map: MapCanvas = game._map
    var points: Dictionary = map._city_points
    var london: Vector2 = map.world_to_screen(points["england_main:0"])
    var edinburgh: Vector2 = map.world_to_screen(points["scotland_main:0"])
    var inspector_left: float = game._province_card.get_global_rect().position.x
    _check(london.x > 30 and edinburgh.x > 30
        and london.x < inspector_left - 10 and edinburgh.x < inspector_left - 10
        and london.y > 80 and edinburgh.y > 80
        and london.y < map.size.y - 65 and edinburgh.y < map.size.y - 65,
        resolution + " frames both capital points outside the side inspector and bars")
    var island: Rect2 = map._land_rects[0]
    var upper_left: Vector2 = map.world_to_screen(island.position)
    var lower_right: Vector2 = map.world_to_screen(island.end)
    _check(upper_left.x > 30 and upper_left.y > 80
        and lower_right.x < inspector_left - 7 and lower_right.y < map.size.y - 70,
        resolution + " frames the entire mainland outside the inspector and bars")


func _test_menu_flow() -> void:
    root.content_scale_size = Vector2i(1280, 720)
    var main: Control = MAIN_SCENE.instantiate()
    root.add_child(main)
    await process_frame
    var menu: MainMenu = main.get("active_screen") as MainMenu
    _check(menu != null and menu.preview_state.scenario["id"] == ScenarioCatalog.DEFAULT_ID,
        "main scene still opens the original schematic campaign")
    if menu == null:
        return
    menu._scenario_option.item_selected.emit(2)
    await process_frame
    var source_menu: MainMenu = main.get("active_screen") as MainMenu
    _check(source_menu != null and source_menu.preview_state.scenario["id"] == ScenarioCatalog.BRITAIN_ID,
        "real main menu switches to the new source atlas")
    if source_menu == null:
        return
    source_menu._on_country_selected(1)
    source_menu._play_button.pressed.emit()
    await process_frame
    var game: GameScreen = main.get("active_screen") as GameScreen
    _check(game != null and game.world.scenario["id"] == ScenarioCatalog.BRITAIN_ID
        and game.world.player_country_id == "scotland",
        "real play button launches the selected pilot/country")
    if game == null:
        return
    game.return_to_menu.emit()
    await process_frame
    var returned: MainMenu = main.get("active_screen") as MainMenu
    _check(returned != null and returned.preview_state.scenario["id"] == ScenarioCatalog.BRITAIN_ID,
        "return from the new campaign preserves its menu selection")
    main.queue_free()
    await process_frame


func _check(ok: bool, description: String) -> void:
    if not ok:
        failures += 1
        push_error("FAIL: " + description)
