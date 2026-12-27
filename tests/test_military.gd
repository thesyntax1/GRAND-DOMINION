extends SceneTree
## Run with: godot --headless --path . --script res://tests/test_military.gd

const TEST_SAVE := "user://tests/grand_dominion_military.json"
var failures: int = 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    _test_routes_and_recruitment()
    _test_attack_and_save()
    _test_defense_and_supply()
    _test_combat_modifiers()
    _test_retreat_and_merge()
    await _test_screen()
    DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE.get_basename() + ".backup.json"))
    print("GRAND DOMINION MILITARY TESTS: ", "PASS" if failures == 0 else "%d FAILED" % failures)
    quit(0 if failures == 0 else 1)


func _new_world(country_id: String = "ottomans") -> WorldState:
    var state := WorldState.new()
    _check(state.load_campaign(), "scenario and military routes load")
    _check(state.choose_country(country_id), "chosen country: " + country_id)
    return state


func _test_routes_and_recruitment() -> void:
    var state: WorldState = _new_world()
    _check(state.armies.size() == 23, "each country begins with one army")
    for country_id in state.country_order:
        var capital: String = str(state.countries[country_id]["capital"])
        var id: String = state.army_at(capital)
        _check(id != "" and state.armies[id]["owner"] == country_id, "starting army at " + capital)
    for province_id in state.province_order:
        _check(not state.neighbors_of(province_id).is_empty(), "province has route: " + province_id)
        for neighbor in state.neighbors_of(province_id):
            _check(
                state.route_type(neighbor, province_id) == state.route_type(province_id, neighbor), "route symmetric"
            )
    _check(state.route_type("london", "paris") == "", "English Channel is not a land route")
    _check(state.route_type("sicily", "tunis") == "", "open sea is not a crossing")
    _check(state.route_type("edirne", "bursa") == "strait", "Marmara crossing is explicitly marked")
    _check(state.route_type("edirne", "constantinople") == "land", "adjacent land attack exists")
    _check(
        state.defense_multiplier("constantinople") > state.defense_multiplier("ankara"), "urban terrain defends better"
    )
    var id: String = state.army_at("edirne")
    var distant: Dictionary = state.order_preview(id, "paris")
    _check(not distant["allowed"] and not state.issue_order(id, "paris"), "non-neighbor attack rejected")
    _check(not state.issue_order(state.army_at("london"), "wessex"), "cannot command another country's army")
    _check(state.army_supply(id) > 0.99, "capital force begins supplied")
    var old_soldiers: int = int(state.armies[id]["soldiers"])
    var old_people: int = int(state.provinces["edirne"]["population"])
    var old_treasury: float = float(state.player_country()["treasury"])
    var old_upkeep: float = float(state.monthly_balance("ottomans")["expenses"])
    _check(
        state.can_recruit_in_province("edirne") and state.recruit_in_province("edirne"), "recruitment succeeds at home"
    )
    _check(int(state.armies[id]["soldiers"]) == old_soldiers + 1000, "recruits join existing army")
    _check(int(state.provinces["edirne"]["population"]) == old_people - 1000, "recruitment costs population")
    _check(float(state.player_country()["treasury"]) == old_treasury - 20.0, "recruitment costs treasury")
    _check(float(state.monthly_balance("ottomans")["expenses"]) > old_upkeep, "army upkeep increases expenses")
    _check(not state.recruit_in_province("paris"), "cannot recruit in foreign province")
    var crossing: Dictionary = state.order_preview(id, "bursa")
    _check(not state.order_preview(id, "constantinople")["allowed"], "foreign attack requires a war")
    _check(state.diplomacy.declare_war(state, "byzantium"), "neighboring state can be declared on")
    var land: Dictionary = state.order_preview(id, "constantinople")
    _check(crossing["allowed"] and land["allowed"] and crossing["days"] > land["days"], "strait takes longer than land")
    _check(state.issue_order(id, "bursa"), "friendly crossing can be ordered")
    _check(not state.issue_order(id, "constantinople"), "army cannot accept second order in transit")
    _check(not state.can_recruit_in_province("edirne"), "marching army cannot be reinforced")
    state.advance_days(int(crossing["days"]))
    _check(state.armies[id]["province"] == "bursa", "friendly march changes army location on arrival")
    _check(state.provinces["bursa"]["owner"] == "ottomans", "friendly march does not change ownership")


func _test_attack_and_save() -> void:
    var state: WorldState = _new_world()
    var id: String = state.army_at("edirne")
    var old_income: float = float(state.monthly_balance("ottomans")["income"])
    _check(state.diplomacy.declare_war(state, "byzantium"), "war declaration precedes a battle")
    var travel: int = int(state.order_preview(id, "constantinople")["days"])
    _check(state.issue_order(id, "constantinople"), "player orders a neighboring attack")
    _check(SaveManager.save_campaign(state, TEST_SAVE), "version 6 save during a march")
    var saved: String = FileAccess.get_file_as_string(TEST_SAVE)
    _check(
        saved.contains('"save_version": 6') and not saved.contains('"parts"') and not saved.contains('"land_routes"'),
        "save includes armies but not static geometry or route graph"
    )
    var resumed: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(resumed != null, "march can be reloaded")
    if resumed == null:
        return
    _check(resumed.armies[id]["destination"] == "constantinople", "destination persists")
    _check(int(resumed.armies[id]["days_left"]) == travel, "remaining days persist")
    state.advance_days(travel - 1)
    resumed.advance_days(travel - 1)
    _check(state.provinces["constantinople"]["owner"] == "byzantium", "no instant conquest before arrival")
    _check(
        state.armies[id]["province"] == "edirne" and state.armies[id]["days_left"] == 1,
        "army remains at source en route"
    )
    state.advance_day()
    resumed.advance_day()
    _check(state.to_save_data() == resumed.to_save_data(), "resumed battle resolves deterministically")
    _check(state.provinces["constantinople"]["owner"] == "ottomans", "battle captures enemy province")
    _check(state.armies[id]["province"] == "constantinople", "victorious army occupies captured province")
    _check(int(state.armies[id]["soldiers"]) < 7800, "battle inflicts attacker casualties")
    _check(state.army_at("edirne") == "", "army no longer occupies its old province")
    _check(
        state.active_capital("byzantium") == "" and not state.armies.has("a2"), "eliminated country loses hub and force"
    )
    _check(float(state.monthly_balance("ottomans")["income"]) > old_income, "conquest raises victor's tax income")
    _check(float(state.monthly_balance("byzantium")["income"]) == 0.0, "conquest removes defeated tax income")
    var report: Dictionary = state.last_military_report
    _check(
        report["outcome"] == "captured" and report["attacker_losses"] > 0,
        "battle result reports victory and casualties"
    )
    _check(report["attack_power"] > report["defense_power"], "battle result follows strength calculation")
    _check(not state.issue_order(id, "sicily"), "captured army still cannot teleport")

    _check(SaveManager.save_campaign(state, TEST_SAVE), "captured province can be saved")
    var backup_path: String = TEST_SAVE.get_basename() + ".backup.json"
    _check(FileAccess.file_exists(backup_path), "previous valid save remains as a backup")
    var previous: WorldState = SaveManager.load_campaign(backup_path)
    _check(previous != null and previous.armies[id]["destination"] == "constantinople", "backup retains earlier march")
    var restored: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(restored != null and restored.to_save_data() == state.to_save_data(), "captured owner and army load intact")
    if restored == null:
        return
    var baseline: Dictionary = restored.to_save_data()
    var malformed: Dictionary = baseline.duplicate(true)
    malformed["armies"][id]["soldiers"] = -3
    _check(not restored.apply_save_data(malformed), "negative troops rejected")
    _check(restored.to_save_data() == baseline, "invalid save does not mutate live state")
    malformed = baseline.duplicate(true)
    malformed["armies"][id]["province"] = "london"
    _check(not restored.apply_save_data(malformed), "army in foreign province rejected")
    malformed = baseline.duplicate(true)
    malformed["armies"][id]["destination"] = "london"
    malformed["armies"][id]["days_left"] = 4
    _check(not restored.apply_save_data(malformed), "non-neighbor saved order rejected")
    malformed = baseline.duplicate(true)
    malformed["next_army_id"] = 2
    _check(not restored.apply_save_data(malformed), "reused army ID rejected")
    _check(restored.to_save_data() == baseline, "multiple invalid saves remain atomic")

    var legacy: Dictionary = _new_world().to_save_data()
    legacy["save_version"] = 1
    legacy.erase("armies")
    legacy.erase("next_army_id")
    _check(restored.apply_save_data(legacy), "version 1 campaign migrates instead of being discarded")
    _check(
        restored.armies.size() == 23 and restored.to_save_data()["save_version"] == 6,
        "legacy migration seeds troops and upgrades"
    )

    var broken: FileAccess = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
    broken.store_string("{broken primary")
    broken.close()
    var fallback: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(
        fallback != null and fallback.provinces["constantinople"]["owner"] == "byzantium",
        "corrupt primary loads prior backup"
    )
    _check(SaveManager.save_campaign(state, TEST_SAVE), "saving after fallback replaces corrupt primary")
    previous = SaveManager.load_campaign(backup_path)
    _check(
        previous != null and previous.armies[id]["destination"] == "constantinople",
        "good backup is not replaced by corrupt primary"
    )


func _test_defense_and_supply() -> void:
    var weaker: WorldState = _new_world("byzantium")
    var id: String = weaker.army_at("constantinople")
    _check(weaker.diplomacy.declare_war(weaker, "ottomans"), "Byzantium can declare on a neighbor")
    var travel: int = int(weaker.order_preview(id, "edirne")["days"])
    _check(weaker.issue_order(id, "edirne"), "smaller state can attempt an attack")
    weaker.advance_days(travel)
    _check(weaker.last_military_report["outcome"] == "repelled", "strong defense repels weak attack")
    _check(weaker.provinces["edirne"]["owner"] == "ottomans", "failed attack does not change owner")
    _check(not weaker.armies.has(id) or int(weaker.armies[id]["soldiers"]) < 3000, "failed attack still causes losses")
    _check(
        weaker.last_military_report["attack_power"] <= weaker.last_military_report["defense_power"],
        "defeat follows strength calculation"
    )

    var isolated: WorldState = _new_world("burgundy")
    _check(
        isolated.army_at("flanders") == "" and isolated.recruit_in_province("flanders"),
        "new army can be raised in a second province"
    )
    var isolated_id: String = isolated.army_at("flanders")
    var factor: float = isolated.army_supply(isolated_id)
    _check(factor < 0.99 and factor > 0.0, "fragmented holdings lose supply connection")
    var before: int = int(isolated.armies[isolated_id]["soldiers"])
    isolated.advance_days(31)
    _check(int(isolated.armies[isolated_id]["soldiers"]) < before, "poor supply causes monthly attrition")
    _check(isolated.last_monthly_report["attrition"] > 0, "attrition appears in monthly report")
    isolated.countries["burgundy"]["treasury"] = -5
    _check(isolated.army_supply(isolated_id) < factor, "bankruptcy further reduces supply")
    _check(not isolated.can_recruit_in_province("flanders"), "cannot recruit with an empty treasury")
    var well_supplied: WorldState = _new_world()
    var home_id: String = well_supplied.army_at("edirne")
    _set_troops(well_supplied.armies[home_id], well_supplied.supply_capacity("edirne") * 2)
    _check(well_supplied.army_supply(home_id) < 0.6, "overstacking exceeds local supply capacity")


func _test_combat_modifiers() -> void:
    var hills: WorldState = _new_world("france")
    _check(hills.diplomacy.declare_war(hills, "burgundy"), "France and Burgundy may fight")
    var id: String = hills.army_at("paris")
    _check(hills.issue_order(id, "dijon"), "France can attack adjacent Dijon")
    hills.advance_days(6)
    _check(hills.last_military_report["outcome"] == "repelled", "hills stop the starting French army")

    var plains: WorldState = _new_world("france")
    _check(plains.diplomacy.declare_war(plains, "burgundy"), "same war can start on plains")
    plains.provinces["dijon"]["terrain"] = "plains"  # Same armies, only the defender's terrain changes.
    id = plains.army_at("paris")
    var days: int = int(plains.order_preview(id, "dijon")["days"])
    _check(plains.issue_order(id, "dijon"), "same attack can be ordered on plains")
    plains.advance_days(days)
    _check(plains.last_military_report["outcome"] == "captured", "plains change the battle result")

    var bankrupt: WorldState = _new_world("france")
    _check(bankrupt.diplomacy.declare_war(bankrupt, "burgundy"), "same war can start without supply")
    bankrupt.provinces["dijon"]["terrain"] = "plains"
    bankrupt.countries["france"]["treasury"] = -1
    id = bankrupt.army_at("paris")
    days = int(bankrupt.order_preview(id, "dijon")["days"])
    _check(bankrupt.issue_order(id, "dijon"), "same attack can be ordered with poor supply")
    bankrupt.advance_days(days)
    _check(bankrupt.last_military_report["outcome"] == "repelled", "lost supply changes the battle result")
    _check(
        bankrupt.last_military_report["attack_power"] < plains.last_military_report["attack_power"],
        "combat calculation records lower attack power when undersupplied"
    )


func _test_retreat_and_merge() -> void:
    var state: WorldState = _new_world("austria")
    _check(state.diplomacy.declare_war(state, "hungary"), "Austria can declare war on Hungary")
    var attacker: String = state.army_at("vienna")
    var defender: String = state.army_at("buda")
    state.provinces["vienna"]["infrastructure"] = 3
    _set_troops(state.armies[attacker], 11000)
    _set_troops(state.armies[defender], 8000)
    var travel: int = int(state.order_preview(attacker, "buda")["days"])
    _check(state.issue_order(attacker, "buda"), "attack on a defended neighbor")
    state.advance_days(travel)
    _check(state.last_military_report["outcome"] == "captured", "favorable attack captures province")
    _check(
        state.last_military_report["defender_retreat"] == "transylvania",
        "surviving defender retreats to owned neighbor"
    )
    _check(state.armies[defender]["province"] == "transylvania", "retreat changes troop position")
    _check(state.active_capital("hungary") == "transylvania", "surviving country receives a temporary supply hub")
    _check(state.army_supply(defender) < 1.0, "lost original capital weakens remaining supply")
    _check(state.armies[defender]["soldiers"] < 8000, "retreating troops take losses")
    _check(
        state.armies[attacker]["province"] == "buda" and state.provinces["buda"]["owner"] == "austria",
        "attacker holds the prize"
    )

    var merge: WorldState = _new_world()
    var origin_id: String = merge.army_at("edirne")
    _check(merge.recruit_in_province("sofia"), "second army can be formed")
    var destination_id: String = merge.army_at("sofia")
    var start_count: int = int(merge.armies[origin_id]["soldiers"]) + int(merge.armies[destination_id]["soldiers"])
    travel = int(merge.order_preview(origin_id, "sofia")["days"])
    _check(merge.issue_order(origin_id, "sofia"), "friendly march can be ordered")
    merge.advance_days(travel)
    _check(
        merge.army_at("sofia") == destination_id and not merge.armies.has(origin_id),
        "friendly armies merge without duplicate stack"
    )
    _check(int(merge.armies[destination_id]["soldiers"]) == start_count, "merge preserves troop totals")
    _check(merge.last_military_report["result_army_id"] == destination_id, "selection can follow merged army")


func _set_troops(army: Dictionary, count: int) -> void:
    army["soldiers"] = count
    MilitaryDirector.initial_formation(army, count, true)


func _test_screen() -> void:
    var state: WorldState = _new_world()
    var screen: GameScreen = preload("res://scenes/world_map/game_screen.tscn").instantiate() as GameScreen
    screen.configure(state)
    root.add_child(screen)
    await process_frame
    screen._context_dock.select("army")
    await process_frame
    for child in screen.get_children():
        if child is PanelContainer and child.visible:
            var minimum: Vector2 = child.get_combined_minimum_size()
            _check(
                child.size.x + 0.5 >= minimum.x and child.size.y + 0.5 >= minimum.y, "military UI card fits 1280x720"
            )
    _check(screen._army_summary.size.x > 280.0, "army status has visible width in the command drawer")
    _check(screen._status_label.size.x > 600.0, "battle reports have room between sidebars")
    var id: String = state.army_at("edirne")
    _check(
        screen.selected_army_id == id and screen._map.command_source_id == "edirne",
        "capital army is selected and shown on map"
    )
    _check(screen._order_button.disabled, "cannot move without selecting a target")
    screen._map.select_province("paris")
    _check(screen._order_button.disabled and screen._recruit_button.disabled, "distant foreign province has no actions")
    screen._map.select_province("constantinople")
    _check(
        screen.selected_army_id == id and not screen._declare_button.disabled,
        "neighbor country can be selected for war"
    )
    _check(screen._order_button.disabled, "attack is disabled until formal war declaration")
    screen._declare_selected_war()
    _check(
        not screen._order_button.disabled and screen._war_summary.text.contains("SAVAŞ"), "declaration enables attack"
    )
    _check(screen._order_button.text.contains("SALDIR"), "attack command is clearly labeled")
    _check(screen._recruit_button.disabled, "cannot recruit in enemy province")
    var travel: int = int(state.order_preview(id, "constantinople")["days"])
    screen._order_selected()
    _check(
        screen._order_button.disabled and screen._army_summary.text.contains("gün"), "order shows remaining travel time"
    )
    state.advance_days(travel)
    _check(state.provinces["constantinople"]["owner"] == "ottomans", "screen command changes map ownership")
    _check(screen._province_owner.text.contains("Osmanlı"), "inspector refreshes after conquest")
    _check(screen._map.command_source_id == "constantinople", "map source follows victorious army")
    _check(not screen._recruit_button.disabled, "conquered province now allows recruitment")
    _check(screen._status_label.text.contains("savaş sona erdi"), "eliminated country and end of war shown to player")
    screen.queue_free()
    await process_frame


func _check(ok: bool, description: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", description)
