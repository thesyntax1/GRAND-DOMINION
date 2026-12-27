extends SceneTree
## Economy, cities, politics, diplomacy, technology, AI and version 6 saves.
## Run with: godot --headless --path . --script res://tests/test_strategy.gd

const TEST_SAVE := "user://tests/grand_dominion_strategy.json"
var failures: int = 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    _test_budget_and_research()
    _test_cities_and_save_migration()
    _test_trade_and_war()
    _test_battle_aftermath()
    _test_unrest_and_ai()
    _test_save_validation_and_migration()
    _test_long_campaign()
    _test_campaign_sweep()
    DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE.get_basename() + ".backup.json"))
    print("GRAND DOMINION STRATEGY TESTS: ", "PASS" if failures == 0 else "%d FAILED" % failures)
    quit(0 if failures == 0 else 1)


func _new_world(country_id: String = "ottomans") -> WorldState:
    var state := WorldState.new()
    _check(state.load_campaign(), "1444 campaign initializes strategic state")
    _check(state.choose_country(country_id), "select " + country_id)
    return state


func _test_budget_and_research() -> void:
    var state: WorldState = _new_world()
    var ottomans: Dictionary = state.player_country()
    _check(float(ottomans["knowledge"]) == 20.0, "initial research points")
    _check(ottomans["technology"] == {"military": 0, "commerce": 0, "civic": 0}, "three research paths")
    var budget: Dictionary = state.monthly_balance("ottomans")
    _check(
        is_equal_approx(float(budget["income"]), float(budget["tax"]) + float(budget["trade"])),
        "tax and trade reconcile with income"
    )
    _check(budget["net"] == snappedf(float(budget["income"]) - float(budget["expenses"]), 0.1), "net reconciles")
    _check(budget["trade"] > 0 and budget["tax"] > 0, "real trade and taxation components")
    _check(state.monthly_balance("invalid")["income"] == 0.0, "unknown country has no revenue")

    var initial_trade: float = float(budget["trade"])
    var initial_tax: float = float(budget["tax"])
    _check(state.invest_in_province("edirne"), "infrastructure is a budget decision")
    _check(float(state.monthly_balance("ottomans")["trade"]) > initial_trade, "roads improve internal trade")
    _check(float(state.monthly_balance("ottomans")["tax"]) > initial_tax, "roads improve taxable production")
    _check(not state.strategy.research(state, "unknown"), "unknown technology rejected")
    _check(state.strategy.research_cost(ottomans, "military") == 18, "first research cost shown")
    _check(state.strategy.research(state, "military"), "starting knowledge unlocks military level one")
    _check(ottomans["technology"]["military"] == 1 and ottomans["knowledge"] == 2.0, "research spends points")
    _check(not state.strategy.research(state, "military"), "insufficient points block repeat research")
    _check(state.army_supply(state.army_at("edirne")) > 0.99, "logistics remains capped at 100 percent")
    state.advance_days(31)
    _check(ottomans["knowledge"] > 2.0, "population generates knowledge monthly")
    _check(state.last_monthly_report["knowledge_delta"] > 0.0, "knowledge progress is visible in monthly report")

    ottomans["knowledge"] = 100.0
    var attack_before: float = float(state.battle_forecast(state.army_at("edirne"), "constantinople")["attack_power"])
    _check(state.strategy.research(state, "military"), "second level accepts 32 points")
    _check(state.strategy.research(state, "military"), "third level accepts 46 points")
    _check(not state.strategy.research(state, "military"), "research capped at level three")
    _check(state.strategy.research_cost(ottomans, "military") == -1, "max level announces no next cost")
    _check(
        float(state.battle_forecast(state.army_at("edirne"), "constantinople")["attack_power"]) > attack_before,
        "military research improves a real combat forecast"
    )

    var capital: Dictionary = state.provinces["edirne"]
    var defenders: int = state.local_defense("edirne")
    var multiplier: float = state.defense_multiplier("edirne")
    var expenses: float = float(state.monthly_balance("ottomans")["expenses"])
    var price: int = state.strategy.fort_cost(capital)
    var treasury: float = float(ottomans["treasury"])
    _check(state.strategy.build_fort(state, "edirne"), "home province can build a fort")
    _check(is_equal_approx(float(ottomans["treasury"]), treasury - price), "fort costs treasury")
    _check(state.local_defense("edirne") == defenders + 300, "fort adds actual local defenders")
    _check(state.defense_multiplier("edirne") > multiplier, "fort increases actual defense")
    var foreign_defense: float = state.defense_multiplier("constantinople")
    state.countries["byzantium"]["technology"]["military"] = (
        state.strategy.tech(state.countries["byzantium"], "military") + 1
    )
    _check(state.defense_multiplier("constantinople") > foreign_defense, "defender's military tech improves defense")
    state.countries["byzantium"]["exhaustion"] = 100.0
    _check(state.defense_multiplier("constantinople") < foreign_defense, "exhaustion weakens defense")
    _check(float(state.monthly_balance("ottomans")["expenses"]) == expenses + 0.5, "fort costs monthly upkeep")
    _check(not state.strategy.build_fort(state, "paris"), "cannot build fort on foreign land")
    ottomans["treasury"] = 500.0
    _check(state.strategy.build_fort(state, "edirne"), "fort level two")
    _check(state.strategy.build_fort(state, "edirne"), "fort level three")
    _check(not state.strategy.build_fort(state, "edirne"), "fort stops at level three")

    var neutral_trade: float = state.strategy.trade_income(state, "ottomans")
    _check(state.strategy.set_policy(state, "mercantile"), "choose trade-focused policy")
    _check(state.strategy.trade_income(state, "ottomans") > neutral_trade, "mercantile policy raises real trade income")
    _check(not state.strategy.set_policy(state, "relief"), "policy cooldown prevents rapid switching")
    var old_stability: float = float(ottomans["stability"])
    state.advance_days(29)  # March 1 after January 31 and leap February 29.
    _check(float(ottomans["stability"]) < old_stability, "mercantile policy sacrifices monthly stability")
    state.advance_days(61)
    _check(state.elapsed_days >= int(ottomans["policy_until"]), "policy cooldown expires on its specified day")
    _check(state.strategy.set_policy(state, "relief"), "switch to welfare once cooldown ends")
    _check(state.strategy.trade_income(state, "ottomans") < neutral_trade, "welfare sacrifices trade revenue")
    _check(not state.strategy.set_policy(state, "unknown"), "unknown policy rejected")


func _test_cities_and_save_migration() -> void:
    var state: WorldState = _new_world()
    _check(state.cities.cities.size() == 100, "100 named settlements are scenario data, not duplicated provinces")
    for id in state.province_order:
        var ids: Array = state.cities.by_province[id]
        _check(ids.size() == 2, id + " has a center and another named settlement")
        var people: int = (
            int(state.cities.cities[ids[0]]["population"]) + int(state.cities.cities[ids[1]]["population"])
        )
        _check(people <= int(state.provinces[id]["population"]), id + " city people are part of province population")
    var target: String = "edirne:1"
    _check(state.cities.cities[target]["name"] == "Tekirdağ", "Edirne contains a distinct named coastal town")
    _check(not state.cities.build_market(state, "bad-city"), "unknown settlement cannot receive investment")
    _check(not state.cities.build_market(state, "paris:0"), "foreign settlement cannot receive investment")
    var before_trade: float = float(state.monthly_balance("ottomans")["trade"])
    var before_treasury: float = float(state.player_country()["treasury"])
    var cost: int = state.cities.market_cost(target)
    _check(state.cities.build_market(state, target), "port market is a real player decision")
    _check(state.cities.cities[target]["market"] == 1, "market level changes after investment")
    _check(float(state.player_country()["treasury"]) == before_treasury - cost, "city investment spends treasury")
    _check(float(state.monthly_balance("ottomans")["trade"]) > before_trade, "city market raises actual trade")
    var before_people: int = int(state.cities.cities[target]["population"])
    state.advance_days(31)
    _check(int(state.cities.cities[target]["population"]) > before_people, "city inhabitants grow with province")
    before_people = int(state.cities.cities[target]["population"])
    _check(state.recruit_in_province("edirne"), "city test recruits from its parent province")
    _check(int(state.cities.cities[target]["population"]) < before_people, "recruitment reduces city population too")
    var baseline: Dictionary = state.to_save_data()
    var restored: WorldState = _new_world()
    _check(restored.apply_save_data(baseline), "v6 save restores changed city population and market")
    _check(restored.to_save_data() == baseline, "city + economy checkpoint round-trips exactly")
    var invalid: Dictionary = baseline.duplicate(true)
    invalid["cities"][target]["market"] = 4
    _reject(state, baseline, invalid, "out-of-range market rejected")
    invalid = baseline.duplicate(true)
    invalid["cities"][target]["population"] = -1
    _reject(state, baseline, invalid, "negative city population rejected")
    invalid = baseline.duplicate(true)
    invalid["cities"]["edirne:0"]["population"] = int(baseline["provinces"]["edirne"]["population"])
    _reject(state, baseline, invalid, "city population cannot exceed parent province")
    invalid = baseline.duplicate(true)
    invalid["cities"].erase(target)
    _reject(state, baseline, invalid, "missing settlement rejected atomically")
    invalid = baseline.duplicate(true)
    invalid.erase("cities")
    _reject(state, baseline, invalid, "missing v5 city section rejected")

    var legacy: Dictionary = baseline.duplicate(true)
    legacy["save_version"] = 4
    legacy.erase("cities")
    var migrated: WorldState = _new_world()
    _check(migrated.apply_save_data(legacy), "v4 save migrates with city seed based on saved population")
    _check(migrated.to_save_data()["save_version"] == 7, "v4 city migration upgrades to v7")
    _check(
        (
            int(migrated.cities.cities[target]["population"])
            == roundi(float(legacy["provinces"]["edirne"]["population"]) * 0.07)
        ),
        "v4 city population derives from the saved province, not the new campaign"
    )
    _check(migrated.cities.cities[target]["market"] == 0, "v4 receives scenario starting markets")
    _check(migrated.apply_save_data(baseline), "migrated campaign can load full city checkpoint")
    _check(migrated.to_save_data() == baseline, "no stale city records after v4-to-v5 load")

    var revolt: WorldState = _new_world()
    var original: int = int(revolt.cities.cities["edirne:0"]["population"])
    revolt.provinces["edirne"]["unrest"] = 80.0
    revolt.advance_days(31)
    _check(int(revolt.cities.cities["edirne:0"]["population"]) < original, "local revolt also hurts the city")
    _check(revolt.cities.cities["edirne:0"]["market"] == 1, "revolt does not invent a destroyed market")

    var ai: WorldState = _new_world()
    ai.countries["venice"]["treasury"] = 500.0
    for province in ai.get_country_provinces("venice"):
        province["infrastructure"] = 5
    var original_market: int = 0
    for province in ai.get_country_provinces("venice"):
        for id in ai.cities.by_province[province["id"]]:
            original_market += int(ai.cities.cities[id]["market"])
    ai.advance_days(31)
    var developed: int = 0
    for province in ai.get_country_provinces("venice"):
        for id in ai.cities.by_province[province["id"]]:
            developed += int(ai.cities.cities[id]["market"])
    _check(developed > original_market, "wealthy AI invests in city market")


func _test_trade_and_war() -> void:
    var state: WorldState = _new_world()
    var key: String = WarDirector.pair_key("ottomans", "byzantium")
    _check(state.strategy.is_neighbor(state, "ottomans", "byzantium"), "real border permits diplomacy")
    _check(not state.strategy.is_neighbor(state, "ottomans", "france"), "distant nation is not a trade neighbor")
    _check(not state.strategy.trade_preview(state, "byzantium")["allowed"], "trust threshold blocks initial pact")
    _check(not state.strategy.sign_trade(state, "france"), "no remote trade treaty")
    var treasury: float = float(state.player_country()["treasury"])
    _check(state.strategy.send_gift(state, "byzantium"), "envoy raises relations")
    _check(state.strategy.relation("byzantium", "ottomans") == 20, "relationship is symmetric")
    _check(float(state.player_country()["treasury"]) == treasury - 15.0, "envoy spends 15 ducats")
    _check(not state.strategy.send_gift(state, "byzantium"), "envoy cooldown starts immediately")
    var own_trade: float = float(state.monthly_balance("ottomans")["trade"])
    var neighbor_trade: float = float(state.monthly_balance("byzantium")["trade"])
    _check(state.strategy.trade_preview(state, "byzantium")["allowed"], "relations unlock pact")
    _check(state.strategy.sign_trade(state, "byzantium"), "both neighbors sign a treaty")
    _check(state.strategy.trade_pacts[key] == StrategyDirector.TRADE_DURATION, "treaty has dated expiry")
    _check(float(state.monthly_balance("ottomans")["trade"]) > own_trade, "player gains trade revenue")
    _check(float(state.monthly_balance("byzantium")["trade"]) > neighbor_trade, "AI partner also gains trade revenue")
    _check(not state.strategy.sign_trade(state, "byzantium"), "active treaty cannot be duplicated")
    _check(state.strategy.relation("ottomans", "byzantium") == 25, "treaty increases relations")
    state.player_country()["knowledge"] = 100.0
    _check(state.strategy.research(state, "commerce"), "commerce technology can be researched")
    _check(float(state.monthly_balance("ottomans")["trade"]) > own_trade, "commerce technology affects income")
    state.advance_days(StrategyDirector.GIFT_COOLDOWN - 1)
    _check(not state.strategy.gift_preview(state, "byzantium")["allowed"], "gift cooldown applies through day 89")
    state.advance_day()
    _check(state.strategy.gift_preview(state, "byzantium")["allowed"], "gift cooldown releases on day 90")
    state.advance_days(StrategyDirector.TRADE_DURATION - StrategyDirector.GIFT_COOLDOWN - 1)
    _check(not state.strategy.trade_preview(state, "byzantium")["allowed"], "treaty active through day 359")
    state.advance_day()
    _check(not state.strategy.trade_pacts.has(key), "expired trade treaty is removed at monthly boundary")
    _check(state.strategy.trade_preview(state, "byzantium")["allowed"], "pact can be renewed on day 360")
    _check(state.strategy.sign_trade(state, "byzantium"), "renewal writes a new expiry")

    var other: WorldState = _new_world()
    _check(other.strategy.send_gift(other, "byzantium"), "new envoy for war-breaking case")
    _check(other.strategy.sign_trade(other, "byzantium"), "new pact for war-breaking case")
    var stability: float = float(other.player_country()["stability"])
    var peace_trade: float = float(other.monthly_balance("ottomans")["trade"])
    _check(other.diplomacy.declare_war(other, "byzantium"), "declaration starts actual war")
    _check(not other.strategy.trade_pacts.has(key), "war immediately terminates existing pact")
    _check(float(other.player_country()["stability"]) == stability - 5.0, "breaking a treaty costs stability")
    _check(other.strategy.relation("ottomans", "byzantium") == -20, "war damages diplomatic relations")
    _check(float(other.monthly_balance("ottomans")["trade"]) < peace_trade, "hostilities reduce trade")
    _check(not other.strategy.gift_preview(other, "byzantium")["allowed"], "no envoy during war")
    other.advance_days(WarDirector.MIN_PEACE_DAYS)
    _check(other.diplomacy.offer_peace(other, "byzantium"), "peace still works after pact breaking")
    _check(other.strategy.relation("ottomans", "byzantium") == -15, "peace softens the rivalry")


func _test_battle_aftermath() -> void:
    var battle: WorldState = _new_world("france")
    battle.provinces["dijon"]["terrain"] = "plains"  # Isolate an otherwise close terrain comparison.
    _check(battle.diplomacy.declare_war(battle, "burgundy"), "after-action test starts a border war")
    var french_army: String = battle.army_at("paris")
    var march_days: int = int(battle.order_preview(french_army, "dijon")["days"])
    _check(battle.issue_order(french_army, "dijon"), "after-action test starts a real battle")
    battle.advance_days(march_days)
    _check(battle.last_military_report["outcome"] == "captured", "army captures an enemy province")
    _check(float(battle.countries["france"]["exhaustion"]) > 0.0, "attacker casualties add war exhaustion")
    _check(float(battle.countries["burgundy"]["exhaustion"]) > 0.0, "defender casualties add war exhaustion")
    _check(float(battle.provinces["dijon"]["unrest"]) >= 34.0, "newly conquered land gains unrest")
    battle.advance_days(31)
    var exhaustion: float = float(battle.countries["france"]["exhaustion"])
    _check(exhaustion > 1.6, "ongoing war continues to raise fatigue monthly")
    _check(battle.diplomacy.offer_peace(battle, "burgundy"), "winning war can end with existing peace mechanic")
    battle.advance_days(31)
    _check(float(battle.countries["france"]["exhaustion"]) < exhaustion, "peacetime recovers war exhaustion")
    var frontier: WorldState = _new_world()
    frontier.countries["mamluks"]["treasury"] = 500.0
    _check(frontier.diplomacy.declare_war(frontier, "mamluks"), "wealthy frontier AI enters a border war")
    frontier.advance_days(31)
    _check(frontier.provinces["ankara"]["owner"] == "mamluks", "AI reaches the Ottoman frontier on foot")
    _check(frontier.provinces["ankara"]["fort"] > 0, "wealthy AI fortifies a threatened captured border")


func _test_unrest_and_ai() -> void:
    var state: WorldState = _new_world()
    var province: Dictionary = state.provinces["edirne"]
    var country: Dictionary = state.player_country()
    var report: Array[Dictionary] = []
    state.strategy_event.connect(func(event: Dictionary) -> void: report.append(event))
    _check(not state.strategy.can_relieve(state, "edirne"), "cannot pay for unnecessary initial relief")
    _check(not state.strategy.relieve(state, "paris"), "foreign province relief blocked")
    _check(state.set_tax_rate("ottomans", 45), "high tax choice")
    country["stability"] = 15.0
    country["exhaustion"] = 90.0
    province["unrest"] = 74.0
    var original_population: int = int(province["population"])
    var original_infrastructure: int = int(province["infrastructure"])
    var low_tax_income: float = float(state.monthly_balance("ottomans")["tax"])
    province["unrest"] = 10.0
    _check(float(state.monthly_balance("ottomans")["tax"]) > low_tax_income, "unrest removes taxable output")
    province["unrest"] = 74.0
    state.advance_days(31)
    _check(state.last_monthly_report["revolts"].has("edirne"), "monthly report records own revolt")
    _check(int(province["population"]) < original_population, "revolt destroys population")
    _check(int(province["infrastructure"]) == original_infrastructure - 1, "revolt damages infrastructure")
    _check(float(province["unrest"]) == 45.0, "revolt resets but does not eliminate local unrest")
    _check(int(province["revolt_until"]) == state.elapsed_days + 90, "revolt cannot recur before 90 days")
    _check(float(country["stability"]) < 15.0, "revolt and war exhaustion erode stability")
    var saw_revolt: bool = false
    for event in report:
        if event["type"] == "revolt" and event["province"] == "edirne":
            saw_revolt = true
    _check(saw_revolt, "revolt is delivered as UI-ready event")
    _check(state.strategy.can_relieve(state, "edirne"), "player can aid an unrestful province")
    var treasury: float = float(country["treasury"])
    _check(state.strategy.relieve(state, "edirne"), "relief reduces local unrest")
    _check(float(province["unrest"]) == 13.0 and province["revolt_until"] == 0, "relief reduces risk by 32")
    _check(float(country["treasury"]) == treasury - 24.0, "relief costs real money")
    _check(not state.strategy.relieve(state, "edirne"), "cannot repeatedly buy relief below threshold")

    var ai: WorldState = _new_world()
    var venice: Dictionary = ai.countries["venice"]
    venice["stability"] = 40.0
    venice["treasury"] = 500.0
    ai.provinces["venice"]["unrest"] = 70.0
    ai.advance_days(31)
    _check(venice["policy"] == "relief", "AI reacts to low stability with welfare policy")
    _check(venice["tax_rate"] <= 23, "AI responds to unrest with lower tax")
    _check(float(ai.provinces["venice"]["unrest"]) < 65.0, "AI pays to ease an unrestful province")
    _check(venice["technology"]["commerce"] == 1, "peacetime AI invests in commerce knowledge")
    _check(ai.provinces["venice"]["infrastructure"] > 2, "wealthy AI also develops profitable infrastructure")
    ai.advance_days(9 * 31)  # AI-AI borders develop diplomatic ties while player stays out.
    var key: String = WarDirector.pair_key("austria", "poland")
    _check(ai.strategy.relation("austria", "poland") >= 25, "peaceful AI neighbors gradually improve relations")
    _check(int(ai.strategy.trade_pacts.get(key, 0)) > ai.elapsed_days, "AI neighbors negotiate mutual trade")
    _check(float(ai.monthly_balance("austria")["trade"]) > 0.0, "AI pact enters the live economy")
    _check(ai.countries["austria"]["technology"]["commerce"] > 0, "AI researches rather than hoarding points")
    var bankrupt: WorldState = _new_world()
    bankrupt.countries["austria"]["treasury"] = -1000.0
    bankrupt.countries["poland"]["treasury"] = -1000.0
    bankrupt.advance_days(10 * 31)
    _check(
        int(bankrupt.strategy.trade_pacts.get(key, 0)) <= bankrupt.elapsed_days,
        "AI cannot sign an unaffordable bilateral treaty"
    )


func _test_save_validation_and_migration() -> void:
    var state: WorldState = _new_world()
    _check(state.strategy.send_gift(state, "byzantium"), "save: envoy")
    _check(state.strategy.sign_trade(state, "byzantium"), "save: treaty")
    _check(state.strategy.research(state, "military"), "save: research")
    _check(state.strategy.set_policy(state, "mercantile"), "save: policy")
    _check(state.strategy.build_fort(state, "edirne"), "save: fort")
    state.provinces["edirne"]["unrest"] = 40.0
    _check(state.strategy.relieve(state, "edirne"), "save: relief")
    _check(state.diplomacy.declare_war(state, "mamluks"), "save: second neighbor war")
    _check(state.issue_order(state.army_at("edirne"), "bursa"), "save: army march")
    var baseline: Dictionary = state.to_save_data()
    _check(baseline["save_version"] == 7, "schema version seven")
    _check(SaveManager.save_campaign(state, TEST_SAVE), "new complex campaign can be saved")
    var json: String = FileAccess.get_file_as_string(TEST_SAVE)
    _check(json.length() < 200000 and not json.contains('"parts"'), "save stays small and omits atlas geometry")
    var restored: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(restored != null, "complex campaign can be loaded")
    if restored == null:
        return
    _check(restored.to_save_data() == baseline, "all strategic, military and diplomatic state round-trips")
    var conflicts: Dictionary = baseline.duplicate(true)
    var war_key: String = WarDirector.pair_key("ottomans", "mamluks")
    conflicts["trade_pacts"][war_key] = state.elapsed_days + 90
    _reject(state, baseline, conflicts, "war and trade on one border cannot coexist")
    var invalid: Dictionary = baseline.duplicate(true)
    invalid["countries"]["ottomans"]["knowledge"] = -1
    _reject(state, baseline, invalid, "negative knowledge rejected")
    invalid = baseline.duplicate(true)
    invalid["countries"]["ottomans"]["technology"]["military"] = 4
    _reject(state, baseline, invalid, "research over maximum rejected")
    invalid = baseline.duplicate(true)
    invalid["countries"]["ottomans"]["policy"] = "fictional"
    _reject(state, baseline, invalid, "invalid government policy rejected")
    invalid = baseline.duplicate(true)
    invalid["countries"]["ottomans"]["policy_until"] = state.elapsed_days + 91
    _reject(state, baseline, invalid, "impossible policy cooldown rejected")
    invalid = baseline.duplicate(true)
    invalid["countries"]["ottomans"]["exhaustion"] = 101
    _reject(state, baseline, invalid, "exhaustion capped in save")
    invalid = baseline.duplicate(true)
    invalid["provinces"]["edirne"]["unrest"] = -4
    _reject(state, baseline, invalid, "invalid unrest rejected")
    invalid = baseline.duplicate(true)
    invalid["provinces"]["edirne"]["fort"] = 4
    _reject(state, baseline, invalid, "invalid fort rejected")
    invalid = baseline.duplicate(true)
    invalid["provinces"]["edirne"]["revolt_until"] = state.elapsed_days + 91
    _reject(state, baseline, invalid, "impossible revolt cooldown rejected")
    invalid = baseline.duplicate(true)
    invalid["relations"][WarDirector.pair_key("ottomans", "byzantium")] = 101
    _reject(state, baseline, invalid, "out-of-range relation rejected")
    invalid = baseline.duplicate(true)
    invalid["relations"]["ottomans|byzantium"] = 0
    _reject(state, baseline, invalid, "noncanonical relation pair rejected")
    invalid = baseline.duplicate(true)
    invalid["trade_pacts"][WarDirector.pair_key("ottomans", "byzantium")] = state.elapsed_days + 361
    _reject(state, baseline, invalid, "impossible treaty duration rejected")
    invalid = baseline.duplicate(true)
    invalid["gift_cooldowns"][WarDirector.pair_key("ottomans", "byzantium")] = state.elapsed_days + 91
    _reject(state, baseline, invalid, "impossible envoy cooldown rejected")
    invalid = baseline.duplicate(true)
    invalid["date"]["elapsed_days"] = "broken"
    _reject(state, baseline, invalid, "malformed date rejected before policy validation")
    invalid = baseline.duplicate(true)
    invalid["save_version"] = [4]
    _reject(state, baseline, invalid, "nonnumeric version rejected without a runtime exception")

    var legacy: Dictionary = baseline.duplicate(true)
    legacy["save_version"] = 3
    legacy.erase("cities")
    legacy.erase("relations")
    legacy.erase("trade_pacts")
    legacy.erase("gift_cooldowns")
    for id in state.country_order:
        for field in ["knowledge", "technology", "policy", "policy_until", "exhaustion"]:
            legacy["countries"][id].erase(field)
    for id in state.province_order:
        for field in ["unrest", "revolt_until", "fort"]:
            legacy["provinces"][id].erase(field)
    var migrated: WorldState = _new_world()
    _check(migrated.apply_save_data(legacy), "version 3 border-war save migrates")
    _check(migrated.to_save_data()["save_version"] == 7, "version 3 save upgrades to version 7")
    _check(migrated.diplomacy.is_at_war("ottomans", "mamluks"), "version 3 war survives migration")
    _check(migrated.armies[migrated.army_at("edirne")]["destination"] == "bursa", "version 3 march survives")
    _check(migrated.strategy.trade_pacts.is_empty(), "version 3 receives empty trade agreements")
    _check(migrated.player_country()["knowledge"] == 20.0, "version 3 receives initial research pool")
    _check(migrated.provinces["edirne"]["fort"] == 0, "version 3 receives starting forts")
    _check(
        not migrated.to_save_data().has("policy") and migrated.player_country()["policy"] == "balanced",
        "migration seeds balanced policy without adding bogus root fields"
    )
    _check(migrated.apply_save_data(baseline), "saved version 7 can replace a migrated live campaign")
    _check(migrated.to_save_data() == baseline, "migration never leaves stale strategic fields")

    state.advance_days(5)
    _check(SaveManager.save_campaign(state, TEST_SAVE), "second valid save preserves a backup")
    var damaged: FileAccess = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
    damaged.store_string(JSON.stringify(invalid))
    damaged.close()
    var fallback: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(fallback != null and fallback.to_save_data() == baseline, "invalid version falls back to strategic backup")
    damaged = FileAccess.open(TEST_SAVE, FileAccess.WRITE)
    damaged.store_string("{bad save")
    damaged.close()
    fallback = SaveManager.load_campaign(TEST_SAVE)
    _check(fallback != null and fallback.to_save_data() == baseline, "corrupt JSON falls back to strategic backup")


func _test_long_campaign() -> void:
    var state: WorldState = _new_world("england")
    _check(state.strategy.send_gift(state, "scotland"), "long test starts with active diplomacy")
    _check(state.strategy.sign_trade(state, "scotland"), "long test starts with mutual trade")
    _check(state.diplomacy.declare_war(state, "burgundy") == false, "non-neighbor war still blocked")
    _check(state.diplomacy.declare_war(state, "scotland"), "long test begins reactive military war")
    var start_time: int = Time.get_ticks_msec()
    for day_index in range(3 * 365):
        state.advance_day()
        if day_index % 91 != 90:
            continue
        var snapshot: Dictionary = state.to_save_data()
        _check(SaveManager.save_campaign(state, TEST_SAVE), "multi-year checkpoint can be written")
        var restored: WorldState = SaveManager.load_campaign(TEST_SAVE)
        var valid: bool = restored != null and restored.to_save_data() == snapshot
        _check(valid, "multi-year checkpoint restores exactly after day %d" % state.elapsed_days)
        if not valid:
            break
        restored.advance_days(13)
        state.advance_days(13)
        _check(restored.to_save_data() == state.to_save_data(), "resumed simulation matches after 13 days")
        # The loop intentionally does not fake player input; it stresses monthly AI,
        # treaty renewal, truce/cooldown expiry and a changing war frontier.
    var duration: int = Time.get_ticks_msec() - start_time
    _check(state.year >= 1447, "simulation crosses several years and leap days")
    _check(state.countries.size() == 23 and state.provinces.size() == 50, "long run keeps all country/province records")
    _check(state.strategy.relation("france", "burgundy") >= 25, "AI diplomacy continues during player's war")
    print(
        (
            "STRATEGY BENCHMARK: %d elapsed days in %d ms; save %d bytes"
            % [state.elapsed_days, duration, FileAccess.get_file_as_bytes(TEST_SAVE).size()]
        )
    )


func _test_campaign_sweep() -> void:
    var reference: WorldState = _new_world()
    var started: int = Time.get_ticks_msec()
    for country_id in reference.country_order:
        var state: WorldState = _new_world(country_id)
        var opponent: String = ""
        for candidate_id in state.country_order:
            if state.diplomacy.war_preview(state, candidate_id)["allowed"]:
                opponent = candidate_id
                break
        _check(opponent != "", country_id + " has a playable border")
        if opponent == "":
            continue
        _check(state.strategy.send_gift(state, opponent), country_id + " can send a starting envoy")
        _check(state.strategy.sign_trade(state, opponent), country_id + " can sign a border treaty")
        _check(state.diplomacy.declare_war(state, opponent), country_id + " can break a treaty and fight")
        for year_index in range(2):
            state.advance_days(365)
            var snapshot: Dictionary = state.to_save_data()
            var resumed: WorldState = WorldState.new()
            var valid: bool = resumed.load_campaign() and resumed.apply_save_data(snapshot)
            _check(valid, "%s: v6 state remains valid after year %d" % [country_id, year_index + 1])
            if not valid:
                break
            _check(resumed.to_save_data() == snapshot, country_id + ": yearly checkpoint round-trips")
            resumed.advance_days(14)
            state.advance_days(14)
            _check(resumed.to_save_data() == state.to_save_data(), country_id + ": deterministic resumed frontier")
    print("STRATEGY SWEEP: 23 playable countries, two in-game years each, %d ms" % [Time.get_ticks_msec() - started])


func _reject(state: WorldState, baseline: Dictionary, invalid: Dictionary, reason: String) -> void:
    _check(not state.apply_save_data(invalid), reason)
    _check(state.to_save_data() == baseline, reason + " without partial mutation")


func _check(ok: bool, description: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", description)
