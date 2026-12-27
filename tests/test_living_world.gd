extends SceneTree
## Real treaty mechanics, v6 migration, atomic v7 JSON and defensive military aid.
## Run with: godot --headless --path . --script res://tests/test_living_world.gd

const TEST_SAVE := "user://tests/grand_dominion_living.json"
const GAME_SCENE = preload("res://scenes/world_map/game_screen.tscn")
var failures: int = 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    _test_nonaggression()
    _test_trade_and_relation_memory()
    _test_defensive_alliance()
    _test_coalition()
    _test_vassal_and_independence()
    _test_garrison_surrender()
    _test_adaptive_ai_and_deterrence()
    _test_paid_administration()
    _test_recovery_market_budget()
    _test_save_and_migration()
    await _test_player_treaty_ui()
    print("GRAND DOMINION LIVING WORLD TESTS: ", "PASS" if failures == 0 else "%d FAILED" % failures)
    quit(0 if failures == 0 else 1)


func _world(country: String = "ottomans", source: bool = false) -> WorldState:
    var state := WorldState.new()
    _check(
        state.load_campaign(
            ScenarioCatalog.path_for(ScenarioCatalog.MARMARA_ID if source else ScenarioCatalog.DEFAULT_ID)
        ),
        "scenario loads"
    )
    _check(state.choose_country(country), "country can be selected")
    return state


func _test_nonaggression() -> void:
    var state: WorldState = _world()
    state.strategy.relations[WarDirector.pair_key("ottomans", "byzantium")] = 20
    _check(
        state.treaties.preview(state, "nonaggression", "ottomans", "byzantium")["allowed"],
        "mutual +20 neighbor pact allowed"
    )
    _check(state.treaties.apply(state, "nonaggression", "ottomans", "byzantium"), "player signs actual NAP")
    _check(not state.diplomacy.war_preview(state, "byzantium")["allowed"], "NAP blocks player's declaration")
    _check(not state.diplomacy._declare_for(state, "byzantium", "ottomans"), "same NAP blocks AI declaration")
    var before: float = float(state.countries["ottomans"]["stability"])
    _check(state.treaties.apply(state, "break_nonaggression", "ottomans", "byzantium"), "player may renounce NAP")
    _check(float(state.countries["ottomans"]["stability"]) == before - 6.0, "renunciation damages actual stability")
    _check(state.strategy.relation("ottomans", "byzantium") == -10, "renunciation damages actual relations")
    _check(
        not state.treaties.preview(state, "nonaggression", "ottomans", "byzantium")["allowed"],
        "cooldown prevents instant re-sign"
    )
    _check(state.diplomacy.declare_war(state, "byzantium"), "explicit breakup permits war with real cost")
    _check(int(state.treaties.threat.get("ottomans", 0)) >= 32, "aggression and breach count toward threat")
    var peaceful: WorldState = _world("ottomans", true)
    peaceful.strategy.relations[WarDirector.pair_key("ottomans", "byzantium")] = 20
    _check(peaceful.treaties.apply(peaceful, "nonaggression", "ottomans", "byzantium"), "regional NAP signs")
    peaceful.advance_days(TreatyDirector.NONAGGRESSION_DAYS - 1)
    _check(peaceful.treaties.protected("ottomans", "byzantium"), "protected through penultimate day")
    peaceful.advance_day()
    _check(not peaceful.treaties.protected("ottomans", "byzantium"), "NAP expires exactly on due day")


func _test_trade_and_relation_memory() -> void:
    var state: WorldState = _world("england")
    var a: String = "austria"
    var b: String = "poland"
    var key: String = WarDirector.pair_key(a, b)
    state.strategy.relations[key] = 20
    var before_a: float = float(state.countries[a]["treasury"])
    var before_b: float = float(state.countries[b]["treasury"])
    var trade_before: float = float(state.monthly_balance(a)["trade"])
    var events: Array[Dictionary] = []
    state.treaty_event.connect(func(event: Dictionary) -> void: events.append(event))
    _check(state.strategy.sign_trade_for(state, a, b), "AI–AI trade uses the player preview and fee")
    _check(
        (
            float(state.countries[a]["treasury"]) == before_a - 10.0
            and float(state.countries[b]["treasury"]) == before_b - 10.0
        ),
        "both trading states pay the actual brokerage cost"
    )
    _check(float(state.monthly_balance(a)["trade"]) > trade_before, "paid AI contract changes recurring trade revenue")
    _check(
        (
            events.size() == 1
            and events[0]["type"] == "signed"
            and events[0]["kind"] == "trade"
            and events[0]["until"] == 360
        ),
        "AI trade signatures have dated, auditable records"
    )
    state.elapsed_days = StrategyDirector.TRADE_DURATION - 1
    state.strategy.expire_pacts(state)
    _check(state.strategy.trade_pacts.has(key), "trade still applies on its penultimate day")
    state.elapsed_days += 1
    state.strategy.expire_pacts(state)
    _check(
        not state.strategy.trade_pacts.has(key) and events[-1]["type"] == "expired",
        "AI trade expiry is exact and recorded"
    )
    var disputed: WorldState = _world("england")
    disputed.strategy.relations[key] = 20
    var broken: Array[Dictionary] = []
    disputed.treaty_event.connect(func(event: Dictionary) -> void: broken.append(event))
    _check(disputed.strategy.sign_trade_for(disputed, a, b), "another border trade can be signed")
    var stability_before: float = float(disputed.countries[a]["stability"])
    _check(disputed.diplomacy._declare_for(disputed, a, b), "trader may break the pact by a real war declaration")
    _check(
        (
            not disputed.strategy.trade_pacts.has(key)
            and float(disputed.countries[a]["stability"]) == stability_before - 5.0
        ),
        "aggressor pays the trade breach penalty"
    )
    _check(
        (
            broken.size() == 2
            and broken[1]["kind"] == "trade"
            and broken[1]["type"] == "broken"
            and broken[1]["cause"] == "war"
        ),
        "trade breach is attributable and logged"
    )
    for observer in ["byzantium", "ottomans"]:
        var rival: WorldState = _world(observer, true)
        rival.advance_days(60)  # Two monthly ticks and no player order.
        _check(
            rival.strategy.relation("byzantium", "ottomans") == -14,
            "opening distrust thaws slowly under either controller"
        )
        _check(rival.strategy.trade_pacts.is_empty(), "hostile player border never auto-signs trade")


func _test_defensive_alliance() -> void:
    var state: WorldState = _world()
    state.strategy.relations[WarDirector.pair_key("hungary", "venice")] = 45
    state.strategy.relations[WarDirector.pair_key("hungary", "poland")] = 45
    state.countries["poland"]["treasury"] = 200.0
    _check(
        state.treaties.apply(state, "alliance", "venice", "hungary"), "AI–AI bordering allies sign with player rules"
    )
    _check(state.treaties.apply(state, "alliance", "hungary", "poland"), "distant defender has a second ally")
    var aids: Array[Dictionary] = []
    state.treaty_event.connect(func(event: Dictionary) -> void: aids.append(event))
    _check(state.diplomacy.declare_war(state, "hungary"), "attacking Hungary triggers defensive guarantees")
    _check(state.diplomacy.is_at_war("venice", "ottomans"), "Venice actually joins a reachable defensive war")
    _check(not state.diplomacy.is_at_war("poland", "ottomans"), "Poland cannot teleport an army across Hungary")
    _check(float(state.countries["poland"]["treasury"]) == 180.0, "distant ally pays exactly 20 real ducats")
    _check(float(state.countries["hungary"]["treasury"]) == 148.0, "attacked state receives actual aid")
    _check(
        aids.any(
            func(event: Dictionary) -> bool: return event["kind"] == "alliance_defense" and event["type"] == "joined"
        ),
        "military entry recorded"
    )
    _check(
        aids.any(
            func(event: Dictionary) -> bool: return event["kind"] == "alliance_defense" and event["type"] == "aid"
        ),
        "financial help recorded"
    )
    state.advance_days(7)
    _check(state.diplomacy.is_at_war("ottomans", "venice"), "alliance war persists through weekly orders")
    _check(state.treaties.allied("venice", "hungary"), "defense does not silently erase the treaty")
    _check(SaveManager.save_campaign(state, TEST_SAVE), "active alliance defense saves to disk")
    var restored: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(
        restored != null and restored.to_save_data() == state.to_save_data(),
        "defense wars and alliances disk-round-trip"
    )
    DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE.get_basename() + ".backup.json"))


func _test_coalition() -> void:
    var state: WorldState = _world()
    state.treaties.threat["ottomans"] = 44
    for member in ["venice", "hungary"]:
        state.strategy.relations[WarDirector.pair_key(member, "ottomans")] = -25
        _check(
            state.treaties.apply(state, "coalition", member, "ottomans"),
            "real threatened neighbor enters coalition: " + member
        )
    _check(state.treaties.coalitions["ottomans"].size() == 2, "two members can now deter and defend")
    _check(state.diplomacy.declare_war(state, "hungary"), "aggressor still may attack an unprotected coalition member")
    _check(state.diplomacy.is_at_war("venice", "ottomans"), "coalition actually joins defensive war via real border")
    var lone: WorldState = _world("venice")
    lone.treaties.threat["ottomans"] = 20
    lone.strategy.relations[WarDirector.pair_key("venice", "ottomans")] = -30
    _check(lone.treaties.apply(lone, "coalition", "venice", "ottomans"), "single warning membership persists")
    _check(not lone.treaties.apply(lone, "coalition", "venice", "ottomans"), "duplicate member rejected")


func _test_vassal_and_independence() -> void:
    var state: WorldState = _world("byzantium", true)
    var key: String = WarDirector.pair_key("ottomans", "byzantium")
    state.strategy.relations[key] = 55
    _check(state.treaties.apply(state, "submit", "byzantium", "ottomans"), "player may seek a real protector")
    _check(state.treaties.overlord_of("byzantium") == "ottomans", "protector recorded once")
    var paid: float = float(state.monthly_balance("byzantium")["tribute_paid"])
    _check(
        paid > 0.0 and state.monthly_balance("ottomans")["tribute_received"] == paid,
        "balanced transfer shares positive surplus, not created money"
    )
    _check(not state.diplomacy.war_preview(state, "ottomans")["allowed"], "subject cannot silently attack overlord")
    state.advance_days(TreatyDirector.RELEASE_AFTER)
    _check(
        state.treaties.preview(state, "independence", "byzantium", "ottomans")["allowed"],
        "subject can seek independence after lock-in"
    )
    _check(
        state.treaties.apply(state, "independence", "byzantium", "ottomans"),
        "armed independence uses actual border war"
    )
    _check(state.treaties.overlord_of("byzantium") == "", "tribute and guarantee cease when vassal breaks free")
    _check(state.diplomacy.is_at_war("byzantium", "ottomans"), "independence is a real war, not UI-only status")
    _check(state.monthly_balance("byzantium")["tribute_paid"] == 0.0, "freed country no longer pays tribute")
    _check(
        int(state.treaties.cooldowns[key]) == state.elapsed_days + TreatyDirector.INDEPENDENCE_COOLDOWN_DAYS,
        "independence imposes a five-year re-submission cooling-off period"
    )
    var ally: WorldState = _world("byzantium", true)
    ally.strategy.relations[key] = 55
    _check(
        ally.treaties.apply(ally, "alliance", "byzantium", "ottomans"),
        "a trusted weak state can first form a defensive alliance"
    )
    _check(
        not ally.treaties.preview(ally, "submit", "byzantium", "ottomans")["allowed"],
        "newly signed alliance cannot convert to vassalage immediately"
    )
    ally.advance_days(365)
    _check(
        ally.treaties.apply(ally, "submit", "byzantium", "ottomans"),
        "mature trusted alliance may become an accepted protectorate"
    )
    _check(
        not ally.treaties.allied("byzantium", "ottomans") and ally.treaties.overlord_of("byzantium") == "ottomans",
        "alliance is upgraded, not duplicated alongside vassalage"
    )
    var restored: WorldState = _world("byzantium", true)
    _check(restored.apply_save_data(ally.to_save_data()), "alliance-to-vassal transition stays a valid saved state")


func _test_garrison_surrender() -> void:
    var state: WorldState = _world("france")
    state.provinces["dijon"]["fort"] = 1
    state.provinces["dijon"]["terrain"] = "plains"
    _check(state.diplomacy.declare_war(state, "burgundy"), "fortified target is a real war")
    var army_id: String = state.army_at("paris")
    var travel: int = int(state.order_preview(army_id, "dijon")["days"])
    _check(state.issue_order(army_id, "dijon"), "besieger enters contested fort")
    state.advance_days(travel)
    _check(state.sieges.sieges.has("dijon"), "field fight begins a real siege")
    if not state.sieges.sieges.has("dijon"):
        return
    _check(state._recruit_for_country("burgundy", "dijon", false), "defender pays for a new besieged garrison")
    var defender_id: String = state.army_at("dijon")
    _check(defender_id != "", "besieged fort has new defender unit")
    state.sieges.sieges["dijon"]["progress"] = 99
    state.advance_days(3)
    _check(state.provinces["dijon"]["owner"] == "france", "siege surrender captures the fort")
    var winner: String = state.army_at("dijon")
    _check(
        winner != "" and state.armies[winner]["owner"] == "france",
        "enemy garrison never merges into conquering formation"
    )
    _check(
        not state.armies.has(defender_id) or state.armies[defender_id]["province"] != "dijon",
        "defender retreats only to own land or disbands"
    )
    var restored: WorldState = _world("france")
    _check(restored.apply_save_data(state.to_save_data()), "late garrison surrender remains a valid v7 save")


func _test_adaptive_ai_and_deterrence() -> void:
    var world: WorldState = _world("england")
    _check(
        world.living_ai.profiles["ottomans"].size() == 6 and world.living_ai.profiles["byzantium"].size() == 6,
        "six opening traits load from the same data file"
    )
    world.elapsed_days = 91
    MilitaryDirector.apply_losses(world.armies[world.army_at("edirne")], 1500)
    var choice: Dictionary = world.living_ai.plan_for(world, "ottomans")["choice"]
    _check(
        choice["kind"] == "war" and choice["target"] == "hungary",
        "opportunistic viable state selects an actual border war"
    )
    world.living_ai.profiles["ottomans"] = {
        "expansionist": 0, "defensive": 5, "commercial": 4, "naval": 0, "diplomatic": 5, "opportunistic": 0
    }
    _check(
        world.living_ai.plan_for(world, "ottomans")["choice"]["kind"] != "war",
        "reversing data weights changes the actual decision, not just a label"
    )
    world.living_ai.run_quarterly(world)
    _check(
        not world.diplomacy.is_at_war("ottomans", "hungary"), "defensive profile does not issue the default aggression"
    )
    var aggressive: WorldState = _world("england")
    aggressive.elapsed_days = 91
    MilitaryDirector.apply_losses(aggressive.armies[aggressive.army_at("edirne")], 1500)
    aggressive.living_ai.run_quarterly(aggressive)
    _check(
        aggressive.diplomacy.is_at_war("ottomans", "hungary"), "expansionist profile actually issues the same war order"
    )
    var weak: WorldState = _world("england")
    weak.countries["ottomans"]["treasury"] = 30.0
    MilitaryDirector.apply_losses(weak.armies[weak.army_at("edirne")], 5000)
    var weak_mood: Dictionary = weak.living_ai.situation(weak, "ottomans")
    _check(
        weak_mood["defensive"] > weak_mood["expansionist"] and weak_mood["diplomatic"] > weak_mood["opportunistic"],
        "same expansionist country adapts to weakness, debt and border threat"
    )
    weak.strategy.relations[WarDirector.pair_key("ottomans", "hungary")] = 35
    weak.elapsed_days = 91
    _check(
        weak.living_ai.plan_for(weak, "ottomans")["choice"]["kind"] == "alliance",
        "threatened former aggressor chooses a usable alliance instead of war"
    )
    weak.living_ai.run_quarterly(weak)
    _check(weak.treaties.allied("ottomans", "hungary"), "AI signs the defensive contract using the same rules")
    var threats: WorldState = _world("england")
    threats.elapsed_days = 91
    var initially: float = float(threats.living_ai.war_option(threats, "ottomans", "hungary")["score"])
    threats.treaties.threat["ottomans"] = 60
    for defender in ["hungary", "venice", "mamluks", "byzantium"]:
        threats.strategy.relations[WarDirector.pair_key(defender, "ottomans")] = -30
        _check(
            threats.treaties.apply(threats, "coalition", defender, "ottomans"),
            "each real Ottoman neighbor may coordinate defense"
        )
    var deterred: float = float(threats.living_ai.war_option(threats, "ottomans", "hungary")["score"])
    _check(
        deterred < initially and deterred < LivingAIDirector.WAR_THRESHOLD,
        "multiple real coalition armies deter a scored aggression"
    )
    var no_consent: WorldState = _world("england")
    no_consent.strategy.relations[WarDirector.pair_key("england", "scotland")] = 60
    no_consent.elapsed_days = 273
    no_consent.living_ai.run_quarterly(no_consent)
    _check(not no_consent.treaties.protected("england", "scotland"), "AI cannot auto-sign a voluntary player contract")
    var emancipated: WorldState = _world("england")
    emancipated.strategy.relations[WarDirector.pair_key("ottomans", "byzantium")] = 55
    _check(
        emancipated.treaties.apply(emancipated, "vassalage", "ottomans", "byzantium"),
        "AI subject can hold a lawful contract"
    )
    emancipated.elapsed_days = 1183  # Quarterly decision after the three-year amicable term.
    emancipated.living_ai.run_quarterly(emancipated)
    _check(
        emancipated.treaties.overlord_of("byzantium") == "ottomans",
        "loyal AI does not auto-revolt on its three-year anniversary"
    )
    MilitaryDirector.apply_losses(emancipated.armies[emancipated.army_at("edirne")], 4800)
    _check(
        emancipated.treaties.preview(emancipated, "independence", "byzantium", "ottomans")["allowed"],
        "AI faces the same independence preview"
    )
    emancipated.living_ai.run_quarterly(emancipated)
    _check(
        emancipated.treaties.overlord_of("byzantium") == "",
        "AI really obtains independence when protector becomes weaker"
    )


func _test_paid_administration() -> void:
    var state: WorldState = _world()
    var country: Dictionary = state.player_country()
    var cost: int = state.strategy.administration_cost(state, "ottomans")
    var baseline: Dictionary = state.monthly_balance("ottomans")
    country["treasury"] = float(cost) - 1.0
    _check(
        not state.strategy.build_administration(state, "ottomans"), "same paid reform refuses insufficient player funds"
    )
    country["treasury"] = 500.0
    _check(state.strategy.build_administration(state, "ottomans"), "player pays for functioning civil service")
    _check(
        country["treasury"] == 500.0 - cost and country["administration"] == 1,
        "investment charges exact cost and records durable level"
    )
    var improved: Dictionary = state.monthly_balance("ottomans")
    _check(
        (
            float(improved["expenses"])
            == float(baseline["expenses"]) + state.strategy.administration_upkeep(state, "ottomans")
        ),
        "real recurring salaries enter monthly budget"
    )
    _check(float(improved["income"]) == float(baseline["income"]), "reform does not print imaginary income")
    state.advance_days(31)
    _check(country["stability"] >= 74.18, "salary-funded administration actually improves monthly stability")
    var amended: Dictionary = state.to_save_data()
    var restored: WorldState = _world()
    _check(
        restored.apply_save_data(amended) and restored.countries["ottomans"]["administration"] == 1,
        "administration persists through v7 save"
    )
    amended["countries"]["ottomans"]["administration"] = 9
    _check(not restored.apply_save_data(amended), "oversized administration rejected atomically")


func _test_recovery_market_budget() -> void:
    var state: WorldState = _world("england")
    var opening: float = float(state.monthly_balance("muscovy")["net"])
    var old_markets: Dictionary = {}
    for id in state.cities.by_province["moscow"]:
        old_markets[id] = int(state.cities.cities[id]["market"])
    _check(opening < -0.1, "small polity faces a real recurring fiscal deficit")
    state.advance_days(31)
    var built: String = ""
    for id in old_markets:
        if int(state.cities.cities[id]["market"]) > int(old_markets[id]):
            built = id
    _check(built != "", "AI funds a useful market before insolvency")
    if built == "":
        return
    var price: int = 30 + 20 * int(old_markets[built])
    _check(
        float(state.countries["muscovy"]["treasury"]) == 98.0 + opening - price,
        "the AI pays the same market price; no balancing treasury gift"
    )
    _check(
        int(state.countries["muscovy"]["tax_rate"]) == 30 and float(state.monthly_balance("muscovy")["net"]) > opening,
        "moderate real tax and market revenue fund a recurring deficit, not an invented subsidy"
    )
    var broke: WorldState = _world("england")
    broke.countries["muscovy"]["treasury"] = 50.0
    broke.advance_days(31)
    _check(
        int(broke.cities.cities[built]["market"]) == int(old_markets[built]),
        "inadequate reserve prevents a positive-return purchase even while solvent"
    )
    var player: WorldState = _world("muscovy")
    var player_before: float = float(player.countries["muscovy"]["treasury"])
    _check(player.cities.build_market(player, built), "player may buy that same market")
    _check(
        (
            float(player.countries["muscovy"]["treasury"]) == player_before - price
            and int(player.cities.cities[built]["market"]) == int(old_markets[built]) + 1
            and float(player.monthly_balance("muscovy")["net"]) > opening
        ),
        "player pays the identical price for the identical recurring benefit"
    )


func _test_player_treaty_ui() -> void:
    var state: WorldState = _world()
    state.strategy.relations[WarDirector.pair_key("ottomans", "byzantium")] = 20
    var screen: GameScreen = GAME_SCENE.instantiate() as GameScreen
    screen.configure(state)
    root.add_child(screen)
    await process_frame
    screen._map.select_province("constantinople")
    screen._context_dock.select("diplomacy")
    var button: Button = screen._diplomacy_card.treaty_actions["nonaggression"]
    _check(not button.disabled and button.text == "SALDIRMAZLIK", "player sees an allowed mutual agreement")
    button.pressed.emit()
    _check(
        state.treaties.protected("ottomans", "byzantium") and screen._declare_button.disabled,
        "UI pact changes the real war gate"
    )
    _check(screen._diplomacy_card.treaty_summary.text.contains("SALDIRMAZLIK"), "actual duration appears in drawer")
    _check(
        screen._status_label.text.contains("Saldırmazlık: imzalandı"),
        "player-facing treaty history names the actual binding pact in Turkish"
    )
    _check(
        button.text == "NAP'I FESHET" and button.tooltip_text.contains("30 ilişki"), "UI exposes breach consequences"
    )
    button.pressed.emit()
    _check(
        not state.treaties.protected("ottomans", "byzantium") and not screen._declare_button.disabled,
        "UI renunciation reopens a lawful border war"
    )
    _check(screen._status_label.text.contains("Saldırmazlık: feshedildi"), "paid breach appears in the player journal")
    screen.queue_free()
    await process_frame


func _test_save_and_migration() -> void:
    for source in [false, true]:
        var state: WorldState = _world("ottomans", source)
        state.strategy.relations[WarDirector.pair_key("ottomans", "byzantium")] = 30
        _check(state.treaties.apply(state, "nonaggression", "ottomans", "byzantium"), "v7 treaty for validation")
        var baseline: Dictionary = state.to_save_data()
        _check(baseline["save_version"] == 7 and baseline.has("treaties"), "v7 carries new section")
        var recovered: WorldState = _world("ottomans", source)
        _check(recovered.apply_save_data(baseline), "v7 live snapshot loads")
        _check(recovered.to_save_data() == baseline, "v7 snapshot exact after reload")
        var cases: Array[Dictionary] = []
        var bad: Dictionary = baseline.duplicate(true)
        bad["treaties"]["nonaggression"]["byzantium|ottomans"]["until"] += 1
        cases.append(bad)
        bad = baseline.duplicate(true)
        bad["treaties"]["alliances"]["ottomans|byzantium"] = {"since": 0, "until": 1825}
        cases.append(bad)
        bad = baseline.duplicate(true)
        bad["treaties"]["vassals"]["byzantium"] = {"overlord": "ottomans", "since": 0, "until": 1825}
        cases.append(bad)
        bad = baseline.duplicate(true)
        bad["treaties"]["threat"]["ottomans"] = 101
        cases.append(bad)
        bad = baseline.duplicate(true)
        bad["treaties"]["coalitions"]["ottomans"] = {"byzantium": {"since": 0, "until": 0}}
        cases.append(bad)
        bad = baseline.duplicate(true)
        bad.erase("treaties")
        cases.append(bad)
        for broken in cases:
            _check(not recovered.apply_save_data(broken), "malformed/contradictory v7 treaty rejected")
            _check(recovered.to_save_data() == baseline, "malformed v7 never partially mutates live state")
        var legacy: Dictionary = baseline.duplicate(true)
        legacy["save_version"] = 6
        legacy.erase("treaties")
        legacy.erase("ai_goals")
        for id in legacy["countries"]:
            legacy["countries"][id].erase("administration")
        _check(recovered.apply_save_data(legacy), "v6-shaped layout loads without v7 fields")
        _check(recovered.treaties.nonaggression.is_empty(), "v6 starts with no invented treaties")
        _check(recovered.to_save_data()["save_version"] == 7, "v6 saves only upgrade on next save")
        var file := FileAccess.open(TEST_SAVE, FileAccess.WRITE)
        _check(file != null, "v6-shaped campaign can be written to the legacy JSON save location")
        if file != null:
            file.store_string(JSON.stringify(legacy, "  ") + "\n")
            file.close()
            var disk: WorldState = SaveManager.load_campaign(TEST_SAVE)
            _check(disk != null, "v6-shaped file really loads through SaveManager")
            if disk != null:
                _check(disk.to_save_data() == recovered.to_save_data(), "disk v6 migration equals live v6 migration")
                disk.advance_days(60)
                recovered.advance_days(60)
                _check(
                    disk.to_save_data() == recovered.to_save_data(),
                    "disk-migrated v6 continues identically for 60 days"
                )
            DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))


func _check(ok: bool, description: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", description)
