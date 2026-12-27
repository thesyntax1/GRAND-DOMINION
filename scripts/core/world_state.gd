class_name WorldState
extends RefCounted
## Data-oriented campaign state. Scenario/routes/atlas are immutable; countries,
## provinces and armies contain only the changing simulation state.

signal day_advanced
signal month_advanced
signal values_changed
signal military_event(report: Dictionary)
signal war_event(report: Dictionary)
signal strategy_event(report: Dictionary)

const SCENARIO_PATH := "res://data/scenarios/1444.json"
const SAVE_VERSION := 5
const RECRUIT_SIZE := 1000
const RECRUIT_COST := 20
const ARMY_UPKEEP_PER_THOUSAND := 0.8
const TERRAIN_DEFENSE := {
    "plains": 1.0, "coast": 1.1, "desert": 1.15, "hills": 1.25, "forest": 1.3, "urban": 1.4, "mountains": 1.55
}
const TERRAIN_TRAVEL := {"plains": 1, "coast": 2, "urban": 2, "hills": 3, "forest": 3, "desert": 5, "mountains": 6}

var scenario: Dictionary = {}
var atlas: Dictionary = {}
var atlas_by_id: Dictionary = {}  # precomputed static lookup; never written into a save
var countries: Dictionary = {}
var provinces: Dictionary = {}
var routes: Dictionary = {}  # province_id -> {neighbor_id: "land" | "strait"}
var armies: Dictionary = {}  # aN -> {owner, province, soldiers, destination, days_left}
var diplomacy: WarDirector = WarDirector.new()
var strategy: StrategyDirector = StrategyDirector.new()
var cities: CityDirector = CityDirector.new()
var events: EventDirector = EventDirector.new()
var next_army_id: int = 1
var country_order: Array[String] = []
var province_order: Array[String] = []
var player_country_id: String = ""
var year: int = 1444
var month: int = 1
var day: int = 1
var elapsed_days: int = 0
var last_monthly_report: Dictionary = {}
var last_military_report: Dictionary = {}


func load_campaign(scenario_path: String = SCENARIO_PATH) -> bool:
    # Only a closed registry may supply scenario paths; a save file cannot
    # redirect the loader to an arbitrary res:// or user:// JSON resource.
    if scenario_path not in ScenarioCatalog.SCENARIOS.values():
        return false
    var source: Dictionary = _read_json(scenario_path)
    var schema: int = int(source.get("schema_version", 0))
    if schema not in [1, 2] or ScenarioCatalog.path_for(str(source.get("id", ""))) != scenario_path:
        return false
    var map_source: Dictionary = _read_json(str(source.get("map", "")))
    if map_source.is_empty() or int(map_source.get("schema_version", 0)) != schema:
        return false
    if (
        schema == 2
        and (not ScenarioValidator.valid_bounds(map_source) or not ScenarioValidator.valid_start_date(source))
    ):
        return false

    scenario = source
    atlas = map_source
    if not _load_entities(source) or not _load_geometry(source, schema):
        return false

    var start: Dictionary = source.get("start_date", {})
    year = int(start.get("year", 1444))
    month = int(start.get("month", 1))
    day = int(start.get("day", 1))
    elapsed_days = 0
    last_monthly_report.clear()
    last_military_report.clear()
    player_country_id = country_order[0]
    diplomacy.wars.clear()
    diplomacy.truces.clear()
    strategy.seed(self)
    if schema == 2:
        for relation in source["starting_relations"]:
            strategy.relations[WarDirector.pair_key(relation["a"], relation["b"])] = int(relation["value"])
    _seed_armies()
    if schema == 2:
        if not events.load_catalog(self, _read_json(str(source.get("events", "")))):
            return false
    else:
        events.load_catalog(self, {"schema_version": 1, "events": []})
    return true


func _load_entities(source: Dictionary) -> bool:
    countries.clear()
    provinces.clear()
    country_order.clear()
    province_order.clear()
    for entry in source.get("countries", []):
        if not (entry is Dictionary) or not entry.has("id"):
            return false
        var id: String = str(entry["id"])
        if countries.has(id):
            return false
        countries[id] = entry.duplicate(true)
        country_order.append(id)
    for entry in source.get("provinces", []):
        if not (entry is Dictionary) or not entry.has("id") or not countries.has(str(entry.get("owner", ""))):
            return false
        var id: String = str(entry["id"])
        if provinces.has(id) or not TERRAIN_DEFENSE.has(str(entry.get("terrain", ""))):
            return false
        provinces[id] = entry.duplicate(true)
        province_order.append(id)
    if countries.is_empty() or provinces.is_empty() or atlas.get("provinces", []).size() != provinces.size():
        return false
    for country_id in country_order:
        var capital: String = str(countries[country_id].get("capital", ""))
        if not provinces.has(capital) or provinces[capital]["owner"] != country_id:
            return false
    return true


func _load_geometry(source: Dictionary, schema: int) -> bool:
    atlas_by_id.clear()
    var geometry_ids: Dictionary = {}
    for geometry in atlas["provinces"]:
        if not (geometry is Dictionary) or not provinces.has(str(geometry.get("id", ""))):
            return false
        var geometry_id: String = str(geometry["id"])
        if geometry_ids.has(geometry_id):
            return false
        geometry_ids[geometry_id] = true
        atlas_by_id[geometry_id] = geometry
        if schema == 2 and not ScenarioValidator.valid_source_cell(self, geometry, provinces[geometry_id]):
            return false
    if schema == 2 and not ScenarioValidator.valid_starting_metadata(self, source):
        return false
    if not _load_routes(source):
        return false
    var city_source: Dictionary = _read_json(str(source.get("cities", "")))
    if city_source.is_empty() or not cities.load_catalog(self, city_source):
        return false

    return true


func _load_routes(source: Dictionary) -> bool:
    routes.clear()
    for id in province_order:
        routes[id] = {}
    for category in ["land_routes", "strait_routes"]:
        var entries: Variant = source.get(category, null)
        if not (entries is Array):
            return false
        var route_kind: String = "land" if category == "land_routes" else "strait"
        for pair in entries:
            if not (pair is Array) or pair.size() != 2 or not (pair[0] is String) or not (pair[1] is String):
                return false
            var a: String = pair[0]
            var b: String = pair[1]
            if a == b or not routes.has(a) or not routes.has(b) or routes[a].has(b):
                return false
            routes[a][b] = route_kind
            routes[b][a] = route_kind
    if int(source["schema_version"]) == 2:
        return ScenarioValidator.valid_route_graph(self, source)
    for id in province_order:
        if routes[id].is_empty():
            return false
    return true


func _seed_armies() -> void:
    armies.clear()
    next_army_id = 1
    if int(scenario.get("schema_version", 1)) == 2:
        for entry in scenario["starting_armies"]:
            _create_army(entry["country"], entry["province"], int(entry["soldiers"]))
        return
    for country_id in country_order:
        var capital: String = active_capital(country_id)
        if capital == "":
            continue
        # Scenario-scale prototype forces, not historical troop estimates.
        var soldiers: int = clampi(1800 + get_country_provinces(country_id).size() * 1200, 2400, 9000)
        _create_army(country_id, capital, soldiers)


func _create_army(country_id: String, province_id: String, soldiers: int) -> String:
    var id: String = "a%d" % next_army_id
    next_army_id += 1
    armies[id] = {"owner": country_id, "province": province_id, "soldiers": soldiers, "destination": "", "days_left": 0}
    return id


func choose_country(id: String) -> bool:
    if not countries.has(id) or active_capital(id) == "":
        return false
    player_country_id = id
    values_changed.emit()
    return true


func player_country() -> Dictionary:
    return countries.get(player_country_id, {})


func get_country_provinces(country_id: String) -> Array[Dictionary]:
    var result: Array[Dictionary] = []
    for province_id in province_order:
        var province: Dictionary = provinces[province_id]
        if str(province["owner"]) == country_id:
            result.append(province)
    return result


func active_capital(country_id: String) -> String:
    if not countries.has(country_id):
        return ""
    var original: String = str(countries[country_id]["capital"])
    if provinces.has(original) and str(provinces[original]["owner"]) == country_id:
        return original
    # A surviving country can administer its remaining land after losing its
    # original capital; an eliminated country has no map marker or supply hub.
    var fallback: String = ""
    for id in province_order:
        if str(provinces[id]["owner"]) == country_id:
            if fallback == "" or int(provinces[id]["population"]) > int(provinces[fallback]["population"]):
                fallback = id
    return fallback


func country_population(country_id: String) -> int:
    var total: int = 0
    for province in get_country_provinces(country_id):
        total += int(province["population"])
    return total


func monthly_balance(country_id: String) -> Dictionary:
    var country: Dictionary = countries.get(country_id, {})
    if country.is_empty():
        return {"tax": 0.0, "trade": 0.0, "income": 0.0, "expenses": 0.0, "net": 0.0}
    var owned: Array[Dictionary] = get_country_provinces(country_id)
    if owned.is_empty():
        return {"tax": 0.0, "trade": 0.0, "income": 0.0, "expenses": 0.0, "net": 0.0}
    var taxable_production: float = 0.0
    var fort_upkeep: float = 0.0
    for province in owned:
        taxable_production += strategy.taxable_production(self, str(province["id"]))
        fort_upkeep += float(province["fort"]) * 0.5
    var stability_factor: float = maxf(0.4, float(country["stability"]) / 100.0)
    var exhaustion_factor: float = 1.0 - float(country["exhaustion"]) * 0.003
    var taxes: float = snappedf(
        taxable_production * float(country["tax_rate"]) / 100.0 * stability_factor * exhaustion_factor, 0.1
    )
    var trade: float = strategy.trade_income(self, country_id)
    var income: float = snappedf(taxes + trade, 0.1)
    var expenses: float = 1.5 + owned.size() * 0.8 + fort_upkeep
    for army in armies.values():
        if str(army["owner"]) == country_id:
            expenses += float(army["soldiers"]) / 1000.0 * ARMY_UPKEEP_PER_THOUSAND
    expenses = snappedf(expenses, 0.1)
    return {
        "tax": taxes, "trade": trade, "income": income, "expenses": expenses, "net": snappedf(income - expenses, 0.1)
    }


func set_tax_rate(country_id: String, rate: int) -> bool:
    if not countries.has(country_id) or rate < 10 or rate > 45:
        return false
    countries[country_id]["tax_rate"] = rate
    values_changed.emit()
    return true


func investment_cost(province_id: String) -> int:
    if not provinces.has(province_id):
        return -1
    var province: Dictionary = provinces[province_id]
    if int(province["infrastructure"]) >= 5:
        return -1
    return 24 + 14 * int(province["infrastructure"])


func invest_in_province(province_id: String) -> bool:
    if not provinces.has(province_id):
        return false
    var province: Dictionary = provinces[province_id]
    if str(province["owner"]) != player_country_id:
        return false
    var cost: int = investment_cost(province_id)
    var country: Dictionary = player_country()
    if cost < 0 or float(country["treasury"]) < cost:
        return false
    country["treasury"] = snappedf(float(country["treasury"]) - cost, 0.1)
    province["infrastructure"] = int(province["infrastructure"]) + 1
    values_changed.emit()
    return true


func route_type(from_id: String, to_id: String) -> String:
    if not routes.has(from_id):
        return ""
    return str(routes[from_id].get(to_id, ""))


func neighbors_of(province_id: String) -> Array[String]:
    var result: Array[String] = []
    if routes.has(province_id):
        for neighbor in routes[province_id]:
            result.append(str(neighbor))
    result.sort()
    return result


func army_at(province_id: String) -> String:
    for id in armies:
        if str(armies[id]["province"]) == province_id:
            return str(id)
    return ""


func can_recruit_in_province(province_id: String) -> bool:
    return _can_recruit_for(player_country_id, province_id)


func _can_recruit_for(country_id: String, province_id: String) -> bool:
    if not countries.has(country_id) or not provinces.has(province_id):
        return false
    if str(provinces[province_id]["owner"]) != country_id:
        return false
    var province: Dictionary = provinces[province_id]
    var stationed: String = army_at(province_id)
    return (
        int(province["population"]) >= RECRUIT_SIZE * 3
        and float(countries[country_id]["treasury"]) >= RECRUIT_COST
        and (
            stationed == ""
            or (int(armies[stationed]["days_left"]) == 0 and int(armies[stationed]["soldiers"]) <= 199000)
        )
    )


func recruit_in_province(province_id: String) -> bool:
    return _recruit_for_country(player_country_id, province_id)


func _recruit_for_country(country_id: String, province_id: String, notify: bool = true) -> bool:
    if not _can_recruit_for(country_id, province_id):
        return false
    var province: Dictionary = provinces[province_id]
    var stationed: String = army_at(province_id)
    countries[country_id]["treasury"] = snappedf(float(countries[country_id]["treasury"]) - RECRUIT_COST, 0.1)
    var before: int = int(province["population"])
    province["population"] = before - RECRUIT_SIZE
    cities.rescale_population(province_id, before, int(province["population"]))
    if stationed == "":
        _create_army(country_id, province_id, RECRUIT_SIZE)
    else:
        armies[stationed]["soldiers"] = int(armies[stationed]["soldiers"]) + RECRUIT_SIZE
    if notify:
        values_changed.emit()
    return true


func supply_capacity(province_id: String) -> int:
    if not provinces.has(province_id):
        return 0
    var province: Dictionary = provinces[province_id]
    var capacity: float = 3000.0 + float(province["population"]) / 50.0 + float(province["infrastructure"]) * 2200.0
    match str(province["terrain"]):
        "mountains", "desert":
            capacity *= 0.75
        "hills", "forest":
            capacity *= 0.9
    return roundi(capacity)


func army_supply(army_id: String) -> float:
    if not armies.has(army_id):
        return 0.0
    var army: Dictionary = armies[army_id]
    var location: String = str(army["province"])
    var country_id: String = str(army["owner"])
    if not provinces.has(location) or str(provinces[location]["owner"]) != country_id:
        return 0.0
    var capacity_factor: float = clampf(float(supply_capacity(location)) / float(army["soldiers"]), 0.35, 1.0)
    var connection: float = 1.0 if _supply_connected(country_id, location) else 0.7
    if str(countries[country_id]["capital"]) != active_capital(country_id):
        connection *= 0.85
    if float(countries[country_id]["treasury"]) < 0.0:
        connection *= 0.8
    var logistics: float = 1.0 + float(strategy.tech(countries[country_id], "military")) * 0.03
    return clampf(capacity_factor * connection * logistics, 0.2, 1.0)


func _supply_connected(country_id: String, location: String) -> bool:
    var hub: String = active_capital(country_id)
    if hub == "":
        return false
    var pending: Array[String] = [location]
    var seen: Dictionary = {location: true}
    var index: int = 0
    while index < pending.size():
        var current: String = pending[index]
        index += 1
        if current == hub:
            return true
        for neighbor in neighbors_of(current):
            if not seen.has(neighbor) and str(provinces[neighbor]["owner"]) == country_id:
                seen[neighbor] = true
                pending.append(neighbor)
    return false


func local_defense(province_id: String) -> int:
    if not provinces.has(province_id):
        return 0
    var province: Dictionary = provinces[province_id]
    var militia: int = maxi(
        350, mini(1500, roundi(float(province["population"]) / 130.0) + int(province["infrastructure"]) * 120)
    )
    return militia + int(province["fort"]) * 300


func defense_multiplier(province_id: String) -> float:
    if not provinces.has(province_id):
        return 0.0
    var province: Dictionary = provinces[province_id]
    var owner: Dictionary = countries[province["owner"]]
    return (
        float(TERRAIN_DEFENSE[province["terrain"]])
        * (1.0 + float(province["infrastructure"]) * 0.04)
        * (1.0 + float(province["fort"]) * 0.22)
        * (1.0 + float(strategy.tech(owner, "military")) * 0.08)
        * (1.0 - float(owner["exhaustion"]) * 0.002)
    )


func order_preview(army_id: String, target_id: String) -> Dictionary:
    return _order_preview_for(army_id, target_id, player_country_id)


func _order_preview_for(army_id: String, target_id: String, country_id: String) -> Dictionary:
    var preview: Dictionary = {
        "allowed": false, "reason": "Önce kendi ordunun bulunduğu eyaleti seç.", "kind": "", "days": 0, "route": ""
    }
    if not armies.has(army_id) or str(armies[army_id]["owner"]) != country_id:
        return preview
    var army: Dictionary = armies[army_id]
    if int(army["days_left"]) > 0:
        preview["reason"] = "Bu ordu zaten yolda; varışını bekle."
        return preview
    var origin: String = str(army["province"])
    if not provinces.has(origin) or str(provinces[origin]["owner"]) != country_id:
        preview["reason"] = "Ordunun bulunduğu eyalet artık sana ait değil."
        return preview
    if not provinces.has(target_id) or target_id == origin:
        preview["reason"] = "Hedef için komşu bir eyalet seç."
        return preview
    var route: String = route_type(origin, target_id)
    if route == "":
        preview["reason"] = "Doğrudan kara yolu veya tanımlı boğaz geçidi yok."
        return preview
    var opponent: String = str(provinces[target_id]["owner"])
    if opponent != country_id and not diplomacy.is_at_war(country_id, opponent):
        preview["reason"] = "Saldırmadan önce hedef devlete savaş ilan et."
        return preview
    preview["allowed"] = true
    preview["reason"] = ""
    preview["kind"] = "move" if opponent == country_id else "attack"
    preview["days"] = 3 + int(TERRAIN_TRAVEL[provinces[target_id]["terrain"]]) + (2 if route == "strait" else 0)
    preview["route"] = route
    return preview


func issue_order(army_id: String, target_id: String) -> bool:
    return _issue_order_for(army_id, target_id, player_country_id)


func _issue_order_for(army_id: String, target_id: String, country_id: String) -> bool:
    var preview: Dictionary = _order_preview_for(army_id, target_id, country_id)
    if not preview["allowed"]:
        return false
    armies[army_id]["destination"] = target_id
    armies[army_id]["days_left"] = int(preview["days"])
    values_changed.emit()
    return true


func advance_day() -> void:
    day += 1
    elapsed_days += 1
    if day > _days_in_month(year, month):
        day = 1
        month += 1
        if month > 12:
            month = 1
            year += 1
        _apply_monthly_change()
        month_advanced.emit()
    _advance_armies()
    diplomacy.expire_truces(self)
    strategy.expire_pacts(self)
    diplomacy.run_weekly_ai(self)
    events.day_tick(self)
    day_advanced.emit()


func advance_days(count: int) -> void:
    for i in range(maxi(0, count)):
        advance_day()


func _advance_armies() -> void:
    var changed: bool = false
    for id in armies.keys():
        var army_id: String = str(id)
        if not armies.has(army_id) or int(armies[army_id]["days_left"]) <= 0:
            continue
        changed = true
        armies[army_id]["days_left"] = int(armies[army_id]["days_left"]) - 1
        if int(armies[army_id]["days_left"]) == 0:
            _resolve_arrival(army_id)
    if changed:
        values_changed.emit()


func _resolve_arrival(army_id: String) -> void:
    var army: Dictionary = armies[army_id]
    var origin: String = str(army["province"])
    var target: String = str(army["destination"])
    var owner: String = str(army["owner"])
    army["destination"] = ""
    army["days_left"] = 0
    if str(provinces[origin]["owner"]) != owner:
        armies.erase(army_id)
        return
    if str(provinces[target]["owner"]) == owner:
        var result_id: String = _relocate_army(army_id, target)
        _publish_military_report(
            {
                "outcome": "move",
                "army_id": army_id,
                "result_army_id": result_id,
                "target": target,
                "attacker_losses": 0,
                "defender_losses": 0
            }
        )
        return
    if not diplomacy.is_at_war(owner, str(provinces[target]["owner"])):
        _publish_military_report(
            {
                "outcome": "halted",
                "army_id": army_id,
                "result_army_id": army_id,
                "target": target,
                "attacker_losses": 0,
                "defender_losses": 0
            }
        )
        return
    _resolve_battle(army_id, target)


func battle_forecast(army_id: String, target: String) -> Dictionary:
    if not armies.has(army_id) or not provinces.has(target):
        return {"attack_power": 0.0, "defense_power": 0.0}
    var army: Dictionary = armies[army_id]
    var route: String = route_type(str(army["province"]), target)
    if route == "":
        return {"attack_power": 0.0, "defense_power": 0.0}
    var defender_id: String = army_at(target)
    var defender_troops: int = int(armies[defender_id]["soldiers"]) if defender_id != "" else 0
    var militia: int = local_defense(target)
    var attacker: Dictionary = countries[army["owner"]]
    var training: float = 1.0 + float(strategy.tech(attacker, "military")) * 0.12
    var morale: float = 1.0 - float(attacker["exhaustion"]) * 0.003
    var attack_power: float = (
        float(army["soldiers"]) * army_supply(army_id) * (0.76 if route == "strait" else 0.88) * training * morale
    )
    var defender_supply: float = army_supply(defender_id) if defender_id != "" else 1.0
    return {
        "attack_power": attack_power,
        "defense_power": (float(defender_troops) * defender_supply + militia) * defense_multiplier(target),
        "militia": militia,
        "defender_troops": defender_troops
    }


func _resolve_battle(army_id: String, target: String) -> void:
    var army: Dictionary = armies[army_id]
    var owner: String = str(army["owner"])
    var defender_owner: String = str(provinces[target]["owner"])
    var defender_id: String = army_at(target)
    var forecast: Dictionary = battle_forecast(army_id, target)
    var defender_troops: int = int(forecast["defender_troops"])
    var militia: int = int(forecast["militia"])
    var attack_power: float = float(forecast["attack_power"])
    var defense_power: float = float(forecast["defense_power"])
    var captured: bool = attack_power > defense_power
    var attackers: int = int(army["soldiers"])
    var attacker_losses: int = mini(
        attackers - (1 if captured else 0), roundi(defense_power * (0.28 if captured else 0.35))
    )
    var defender_losses: int = mini(defender_troops, roundi(attack_power * (0.72 if captured else 0.24)))
    army["soldiers"] = attackers - attacker_losses
    if defender_id != "":
        armies[defender_id]["soldiers"] = defender_troops - defender_losses
    var defender_retreat: String = ""
    var result_id: String = army_id
    if captured:
        provinces[target]["owner"] = owner
        if defender_id != "":
            defender_retreat = _retreat_army(defender_id, target)
        result_id = _relocate_army(army_id, target)
    elif int(army["soldiers"]) == 0:
        armies.erase(army_id)
        result_id = ""
    elif defender_id != "" and int(armies[defender_id]["soldiers"]) == 0:
        armies.erase(defender_id)
    var report: Dictionary = {
        "outcome": "captured" if captured else "repelled",
        "army_id": army_id,
        "attacker_country": owner,
        "result_army_id": result_id,
        "target": target,
        "former_owner": defender_owner,
        "attacker_losses": attacker_losses,
        "defender_losses": defender_losses,
        "militia": militia,
        "attack_power": attack_power,
        "defense_power": defense_power,
        "defender_retreat": defender_retreat
    }
    _publish_military_report(report)
    strategy.battle_losses(self, report)
    diplomacy.record_battle(self, report)
    values_changed.emit()


func _retreat_army(army_id: String, from_id: String) -> String:
    if int(armies[army_id]["soldiers"]) <= 0:
        armies.erase(army_id)
        return ""
    var owner: String = str(armies[army_id]["owner"])
    for neighbor in neighbors_of(from_id):
        if str(provinces[neighbor]["owner"]) == owner:
            _relocate_army(army_id, neighbor)
            return neighbor
    armies.erase(army_id)
    return ""


func _relocate_army(army_id: String, target: String) -> String:
    var existing: String = army_at(target)
    if existing != "" and existing != army_id:
        armies[existing]["soldiers"] = int(armies[existing]["soldiers"]) + int(armies[army_id]["soldiers"])
        armies[existing]["destination"] = ""
        armies[existing]["days_left"] = 0
        armies.erase(army_id)
        return existing
    armies[army_id]["province"] = target
    armies[army_id]["destination"] = ""
    armies[army_id]["days_left"] = 0
    return army_id


func _publish_military_report(report: Dictionary) -> void:
    last_military_report = report
    military_event.emit(report)


func date_text() -> String:
    const MONTHS := [
        "Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"
    ]
    return "%02d %s %d" % [day, MONTHS[month - 1], year]


func to_save_data() -> Dictionary:
    var country_changes: Dictionary = {}
    var province_changes: Dictionary = {}
    var army_changes: Dictionary = {}
    for id in country_order:
        var country: Dictionary = countries[id]
        country_changes[id] = {
            "treasury": _save_decimal(float(country["treasury"])),
            "tax_rate": int(country["tax_rate"]),
            "stability": _save_decimal(float(country["stability"])),
            "knowledge": _save_decimal(float(country["knowledge"])),
            "technology":
            {
                "military": strategy.tech(country, "military"),
                "commerce": strategy.tech(country, "commerce"),
                "civic": strategy.tech(country, "civic")
            },
            "policy": str(country["policy"]),
            "policy_until": int(country["policy_until"]),
            "exhaustion": _save_decimal(float(country["exhaustion"]))
        }
    for id in province_order:
        var province: Dictionary = provinces[id]
        province_changes[id] = {
            "owner": str(province["owner"]),
            "population": int(province["population"]),
            "infrastructure": int(province["infrastructure"]),
            "unrest": _save_decimal(float(province["unrest"])),
            "revolt_until": int(province["revolt_until"]),
            "fort": int(province["fort"])
        }
        if int(scenario.get("schema_version", 1)) == 2:
            province_changes[id]["production"] = int(province["production"])
    for id in armies:
        var army: Dictionary = armies[id]
        army_changes[id] = {
            "owner": str(army["owner"]),
            "province": str(army["province"]),
            "soldiers": int(army["soldiers"]),
            "destination": str(army["destination"]),
            "days_left": int(army["days_left"])
        }
    var data: Dictionary = {
        "save_version": SAVE_VERSION,
        "scenario_id": scenario["id"],
        "player_country_id": player_country_id,
        "date": {"year": year, "month": month, "day": day, "elapsed_days": elapsed_days},
        "countries": country_changes,
        "provinces": province_changes,
        "cities": cities.save_data(),
        "armies": army_changes,
        "next_army_id": next_army_id,
        "wars": diplomacy.save_wars(),
        "truces": diplomacy.save_truces(),
        "relations": strategy.relations.duplicate(true),
        "trade_pacts": strategy.trade_pacts.duplicate(true),
        "gift_cooldowns": strategy.gift_cooldowns.duplicate(true),
    }
    if int(scenario.get("schema_version", 1)) == 2:
        data["event_state"] = events.save_data()
    return data


func apply_save_data(data: Dictionary) -> bool:
    var raw_version: Variant = data.get("save_version", null)
    if not _valid_int(raw_version, 1, SAVE_VERSION):
        return false
    var version: int = int(raw_version)
    var source_based: bool = int(scenario.get("schema_version", 1)) == 2
    if (
        str(data.get("scenario_id", "")) != str(scenario.get("id", ""))
        or (source_based and (version != 5 or not events.validate_save(data.get("event_state", null))))
    ):
        return false
    var saved_countries: Variant = data.get("countries", null)
    var saved_provinces: Variant = data.get("provinces", null)
    var saved_date: Variant = data.get("date", null)
    if not (saved_countries is Dictionary) or not (saved_provinces is Dictionary) or not (saved_date is Dictionary):
        return false
    if saved_countries.size() != countries.size() or saved_provinces.size() != provinces.size():
        return false
    var saved_player: String = str(data.get("player_country_id", ""))
    if (
        not countries.has(saved_player)
        or not _valid_int(saved_date.get("year", null), 1444, 10000)
        or not _valid_int(saved_date.get("month", null), 1, 12)
        or not _valid_int(saved_date.get("elapsed_days", null), 0, 100000000)
    ):
        return false
    var new_year: int = int(saved_date["year"])
    var new_month: int = int(saved_date["month"])
    var elapsed: int = int(saved_date["elapsed_days"])
    if not _valid_int(saved_date.get("day", null), 1, _days_in_month(new_year, new_month)):
        return false
    for id in country_order:
        if not saved_countries.has(id) or not (saved_countries[id] is Dictionary):
            return false
        var change: Dictionary = saved_countries[id]
        if (
            not _valid_number(change.get("treasury", null), -1000000000.0, 1000000000.0)
            or not _valid_int(change.get("tax_rate", null), 10, 45)
            or not _valid_number(change.get("stability", null), 0.0, 100.0)
            or (version >= 4 and not strategy.validate_country(change, elapsed))
        ):
            return false
    for id in province_order:
        if not saved_provinces.has(id) or not (saved_provinces[id] is Dictionary):
            return false
        var change: Dictionary = saved_provinces[id]
        if (
            not countries.has(str(change.get("owner", "")))
            or not _valid_int(change.get("population", null), 0, 1000000000)
            or not _valid_int(change.get("infrastructure", null), 0, 5)
            or (source_based and not _valid_int(change.get("production", null), 1, 100))
            or (version >= 4 and not strategy.validate_province(change, elapsed))
        ):
            return false
    var saved_armies: Variant = data.get("armies", null)
    var saved_wars: Variant = data.get("wars", null)
    var saved_truces: Variant = data.get("truces", null)
    if (
        (version >= 2 and not _saved_armies_valid(saved_armies, saved_provinces, data.get("next_army_id", null)))
        or (
            version >= 3
            and not diplomacy.validate_save(self, saved_wars, saved_truces, saved_provinces, elapsed, saved_player)
        )
        or (
            version >= 4
            and not strategy.validate_save(
                self,
                data.get("relations", null),
                data.get("trade_pacts", null),
                data.get("gift_cooldowns", null),
                saved_wars,
                elapsed
            )
        )
        or (version >= 5 and not cities.validate_save(data.get("cities", null), saved_provinces))
    ):
        return false
    var new_next_id: int = int(data["next_army_id"]) if version >= 2 else 1

    # All fields are checked before mutating the live campaign. A corrupt save
    # must not partially overwrite state or block the backup fallback.
    for id in country_order:
        for field in ["treasury", "tax_rate", "stability"]:
            countries[id][field] = saved_countries[id][field]
    for id in province_order:
        for field in ["owner", "population", "infrastructure"]:
            provinces[id][field] = saved_provinces[id][field]
        if source_based:
            provinces[id]["production"] = saved_provinces[id]["production"]
    strategy.seed(self)
    if version >= 4:
        for id in country_order:
            for field in ["knowledge", "policy", "policy_until", "exhaustion"]:
                countries[id][field] = saved_countries[id][field]
            countries[id]["technology"] = {
                "military": int(saved_countries[id]["technology"]["military"]),
                "commerce": int(saved_countries[id]["technology"]["commerce"]),
                "civic": int(saved_countries[id]["technology"]["civic"])
            }
        for id in province_order:
            for field in ["unrest", "revolt_until", "fort"]:
                provinces[id][field] = saved_provinces[id][field]
        strategy.restore(data)
    # Older saves have no city entries: populate settlements from the *saved*
    # province population. A v5 save replaces the entire validated city state.
    if version >= 5:
        cities.restore(data["cities"])
    else:
        cities.seed_populations(self)
    player_country_id = saved_player
    year = new_year
    month = new_month
    day = int(saved_date["day"])
    elapsed_days = int(saved_date["elapsed_days"])
    last_monthly_report.clear()
    last_military_report.clear()
    if version == 1:
        # Version 1 had no armies; version 2 had no formal wars. Both are
        # migrated without changing provinces or treasury.
        _seed_armies()
        diplomacy.wars.clear()
        diplomacy.truces.clear()
    else:
        armies = saved_armies.duplicate(true)
        next_army_id = new_next_id
        if version == 2:
            diplomacy.migrate_legacy_orders(self)
        else:
            diplomacy.restore(saved_wars, saved_truces)
    if source_based:
        events.restore(data["event_state"])
    values_changed.emit()
    return true


func _saved_armies_valid(saved: Variant, saved_provinces: Dictionary, raw_next_id: Variant) -> bool:
    if not (saved is Dictionary) or not _valid_int(raw_next_id, 1, 1000000000):
        return false
    var highest_id: int = 0
    var occupied: Dictionary = {}
    for key in saved:
        if not (key is String) or not key.begins_with("a") or not key.substr(1).is_valid_int():
            return false
        var numeric_id: int = int(key.substr(1))
        if numeric_id <= 0 or not (saved[key] is Dictionary):
            return false
        highest_id = maxi(highest_id, numeric_id)
        var army: Dictionary = saved[key]
        var owner: String = str(army.get("owner", ""))
        var location: String = str(army.get("province", ""))
        var destination: Variant = army.get("destination", null)
        if (
            not countries.has(owner)
            or not provinces.has(location)
            or str(saved_provinces[location]["owner"]) != owner
            or occupied.has(location)
            or not _valid_int(army.get("soldiers", null), 1, 10000000)
            or not (destination is String)
        ):
            return false
        occupied[location] = true
        var days: Variant = army.get("days_left", null)
        if destination == "":
            if not _valid_int(days, 0, 0):
                return false
        else:
            var route: String = route_type(location, destination)
            if route == "":
                return false
            var maximum_days: int = 3 + int(TERRAIN_TRAVEL[provinces[destination]["terrain"]])
            if not _valid_int(days, 1, maximum_days + (2 if route == "strait" else 0)):
                return false
    return int(raw_next_id) > highest_id


func _apply_monthly_change() -> void:
    # One deterministic monthly transition: budget, demography, attrition,
    # reactive army AI, then unrest/policy/research/trade AI. No daily AI scan.
    var player: Dictionary = player_country()
    var previous_stability: float = float(player["stability"])
    var previous_knowledge: float = float(player["knowledge"])
    for id in country_order:
        var country: Dictionary = countries[id]
        var balance: Dictionary = monthly_balance(id)
        country["treasury"] = snappedf(float(country["treasury"]) + float(balance["net"]), 0.1)
        var rate: int = int(country["tax_rate"])
        var stability_delta: float = 0.08 if rate <= 30 else -0.08 * float(rate - 30)
        if rate <= 20:
            stability_delta = 0.35
        country["stability"] = snappedf(clampf(float(country["stability"]) + stability_delta, 0.0, 100.0), 0.01)
        if id == player_country_id:
            last_monthly_report = {"net": balance["net"], "trade": balance["trade"], "attrition": 0}
    for province_id in province_order:
        var province: Dictionary = provinces[province_id]
        var country: Dictionary = countries[province["owner"]]
        var unrest_factor: float = 1.0 - float(province["unrest"]) * 0.006
        var exhaustion_factor: float = 1.0 - float(country["exhaustion"]) * 0.004
        var civic_factor: float = 1.0 + float(strategy.tech(country, "civic")) * 0.08
        var growth: float = 0.000006 * float(country["stability"]) * unrest_factor * exhaustion_factor * civic_factor
        var before: int = int(province["population"])
        province["population"] = mini(1000000000, roundi(float(before) * (1.0 + growth)))
        cities.rescale_population(province_id, before, int(province["population"]))
    for id in armies.keys():
        var army_id: String = str(id)
        var factor: float = army_supply(army_id)
        if factor >= 0.999:
            continue
        var army: Dictionary = armies[army_id]
        var loss: int = mini(int(army["soldiers"]), ceili(float(army["soldiers"]) * (1.0 - factor) * 0.06))
        army["soldiers"] = int(army["soldiers"]) - loss
        if str(army["owner"]) == player_country_id:
            last_monthly_report["attrition"] = int(last_monthly_report["attrition"]) + loss
        if int(army["soldiers"]) == 0:
            armies.erase(army_id)
    diplomacy.recruit_monthly(self)
    var revolts: Array[String] = strategy.monthly_tick(self)
    last_monthly_report["stability_delta"] = snappedf(float(player["stability"]) - previous_stability, 0.01)
    last_monthly_report["knowledge_delta"] = snappedf(float(player["knowledge"]) - previous_knowledge, 0.1)
    last_monthly_report["exhaustion"] = float(player["exhaustion"])
    last_monthly_report["revolts"] = revolts
    values_changed.emit()


static func _save_decimal(value: float) -> float:
    # JSON serializes rounded decimal text, not the in-memory result of
    # snappedf. Normalize first so disk checkpoints compare exactly to memory.
    return float("%.2f" % value)


static func _valid_number(value: Variant, minimum: float, maximum: float) -> bool:
    return (value is int or value is float) and float(value) >= minimum and float(value) <= maximum


static func _valid_int(value: Variant, minimum: int, maximum: int) -> bool:
    return _valid_number(value, float(minimum), float(maximum)) and float(value) == floorf(float(value))


static func _days_in_month(value_year: int, value_month: int) -> int:
    if value_month == 2:
        return 29 if value_year % 4 == 0 and (value_year % 100 != 0 or value_year % 400 == 0) else 28
    return 30 if value_month in [4, 6, 9, 11] else 31


static func _read_json(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        push_error("Dosya bulunamadı: " + path)
        return {}
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if not (parsed is Dictionary):
        push_error("Geçersiz JSON: " + path)
        return {}
    return parsed
