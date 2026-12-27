extends SceneTree
## Run with: godot --headless --path . --script res://tests/test_campaign.gd

const TEST_SAVE := "user://tests/grand_dominion_test.json"
var failures: int = 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var state := WorldState.new()
    _check(state.load_campaign(), "1444 scenario loads")
    if state.scenario.is_empty():
        quit(1)
        return
    _check(state.countries.size() == 23, "23 playable countries")
    _check(state.provinces.size() == 50, "50 selectable provinces")
    _check(state.atlas["provinces"].size() == 50, "map geometry count matches scenario")
    var edges: Array = state.atlas.get("frontiers", [])
    _check(edges.size() >= 80, "map has shared geometric edges for nation borders")
    var valid_edges: bool = true
    for edge in edges:
        valid_edges = valid_edges and state.provinces.has(edge["a"]) and state.provinces.has(edge["b"])
        valid_edges = valid_edges and edge["paths"].size() > 0 and edge["a"] != edge["b"]
        for path in edge["paths"]:
            valid_edges = valid_edges and path.size() >= 2
    _check(valid_edges, "national edges refer to real adjacent scenario provinces")
    _check(state.choose_country("ottomans"), "country selection")
    _check(not state.choose_country("unknown"), "invalid country rejected")
    _check(state.country_population("ottomans") > 0, "population aggregation")

    var initial_treasury: float = float(state.player_country()["treasury"])
    var normal_income: float = float(state.monthly_balance("ottomans")["income"])
    state.advance_days(31)
    _check(state.year == 1444 and state.month == 2 and state.day == 1, "calendar advances into February")
    _check(float(state.player_country()["treasury"]) != initial_treasury, "monthly budget changes treasury")
    _check(int(state.provinces["edirne"]["population"]) > 112000, "monthly population update")
    _check(state.last_monthly_report.has("net"), "monthly decision feedback recorded")

    var initial_stability: float = float(state.player_country()["stability"])
    _check(state.set_tax_rate("ottomans", 45), "high tax accepted")
    _check(float(state.monthly_balance("ottomans")["income"]) > normal_income, "high tax increases revenue")
    state.advance_days(29)  # Leap year 1444 has a 29-day February.
    _check(state.month == 3 and state.day == 1, "leap year calendar")
    _check(float(state.player_country()["stability"]) < initial_stability, "high tax decreases stability")
    _check(float(state.last_monthly_report["stability_delta"]) < 0.0, "feedback reflects high-tax cost")
    _check(state.set_tax_rate("ottomans", 10), "low tax accepted")
    initial_stability = float(state.player_country()["stability"])
    state.advance_days(31)
    _check(float(state.player_country()["stability"]) > initial_stability, "low tax recovers stability")
    _check(not state.set_tax_rate("ottomans", 90), "out-of-range tax rejected")

    var province: Dictionary = state.provinces["edirne"]
    var old_infrastructure: int = int(province["infrastructure"])
    var cost: int = state.investment_cost("edirne")
    initial_treasury = float(state.player_country()["treasury"])
    _check(state.invest_in_province("edirne"), "own province can be developed")
    _check(int(province["infrastructure"]) == old_infrastructure + 1, "investment changes infrastructure")
    _check(
        is_equal_approx(float(state.player_country()["treasury"]), initial_treasury - cost),
        "investment spends treasury"
    )
    _check(not state.invest_in_province("paris"), "foreign province cannot be developed")

    _check(SaveManager.save_campaign(state, TEST_SAVE), "manual save")
    _check(SaveManager.has_save(TEST_SAVE), "saved game detected")
    var saved_text: String = FileAccess.get_file_as_string(TEST_SAVE)
    _check(not saved_text.contains('"parts"'), "save excludes static map geometry")
    var restored: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(restored != null, "save can be loaded")
    if restored != null:
        _check(restored.date_text() == state.date_text(), "date round-trip")
        _check(restored.player_country_id == "ottomans", "player country round-trip")
        _check(int(restored.provinces["edirne"]["infrastructure"]) == old_infrastructure + 1, "investment round-trip")
        _check(
            is_equal_approx(float(restored.player_country()["treasury"]), float(state.player_country()["treasury"])),
            "treasury round-trip"
        )
        var incompatible: Dictionary = state.to_save_data()
        incompatible["save_version"] = 999
        _check(not restored.apply_save_data(incompatible), "incompatible save is rejected")

    var backup_path: String = TEST_SAVE.get_basename() + ".backup.json"
    var backup: FileAccess = FileAccess.open(backup_path, FileAccess.WRITE)
    backup.store_string(saved_text)
    backup.close()
    var broken: FileAccess = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
    broken.store_string("{invalid JSON")
    broken.close()
    _check(SaveManager.load_campaign(TEST_SAVE) != null, "corrupt primary save falls back to backup")

    var menu: MainMenu = preload("res://scenes/main_menu/main_menu.tscn").instantiate() as MainMenu
    menu.configure(state)
    root.add_child(menu)
    await process_frame
    _check_panels_fit(menu, "main menu")
    _check(menu._country_option.item_count == 23, "country selection menu populated")
    menu._on_country_selected(2)
    _check(menu._map.focus_country_id == "france", "country selection highlights the map")
    menu.queue_free()
    await process_frame

    var game: GameScreen = preload("res://scenes/world_map/game_screen.tscn").instantiate() as GameScreen
    game.configure(state)
    root.add_child(game)
    await process_frame
    _check_panels_fit(game, "campaign screen")
    var map: MapCanvas = game._map
    _check(map._frontiers.size() == edges.size(), "map prepares each shared country frontier once")
    var edirne_edge: Dictionary = {}
    for edge in map._frontiers:
        if (
            (edge["a"] == "edirne" and edge["b"] == "constantinople")
            or (edge["b"] == "edirne" and edge["a"] == "constantinople")
        ):
            edirne_edge = edge
            break
    _check(not edirne_edge.is_empty(), "Ottoman / Byzantine country border has a geographic edge")
    if not edirne_edge.is_empty():
        _check(map._is_country_frontier(edirne_edge), "initial nation boundary is drawn")
        state.provinces["constantinople"]["owner"] = "ottomans"
        _check(not map._is_country_frontier(edirne_edge), "conquest removes obsolete national border")
        state.provinces["constantinople"]["owner"] = "byzantium"
        _check(map._is_country_frontier(edirne_edge), "restoring ownership restores nation boundary")
    for geometry in state.atlas["provinces"]:
        var anchor: Vector2 = Vector2(geometry["anchor"][0], geometry["anchor"][1])
        _check(
            map.province_at(map.world_to_screen(anchor)) == str(geometry["id"]), "map hit test: " + str(geometry["id"])
        )
    var cursor := Vector2(640, 360)
    var before_zoom: Vector2 = map.screen_to_world(cursor)
    map.zoom_at_cursor(1.2, cursor)
    _check(before_zoom.distance_to(map.screen_to_world(cursor)) < 0.01, "zoom stays under the cursor")
    map.select_province("paris")
    _check(game.selected_province_id == "paris", "province selection updates inspector")
    _check(game._invest_button.disabled, "foreign province investment disabled in UI")
    map.select_province("edirne")
    _check(not game._invest_button.disabled, "own province investment enabled in UI")
    var before: int = state.elapsed_days
    game._set_speed(5)
    game._process(1.0)
    _check(state.elapsed_days > before, "5x speed advances time")
    game.queue_free()
    await process_frame

    var app: Node = preload("res://scenes/main.tscn").instantiate()
    root.add_child(app)
    _check(app.get("active_screen") is MainMenu, "entry scene opens campaign menu")
    app.call("_start_campaign", "france")
    var active: Variant = app.get("active_screen")
    _check(active is GameScreen and active.world.player_country_id == "france", "entry scene starts chosen country")
    app.queue_free()
    await process_frame

    DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE.get_basename() + ".backup.json"))
    print("GRAND DOMINION TESTS: ", "PASS" if failures == 0 else "%d FAILED" % failures)
    quit(0 if failures == 0 else 1)


func _check_panels_fit(screen: Control, context: String) -> void:
    for child in screen.get_children():
        if child is PanelContainer and child.visible:
            var minimum: Vector2 = child.get_combined_minimum_size()
            _check(child.size.x + 0.5 >= minimum.x and child.size.y + 0.5 >= minimum.y, context + " fits at 1280x720")


func _check(ok: bool, description: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", description)
