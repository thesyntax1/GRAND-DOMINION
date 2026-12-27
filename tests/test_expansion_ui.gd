extends SceneTree
## Real ship/army/siege buttons and six-tab layout at both target resolutions.
## Run with: godot --headless --path . --script res://tests/test_expansion_ui.gd

const GAME = preload("res://scenes/world_map/game_screen.tscn")
var failures: int = 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    await _test_naval_screen()
    await _test_regional_siege()
    print("GRAND DOMINION EXPANSION UI TESTS: ", "PASS" if failures == 0 else "%d FAILED" % failures)
    quit(0 if failures == 0 else 1)


func _new_world(country: String, source: bool = false) -> WorldState:
    var state := WorldState.new()
    _check(
        state.load_campaign(
            ScenarioCatalog.path_for(ScenarioCatalog.MARMARA_ID if source else ScenarioCatalog.DEFAULT_ID)
        ),
        "open scenario for UI"
    )
    _check(state.choose_country(country), "choose player for UI")
    return state


func _screen(world: WorldState) -> GameScreen:
    var screen: GameScreen = GAME.instantiate() as GameScreen
    screen.configure(world)
    root.add_child(screen)
    return screen


func _test_naval_screen() -> void:
    root.content_scale_size = Vector2i(1280, 720)
    var state: WorldState = _new_world("england")
    var army_id: String = state.army_at("london")
    var screen: GameScreen = _screen(state)
    await process_frame
    screen._context_dock.select("naval")
    _check(screen._context_dock._buttons.size() == 6 and screen._naval_panel.visible, "fleet drawer is accessible")
    _check(screen._naval_panel._port_label.text.contains("Liman 1/3"), "shipyard displays port and blockade")
    _check(screen._naval_panel._fleet_label.text.contains("Henüz"), "no fictional starting fleet")
    _check(screen._naval_panel._embark_button.disabled, "can't load without transports")
    _check_layout(screen, "1280 opening fleet drawer")

    var needed: int = ceili(float(state.armies[army_id]["soldiers"]) / NavalDirector.TRANSPORT_CAPACITY)
    var before: float = float(state.countries["england"]["treasury"])
    for i in range(needed):
        _check(not screen._naval_panel._transport_button.disabled, "shipyard button is enabled when affordable")
        screen._naval_panel._transport_button.pressed.emit()
    _check(
        is_equal_approx(
            float(state.countries["england"]["treasury"]), before - needed * NavalDirector.SHIP_COST["transports"]
        ),
        "shipyard UI charges actual ship cost"
    )
    var fleet_id: String = screen._naval_panel.selected_fleet_id
    _check(screen._naval_panel._fleet_list.item_count == 1 and fleet_id != "", "aggregate fleet listed once")
    _check(not screen._naval_panel._embark_button.disabled, "transport capacity enables army load")
    _check(screen._map.get_child_count() == 0, "the map does not spawn a node for each ship")

    screen._map.select_province("normandy")
    screen._context_dock.select("diplomacy")
    _check(not screen._declare_button.disabled, "sea invasion enables war action in diplomacy")
    _check(screen._declare_button.tooltip_text.contains("denizden"), "route is labeled sea, not invented land")
    screen._declare_button.pressed.emit()
    _check(state.diplomacy.is_at_war("england", "france"), "UI declares real maritime war")
    screen._map.select_province("london")
    screen._context_dock.select("naval")
    screen._naval_panel._embark_button.pressed.emit()
    _check(state.armies[army_id]["embarked_on"] == fleet_id, "load button embarks the army")
    _check(screen._map.command_source_id == "", "loaded army no longer highlights an inland route")
    _check(screen._naval_panel._fleet_status.text.contains("Yük"), "fleet inspector displays actual cargo")
    _check(not screen._naval_panel._patrol_button.disabled, "sortie is an available fleet order")
    screen._naval_panel._patrol_button.pressed.emit()
    _check(screen._naval_panel._land_button.disabled, "no land button until port approach")
    state.advance_days(NavalDirector.PORT_APPROACH_DAYS)
    _check(state.naval.fleets[fleet_id]["berth"] == "", "sortie leaves home berth after two days")
    _check(screen._naval_panel._zone_buttons.has("north_sea"), "separate sea graph exposes neighboring zone")
    screen._naval_panel._zone_buttons["north_sea"].pressed.emit()
    _check(state.naval.fleets[fleet_id]["destination"] == "north_sea", "sea lane button orders actual travel")
    state.advance_days(NavalDirector.VOYAGE_DAYS)
    screen._naval_panel._zone_buttons["english_channel"].pressed.emit()
    state.advance_days(NavalDirector.VOYAGE_DAYS)
    _check(screen._naval_panel._port_buttons.has("normandy"), "target coast is listed in the fleet zone")
    screen._naval_panel._port_buttons["normandy"].pressed.emit()
    _check(
        screen.selected_province_id == "normandy" and screen._naval_panel.visible,
        "port order focuses map and keeps fleet drawer"
    )
    state.advance_days(NavalDirector.PORT_APPROACH_DAYS)
    _check(not screen._naval_panel._land_button.disabled, "approached unfortified coast unlocks landing")
    screen._naval_panel._land_button.pressed.emit()
    _check(state.provinces["normandy"]["owner"] == "england", "landing button resolves battle and ownership")
    _check(state.armies[army_id]["embarked_on"] == "", "landing removes the army from cargo")
    _check(screen._province_card.port.text.contains("1 / 3"), "province inspector shows actual port level")
    _check_layout(screen, "1280 landing complete")

    state.countries["england"]["treasury"] = 200.0
    state.values_changed.emit()
    before = float(state.countries["england"]["treasury"])
    var port_cost: int = state.naval.port_cost(state, "normandy")
    _check(not screen._naval_panel._port_button.disabled, "owned port may be upgraded")
    screen._naval_panel._port_button.pressed.emit()
    _check(
        (
            state.provinces["normandy"]["port"] == 2
            and is_equal_approx(float(state.countries["england"]["treasury"]), before - port_cost)
        ),
        "port button changes blockade resistance and spends the listed funds"
    )
    screen._context_dock.select("army")
    _check(screen._army_expansion.formation.text.contains("Süvari"), "army drawer shows typed troops")
    _check(not screen._army_expansion.training_buttons["shock"].disabled, "valid commander training enabled")
    screen._army_expansion.training_buttons["shock"].pressed.emit()
    _check(state.armies[army_id]["commander"]["shock"] == 1, "commander UI changes combat trait")
    _check(not screen._army_expansion.recruit_buttons["cavalry"].disabled, "captured own land can recruit cavalry")
    before = float(state.countries["england"]["treasury"])
    var prior: int = int(state.armies[army_id]["composition"]["cavalry"])
    screen._army_expansion.recruit_buttons["cavalry"].pressed.emit()
    _check(
        (
            (
                int(state.armies[army_id]["composition"]["cavalry"])
                == prior + MilitaryDirector.RECRUITS["cavalry"]["soldiers"]
            )
            and float(state.countries["england"]["treasury"]) < before
        ),
        "troop-type button spends funds and adds actual cavalry"
    )
    _check_layout(screen, "1280 army details")
    screen.queue_free()
    await process_frame


func _test_regional_siege() -> void:
    root.content_scale_size = Vector2i(1366, 768)
    await process_frame
    var state: WorldState = _new_world("ottomans", true)
    var army_id: String = state._create_army("ottomans", "istanbul_eu_ot", 4000)
    _check(state.diplomacy.declare_war(state, "byzantium"), "regional war for siege UI")
    _check(state.issue_order(army_id, "istanbul_byz"), "attack fortified regional cell")
    state.advance_days(int(state.armies[army_id]["days_left"]))
    _check(state.sieges.sieges.has("istanbul_byz"), "regional field combat starts real siege")
    var screen: GameScreen = _screen(state)
    await process_frame
    screen._map.select_province("istanbul_eu_ot")
    screen._select_local_army()
    screen._map.select_province("istanbul_byz")
    _check(screen._province_card.siege.text.contains("%"), "enemy fort reports current siege progress")
    _check(screen._province_card.siege.tooltip_text.contains("erzağı"), "province explains attacker supply")
    _check(screen._fort_button.disabled, "no fortress upgrade while besieged")
    screen._context_dock.select("army")
    _check(screen._army_expansion._siege_actions.visible, "selected besieger exposes only real siege orders")
    _check(not screen._army_expansion.equipment_button.disabled, "equipment buy enabled with treasury")
    screen._army_expansion.equipment_button.pressed.emit()
    _check(state.sieges.sieges["istanbul_byz"]["equipment"] == 1, "equipment button strengthens active siege")
    state.advance_days(6)
    _check(not screen._army_expansion.supply_button.disabled, "low siege supplies unlock convoy")
    screen._army_expansion.supply_button.pressed.emit()
    _check(state.sieges.sieges["istanbul_byz"]["supplies"] > 88, "supply button replenishes actual siege store")
    _check_layout(screen, "1366 source-based siege drawer")
    screen._army_expansion.withdraw_button.pressed.emit()
    _check(
        state.sieges.sieges.is_empty() and state.provinces["istanbul_byz"]["owner"] == "byzantium",
        "withdrawal keeps the defended fort"
    )
    _check(not screen._army_expansion._siege_actions.visible, "cancelled siege orders disappear")
    screen._map.select_province("bursa_ot")
    screen._context_dock.select("naval")
    _check(screen._naval_panel._port_label.text.contains("Bursa"), "regional port belongs to existing cells")
    _check(not screen._naval_panel._transport_button.disabled, "regional shipyard can build transports")
    _check(screen._naval_panel._land_button.disabled, "no fake amphibious landing without cargo")
    _check_layout(screen, "1366 regional navy")
    screen.queue_free()
    await process_frame
    root.content_scale_size = Vector2i(1280, 720)
    await process_frame


func _check_layout(screen: GameScreen, context: String) -> void:
    var bounds: Rect2 = screen.get_global_rect()
    for child in screen.get_children():
        if child is PanelContainer and child.visible:
            var minimum: Vector2 = child.get_combined_minimum_size()
            _check(child.size.x + 0.5 >= minimum.x and child.size.y + 0.5 >= minimum.y, context + ": panel fits")
            _check(
                bounds.grow(0.5).encloses(child.get_global_rect()),
                context + ": panel inside viewport: " + child.name + " " + str(child.get_global_rect())
            )
    for button in screen._context_dock._buttons.values():
        _check_text(button, context + ": tab")
    if screen._naval_panel.visible:
        for button in [
            screen._naval_panel._galley_button,
            screen._naval_panel._transport_button,
            screen._naval_panel._port_button,
            screen._naval_panel._embark_button,
            screen._naval_panel._land_button,
            screen._naval_panel._patrol_button,
            screen._naval_panel._approach_button
        ]:
            _check_text(button, context + ": naval action")
    if screen._military_card.visible:
        for button in screen._army_expansion.training_buttons.values():
            _check_text(button, context + ": commander action")
        for button in screen._army_expansion.recruit_buttons.values():
            _check_text(button, context + ": recruit action")


func _check_text(button: Button, context: String) -> void:
    var font: Font = button.get_theme_font("font")
    var width: float = (
        font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
    )
    var style: StyleBox = button.get_theme_stylebox("normal")
    var available: float = button.size.x - style.get_content_margin(SIDE_LEFT) - style.get_content_margin(SIDE_RIGHT)
    _check(width <= available + 1.0, context + " text visible: " + button.text)


func _check(ok: bool, description: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", description)
