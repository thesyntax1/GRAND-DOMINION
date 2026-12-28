class_name StrategyDirector
extends RefCounted
## Monthly, data-oriented domestic/economic/diplomatic decisions. No per-province
## nodes and no daily country AI. All values are small enough to save directly.

const TECH_TRACKS := ["military", "commerce", "civic"]
const POLICIES := ["balanced", "mercantile", "relief"]
const MAX_TECH := 3
const MAX_FORT := 3
const MAX_ADMINISTRATION := 3
const GIFT_COST := 15.0
const TRADE_COST := 20.0
const POLICY_COST := 12.0
const RELIEF_COST := 24.0
const GIFT_COOLDOWN := 90
const POLICY_COOLDOWN := 90
const TRADE_DURATION := 360

var relations: Dictionary = {}  # sorted country pair -> -100..100
var trade_pacts: Dictionary = {}  # sorted country pair -> expiry elapsed day
var gift_cooldowns: Dictionary = {}  # sorted country pair -> earliest next gift day


func seed(world: WorldState) -> void:
    relations.clear()
    trade_pacts.clear()
    gift_cooldowns.clear()
    for country in world.countries.values():
        country["knowledge"] = 20.0
        country["technology"] = {"military": 0, "commerce": 0, "civic": 0}
        country["policy"] = "balanced"
        country["policy_until"] = 0
        country["exhaustion"] = 0.0
        country["administration"] = 0
    for province in world.provinces.values():
        province["unrest"] = 10.0
        province["revolt_until"] = 0
        province["fort"] = int(province.get("fort", 0))


func relation(a: String, b: String) -> int:
    return int(relations.get(WarDirector.pair_key(a, b), 0)) if a != b else 0


func is_neighbor(world: WorldState, a: String, b: String) -> bool:
    if a == b or not world.countries.has(a) or not world.countries.has(b):
        return false
    for province in world.get_country_provinces(a):
        for neighbor in world.neighbors_of(str(province["id"])):
            if str(world.provinces[neighbor]["owner"]) == b:
                return true
    return false


func taxable_production(world: WorldState, province_id: String) -> float:
    var province: Dictionary = world.provinces[province_id]
    return (
        float(province["production"])
        * (1.0 + float(province["infrastructure"]) * 0.18)
        * (1.0 - float(province["unrest"]) * 0.005)
    )


func province_income_estimate(world: WorldState, province_id: String) -> Dictionary:
    # The local share of the real budget calculation. Cross-border pacts are
    # country-wide and deliberately not attributed to an invented city route.
    if not world.provinces.has(province_id):
        return {"tax": 0.0, "trade": 0.0}
    var country: Dictionary = world.countries[world.provinces[province_id]["owner"]]
    var tax: float = taxable_production(world, province_id) * float(country["tax_rate"]) / 100.0
    tax *= maxf(0.4, float(country["stability"]) / 100.0) * (1.0 - float(country["exhaustion"]) * 0.003)
    var trade: float = _local_trade_base(world, province_id) * trade_modifier(country)
    return {"tax": snappedf(tax, 0.1), "trade": snappedf(trade, 0.1)}


func _local_trade_base(world: WorldState, province_id: String) -> float:
    var province: Dictionary = world.provinces[province_id]
    var base: float = (
        float(province["production"]) * (0.065 + float(province["infrastructure"]) * 0.016)
        + world.cities.province_trade_base(province_id, province)
    )
    return base * (1.0 - world.naval.blockade(world, province_id) * 0.65)


func trade_income(world: WorldState, country_id: String) -> float:
    var owned: Array[Dictionary] = world.get_country_provinces(country_id)
    if owned.is_empty():
        return 0.0
    var country: Dictionary = world.countries[country_id]
    var base: float = 0.0
    var neighbors: Dictionary = {}
    for province in owned:
        var id: String = str(province["id"])
        base += _local_trade_base(world, id)
        for neighbor in world.neighbors_of(id):
            var other: String = str(world.provinces[neighbor]["owner"])
            if other != country_id and not world.diplomacy.is_at_war(country_id, other):
                neighbors[other] = true
    for other in neighbors:
        base += (
            (0.7 + float(relation(country_id, str(other))) / 250.0)
            * (
                2.0
                if int(trade_pacts.get(WarDirector.pair_key(country_id, str(other)), 0)) > world.elapsed_days
                else 0.7
            )
        )
    return snappedf(maxf(0.0, base * trade_modifier(country)), 0.1)


func trade_modifier(country: Dictionary) -> float:
    var policy_factor: float = (
        1.25 if country["policy"] == "mercantile" else (0.8 if country["policy"] == "relief" else 1.0)
    )
    return policy_factor * (1.0 - float(country["exhaustion"]) * 0.004) * (1.0 + 0.12 * tech(country, "commerce"))


func tech(country: Dictionary, track: String) -> int:
    return int(country["technology"].get(track, 0))


func research_cost(country: Dictionary, track: String) -> int:
    if track not in TECH_TRACKS or tech(country, track) >= MAX_TECH:
        return -1
    return 18 + 14 * tech(country, track)


func research(world: WorldState, track: String) -> bool:
    var country: Dictionary = world.player_country()
    var cost: int = research_cost(country, track)
    if cost < 0 or float(country["knowledge"]) < cost or world.active_capital(world.player_country_id) == "":
        return false
    country["knowledge"] = snappedf(float(country["knowledge"]) - cost, 0.1)
    country["technology"][track] = tech(country, track) + 1
    world.strategy_event.emit({"type": "research", "track": track, "level": tech(country, track)})
    world.values_changed.emit()
    return true


func set_policy(world: WorldState, policy: String) -> bool:
    var country: Dictionary = world.player_country()
    if (
        policy not in POLICIES
        or country["policy"] == policy
        or world.elapsed_days < int(country["policy_until"])
        or float(country["treasury"]) < POLICY_COST
        or world.active_capital(world.player_country_id) == ""
    ):
        return false
    world._set_treasury(world.player_country_id, snappedf(float(country["treasury"]) - POLICY_COST, 0.1), "domestic_policy")
    country["policy"] = policy
    country["policy_until"] = world.elapsed_days + POLICY_COOLDOWN
    world.strategy_event.emit({"type": "policy", "policy": policy})
    world.values_changed.emit()
    return true


func administration_cost(world: WorldState, country_id: String) -> int:
    if not world.countries.has(country_id) or world.active_capital(country_id) == "":
        return -1
    var level: int = int(world.countries[country_id]["administration"])
    return -1 if level >= MAX_ADMINISTRATION else 70 + 50 * level + 10 * world.get_country_provinces(country_id).size()


func administration_upkeep(world: WorldState, country_id: String) -> float:
    return snappedf(
        (
            int(world.countries[country_id]["administration"])
            * (1.0 + 0.4 * world.get_country_provinces(country_id).size())
        ),
        0.1
    )


func build_administration(world: WorldState, country_id: String) -> bool:
    var cost: int = administration_cost(world, country_id)
    if cost < 0 or float(world.countries[country_id]["treasury"]) < cost:
        return false
    var country: Dictionary = world.countries[country_id]
    world._set_treasury(country_id, snappedf(float(country["treasury"]) - cost, 0.1), "investment_administration")
    country["administration"] = int(country["administration"]) + 1
    world.strategy_event.emit(
        {"type": "administration", "actor": country_id, "level": country["administration"], "cost": cost}
    )
    world.values_changed.emit()
    return true


func fort_cost(province: Dictionary) -> int:
    return -1 if int(province["fort"]) >= MAX_FORT else 45 + 25 * int(province["fort"])


func build_fort(world: WorldState, province_id: String) -> bool:
    if not world.provinces.has(province_id):
        return false
    var province: Dictionary = world.provinces[province_id]
    var cost: int = fort_cost(province)
    var country: Dictionary = world.player_country()
    if (
        str(province["owner"]) != world.player_country_id
        or cost < 0
        or float(country["treasury"]) < cost
        or world.sieges.sieges.has(province_id)
    ):
        return false
    world._set_treasury(world.player_country_id, snappedf(float(country["treasury"]) - cost, 0.1), "investment_fort")
    province["fort"] = int(province["fort"]) + 1
    world.strategy_event.emit({"type": "fort", "province": province_id, "level": province["fort"]})
    world.values_changed.emit()
    return true


func can_relieve(world: WorldState, province_id: String) -> bool:
    if not world.provinces.has(province_id):
        return false
    var province: Dictionary = world.provinces[province_id]
    return (
        str(province["owner"]) == world.player_country_id
        and world.active_capital(world.player_country_id) != ""
        and float(world.player_country()["treasury"]) >= RELIEF_COST
        and (float(province["unrest"]) >= 15.0 or int(province["revolt_until"]) > world.elapsed_days)
    )


func relieve(world: WorldState, province_id: String) -> bool:
    if not can_relieve(world, province_id):
        return false
    var province: Dictionary = world.provinces[province_id]
    var country: Dictionary = world.player_country()
    world._set_treasury(world.player_country_id, snappedf(float(country["treasury"]) - RELIEF_COST, 0.1), "domestic_relief")
    province["unrest"] = snappedf(maxf(0.0, float(province["unrest"]) - 32.0), 0.1)
    province["revolt_until"] = 0
    world.strategy_event.emit({"type": "relief", "province": province_id})
    world.values_changed.emit()
    return true


func gift_preview(world: WorldState, target_id: String) -> Dictionary:
    var result: Dictionary = {"allowed": false, "reason": "İlişki için yabancı bir devlet seç."}
    var player: String = world.player_country_id
    if target_id == player or not world.countries.has(target_id) or world.active_capital(target_id) == "":
        return result
    if world.active_capital(player) == "" or world.diplomacy.is_at_war(player, target_id):
        result["reason"] = "Savaşta veya topraksızken hediye gönderilemez."
    elif world.elapsed_days < int(gift_cooldowns.get(WarDirector.pair_key(player, target_id), 0)):
        result["reason"] = (
            "Yeni elçi için %d gün bekle."
            % (int(gift_cooldowns[WarDirector.pair_key(player, target_id)]) - world.elapsed_days)
        )
    elif float(world.player_country()["treasury"]) < GIFT_COST:
        result["reason"] = "%d duka gerekli." % int(GIFT_COST)
    elif relation(player, target_id) >= 100:
        result["reason"] = "İlişkiler zaten en yüksek düzeyde."
    else:
        result = {
            "allowed": true, "reason": "+20 ilişki; %d duka, %d gün elçi beklemesi." % [int(GIFT_COST), GIFT_COOLDOWN]
        }
    return result


func send_gift(world: WorldState, target_id: String) -> bool:
    if not gift_preview(world, target_id)["allowed"]:
        return false
    var player: String = world.player_country_id
    var key: String = WarDirector.pair_key(player, target_id)
    world._set_treasury(player, snappedf(float(world.player_country()["treasury"]) - GIFT_COST, 0.1), "diplomatic_gift")
    relations[key] = mini(100, relation(player, target_id) + 20)
    gift_cooldowns[key] = world.elapsed_days + GIFT_COOLDOWN
    world.strategy_event.emit({"type": "gift", "target": target_id, "relation": relations[key]})
    world.values_changed.emit()
    return true


func trade_preview(world: WorldState, target_id: String) -> Dictionary:
    return _trade_preview_for(world, world.player_country_id, target_id)


func _trade_preview_for(world: WorldState, actor: String, target_id: String) -> Dictionary:
    var result: Dictionary = {"allowed": false, "reason": "Ticaret için komşu yabancı devlet seç."}
    if (
        actor == target_id
        or not world.countries.has(actor)
        or not world.countries.has(target_id)
        or world.active_capital(actor) == ""
        or world.active_capital(target_id) == ""
    ):
        return result
    var key: String = WarDirector.pair_key(actor, target_id)
    if world.diplomacy.is_at_war(actor, target_id):
        result["reason"] = "Savaşta ticaret anlaşması yapılamaz."
    elif int(trade_pacts.get(key, 0)) > world.elapsed_days:
        result["reason"] = "Anlaşma sürüyor: %d gün." % (int(trade_pacts[key]) - world.elapsed_days)
    elif not is_neighbor(world, actor, target_id):
        result["reason"] = "Doğrudan kara yolu veya boğaz komşuluğu gerekli."
    elif relation(actor, target_id) < 15:
        result["reason"] = "En az +15 ilişki gerekli (elçi gönderebilirsin)."
    elif (
        float(world.countries[actor]["treasury"]) < TRADE_COST * 0.5
        or float(world.countries[target_id]["treasury"]) < TRADE_COST * 0.5
    ):
        result["reason"] = "İki devletin de %d duka komisyonu olmalı." % int(TRADE_COST * 0.5)
    else:
        result = {
            "allowed": true,
            "reason": "%d gün çift taraflı ticaret; her devlet %d duka öder." % [TRADE_DURATION, int(TRADE_COST * 0.5)]
        }
    return result


func sign_trade(world: WorldState, target_id: String) -> bool:
    return sign_trade_for(world, world.player_country_id, target_id)


func sign_trade_for(world: WorldState, actor: String, target_id: String) -> bool:
    if not _trade_preview_for(world, actor, target_id)["allowed"]:
        return false
    var key: String = WarDirector.pair_key(actor, target_id)
    # One contract, one rule: player and AI *each* pay the same real fee.
    for id in [actor, target_id]:
        world._set_treasury(id, snappedf(float(world.countries[id]["treasury"]) - TRADE_COST * 0.5, 0.1), "diplomatic_trade_fee")
    trade_pacts[key] = world.elapsed_days + TRADE_DURATION
    relations[key] = mini(100, relation(actor, target_id) + 5)
    world.treaty_event.emit(
        {
            "type": "signed",
            "kind": "trade",
            "actor": actor,
            "target": target_id,
            "day": world.elapsed_days,
            "until": trade_pacts[key],
            "cost_each": TRADE_COST * 0.5
        }
    )
    if actor == world.player_country_id:
        world.strategy_event.emit({"type": "trade", "target": target_id, "until": trade_pacts[key]})
    world.values_changed.emit()
    return true


func war_declared(world: WorldState, attacker: String, defender: String) -> bool:
    var key: String = WarDirector.pair_key(attacker, defender)
    relations[key] = maxi(-100, relation(attacker, defender) - 45)
    var broke_pact: bool = trade_pacts.has(key)
    if broke_pact:
        trade_pacts.erase(key)
        world.countries[attacker]["stability"] = snappedf(
            maxf(0.0, float(world.countries[attacker]["stability"]) - 5.0), 0.01
        )
        world.strategy_event.emit({"type": "broken_trade", "target": defender, "attacker": attacker})
        world.treaty_event.emit(
            {
                "type": "broken",
                "kind": "trade",
                "actor": attacker,
                "target": defender,
                "day": world.elapsed_days,
                "cause": "war",
                "stability_cost": 5.0
            }
        )
    return broke_pact


func war_finished(world: WorldState, a: String, b: String, outcome: String) -> void:
    if outcome == "peace" and world.active_capital(a) != "" and world.active_capital(b) != "":
        var key: String = WarDirector.pair_key(a, b)
        relations[key] = mini(100, relation(a, b) + 5)


func battle_losses(world: WorldState, report: Dictionary) -> void:
    for role in ["attacker", "former"]:
        var id: String = str(report["attacker_country"] if role == "attacker" else report["former_owner"])
        var losses: int = int(report["attacker_losses"] if role == "attacker" else report["defender_losses"])
        world.countries[id]["exhaustion"] = snappedf(
            minf(100.0, float(world.countries[id]["exhaustion"]) + minf(5.0, float(losses) / 700.0)), 0.1
        )
    if report["outcome"] == "captured":
        var province: Dictionary = world.provinces[report["target"]]
        province["unrest"] = minf(100.0, float(province["unrest"]) + 24.0)


func monthly_tick(world: WorldState) -> Array[String]:
    var player_revolts: Array[String] = []
    for id in world.country_order:
        var country: Dictionary = world.countries[id]
        if world.active_capital(id) == "":
            continue
        var tech_growth: float = (
            1.0 + minf(5.0, float(world.country_population(id)) / 110000.0) + 0.2 * int(country["administration"])
        )
        country["knowledge"] = snappedf(minf(100.0, float(country["knowledge"]) + tech_growth), 0.1)
        var wars: int = 0
        for war in world.diplomacy.wars.values():
            if id in [str(war["attacker"]), str(war["defender"])]:
                wars += 1
        country["exhaustion"] = snappedf(
            clampf(float(country["exhaustion"]) + (1.6 * wars if wars > 0 else -2.5), 0.0, 100.0), 0.1
        )
        if float(country["exhaustion"]) >= 35.0:
            country["stability"] = snappedf(
                maxf(0.0, float(country["stability"]) - (float(country["exhaustion"]) - 30.0) * 0.017), 0.01
            )
        if country["policy"] == "relief":
            country["stability"] = snappedf(minf(100.0, float(country["stability"]) + 0.3), 0.01)
        elif country["policy"] == "mercantile":
            country["stability"] = snappedf(maxf(0.0, float(country["stability"]) - 0.12), 0.01)
    for province_id in world.province_order:
        var revolt: String = _update_province(world, province_id)
        if revolt != "":
            player_revolts.append(revolt)
    _monthly_ai(world)
    return player_revolts


func expire_pacts(world: WorldState) -> void:
    # Expiry is exact even in the middle of a month; income and UI agree.
    for key in trade_pacts.keys():
        if int(trade_pacts[key]) > world.elapsed_days:
            continue
        trade_pacts.erase(key)
        var pair: PackedStringArray = str(key).split("|")
        world.treaty_event.emit(
            {"type": "expired", "kind": "trade", "actor": pair[0], "target": pair[1], "day": world.elapsed_days}
        )
        if world.player_country_id in pair:
            var other: String = pair[1] if pair[0] == world.player_country_id else pair[0]
            world.strategy_event.emit({"type": "trade_expired", "target": other})
        world.values_changed.emit()


func _update_province(world: WorldState, province_id: String) -> String:
    var province: Dictionary = world.provinces[province_id]
    var owner: String = str(province["owner"])
    var country: Dictionary = world.countries[owner]
    var troops: String = world.army_at(province_id)
    var garrison: float = 9.0 if troops != "" and str(world.armies[troops]["owner"]) == owner else 0.0
    var policy_bonus: float = 14.0 if country["policy"] == "relief" else 0.0
    var target: float = (
        12.0
        + maxf(0.0, float(country["tax_rate"]) - 25.0) * 2.0
        + (100.0 - float(country["stability"])) * 0.25
        + float(country["exhaustion"]) * 0.37
        - float(tech(country, "civic")) * 7.0
        - float(country["administration"]) * 4.0
        - garrison
        - policy_bonus
    )
    province["unrest"] = snappedf(
        clampf(float(province["unrest"]) + clampf(target - float(province["unrest"]), -5.0, 5.0), 0.0, 100.0), 0.1
    )
    if float(province["unrest"]) < 75.0 or int(province["revolt_until"]) > world.elapsed_days:
        return ""
    province["revolt_until"] = world.elapsed_days + 90
    province["unrest"] = 45.0
    var before: int = int(province["population"])
    province["population"] = maxi(0, before - maxi(500, roundi(float(before) * 0.01)))
    world.cities.rescale_population(province_id, before, int(province["population"]))
    province["infrastructure"] = maxi(0, int(province["infrastructure"]) - 1)
    country["stability"] = snappedf(maxf(0.0, float(country["stability"]) - 3.0), 0.01)
    world.strategy_event.emit({"type": "revolt", "province": province_id, "owner": owner})
    return province_id if owner == world.player_country_id else ""


func _monthly_ai(world: WorldState) -> void:
    for id in world.country_order:
        if id == world.player_country_id or world.active_capital(id) == "":
            continue
        var country: Dictionary = world.countries[id]
        var fighting: bool = _at_war(world, id)
        var lowest_level: int = mini(tech(country, "military"), mini(tech(country, "commerce"), tech(country, "civic")))
        var disposition: Dictionary = world.living_ai.situation(world, id)
        var priorities: Array[String] = ["commerce", "civic", "military"]
        if (
            fighting
            or (
                disposition["defensive"] > disposition["commercial"] + 1.0
                and world.treaties.threatened(world, id) != ""
            )
        ):
            priorities = ["military", "civic", "commerce"]
        elif disposition["diplomatic"] > disposition["commercial"] + 1.0:
            priorities = ["civic", "commerce", "military"]
        for track in priorities:
            if tech(country, track) > lowest_level:
                continue
            var cost: int = research_cost(country, track)
            if cost > 0 and float(country["knowledge"]) >= cost:
                country["knowledge"] = snappedf(float(country["knowledge"]) - cost, 0.1)
                country["technology"][track] = tech(country, track) + 1
                break
        var restless: bool = false
        for province in world.get_country_provinces(id):
            if float(province["unrest"]) >= 60.0:
                restless = true
                break
        var net: float = float(world.monthly_balance(id)["net"])
        var forecast: float = float(country["treasury"]) + net
        var deficit_runway: float = forecast / -net if net < -0.1 else INF
        if (
            (forecast < 15.0 or deficit_runway < 120.0 and int(country["tax_rate"]) < 30)
            and float(country["stability"]) > 45.0
            and not restless
        ):
            # Act before the reserve is gone. A moderate tax pays for a real
            # market/army upkeep at the price of higher local unrest; 35% still
            # has its existing stability penalty. Never print treasury.
            country["tax_rate"] = mini(35, roundi(float(country["tax_rate"]) / 5.0) * 5 + 5)
        elif restless and int(country["tax_rate"]) > 15:
            country["tax_rate"] = maxi(10, roundi(float(country["tax_rate"]) / 5.0) * 5 - 5)
        if world.elapsed_days >= int(country["policy_until"]) and float(country["treasury"]) >= POLICY_COST:
            if float(country["stability"]) < 50.0 and country["policy"] != "relief":
                world._set_treasury(id, snappedf(float(country["treasury"]) - POLICY_COST, 0.1), "domestic_policy")
                country["policy"] = "relief"
                country["policy_until"] = world.elapsed_days + POLICY_COOLDOWN
            elif (
                float(country["stability"]) >= 72.0
                and float(country["treasury"]) > 150.0
                and country["policy"] == "balanced"
                and not fighting
            ):
                world._set_treasury(id, snappedf(float(country["treasury"]) - POLICY_COST, 0.1), "domestic_policy")
                country["policy"] = "mercantile"
                country["policy_until"] = world.elapsed_days + POLICY_COOLDOWN
        if float(country["treasury"]) < RELIEF_COST:
            continue
        for province in world.get_country_provinces(id):
            if float(province["unrest"]) >= 65.0:
                world._set_treasury(id, snappedf(float(country["treasury"]) - RELIEF_COST, 0.1), "domestic_relief")
                province["unrest"] = snappedf(maxf(0.0, float(province["unrest"]) - 32.0), 0.1)
                province["revolt_until"] = 0
                break
        var admin_cost: int = administration_cost(world, id)
        var affordable: bool = (
            admin_cost > 0
            and float(country["treasury"]) >= admin_cost + 80.0
            and float(world.monthly_balance(id)["net"]) >= 2.0
        )
        var unrest: bool = false
        for province in world.get_country_provinces(id):
            if float(province["unrest"]) >= 40.0:
                unrest = true
                break
        if (
            affordable
            and (unrest or float(country["stability"]) < 68.0 or fighting and float(country["exhaustion"]) >= 25.0)
        ):
            build_administration(world, id)
        else:
            _ai_investment(world, id, fighting, disposition)
    # Border contact alone does not erase a historic rivalry in five months.
    # Trust can grow between neutral neighbors, but a hostile border takes
    # years to thaw without gifts or actual treaties. Apply exactly the same
    # drift to player and AI; only AI–AI may *automatically* sign contracts.
    var borders: Dictionary = {}
    for province_id in world.province_order:
        var a: String = str(world.provinces[province_id]["owner"])
        for neighbor in world.neighbors_of(province_id):
            var b: String = str(world.provinces[neighbor]["owner"])
            if b != a:
                borders[WarDirector.pair_key(a, b)] = true
    for key in borders:
        var pair: PackedStringArray = str(key).split("|")
        if world.diplomacy.is_at_war(pair[0], pair[1]):
            continue
        var goodwill: int = relation(pair[0], pair[1])
        var pressure: int = maxi(int(world.treaties.threat.get(pair[0], 0)), int(world.treaties.threat.get(pair[1], 0)))
        if pressure >= 20:
            relations[key] = maxi(-100, goodwill - maxi(1, pressure / 20))
        elif goodwill < 0:
            if world.month == 1 and not world.treaties.war_memory.has(key):
                relations[key] = mini(0, goodwill + 1)
        elif goodwill < 25:
            relations[key] = mini(25, goodwill + 3)
        if world.player_country_id not in pair and relation(pair[0], pair[1]) >= 25:
            sign_trade_for(world, pair[0], pair[1])


func _ai_investment(world: WorldState, country_id: String, fighting: bool, mood: Dictionary) -> void:
    var country: Dictionary = world.countries[country_id]
    var net: float = float(world.monthly_balance(country_id)["net"])
    var reserve: float = maxf(80.0, -net * 6.0 + 60.0)
    if net < -0.1 and not fighting and float(country["stability"]) >= 60.0:
        # A solvent, stable but declining country may finance an existing *productive*
        # market before its last cash disappears. Require a year's deficit plus
        # 30 D in reserve, and a return before the treasury's projected runway.
        # This buys exactly the player market's level at the player price; no
        # treasury adjustment or guaranteed bonus is created for the AI.
        reserve = maxf(30.0, -net * 12.0 + 30.0)
        var runway: float = maxf(36.0, float(country["treasury"]) / -net)
        if _ai_market(world, country_id, mood, reserve, 1.0 / runway, true):
            return
    var imminent: String = world.treaties.threatened(world, country_id)
    var defensive_build: bool = (
        fighting or (float(mood["defensive"]) > float(mood["commercial"]) + 1.0 and imminent != "")
    )
    var best: String = ""
    var best_value: float = 0.0
    for province in world.get_country_provinces(country_id):
        var id: String = str(province["id"])
        if defensive_build:
            var threatened: bool = false
            for neighbor in world.neighbors_of(id):
                var other: String = str(world.provinces[neighbor]["owner"])
                if (
                    other != country_id
                    and (
                        other == imminent
                        or world.diplomacy.is_at_war(country_id, other)
                        or int(world.treaties.threat.get(other, 0)) >= 20
                    )
                ):
                    threatened = true
                    break
            var fort_cost_value: int = fort_cost(province)
            if (
                not threatened
                or world.sieges.sieges.has(id)
                or fort_cost_value < 0
                or float(country["treasury"]) < fort_cost_value + reserve
            ):
                continue
            var priority: float = (
                float(province["population"]) / 1000.0
                + (20.0 if province["id"] == world.active_capital(country_id) else 0.0)
            )
            if priority > best_value:
                best = id
                best_value = priority
        else:
            var cost: int = world.investment_cost(id)
            if cost < 0 or float(country["treasury"]) < cost + reserve:
                continue
            var priority: float = float(province["production"]) / float(int(province["infrastructure"]) + 1)
            if priority > best_value:
                best = id
                best_value = priority
    if best == "":
        if not fighting:
            _ai_market(world, country_id, mood, reserve)
        return
    if defensive_build:
        world._set_treasury(country_id, snappedf(float(country["treasury"]) - fort_cost(world.provinces[best]), 0.1), "investment_fort")
        world.provinces[best]["fort"] = int(world.provinces[best]["fort"]) + 1
    else:
        var province: Dictionary = world.provinces[best]
        var infra_gain: float = (
            float(province["production"])
            * (float(country["tax_rate"]) / 100.0 * 0.18 + 0.016 * trade_modifier(country))
        )
        var infra_roi: float = infra_gain / float(world.investment_cost(best))
        if (
            float(mood["commercial"]) >= 4.0
            and int(province["infrastructure"]) >= 3
            and _ai_market(world, country_id, mood, reserve, infra_roi * 1.1)
        ):
            return  # A measured market return beat further road construction.
        world._set_treasury(country_id, snappedf(float(country["treasury"]) - world.investment_cost(best), 0.1), "investment_infrastructure")
        world.provinces[best]["infrastructure"] = int(world.provinces[best]["infrastructure"]) + 1


func _ai_market(
    world: WorldState,
    country_id: String,
    mood: Dictionary,
    reserve: float,
    minimum_return: float = 0.0,
    deficit_recovery: bool = false
) -> bool:
    if (
        not deficit_recovery
        and float(mood["commercial"]) + 1.0 < float(mood["defensive"])
        and float(mood["pressure"]) > 0.5
    ):
        return false  # A prestige market cannot outrank a real border defense.
    var country: Dictionary = world.countries[country_id]
    var best: String = ""
    var best_return: float = minimum_return
    for province in world.get_country_provinces(country_id):
        for id in world.cities.by_province[province["id"]]:
            var city: Dictionary = world.cities.cities[id]
            var cost: int = world.cities.market_cost(id)
            if cost < 0 or float(country["treasury"]) < cost + (reserve if deficit_recovery else maxf(100.0, reserve)):
                continue
            var potential: float = world.cities.market_gain_base(id, province) / float(cost)
            if deficit_recovery:
                potential *= trade_modifier(country) * (1.0 - world.naval.blockade(world, str(province["id"])) * 0.65)
            if potential > best_return:
                best = str(id)
                best_return = potential
    if best != "":
        world._set_treasury(country_id, snappedf(float(country["treasury"]) - world.cities.market_cost(best), 0.1), "investment_market")
        world.cities.cities[best]["market"] = int(world.cities.cities[best]["market"]) + 1
        return true
    return false


func _at_war(world: WorldState, country_id: String) -> bool:
    for war in world.diplomacy.wars.values():
        if country_id in [str(war["attacker"]), str(war["defender"])]:
            return true
    return false


func validate_country(change: Dictionary, elapsed: int) -> bool:
    var raw_tech: Variant = change.get("technology", null)
    if not (raw_tech is Dictionary) or raw_tech.size() != TECH_TRACKS.size():
        return false
    for track in TECH_TRACKS:
        if not raw_tech.has(track) or not _valid_int(raw_tech[track], 0, MAX_TECH):
            return false
    return (
        _valid_number(change.get("knowledge", null), 0.0, 100.0)
        and _valid_number(change.get("exhaustion", null), 0.0, 100.0)
        and change.get("policy", null) in POLICIES
        and _valid_int(change.get("policy_until", null), 0, elapsed + POLICY_COOLDOWN)
    )


func validate_province(change: Dictionary, elapsed: int) -> bool:
    return (
        _valid_number(change.get("unrest", null), 0.0, 100.0)
        and _valid_int(change.get("revolt_until", null), 0, elapsed + 90)
        and _valid_int(change.get("fort", null), 0, MAX_FORT)
    )


func validate_save(
    world: WorldState,
    raw_relations: Variant,
    raw_pacts: Variant,
    raw_cooldowns: Variant,
    raw_wars: Dictionary,
    elapsed: int
) -> bool:
    if not (raw_relations is Dictionary) or not (raw_pacts is Dictionary) or not (raw_cooldowns is Dictionary):
        return false
    for pair_map in [raw_relations, raw_pacts, raw_cooldowns]:
        for key in pair_map:
            if not _valid_pair(world, key):
                return false
    for key in raw_relations:
        if not _valid_int(raw_relations[key], -100, 100):
            return false
    for key in raw_pacts:
        if not _valid_int(raw_pacts[key], 0, elapsed + TRADE_DURATION) or raw_wars.has(key):
            return false
    for key in raw_cooldowns:
        if not _valid_int(raw_cooldowns[key], 0, elapsed + GIFT_COOLDOWN):
            return false
    return true


func restore(data: Dictionary) -> void:
    # Godot's JSON decoder returns floating point numbers for all JSON numbers.
    # Normalize integer-valued maps so a save/load/simulate round trip is exact.
    relations.clear()
    trade_pacts.clear()
    gift_cooldowns.clear()
    for key in data["relations"]:
        relations[key] = int(data["relations"][key])
    for key in data["trade_pacts"]:
        trade_pacts[key] = int(data["trade_pacts"][key])
    for key in data["gift_cooldowns"]:
        gift_cooldowns[key] = int(data["gift_cooldowns"][key])


static func _valid_pair(world: WorldState, key: Variant) -> bool:
    if not (key is String):
        return false
    var pair: PackedStringArray = key.split("|")
    return pair.size() == 2 and pair[0] < pair[1] and world.countries.has(pair[0]) and world.countries.has(pair[1])


static func _valid_number(value: Variant, minimum: float, maximum: float) -> bool:
    return (value is int or value is float) and float(value) >= minimum and float(value) <= maximum


static func _valid_int(value: Variant, minimum: int, maximum: int) -> bool:
    return _valid_number(value, float(minimum), float(maximum)) and float(value) == floorf(float(value))
