extends SceneTree
## Simulation Quality & Balance v1: decade outcomes and controlled existing
## commands, not historic population/army estimates or graphical performance.
## godot --headless --path . --script res://tests/test_balance.gd

const SAVE := "user://tests/grand_dominion_balance.json"
var failures: int = 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    _test_starting_economies_and_legacy_values()
    _test_defensive_navy_and_paid_recovery()
    _test_early_ai_peace()
    _test_artillery_siege()
    _test_decade_and_disk_checkpoints()
    _test_severe_economic_shock()
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE.get_basename() + ".backup.json"))
    print("GRAND DOMINION BALANCE TESTS: ", "PASS" if failures == 0 else "%d FAILED" % failures)
    quit(0 if failures == 0 else 1)


func _world(scenario_id: String, observer: String) -> WorldState:
    var state := WorldState.new()
    if not state.load_campaign(ScenarioCatalog.path_for(scenario_id)) or not state.choose_country(observer):
        _check(false, "cannot open balance scenario %s as %s" % [scenario_id, observer])
        return null
    return state


func _test_starting_economies_and_legacy_values() -> void:
    var west: WorldState = _world(ScenarioCatalog.DEFAULT_ID, "england")
    var marmara: WorldState = _world(ScenarioCatalog.MARMARA_ID, "ottomans")
    _check(west.countries.size() == 23 and west.provinces.size() == 50, "default geography stays at 23/50")
    _check(marmara.countries.size() == 2 and marmara.provinces.size() == 11, "source slice stays at 2/11")
    _check(float(west.monthly_balance("scotland")["net"]) > 0.0, "Scottish starting budget can fund upkeep")
    _check(float(west.monthly_balance("byzantium")["net"]) >= -0.1, "western Byzantine deficit is bounded")
    _check(float(marmara.monthly_balance("byzantium")["net"]) >= 0.0, "source Byzantine cell is viable at peace")
    _check(
        (
            marmara.cities.cities["istanbul_byz:0"]["market"] == 3
            and int(marmara.provinces["istanbul_byz"]["production"]) == 12
        ),
        "source capital uses authored economic weights, not polygon area as output"
    )
    _check(
        not west.to_save_data()["provinces"]["lothian"].has("production"),
        "schema-1 saves do not claim to store a historical production estimate"
    )

    # Source-based v6 saves DO store old production and markets. A rebalanced
    # scenario must not silently rewrite an existing campaign's paid choices.
    var old_v6: Dictionary = marmara.to_save_data()
    old_v6["save_version"] = 6
    old_v6.erase("treaties")
    old_v6.erase("ai_goals")
    old_v6["provinces"]["istanbul_byz"]["production"] = 2
    old_v6["cities"]["istanbul_byz:0"]["market"] = 1
    var restored: WorldState = _world(ScenarioCatalog.MARMARA_ID, "ottomans")
    _check(restored.apply_save_data(old_v6), "old v6 source campaign is still loadable")
    _check(
        (
            int(restored.provinces["istanbul_byz"]["production"]) == 2
            and int(restored.cities.cities["istanbul_byz:0"]["market"]) == 1
        ),
        "existing source campaign keeps its original production and city markets"
    )
    _check(
        (
            restored.to_save_data()["provinces"] == old_v6["provinces"]
            and restored.to_save_data()["cities"] == old_v6["cities"]
            and restored.to_save_data()["save_version"] == 7
        ),
        "old v6 source numeric values survive upgrade to v7"
    )


func _test_defensive_navy_and_paid_recovery() -> void:
    var state: WorldState = _world(ScenarioCatalog.DEFAULT_ID, "england")
    state.countries["france"]["treasury"] = 300.0
    NavalAIDirector.ai_monthly(state, state.naval)
    var fleet_id: String = state.naval.fleet_for_port(state, "normandy", "france")
    _check(fleet_id != "", "solvent coastal AI funds a real home-port defense galley")
    _check(
        fleet_id != "" and int(state.naval.fleets[fleet_id]["ships"]["galleys"]) == 1,
        "peacetime ship cap is one rather than an unchecked fleet build"
    )
    _check(
        float(state.countries["france"]["treasury"]) == 276.0 and state.naval.monthly_upkeep("france") == 0.4,
        "defensive galley pays the same purchase cost and upkeep as a player ship"
    )
    NavalAIDirector.ai_monthly(state, state.naval)
    _check(state.naval.fleets.size() == 1, "second monthly decision does not spam idle galleys")
    state.advance_days(7)
    _check(state.naval.fleets[fleet_id]["berth"] == "normandy", "peacetime AI does not fake a blockade")
    var poor: WorldState = _world(ScenarioCatalog.DEFAULT_ID, "england")
    poor.countries["france"]["treasury"] = 40.0
    NavalAIDirector.ai_monthly(poor, poor.naval)
    _check(poor.naval.fleets.is_empty(), "low-reserve AI cannot buy a prestige fleet")

    var defeated: WorldState = _world(ScenarioCatalog.DEFAULT_ID, "england")
    var standing_treasury: float = float(defeated.countries["burgundy"]["treasury"])
    defeated.diplomacy.recruit_monthly(defeated)
    _check(
        float(defeated.countries["burgundy"]["treasury"]) == standing_treasury,
        "AI does not recruit another army while the existing 4,200 troops stand"
    )
    defeated.armies.erase(defeated.army_at("dijon"))
    var before_treasury: float = float(defeated.countries["burgundy"]["treasury"])
    var before_population: int = int(defeated.provinces["dijon"]["population"])
    defeated.diplomacy.recruit_monthly(defeated)
    var rebuilt_id: String = defeated.army_at("dijon")
    _check(rebuilt_id != "", "peaceful AI can rebuild an eliminated field army")
    _check(
        rebuilt_id != "" and defeated.armies[rebuilt_id]["soldiers"] == 1000,
        "AI uses one existing 1,000-infantry recruitment order"
    )
    _check(
        (
            float(defeated.countries["burgundy"]["treasury"]) == before_treasury - WorldState.RECRUIT_COST
            and int(defeated.provinces["dijon"]["population"]) == before_population - WorldState.RECRUIT_SIZE
        ),
        "AI reconstruction charges treasury and parent city population"
    )
    defeated.diplomacy.recruit_monthly(defeated)
    defeated.diplomacy.recruit_monthly(defeated)
    _check(
        int(defeated.armies[rebuilt_id]["soldiers"]) == 3000,
        "threatened AI raises a third paid defensive unit when reserve permits"
    )
    _check(_roundtrip(defeated), "reconstructed army survives v6 disk save")
    poor.armies.erase(poor.army_at("dijon"))
    poor.countries["burgundy"]["treasury"] = 30.0
    poor.diplomacy.recruit_monthly(poor)
    _check(poor.army_at("dijon") == "", "a deficit/low-reserve AI cannot mint free soldiers")
    var player: WorldState = _world(ScenarioCatalog.DEFAULT_ID, "burgundy")
    player.armies.erase(player.army_at("dijon"))
    player.diplomacy.recruit_monthly(player)
    _check(player.army_at("dijon") == "", "automatic rebuild never overrides player recruitment")
    _check(player.recruit_in_province("dijon"), "player can use the identical paid recruitment action")


func _test_early_ai_peace() -> void:
    var state: WorldState = _world(ScenarioCatalog.DEFAULT_ID, "england")
    _check(state.diplomacy._declare_for(state, "france", "burgundy"), "two AI states start a real border war")
    _check(
        state._issue_order_for(state.army_at("paris"), "flanders", "france"),
        "field army receives a legitimate border order"
    )
    state.advance_days(14)
    _check(state.provinces["flanders"]["owner"] == "france", "first offensive captures actual territory")
    _check(
        not state.diplomacy.is_at_war("france", "burgundy") and state.get_country_provinces("burgundy").size() == 1,
        "AI-AI peace closes on a scored result before erasing the beaten state"
    )
    var pair: String = WarDirector.pair_key("france", "burgundy")
    _check(
        int(state.diplomacy.truces.get(pair, 0)) == state.elapsed_days + WarDirector.TRUCE_DAYS,
        "scored AI peace keeps the established 90-day truce, not a hidden rule"
    )
    _check(_roundtrip(state), "scored AI peace with surviving state round-trips")
    var player: WorldState = _world(ScenarioCatalog.DEFAULT_ID, "france")
    _check(player.diplomacy.declare_war(player, "burgundy"), "player can declare a real border war")
    player.diplomacy.wars[WarDirector.pair_key("france", "burgundy")]["score"] = 25
    player.advance_days(21)
    _check(player.diplomacy.is_at_war("france", "burgundy"), "player war is never auto-peaced")


func _test_artillery_siege() -> void:
    # Ottoman/Byzantine siege baselines are intentionally the original pair.
    for scenario_id in [ScenarioCatalog.DEFAULT_ID, ScenarioCatalog.MARMARA_ID]:
        var plain: int = _siege_days(scenario_id, false)
        var with_artillery: int = _siege_days(scenario_id, true)
        _check(plain >= 40 and plain < 60, scenario_id + " remains a supplied, non-instant siege")
        _check(
            with_artillery > 14 and with_artillery <= 30 and with_artillery < plain,
            scenario_id + " artillery helps substantially without instant surrender"
        )
        print("BALANCE SIEGE: %s 200-artillery fixture %d -> %d days" % [scenario_id, plain, with_artillery])


func _siege_days(scenario_id: String, artillery: bool) -> int:
    var state: WorldState = _world(scenario_id, "ottomans")
    var target: String = "istanbul_byz" if scenario_id == ScenarioCatalog.MARMARA_ID else "constantinople"
    var origin: String = "istanbul_eu_ot" if scenario_id == ScenarioCatalog.MARMARA_ID else "edirne"
    var army_id: String = state.army_at("edirne_ot" if scenario_id == ScenarioCatalog.MARMARA_ID else origin)
    var army: Dictionary = state.armies[army_id]
    army["province"] = origin  # Both fixtures stage on owned adjacent land.
    state.provinces[target]["fort"] = 1
    if artillery:
        army["composition"]["infantry"] = int(army["composition"]["infantry"]) - 200
        army["composition"]["artillery"] = 200
    if not state.diplomacy.declare_war(state, "byzantium") or not state.issue_order(army_id, target):
        return -1
    var travel: int = int(army["days_left"])
    for _step in range(travel):
        state.advance_day()
        _decline_event(state)
    if not state.sieges.sieges.has(target):
        return -1
    var start: int = state.elapsed_days
    for _step in range(60):
        state.advance_day()
        _decline_event(state)
        if not state.sieges.sieges.has(target):
            return state.elapsed_days - start if state.provinces[target]["owner"] == "ottomans" else -1
    return -1


func _test_decade_and_disk_checkpoints() -> void:
    # Preserve the original two-scenario decade fixtures; Britain has a new
    # independent simulation/disk continuation test.
    for scenario_id in [ScenarioCatalog.DEFAULT_ID, ScenarioCatalog.MARMARA_ID]:
        var observers: Array[String] = ["england", "ottomans"]
        if scenario_id == ScenarioCatalog.MARMARA_ID:
            observers = ["byzantium", "ottomans"]
        for observer in observers:
            var state: WorldState = _world(scenario_id, observer)
            var target_year: int = state.year + 10
            var start_month: int = state.month
            var start_day: int = state.day
            var checkpoint_ok: bool = false
            var negative_alive_country_months: int = 0
            for _step in range(10 * 366 + 1):
                if state.year == target_year and state.month == start_month and state.day == start_day:
                    break
                state.advance_day()
                _decline_event(state)
                if state.day == 1:
                    for country_id in state.country_order:
                        if (
                            state.active_capital(country_id) != ""
                            and float(state.countries[country_id]["treasury"]) < 0.0
                        ):
                            negative_alive_country_months += 1
                if state.year == target_year - 5 and state.month == start_month and state.day == start_day:
                    checkpoint_ok = _roundtrip(state, false)
                    var restored: WorldState = SaveManager.load_campaign(SAVE)
                    checkpoint_ok = (
                        checkpoint_ok and restored != null and restored.to_save_data() == state.to_save_data()
                    )
                    var mirror: WorldState = _world(scenario_id, observer)
                    if checkpoint_ok and mirror.apply_save_data(state.to_save_data()):
                        mirror.advance_days(60)
                        restored.advance_days(60)
                        checkpoint_ok = checkpoint_ok and mirror.to_save_data() == restored.to_save_data()
            _check(checkpoint_ok, scenario_id + "/" + observer + " five-year disk/60-day AI continuation")
            _check(
                negative_alive_country_months == 0,
                scenario_id + "/" + observer + " has no negative treasury in any living country-month"
            )
            _check(
                state.year == target_year and state.month == start_month and state.day == start_day,
                scenario_id + "/" + observer + " reached an exact ten-year anniversary"
            )
            if scenario_id == ScenarioCatalog.DEFAULT_ID:
                _check(
                    state.active_capital("scotland") != "" and float(state.countries["scotland"]["treasury"]) >= 0,
                    observer + " passive run does not bankrupt Scotland"
                )
                var ships: int = 0
                for fleet in state.naval.fleets.values():
                    ships += int(fleet["ships"]["galleys"]) + int(fleet["ships"]["transports"])
                _check(ships >= 1, observer + " passive campaign has funded coastal defense")
            elif observer == "ottomans":
                _check(
                    state.active_capital("byzantium") != "" and float(state.countries["byzantium"]["treasury"]) >= 0,
                    "source AI Byzantium can pay its peacetime bills when the Ottoman player remains passive"
                )
            var saved: Dictionary = state.to_save_data()
            var corrupt: Dictionary = saved.duplicate(true)
            corrupt["countries"][observer]["treasury"] = -1000000001.0
            _check(not state.apply_save_data(corrupt), "decade end refuses out-of-range treasury")
            _check(state.to_save_data() == saved, "malformed decade save never partially mutates live state")
            print(
                (
                    "BALANCE DECADE: %s/%s %d days, treasury %.1f"
                    % [scenario_id, observer, state.elapsed_days, float(state.countries[observer]["treasury"])]
                )
            )


func _test_severe_economic_shock() -> void:
    var state: WorldState = _world(ScenarioCatalog.MARMARA_ID, "ottomans")
    var country: Dictionary = state.countries["byzantium"]
    country["treasury"] = -80.0
    country["stability"] = 20.0
    country["tax_rate"] = 35
    state.provinces["istanbul_byz"]["unrest"] = 85.0
    var revolts: Array[String] = []
    state.strategy_event.connect(
        func(report: Dictionary) -> void:
            if report.get("type", "") == "revolt":
                revolts.append(str(report["province"]))
    )
    for _step in range(730):
        state.advance_day()
        _decline_event(state)
    _check(float(country["treasury"]) < 0.0, "an imposed severe loss can still produce persistent debt")
    _check("istanbul_byz" in revolts, "severe unrest still causes an actual city revolt")
    _check(
        0.0 <= float(country["stability"]) and float(country["stability"]) <= 100.0, "stress stability remains bounded"
    )
    _check(_roundtrip(state), "two-year unrest/debt stress checkpoint is saveable")
    print(
        (
            "BALANCE STRESS: -80 D / 20 stability; 730d treasury %.1f, stability %.1f, revolts %d"
            % [float(country["treasury"]), float(country["stability"]), revolts.size()]
        )
    )


func _roundtrip(state: WorldState, check_equality: bool = true) -> bool:
    if not SaveManager.save_campaign(state, SAVE):
        return false
    var reloaded: WorldState = SaveManager.load_campaign(SAVE)
    return reloaded != null and (not check_equality or reloaded.to_save_data() == state.to_save_data())


func _decline_event(state: WorldState) -> void:
    if state.events.pending_id != "" and not state.events.choose(state, "decline"):
        _check(false, "fictional pending event should have a decline option")


func _check(condition: bool, description: String) -> void:
    if not condition:
        failures += 1
        printerr("FAIL: ", description)
