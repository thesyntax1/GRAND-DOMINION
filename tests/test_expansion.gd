extends SceneTree
## Military & Naval Expansion v1 acceptance and persistence tests.
## Run with: godot --headless --path . --script res://tests/test_expansion.gd

const TEST_SAVE := "user://tests/grand_dominion_expansion.json"
var failures: int = 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    _test_v5_upgrade()
    _test_save_rejections()
    _test_formation_math()
    _test_transports_and_sea_war()
    _test_fortified_landing()
    _test_blockade_and_sea_battle()
    _test_naval_endurance()
    _test_siege()
    _test_siege_pressure_and_starvation()
    _test_ai_decisions()
    _test_long_campaigns()
    DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE.get_basename() + ".backup.json"))
    print("GRAND DOMINION EXPANSION TESTS: ", "PASS" if failures == 0 else "%d FAILED" % failures)
    quit(0 if failures == 0 else 1)


func _new_world(country: String = "ottomans", source: bool = false) -> WorldState:
    var state := WorldState.new()
    var scenario_id: String = ScenarioCatalog.MARMARA_ID if source else ScenarioCatalog.DEFAULT_ID
    _check(state.load_campaign(ScenarioCatalog.path_for(scenario_id)), "load campaign: " + scenario_id)
    _check(state.choose_country(country), "select nation: " + country)
    return state


func _roundtrip(state: WorldState, label: String) -> WorldState:
    _check(SaveManager.save_campaign(state, TEST_SAVE), label + ": disk save")
    var loaded: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(loaded != null, label + ": disk load")
    if loaded != null:
        _check(loaded.to_save_data() == state.to_save_data(), label + ": state equals JSON round-trip")
    return loaded


func _test_v5_upgrade() -> void:
    for source in [false, true]:
        var original: WorldState = _new_world("ottomans", source)
        var legacy: Dictionary = original.to_save_data()
        legacy["save_version"] = 5
        legacy.erase("fleets")
        legacy.erase("next_fleet_id")
        legacy.erase("sieges")
        for province in legacy["provinces"].values():
            province.erase("port")
        for army in legacy["armies"].values():
            for field in ["composition", "morale", "discipline", "commander", "embarked_on"]:
                army.erase(field)
        # A v5 JSON file, not only an in-memory Dictionary, takes the same path.
        var legacy_path: String = ProjectSettings.globalize_path(TEST_SAVE)
        DirAccess.make_dir_recursive_absolute(legacy_path.get_base_dir())
        var file: FileAccess = FileAccess.open(legacy_path, FileAccess.WRITE)
        file.store_string(JSON.stringify(legacy))
        file.close()
        var upgraded: WorldState = SaveManager.load_campaign(TEST_SAVE)
        _check(upgraded != null, "v5->v7 migration via slot, source=" + str(source))
        if upgraded != null:
            _check(upgraded.scenario["id"] == original.scenario["id"], "scenario slot identity survives v5 upgrade")
            _check(upgraded.cities.save_data() == original.cities.save_data(), "v5 settlement data survives upgrade")
            _check(upgraded.naval.fleets.is_empty() and upgraded.sieges.sieges.is_empty(), "v5 adds empty commands")
            for id in upgraded.armies:
                var army: Dictionary = upgraded.armies[id]
                _check(
                    (
                        army["composition"]["infantry"] == army["soldiers"]
                        and army["composition"]["cavalry"] == 0
                        and army["composition"]["artillery"] == 0
                    ),
                    "v5 legacy army retains its soldiers as infantry"
                )
            for id in upgraded.province_order:
                _check(
                    (
                        upgraded.provinces[id]["port"]
                        == (upgraded.naval.ports[id]["initial_level"] if upgraded.naval.ports.has(id) else 0)
                    ),
                    "authored port defaults after v5 upgrade: " + id
                )
            _roundtrip(upgraded, "migrated v7 slot")
        DirAccess.remove_absolute(legacy_path)
        DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE.get_basename() + ".backup.json"))


func _test_save_rejections() -> void:
    var state: WorldState = _new_world("england")
    _check(state.naval.build_ship(state, "england", "london", "transports"), "fleet for rejection tests")
    var fleet_id: String = state.naval.fleet_for_port(state, "london", "england")
    var baseline: Dictionary = state.to_save_data()
    var corrupt: Dictionary = baseline.duplicate(true)
    corrupt["fleets"][fleet_id]["berth"] = "paris"
    _reject_save(state, corrupt, "fleet cannot berth in an inland province")
    corrupt = baseline.duplicate(true)
    corrupt["fleets"][fleet_id].erase("destination_port")
    _reject_save(state, corrupt, "fleet save needs full v6 navigation fields")
    corrupt = baseline.duplicate(true)
    corrupt["fleets"][fleet_id]["berth"] = ""
    corrupt["fleets"][fleet_id]["destination"] = "black_sea"
    corrupt["fleets"][fleet_id]["days_left"] = NavalDirector.VOYAGE_DAYS
    _reject_save(state, corrupt, "fleet cannot leap across nonadjacent sea zones")
    corrupt = baseline.duplicate(true)
    corrupt["fleets"][fleet_id]["cargo"] = state.army_at("london")
    _reject_save(state, corrupt, "cargo requires matching army embark reference")
    corrupt = baseline.duplicate(true)
    corrupt["fleets"][fleet_id]["ships"] = {"galleys": 0, "transports": 0}
    _reject_save(state, corrupt, "empty fleet cannot be restored")
    corrupt = baseline.duplicate(true)
    corrupt["provinces"]["paris"]["port"] = 1
    _reject_save(state, corrupt, "inland port cannot be fabricated in a save")
    corrupt = baseline.duplicate(true)
    corrupt["armies"][state.army_at("london")]["composition"]["infantry"] = -1
    _reject_save(state, corrupt, "invalid negative troop count rejected")

    var siege: WorldState = _new_world()
    siege.provinces["constantinople"]["fort"] = 1
    var army_id: String = siege.army_at("edirne")
    siege.diplomacy.declare_war(siege, "byzantium")
    siege.issue_order(army_id, "constantinople")
    siege.advance_days(int(siege.armies[army_id]["days_left"]))
    _check(siege.sieges.sieges.has("constantinople"), "rejection fixture has an active siege")
    baseline = siege.to_save_data()
    corrupt = baseline.duplicate(true)
    corrupt["sieges"]["constantinople"]["army"] = "a99999"
    _reject_save(siege, corrupt, "siege cannot refer to a nonexistent army")
    corrupt = baseline.duplicate(true)
    corrupt["sieges"]["constantinople"]["supplies"] = 0
    _reject_save(siege, corrupt, "depleted siege cannot be loaded as active")
    corrupt = baseline.duplicate(true)
    corrupt["sieges"]["constantinople"]["defender"] = "hungary"
    _reject_save(siege, corrupt, "siege defender must match province and war")


func _reject_save(state: WorldState, corrupt: Dictionary, label: String) -> void:
    var unchanged: Dictionary = state.to_save_data()
    _check(not state.apply_save_data(corrupt), label)
    _check(state.to_save_data() == unchanged, label + ": rejected save cannot mutate live campaign")


func _test_formation_math() -> void:
    var state: WorldState = _new_world()
    var army_id: String = state.army_at("edirne")
    var army: Dictionary = state.armies[army_id]
    _check(MilitaryDirector.valid_formation(army), "starting aggregate formation is valid")
    _check(not state._can_recruit_for("ottomans", "edirne", "artillery"), "artillery needs military research")
    var base: float = float(state.battle_forecast(army_id, "constantinople")["attack_power"])
    state.countries["ottomans"]["technology"]["military"] = 1
    _check(state.recruit_type_in_province("edirne", "cavalry"), "500 cavalry are actually recruited")
    _check(state.recruit_type_in_province("edirne", "artillery"), "200 artillery can be recruited after tech")
    _check(army["composition"]["cavalry"] >= 500 and army["composition"]["artillery"] == 200, "troop mix persists")
    _check(
        (
            army["soldiers"]
            == (
                int(army["composition"]["infantry"])
                + int(army["composition"]["cavalry"])
                + int(army["composition"]["artillery"])
            )
        ),
        "troop types sum to the formation headcount"
    )
    var upgraded: float = float(state.battle_forecast(army_id, "constantinople")["attack_power"])
    _check(upgraded > base, "troop mix and research change real combat power")
    var before: float = float(state.player_country()["treasury"])
    _check(MilitaryDirector.train_commander(state, army_id, "shock"), "commander training costs real funds")
    _check(float(state.player_country()["treasury"]) < before, "commander training deducted treasury")
    _check(float(state.battle_forecast(army_id, "constantinople")["attack_power"]) > upgraded, "shock affects forecast")
    army["morale"] = 30.0
    var poor: float = float(state.battle_forecast(army_id, "constantinople")["attack_power"])
    army["morale"] = 100.0
    _check(poor < float(state.battle_forecast(army_id, "constantinople")["attack_power"]), "morale changes strength")
    army["discipline"] = 1.20
    _check(float(state.battle_forecast(army_id, "constantinople")["attack_power"]) > upgraded, "discipline matters")
    var before_count: int = int(army["soldiers"])
    _check(MilitaryDirector.apply_losses(army, 173) == 173, "losses are applied to the aggregate")
    _check(
        army["soldiers"] == before_count - 173 and MilitaryDirector.valid_formation(army),
        "losses preserve troop mix invariant"
    )
    _roundtrip(state, "mixed force, morale, discipline, commander")


func _test_transports_and_sea_war() -> void:
    var state: WorldState = _new_world("england")
    var army_id: String = state.army_at("london")
    var soldiers: int = int(state.armies[army_id]["soldiers"])
    var needed: int = ceili(float(soldiers) / NavalDirector.TRANSPORT_CAPACITY)
    _check(state.route_type("london", "normandy") == "", "the atlas does not invent a land sea-link")
    _check(not state.diplomacy.war_preview(state, "france")["allowed"], "sea war requires usable transport")
    for i in range(needed):
        _check(state.naval.build_ship(state, "england", "london", "transports"), "shipyard produces transport %d" % i)
    var fleet_id: String = state.naval.fleet_for_port(state, "london", "england")
    _check(fleet_id != "" and state.naval.can_embark(state, army_id, fleet_id), "ship capacity matches troop load")
    _check(state.diplomacy.war_preview(state, "france")["route"] == "sea", "prepared landing enables naval declaration")
    _check(state.diplomacy.declare_war(state, "france"), "cross-water declaration starts a real war")
    _check(not state.naval.can_disembark(state, fleet_id, "normandy"), "no instant disembark across shared water")
    _check(state.naval.embark(state, army_id, fleet_id), "load army at the actual home berth")
    _check(
        state.army_at("london") == "" and state.naval.fleets[fleet_id]["cargo"] == army_id, "cargo is not a land army"
    )
    _check(not state.naval.can_sail(state, fleet_id, "black_sea"), "non-adjacent sea zone rejected")
    _check(state.naval.order_patrol(state, fleet_id), "ship sorties into sea zone in two days")
    _check(not state.naval.can_disembark(state, fleet_id, "normandy"), "cannot unload en route")
    var saved: WorldState = _roundtrip(state, "loaded transport in port-approach transit")
    if saved != null:
        state.advance_days(NavalDirector.PORT_APPROACH_DAYS)
        saved.advance_days(NavalDirector.PORT_APPROACH_DAYS)
        _check(saved.to_save_data() == state.to_save_data(), "save reproduces naval transit")
    _check(state.naval.fleets[fleet_id]["berth"] == "", "open-water fleet is no longer at London berth")
    _check(not state.naval.can_disembark(state, fleet_id, "normandy"), "cannot land until Normandy is approached")
    _check(state.naval.order_approach(state, fleet_id, "normandy"), "fleet approaches an enemy port at war")
    _check(not state.naval.can_disembark(state, fleet_id, "normandy"), "landing requires arrival, not only an order")
    state.advance_days(NavalDirector.PORT_APPROACH_DAYS)
    _check(state.naval.can_disembark(state, fleet_id, "normandy"), "unfortified enemy coast becomes reachable")
    _check(state.naval.disembark(state, fleet_id, "normandy"), "beachhead resolves an actual land battle")
    _check(state.provinces["normandy"]["owner"] == "england", "successful landing changes ownership")
    _check(state.naval.fleets[fleet_id]["cargo"] == "", "cargo removed after successful battle")
    _check(state.armies[army_id]["embarked_on"] == "", "landed army leaves carrier")
    _check(state.route_type("london", "normandy") == "", "sea voyage never writes a land connection")
    _roundtrip(state, "amphibious conquest")


func _test_fortified_landing() -> void:
    var state: WorldState = _new_world("ottomans", true)
    var army_id: String = state._create_army("ottomans", "kocaeli_ot", 1600)
    _check(state.naval.build_ship(state, "ottomans", "kocaeli_ot", "transports"), "regional ferry built")
    var fleet_id: String = state.naval.fleet_for_port(state, "kocaeli_ot", "ottomans")
    _check(state.diplomacy.declare_war(state, "byzantium"), "regional war declared using land frontier")
    _check(state.naval.embark(state, army_id, fleet_id), "regional army loads")
    _check(state.naval.order_patrol(state, fleet_id), "regional ferry leaves port")
    state.advance_days(NavalDirector.PORT_APPROACH_DAYS)
    _check(state.naval.order_approach(state, fleet_id, "istanbul_byz"), "fortified shore can be scouted")
    state.advance_days(NavalDirector.PORT_APPROACH_DAYS)
    _check(not state.naval.can_disembark(state, fleet_id, "istanbul_byz"), "enemy fort blocks instant sea conquest")
    _check(state.provinces["istanbul_byz"]["owner"] == "byzantium", "fortified province remains defended")
    _check(state.naval.fleets[fleet_id]["cargo"] == army_id, "blocked landing keeps army aboard")
    _roundtrip(state, "fleet poised off fortified shore")
    _check(state.naval.order_approach(state, fleet_id, "kocaeli_ot"), "transport can return to friendly port")
    state.advance_days(NavalDirector.PORT_APPROACH_DAYS)
    _check(state.naval.disembark(state, fleet_id, "kocaeli_ot"), "friendly landing is allowed")
    _check(state.army_at("kocaeli_ot") == army_id, "army appears only after friendly unloading")


func _test_blockade_and_sea_battle() -> void:
    var state: WorldState = _new_world("england")
    var army_id: String = state.army_at("london")
    var needed: int = ceili(float(state.armies[army_id]["soldiers"]) / NavalDirector.TRANSPORT_CAPACITY)
    for i in range(needed):
        state.naval.build_ship(state, "england", "london", "transports")
    _check(state.diplomacy.declare_war(state, "france"), "blockade war is declared across sea")
    var before: float = float(state.strategy.trade_income(state, "france"))
    _check(state.naval.build_ship(state, "england", "london", "galleys"), "galley squadron built at port")
    var fleet_id: String = state.naval.fleet_for_port(state, "london", "england")
    _check(state.naval.blockade(state, "normandy") == 0.0, "berthed ship does not blockade foreign port")
    _check(state.naval.order_patrol(state, fleet_id), "war fleet sorties into the channel")
    state.advance_days(NavalDirector.PORT_APPROACH_DAYS)
    _check(state.naval.blockade(state, "normandy") > 0.0, "galley at sea blockades coastal trade")
    _check(float(state.strategy.trade_income(state, "france")) < before, "blockade changes monthly trade calculation")
    _check(state.naval.blockade(state, "paris") == 0.0, "inland province cannot be blockaded")

    var battle: WorldState = _new_world("england")
    var loaded_army: String = battle.army_at("london")
    for i in range(needed):
        battle.naval.build_ship(battle, "england", "london", "transports")
    var english: String = battle.naval.fleet_for_port(battle, "london", "england")
    for i in range(3):
        _check(battle.naval.build_ship(battle, "france", "normandy", "galleys"), "French naval defense built")
    var french: String = battle.naval.fleet_for_port(battle, "normandy", "france")
    _check(battle.diplomacy.declare_war(battle, "france"), "war does not sink ships moored in separate ports")
    _check(battle.naval.fleets.has(english) and battle.naval.fleets.has(french), "port fleets survive declaration")
    _check(battle.naval.embark(battle, loaded_army, english), "English army embarks before clash")
    _check(battle.naval.order_patrol(battle, english), "loaded carrier sails into contested sea")
    _check(battle.naval.order_patrol(battle, french, "france"), "French fleet sorties from port")
    battle.advance_days(NavalDirector.PORT_APPROACH_DAYS)
    _check(not battle.naval.fleets.has(english), "weaker carrier is destroyed or sunk in sea combat")
    _check(not battle.armies.has(loaded_army), "transport loss removes its army, not an orphan cargo")
    _roundtrip(battle, "naval clash and cargo loss")


func _test_naval_endurance() -> void:
    var state: WorldState = _new_world("england")
    _check(state.naval.build_ship(state, "england", "london", "galleys"), "endurance galley built")
    var fleet_id: String = state.naval.fleet_for_port(state, "london", "england")
    var upkeep: float = float(state.monthly_balance("england")["expenses"])
    state.naval.order_patrol(state, fleet_id)
    state.advance_days(61)
    _check(state.naval.fleets.has(fleet_id), "fleet survives until the first unsupplied attrition tick")
    if state.naval.fleets.has(fleet_id):
        _check(state.naval.fleets[fleet_id]["sea_days"] > 60, "open sea consumes days without a home-port resupply")
    state.advance_days(32)
    _check(not state.naval.fleets.has(fleet_id), "unresupplied fleet loses its last vessel")
    _check(float(state.monthly_balance("england")["expenses"]) < upkeep, "lost ships stop costing monthly upkeep")
    _roundtrip(state, "long voyage attrition")


func _test_siege() -> void:
    var state: WorldState = _new_world()
    var army_id: String = state.army_at("edirne")
    state.provinces["constantinople"]["fort"] = 1
    _check(state.diplomacy.declare_war(state, "byzantium"), "siege war declared")
    var days: int = int(state.order_preview(army_id, "constantinople")["days"])
    _check(state.issue_order(army_id, "constantinople"), "field attack ordered against fort")
    state.advance_days(days)
    _check(state.last_military_report["outcome"] == "siege_started", "field victory starts siege")
    _check(state.provinces["constantinople"]["owner"] == "byzantium", "field victory does not capture fort")
    _check(state.sieges.sieges.has("constantinople"), "siege has its own state")
    _check(not state.order_preview(army_id, "constantinople")["allowed"], "besieging army cannot receive new attack")
    var town: Dictionary = state.sieges.sieges["constantinople"]
    var before_supply: int = int(town["supplies"])
    state.advance_days(SiegeDirector.TICK_DAYS)
    _check(town["progress"] > 0 and town["morale"] < 100, "siege tick advances and lowers garrison morale")
    _check(town["supplies"] < before_supply, "besieging army spends supplies")
    state.advance_days(SiegeDirector.TICK_DAYS)  # 88 supply: convoy unlocks below 90.
    var cost: float = float(state.player_country()["treasury"])
    _check(state.sieges.supply_siege(state, army_id), "siege supply convoy can replenish stock")
    _check(town["supplies"] > before_supply - 10, "supply convoy has a real effect")
    _check(state.sieges.equip_siege(state, army_id), "siege equipment purchased")
    _check(town["equipment"] == 1 and float(state.player_country()["treasury"]) < cost, "equipment costs funds")
    _roundtrip(state, "active siege with equipment")
    state.advance_days(60)
    _check(state.provinces["constantinople"]["owner"] == "ottomans", "garrison surrender grants province")
    _check(not state.sieges.sieges.has("constantinople"), "completed siege frees the formation")

    var withdraw: WorldState = _new_world()
    withdraw.provinces["constantinople"]["fort"] = 1
    var withdraw_army: String = withdraw.army_at("edirne")
    withdraw.diplomacy.declare_war(withdraw, "byzantium")
    withdraw.issue_order(withdraw_army, "constantinople")
    withdraw.advance_days(int(withdraw.armies[withdraw_army]["days_left"]))
    _check(withdraw.sieges.withdraw(withdraw, withdraw_army), "explicit withdrawal cancels active siege")
    _check(withdraw.sieges.sieges.is_empty(), "withdrawal clears siege progress")
    _check(withdraw.order_preview(withdraw_army, "constantinople")["allowed"], "withdrawn army can try again")
    withdraw.sieges.start(withdraw, withdraw_army, "constantinople")
    withdraw.advance_days(WarDirector.MIN_PEACE_DAYS)
    _check(withdraw.diplomacy.offer_peace(withdraw, "byzantium"), "peace during an active siege")
    _check(withdraw.sieges.sieges.is_empty(), "peace cancels unfinished siege")
    _check(withdraw.provinces["constantinople"]["owner"] == "byzantium", "peace cannot award unsurrendered fort")
    _roundtrip(withdraw, "peace cancels siege")


func _test_siege_pressure_and_starvation() -> void:
    var state: WorldState = _new_world()
    state.provinces["constantinople"]["fort"] = 1
    state.diplomacy.declare_war(state, "byzantium")
    var army_id: String = state.army_at("edirne")
    state.issue_order(army_id, "constantinople")
    state.advance_days(int(state.armies[army_id]["days_left"]))
    _check(state.sieges.sieges.has("constantinople"), "comparison starts with intact siege")
    var comparison: WorldState = _new_world()
    _check(comparison.apply_save_data(state.to_save_data()), "siege comparison restores same checkpoint")
    _check(state.naval.build_ship(state, "ottomans", "bursa", "galleys"), "siege blockade galley built")
    var fleet_id: String = state.naval.fleet_for_port(state, "bursa", "ottomans")
    state.naval.order_patrol(state, fleet_id)
    state.advance_days(4)  # Port departure and the following three-day siege tick.
    comparison.advance_days(4)
    _check(state.naval.blockade(state, "constantinople") > 0.0, "besieged port is blockaded")
    _check(
        (
            int(state.sieges.sieges["constantinople"]["progress"])
            > int(comparison.sieges.sieges["constantinople"]["progress"])
        ),
        "same siege progresses faster when the navy blocks the defender's harbor"
    )
    var force: int = int(state.armies[army_id]["soldiers"])
    state.sieges.sieges["constantinople"]["supplies"] = 1
    state.advance_days(3)
    _check(state.sieges.sieges.is_empty(), "exhausted attacker supplies end the siege")
    _check(state.provinces["constantinople"]["owner"] == "byzantium", "starved besieger cannot capture fort")
    _check(int(state.armies[army_id]["soldiers"]) < force, "starving besieger suffers troop losses")
    _roundtrip(state, "fleet blockade and siege starvation")


func _test_ai_decisions() -> void:
    var state: WorldState = _new_world("england")
    state.elapsed_days = 91
    state.diplomacy._consider_ai_wars(state)
    _check(state.diplomacy._opponent("ottomans") != "", "AI initiates a feasible scored border war on decision tick")
    var restricted: WorldState = _new_world("england")
    restricted.elapsed_days = 91
    restricted.armies[restricted.army_at("edirne")]["morale"] = 0.0
    restricted.diplomacy._consider_ai_wars(restricted)
    _check(not restricted.diplomacy.is_at_war("ottomans", "byzantium"), "weakened army cannot trigger war")
    var truce: WorldState = _new_world("england")
    truce.elapsed_days = 91
    for other in truce.country_order:
        if truce.strategy.is_neighbor(truce, "ottomans", other):
            truce.diplomacy.truces[WarDirector.pair_key("ottomans", other)] = 200
    truce.diplomacy._consider_ai_wars(truce)
    _check(truce.diplomacy._opponent("ottomans") == "", "truces block all spontaneous AI redeclarations")

    var navy: WorldState = _new_world("byzantium")
    _check(navy.naval.build_ship(navy, "ottomans", "bursa", "galleys"), "AI can build its own galleys")
    var fleet_id: String = navy.naval.fleet_for_port(navy, "bursa", "ottomans")
    _check(navy.diplomacy._declare_for(navy, "ottomans", "byzantium"), "AI can declare a real war")
    navy.elapsed_days = 7
    NavalAIDirector.ai_weekly(navy, navy.naval)
    _check(navy.naval.fleets[fleet_id]["destination"] != "", "AI sends navy toward hostile coast")
    navy.elapsed_days = 0
    navy.advance_days(NavalDirector.PORT_APPROACH_DAYS)
    _check(navy.naval.blockade(navy, "constantinople") > 0.0, "AI navy actually imposes blockade")


func _test_long_campaigns() -> void:
    for source in [false, true]:
        var state: WorldState = _new_world("byzantium", source)
        var declarations: Array[String] = []
        state.war_event.connect(
            func(report: Dictionary) -> void:
                if report["type"] == "declared":
                    declarations.append(str(report["attacker"]))
        )
        state.advance_days(750)
        _check(not declarations.is_empty(), "750-day AI campaign includes spontaneous war (source=%s)" % source)
        var saved: WorldState = _roundtrip(state, "750-day campaign, source=" + str(source))
        if saved != null:
            state.advance_days(30)
            saved.advance_days(30)
            _check(state.to_save_data() == saved.to_save_data(), "30-day continuation matches after reload")


func _check(ok: bool, description: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", description)
