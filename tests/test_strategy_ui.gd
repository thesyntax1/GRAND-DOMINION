extends SceneTree
## Playable 1280x720 strategy controls, selection, real actions, and map overlay.
## Run with: godot --headless --path . --script res://tests/test_strategy_ui.gd

const GAME_SCENE = preload("res://scenes/world_map/game_screen.tscn")
const MENU_SCENE = preload("res://scenes/main_menu/main_menu.tscn")
var failures: int = 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    await _test_strategy_controls()
    await _test_all_country_layouts()
    await _test_widescreen_and_menu()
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
    _check(
        not screen._strategy_panel.visible and not screen._country_card.visible,
        "map-first HUD starts with no left overlay"
    )
    _check(screen._context_dock.active_tab == "province", "province details replace permanent center overlays")
    _check(screen._context_dock._buttons.size() == 6, "six contextual tabs include real economy and fleets")
    var opening_balance: Dictionary = state.monthly_balance("ottomans")
    _check(screen._top_income.text.contains("%.1f" % opening_balance["income"]), "top bar shows real monthly income")
    _check(screen._top_expenses.text.contains("%.1f" % opening_balance["expenses"]), "top bar shows real expenses")
    _check(screen._knowledge_label.text.contains("20"), "research points appear in the top bar")
    _check(screen._country_banner.tooltip_text.contains("Temsili"), "country banner is labeled as representative")
    _check(
        not screen._military_card.visible and not screen._diplomacy_card.visible,
        "army and diplomacy panels stay off the map until selected"
    )
    screen._country_toggle.pressed.emit()
    await process_frame
    _check(screen._country_card.visible, "country ledger opens only when requested")
    _check_layout(screen, "country ledger open")
    screen._country_toggle.pressed.emit()
    _check(screen._trade_value.text.begins_with("+"), "monthly trade breakdown displayed")
    _check(screen._exhaustion_label.text.contains("0 / 100"), "war exhaustion displayed")
    _check(screen._province_unrest.text.contains("/ 100"), "local unrest displayed")
    _check(screen._province_fort.text.contains("/ 3"), "fort level displayed")
    screen._context_dock._buttons["economy"].pressed.emit()
    await process_frame
    _check(screen._economy_panel.visible and screen._context_dock.active_tab == "economy", "economy tab opens")
    _check_layout(screen, "economy drawer open")
    _check(screen._economy_panel._tax.text.contains("%.1f" % opening_balance["tax"]), "economy shows real tax")
    _check(screen._economy_panel._trade.text.contains("%.1f" % opening_balance["trade"]), "economy shows trade")
    _check(
        roundi(screen._economy_panel._tax_bar.value + screen._economy_panel._trade_bar.value) == 100,
        "economy bars show actual income shares"
    )
    screen._economy_panel._slider.value = 30
    _check(state.player_country()["tax_rate"] == 30, "economy tax slider changes world state")
    _check(screen._tax_value.text == "%30", "country ledger and economy stay synchronized")
    screen._economy_panel._slider.value = 25
    _check(state.player_country()["tax_rate"] == 25, "tax decision can be reversed")
    screen._context_dock.select("province")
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
    screen._context_dock._buttons["cities"].pressed.emit()
    await process_frame
    _check(screen._city_panel.visible and not screen._province_card.visible, "settlement tab replaces province panel")
    _check(
        screen._city_panel._city_buttons[1].text.contains("Tekirdağ"), "second named town shown, not cloned province"
    )
    screen._city_panel._city_buttons[1].pressed.emit()
    _check(screen._map.selected_city_id == "edirne:1", "city list selects the corresponding map marker")
    _check(
        screen._city_panel._population.text != screen._province_population.text, "city and province populations differ"
    )
    var before_city_trade: float = float(state.monthly_balance("ottomans")["trade"])
    var before_local: String = screen._province_income.text
    var before_treasury: float = float(state.player_country()["treasury"])
    var price: int = state.cities.market_cost("edirne:1")
    var forecast: float = (
        state.cities.market_gain_base("edirne:1", state.provinces["edirne"])
        * state.strategy.trade_modifier(state.player_country())
    )
    _check(
        screen._city_panel._market_button.text.contains("+%.1f/AY" % forecast), "market shows its real expected gain"
    )
    screen._city_panel._market_button.pressed.emit()
    _check(state.cities.cities["edirne:1"]["market"] == 1, "city market button upgrades live settlement")
    _check(float(state.player_country()["treasury"]) == before_treasury - price, "market button spends the listed cost")
    var actual_gain: float = float(state.monthly_balance("ottomans")["trade"]) - before_city_trade
    _check(absf(actual_gain - forecast) <= 0.11, "market forecast matches the rounded actual budget")
    _check(actual_gain > 0.0, "city upgrade changes actual budget")
    _check(screen._province_income.text != before_local, "province income details reflect the market upgrade")
    _check(screen._city_panel._market_level.text.contains("1 / 3"), "market level reflects investment")
    _check(screen._status_label.text.contains("pazarı"), "city decision explains its effect")
    var marker: Vector2 = screen._map.world_to_screen(screen._map._city_points["edirne:1"])
    _check(screen._map.city_at(marker) == "edirne:1", "settlement point can be clicked on the map")
    screen._map.select_city("edirne:0", true)
    _check(screen._city_panel.selected_city_id == "edirne:0", "map city selection updates the city drawer")
    var motion := InputEventMouseMotion.new()
    motion.position = marker
    screen._map._gui_input(motion)
    _check(screen._map.hovered_city_id == "edirne:1", "hover identifies the second settlement")
    var click := InputEventMouseButton.new()
    click.button_index = MOUSE_BUTTON_LEFT
    click.position = marker
    click.pressed = true
    screen._map._gui_input(click)
    click.pressed = false
    screen._map._gui_input(click)
    _check(screen._map.selected_city_id == "edirne:1", "map click selects the correct settlement marker")
    _check(screen._city_panel.selected_city_id == "edirne:1", "map click opens the selected city's detail")
    _check(screen._context_dock.active_tab == "cities", "map click enters the city drawer")
    screen._map.mouse_exited.emit()
    _check(screen._map.hovered_city_id == "" and screen._map.hovered_id == "", "map hover clears on exit")
    _check_layout(screen, "settlement drawer open")
    screen._context_dock.select("province")
    screen._map_mode_button.pressed.emit()
    _check(screen._map.view_mode == "unrest", "political map switches to unrest overlay")
    _check(screen._map_mode_button.text.contains("SİYASİ"), "map mode switch offers return path")
    screen._map_mode_button.pressed.emit()
    _check(screen._map.view_mode == "political", "political colors can be restored")
    screen._map.set_view_mode("bogus")
    _check(screen._map.view_mode == "political", "unknown map layer cannot corrupt state")

    screen._context_dock.select("army")
    await process_frame
    _check_layout(screen, "army drawer open")
    var source_id: String = screen.selected_army_id
    var bursa_route: Button
    for item in screen._route_list.get_children():
        if item is Button and item.text.contains("Bursa"):
            bursa_route = item
    _check(bursa_route != null, "army drawer lists reachable neighboring province")
    if bursa_route != null:
        bursa_route.pressed.emit()
        _check(screen._context_dock.active_tab == "army", "route selection stays in army drawer")
        _check(screen.selected_army_id == source_id, "friendly destination does not discard selected army")
        _check(not screen._order_button.disabled and screen._order_button.text.contains("YÜRÜ"), "friendly march works")
    screen._map.select_province("edirne")
    screen._map.select_province("constantinople")
    _check(screen.diplomatic_country_id == "byzantium", "foreign selection targets real nation")
    _check(screen._fort_button.disabled and screen._relief_button.disabled, "cannot aid or fortify foreign land")
    screen._context_dock.select("cities")
    _check(screen._city_panel._market_button.disabled, "foreign city investment is blocked")
    screen._context_dock._buttons["diplomacy"].pressed.emit()
    await process_frame
    _check(screen._diplomacy_card.visible, "foreign diplomacy has a dedicated readable drawer")
    _check_layout(screen, "diplomacy drawer open")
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
    screen._map.zoom = 1.25
    for province_id in state.province_order:
        var ids: Array = state.cities.by_province[province_id]
        var first: Vector2 = screen._map._city_points[ids[0]]
        var second: Vector2 = screen._map._city_points[ids[1]]
        _check(first.distance_to(second) >= 9.0, province_id + " has distinct city markers")
        for id in ids:
            var point: Vector2 = screen._map.world_to_screen(screen._map._city_points[id])
            _check(
                screen._map.province_at(point) == province_id, province_id + " city marker stays inside its province"
            )
            _check(screen._map.city_at(point) == id, province_id + " city marker can be individually selected")
    for country_id in state.country_order:
        _check(state.choose_country(country_id), "country selectable: " + country_id)
        screen._map.select_province(str(state.countries[country_id]["capital"]))
        await process_frame
        _check_layout(screen, "1280x720 province: " + country_id)
        screen._context_dock.select("cities")
        await process_frame
        _check_layout(screen, "1280x720 cities: " + country_id)
        _check(
            screen._city_panel.get_global_rect().grow(1).encloses(screen._city_panel._market_button.get_global_rect()),
            "market action visible in city drawer: " + country_id
        )
        screen._context_dock.select("province")
    screen.queue_free()
    await process_frame


func _test_widescreen_and_menu() -> void:
    root.content_scale_size = Vector2i(1366, 768)
    var state := WorldState.new()
    _check(state.load_campaign() and state.choose_country("ottomans"), "widescreen campaign starts")
    var screen: GameScreen = GAME_SCENE.instantiate() as GameScreen
    screen.configure(state)
    root.add_child(screen)
    await process_frame
    _check(screen.size == Vector2(1366, 768), "1366x768 scales the actual game controls")
    for tab in ["province", "cities", "army", "diplomacy", "economy"]:
        screen._context_dock.select(tab)
        await process_frame
        _check_layout(screen, "1366x768 " + tab)
    _check(
        screen._economy_panel.get_global_rect().grow(1).encloses(screen._economy_panel._slider.get_global_rect()),
        "1366x768 economy tax control is on screen"
    )
    screen._country_toggle.pressed.emit()
    await process_frame
    _check_layout(screen, "1366x768 country ledger")
    screen._country_toggle.pressed.emit()
    screen._strategy_toggle.pressed.emit()
    await process_frame
    _check_layout(screen, "1366x768 strategy cabinet")
    screen._set_speed(3)
    var before: int = state.elapsed_days
    for tick in range(4):
        screen._process(0.25)
    _check(state.elapsed_days > before, "time controls advance the live simulation")
    screen._set_speed(0)
    _check(screen.speed == 0, "pause control stops time")
    screen.queue_free()
    await process_frame

    var menu: MainMenu = MENU_SCENE.instantiate() as MainMenu
    menu.configure(state)
    root.add_child(menu)
    await process_frame
    _check(menu.size == Vector2(1366, 768), "main menu follows 1366x768 viewport")
    _check(menu._country_option.item_count == state.country_order.size(), "main menu lists all playable states")
    _check(menu._country_info.text.contains("Başkent"), "main menu shows a live country profile")
    menu.queue_free()
    await process_frame
    root.content_scale_size = Vector2i(1280, 720)
    await process_frame


func _check_layout(screen: GameScreen, context: String) -> void:
    var cards: Array[PanelContainer] = []
    for child in screen.get_children():
        if child is PanelContainer and child.visible:
            cards.append(child)
            var minimum: Vector2 = child.get_combined_minimum_size()
            _check(child.size.x + 0.5 >= minimum.x and child.size.y + 0.5 >= minimum.y, context + " card fits")
    for i in range(cards.size()):
        for j in range(i + 1, cards.size()):
            _check(
                not cards[i].get_global_rect().intersects(cards[j].get_global_rect()), context + " cards don't overlap"
            )
    var bounds: Rect2 = screen.get_global_rect()
    _check(screen._strategy_toggle.get_global_rect().end.x <= bounds.end.x - 16.0, context + " top bar stays visible")
    for button in [screen._country_toggle, screen._map_mode_button, screen._strategy_toggle]:
        _check_button_text(button, context)
    for tab_button in screen._context_dock._buttons.values():
        _check_button_text(tab_button, context)
    for speed_button in screen._speed_buttons.values():
        _check_button_text(speed_button, context)
    _check(
        not screen._province_card.visible or screen._relief_button.get_global_rect().end.y <= bounds.end.y - 74.0,
        context + " province actions remain visible"
    )
    for card in cards:
        _check(
            not card.get_global_rect().has_point(bounds.position + bounds.size * Vector2(0.55, 0.47)),
            context + " central map remains visible"
        )


func _check_button_text(button: Button, context: String) -> void:
    var width: float = (
        button
        . get_theme_font("font")
        . get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size"))
        . x
    )
    var style: StyleBox = button.get_theme_stylebox("normal")
    var available: float = button.size.x - style.get_content_margin(SIDE_LEFT) - style.get_content_margin(SIDE_RIGHT)
    _check(width <= available + 1.0, context + " button text fits: " + button.text)


func _check(ok: bool, description: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", description)
