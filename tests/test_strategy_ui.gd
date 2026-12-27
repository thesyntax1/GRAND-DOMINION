extends SceneTree
## Playable 1280x720 strategy controls, selection, real actions, and map overlay.
## Run with: godot --headless --path . --script res://tests/test_strategy_ui.gd

const GAME_SCENE = preload("res://scenes/world_map/game_screen.tscn")
var failures: int = 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    await _test_strategy_controls()
    await _test_all_country_layouts()
    print("GRAND DOMINION STRATEGY UI TESTS: ", "PASS" if failures == 0 else "%d FAILED" % failures)
    quit(0 if failures == 0 else 1)


func _test_strategy_controls() -> void:
    var state := WorldState.new()
    _check(state.load_campaign() and state.choose_country("ottomans"), "UI campaign loads")
    var screen: GameScreen = GAME_SCENE.instantiate() as GameScreen
    screen.configure(state)
    root.add_child(screen)
    await process_frame
    _check_layout(screen, "initial strategy screen")
    _check(not screen._strategy_panel.visible, "optional strategy cabinet keeps map visible by default")
    _check(screen._trade_value.text.begins_with("+"), "monthly trade breakdown displayed")
    _check(screen._exhaustion_label.text.contains("0 / 100"), "war exhaustion displayed")
    _check(screen._province_unrest.text.contains("/ 100"), "local unrest displayed")
    _check(screen._province_fort.text.contains("/ 3"), "fort level displayed")
    _check(not screen._strategy_panel._research_buttons["military"].disabled, "first technology can be bought")
    screen._strategy_toggle.pressed.emit()
    await process_frame
    _check(screen._strategy_panel.visible, "strategy cabinet toggles open")
    _check_layout(screen, "open strategy cabinet")
    for track in StrategyDirector.TECH_TRACKS:
        var button: Button = screen._strategy_panel._research_buttons[track]
        _check(
            screen._strategy_panel.get_global_rect().grow(1).encloses(button.get_global_rect()),
            "research button reachable in cabinet: " + track
        )
    for policy in StrategyDirector.POLICIES:
        var button: Button = screen._strategy_panel._policy_buttons[policy]
        _check(
            screen._strategy_panel.get_global_rect().grow(1).encloses(button.get_global_rect()),
            "policy button reachable in cabinet: " + policy
        )
    screen._strategy_panel._research_buttons["military"].pressed.emit()
    _check(state.player_country()["technology"]["military"] == 1, "research button changes real technology")
    _check(screen._strategy_panel._research_buttons["military"].disabled, "insufficient research points disable repeat")
    _check(screen._status_label.text.contains("araştırması"), "research result appears in feedback bar")
    screen._strategy_panel._policy_buttons["mercantile"].pressed.emit()
    _check(state.player_country()["policy"] == "mercantile", "policy button changes live monthly effects")
    _check(screen._strategy_panel._policy_buttons["relief"].disabled, "policy change locks next vote")
    _check(screen._strategy_panel._policy_hint.text.contains("90 gün"), "policy cooldown displayed")

    _check(
        not screen._fort_button.disabled and screen._relief_button.disabled,
        "initial own land can fortify, needs no aid"
    )
    screen._fort_button.pressed.emit()
    _check(state.provinces["edirne"]["fort"] == 1, "province button builds a fort")
    _check(screen._province_fort.text.contains("1 / 3"), "inspector reflects construction")
    state.provinces["edirne"]["unrest"] = 75.0
    state.values_changed.emit()
    _check(not screen._relief_button.disabled, "unrest enables local aid")
    screen._relief_button.pressed.emit()
    _check(float(state.provinces["edirne"]["unrest"]) == 43.0, "aid button reduces actual unrest")
    _check(screen._province_unrest.text.contains("43 / 100"), "inspector updates after aid")
    screen._map_mode_button.pressed.emit()
    _check(screen._map.view_mode == "unrest", "political map switches to unrest overlay")
    _check(screen._map_mode_button.text.contains("SİYASİ"), "map mode switch offers return path")
    screen._map_mode_button.pressed.emit()
    _check(screen._map.view_mode == "political", "political colors can be restored")
    screen._map.set_view_mode("bogus")
    _check(screen._map.view_mode == "political", "unknown map layer cannot corrupt state")

    screen._map.select_province("constantinople")
    _check(screen.diplomatic_country_id == "byzantium", "foreign selection targets real nation")
    _check(screen._fort_button.disabled and screen._relief_button.disabled, "cannot aid or fortify foreign land")
    _check(
        not screen._gift_button.disabled and screen._trade_button.disabled, "initial relations permit envoy, not treaty"
    )
    screen._gift_button.pressed.emit()
    _check(state.strategy.relation("ottomans", "byzantium") == 20, "envoy UI raises actual relations")
    _check(
        screen._gift_button.disabled and not screen._trade_button.disabled, "envoy cooldown and treaty unlock refresh"
    )
    _check(screen._trade_hint.text.contains("+20"), "relationship shown beside negotiations")
    screen._trade_button.pressed.emit()
    var key: String = WarDirector.pair_key("ottomans", "byzantium")
    _check(state.strategy.trade_pacts.has(key), "treaty UI changes actual economy")
    _check(screen._trade_button.disabled, "already-signed pact is disabled")
    _check(screen._trade_value.text != "+0.0", "trade revenue visibly changes after treaty")
    state.advance_days(89)
    _check(screen._strategy_panel._policy_buttons["relief"].disabled, "policy remains locked on day 89")
    _check(screen._gift_button.disabled, "envoy remains locked on day 89")
    state.advance_day()
    _check(not screen._strategy_panel._policy_buttons["relief"].disabled, "policy button unlocks exactly day 90")
    _check(not screen._gift_button.disabled, "envoy button unlocks exactly day 90")
    _check(not screen._declare_button.disabled, "war remains a different diplomatic option")
    screen._declare_button.pressed.emit()
    _check(state.diplomacy.is_at_war("ottomans", "byzantium"), "UI war declaration remains functional")
    _check(not state.strategy.trade_pacts.has(key), "war ends the visible treaty")
    _check(screen._gift_button.disabled and screen._trade_button.disabled, "enemy cannot trade or receive envoy")
    _check(
        screen._status_label.text.contains("savaş") and screen._status_label.text.contains("−5 istikrar"),
        "declaration reports the war and the broken pact penalty"
    )
    _check_layout(screen, "cabinet and diplomacy after war")
    screen._strategy_panel.close_requested.emit()
    _check(not screen._strategy_panel.visible, "close button hides cabinet")
    screen.queue_free()
    await process_frame


func _test_all_country_layouts() -> void:
    var state := WorldState.new()
    _check(state.load_campaign(), "all-country layout scenario loads")
    var screen: GameScreen = GAME_SCENE.instantiate() as GameScreen
    screen.configure(state)
    root.add_child(screen)
    await process_frame
    for country_id in state.country_order:
        _check(state.choose_country(country_id), "country selectable: " + country_id)
        screen._map.select_province(str(state.countries[country_id]["capital"]))
        await process_frame
        _check_layout(screen, "1280x720: " + country_id)
    screen.queue_free()
    await process_frame


func _check_layout(screen: GameScreen, context: String) -> void:
    var cards: Array[PanelContainer] = []
    for child in screen.get_children():
        if child is PanelContainer:
            cards.append(child)
            var minimum: Vector2 = child.get_combined_minimum_size()
            _check(child.size.x + 0.5 >= minimum.x and child.size.y + 0.5 >= minimum.y, context + " card fits")
    for i in range(cards.size()):
        for j in range(i + 1, cards.size()):
            _check(
                not cards[i].get_global_rect().intersects(cards[j].get_global_rect()), context + " cards don't overlap"
            )
    _check(screen._strategy_toggle.get_global_rect().end.x <= 1264.0, context + " top bar remains on screen")
    _check(screen._relief_button.get_global_rect().end.y <= 630.0, context + " province actions initially visible")


func _check(ok: bool, description: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", description)
