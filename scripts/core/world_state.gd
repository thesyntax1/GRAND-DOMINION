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
signal naval_event(report: Dictionary)
signal siege_event(report: Dictionary)
signal treaty_event(report: Dictionary)

const SCENARIO_PATH := "res://data/scenarios/1444.json"
const SAVE_VERSION := 7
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
var armies: Dictionary = {}  # aN -> aggregate infantry/cavalry/artillery, morale, commander, orders
var naval: NavalDirector = NavalDirector.new()  # independent sea graph and fleet state
var sieges: SiegeDirector = SiegeDirector.new()
var diplomacy: WarDirector = WarDirector.new()
var treaties: TreatyDirector = TreatyDirector.new()
var living_ai: LivingAIDirector = LivingAIDirector.new()
var strategy: StrategyDirector = StrategyDirector.new()
var cities: CityDirector = CityDirector.new()
var events: EventDirector = EventDirector.new()
# Opt-in audit observer; deliberately absent from saves and ordinary gameplay.
var diagnostics: SimulationDiagnostics = null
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
        and (
            not ScenarioValidator.valid_bounds(map_source)
            or not ScenarioValidator.valid_start_date(source)
            or not ScenarioValidator.valid_historical_snapshot(source)
        )
    ):
        return false

    scenario = source
    atlas = map_source
    if not _load_entities(source) or not _load_geometry(source, schema):
        return false
    if not naval.configure(self, _read_json(str(source.get("naval_map", "")))):
        return false
    sieges.sieges.clear()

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
    treaties.clear()
    strategy.seed(self)
    if not living_ai.configure(self):
        return false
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
    if schema == 2 and not ScenarioValidator.valid_city_points(self):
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
    MilitaryDirector.initial_formation(armies[id], soldiers)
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


func monthly_balance(country_id: String, include_tribute: bool = true, with_details: bool = false) -> Dictionary:
    var country: Dictionary = countries.get(country_id, {})
    var owned: Array[Dictionary] = get_country_provinces(country_id)
    if country.is_empty() or owned.is_empty():
        return {
            "tax": 0.0,
            "trade": 0.0,
            "income": 0.0,
            "expenses": 0.0,
            "net": 0.0,
            "tribute_paid": 0.0,
            "tribute_received": 0.0
        }
    var taxable_production: float = 0.0
    var fort_upkeep: float = 0.0
    for province in owned:
        taxable_production += strategy.taxable_production(self, str(province["id"]))
        fort_upkeep += float(province["fort"]) * 0.5 + float(province["port"]) * 0.2
    var stability_factor: float = maxf(0.4, float(country["stability"]) / 100.0)
    var exhaustion_factor: float = 1.0 - float(country["exhaustion"]) * 0.003
    var taxes: float = snappedf(
        taxable_production * float(country["tax_rate"]) / 100.0 * stability_factor * exhaustion_factor, 0.1
    )
    var trade: float = strategy.trade_income(self, country_id)
    var income: float = snappedf(taxes + trade, 0.1)
    var expenses: float = (
        1.5
        + owned.size() * 0.8
        + fort_upkeep
        + naval.monthly_upkeep(country_id)
        + strategy.administration_upkeep(self, country_id)
    )
    var army_upkeep: float = 0.0
    for army in armies.values():
        if str(army["owner"]) == country_id:
            var upkeep: float = float(army["soldiers"]) / 1000.0 * ARMY_UPKEEP_PER_THOUSAND
            expenses += upkeep
            if with_details:
                army_upkeep += upkeep
    expenses = snappedf(expenses, 0.1)
    var tribute_paid: float = 0.0
    var tribute_received: float = 0.0
    if include_tribute:
        tribute_paid = treaties.tribute(self, country_id)
        for subject in treaties.subjects_of(country_id):
            tribute_received += treaties.tribute(self, subject)
        income = snappedf(income + tribute_received, 0.1)
        expenses = snappedf(expenses + tribute_paid, 0.1)
    var result: Dictionary = {
        "tax": taxes,
        "trade": trade,
        "income": income,
        "expenses": expenses,
        "tribute_paid": tribute_paid,
        "tribute_received": tribute_received,
        "net": snappedf(income - expenses, 0.1)
    }
    if with_details:
        var port_upkeep: float = 0.0
        for province in owned:
            port_upkeep += float(province["port"]) * 0.2
        var components: Dictionary = {
            "civil_upkeep": 1.5 + owned.size() * 0.8,
            "fort_upkeep": fort_upkeep - port_upkeep,
            "port_upkeep": port_upkeep,
            "naval_upkeep": naval.monthly_upkeep(country_id),
            "administration_upkeep": strategy.administration_upkeep(self, country_id),
            "army_upkeep": army_upkeep,
            "tribute_paid": tribute_paid
        }
        var itemized: float = 0.0
        for amount in components.values():
            itemized += float(amount)
        # The live budget snaps the subtotal and then snaps tribute again;
        # preserve the exact difference as an explicit rounding entry.
        components["expense_rounding"] = expenses - itemized
        result["expenses_detail"] = components
    return result


func _set_treasury(country_id: String, value: Variant, category: String) -> void:
    # Exactly the caller's original value, including the one unsnapped staging
    # debit. The observer records the actual delta; it never changes money.
    var before: float = float(countries[country_id]["treasury"])
    countries[country_id]["treasury"] = value
    if diagnostics != null:
        diagnostics.treasury_change(self, country_id, before, category)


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
    _set_treasury(player_country_id, snappedf(float(country["treasury"]) - cost, 0.1), "investment_infrastructure")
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
        if str(armies[id]["province"]) == province_id and str(armies[id]["embarked_on"]) == "":
            return str(id)
    return ""


func can_recruit_in_province(province_id: String) -> bool:
    return _can_recruit_for(player_country_id, province_id)


func _can_recruit_for(country_id: String, province_id: String, kind: String = "infantry") -> bool:
    return MilitaryDirector.can_recruit(self, country_id, province_id, kind)


func recruit_in_province(province_id: String) -> bool:
    return _recruit_for_country(player_country_id, province_id)


func recruit_type_in_province(province_id: String, kind: String) -> bool:
    return _recruit_for_country(player_country_id, province_id, true, kind)


func _recruit_for_country(
    country_id: String, province_id: String, notify: bool = true, kind: String = "infantry"
) -> bool:
    return MilitaryDirector.recruit(self, country_id, province_id, notify, kind)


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
    if str(army["embarked_on"]) != "":
        var fleet_id: String = str(army["embarked_on"])
        if not naval.fleets.has(fleet_id):
            return 0.0
        var fleet: Dictionary = naval.fleets[fleet_id]
        var sea_supply: float = clampf(1.0 - float(fleet["sea_days"]) * 0.006, 0.3, 1.0)
        if naval.hostile_fleet_in(self, str(fleet["zone"]), country_id) != "":
            sea_supply *= 0.65
        return sea_supply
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
    if str(army["embarked_on"]) != "":
        preview["reason"] = "Ordu gemide; önce limanda karaya çıkar."
        return preview
    if sieges.target_of_army(army_id) != "":
        preview["reason"] = "Ordu kuşatmada; önce kuşatmadan çekil."
        return preview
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
    if opponent != country_id and sieges.sieges.has(target_id):
        preview["reason"] = "Hedef zaten kuşatmada; sonuçlanmasını bekle."
        return preview
    if opponent != country_id and not diplomacy.is_at_war(country_id, opponent):
        preview["reason"] = "Saldırmadan önce hedef devlete savaş ilan et."
        return preview
    if opponent != country_id and float(army["morale"]) < 25.0:
        preview["reason"] = "Ordu morali saldırı için yetersiz; dinlen veya ikmal sağla."
        return preview
    preview["allowed"] = true
    preview["reason"] = ""
    preview["kind"] = "move" if opponent == country_id else "attack"
    preview["days"] = maxi(
        2,
        (
            3
            + int(TERRAIN_TRAVEL[provinces[target_id]["terrain"]])
            + (2 if route == "strait" else 0)
            - int(army["commander"]["maneuver"])
        )
    )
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
        # The budget is charged on the FIRST of the new calendar month. Close
        # the prior ledger *before* that charge, not after the new month's AI.
        if diagnostics != null:
            diagnostics.roll_month(self)
        _apply_monthly_change()
        month_advanced.emit()
    _advance_armies()
    naval.advance_day(self)
    sieges.advance_day(self)
    diplomacy.expire_truces(self)
    strategy.expire_pacts(self)
    treaties.expire(self)
    diplomacy.run_weekly_ai(self)
    NavalAIDirector.ai_weekly(self, naval)
    sieges.ai_weekly(self)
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
    if not diplomacy.is_at_war(owner, str(provinces[target]["owner"])) or sieges.sieges.has(target):
        _publish_military_report(
            {
                "outcome": "halted",
                "army_id": army_id,
                "result_army_id": army_id,
                "target": target,
                "attacker_losses": 0,
                "defender_losses": 0,
                "reason": "siege" if sieges.sieges.has(target) else "peace"
            }
        )
        return
    _resolve_battle(army_id, target)


func battle_forecast(army_id: String, target: String, sea_landing: bool = false) -> Dictionary:
    return BattleDirector.forecast(self, army_id, target, sea_landing)


func _resolve_battle(army_id: String, target: String, sea_landing: bool = false) -> void:
    BattleDirector.resolve(self, army_id, target, sea_landing)


func _finish_siege(army_id: String, target: String) -> void:
    BattleDirector.finish_siege(self, army_id, target)


func _retreat_army(army_id: String, from_id: String) -> String:
    return BattleDirector.retreat(self, army_id, from_id)


func _relocate_army(army_id: String, target: String) -> String:
    return BattleDirector.relocate(self, army_id, target)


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
            "exhaustion": _save_decimal(float(country["exhaustion"])),
            "administration": int(country["administration"])
        }
    for id in province_order:
        var province: Dictionary = provinces[id]
        province_changes[id] = {
            "owner": str(province["owner"]),
            "population": int(province["population"]),
            "infrastructure": int(province["infrastructure"]),
            "unrest": _save_decimal(float(province["unrest"])),
            "revolt_until": int(province["revolt_until"]),
            "fort": int(province["fort"]),
            "port": int(province["port"])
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
            "days_left": int(army["days_left"]),
            "composition": MilitaryDirector.save_composition(army),
            "morale": _save_decimal(float(army["morale"])),
            "discipline": _save_decimal(float(army["discipline"])),
            "commander": MilitaryDirector.save_commander(army),
            "embarked_on": str(army["embarked_on"])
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
        "fleets": naval.save_data(),
        "next_fleet_id": naval.next_fleet_id,
        "sieges": sieges.save_data(),
        "wars": diplomacy.save_wars(),
        "truces": diplomacy.save_truces(),
        "relations": strategy.relations.duplicate(true),
        "trade_pacts": strategy.trade_pacts.duplicate(true),
        "gift_cooldowns": strategy.gift_cooldowns.duplicate(true),
        "treaties": treaties.save_data(),
        "ai_goals": living_ai.goals.duplicate(true)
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
        or (source_based and (version < 5 or not events.validate_save(data.get("event_state", null))))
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
        or not _valid_int(saved_date.get("year", null), int(scenario["start_date"]["year"]), 10000)
        or not _valid_int(saved_date.get("month", null), 1, 12)
        or not _valid_int(saved_date.get("elapsed_days", null), 0, 100000000)
    ):
        return false
    var new_year: int = int(saved_date["year"])
    var new_month: int = int(saved_date["month"])
    var elapsed: int = int(saved_date["elapsed_days"])
    if not _valid_int(saved_date.get("day", null), 1, _days_in_month(new_year, new_month)):
        return false
    var start: Dictionary = scenario["start_date"]
    if (
        (new_year == int(start["year"]) and new_month < int(start["month"]))
        or (
            new_year == int(start["year"]) and new_month == int(start["month"])
            and int(saved_date["day"]) < int(start["day"])
        )
        or (
            elapsed == 0 and (
                new_year != int(start["year"]) or new_month != int(start["month"])
                or int(saved_date["day"]) != int(start["day"])
            )
        )
    ):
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
            or (
                version >= 7
                and not _valid_int(change.get("administration", null), 0, StrategyDirector.MAX_ADMINISTRATION)
            )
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
            or (version >= 6 and not _valid_int(change.get("port", null), 0, NavalDirector.MAX_PORT))
            or (source_based and not _valid_int(change.get("production", null), 1, 100))
            or (version >= 4 and not strategy.validate_province(change, elapsed))
        ):
            return false
    var saved_armies: Variant = data.get("armies", null)
    var saved_wars: Variant = data.get("wars", null)
    var saved_truces: Variant = data.get("truces", null)
    if (
        (
            version >= 2
            and not _saved_armies_valid(saved_armies, saved_provinces, data.get("next_army_id", null), version)
        )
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
        or (
            version >= 6
            and not NavalSaveValidator.validate(
                self,
                naval,
                data.get("fleets", null),
                data.get("next_fleet_id", null),
                saved_provinces,
                saved_armies,
                saved_wars
            )
        )
        or (
            version >= 6
            and not sieges.validate_save(
                self, data.get("sieges", null), saved_armies, saved_provinces, saved_wars, elapsed
            )
        )
        or (
            version >= 7
            and (
                not treaties.validate_save(self, data.get("treaties", null), saved_provinces, saved_wars, elapsed)
                or not living_ai.validate_save(self, data.get("ai_goals", null), elapsed)
            )
        )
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
        provinces[id]["port"] = (
            int(saved_provinces[id]["port"])
            if version >= 6
            else (int(naval.ports[id]["initial_level"]) if naval.ports.has(id) else 0)
        )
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
    if version >= 7:
        for id in country_order:
            countries[id]["administration"] = int(saved_countries[id]["administration"])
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
        if version < 6:
            for army in armies.values():
                MilitaryDirector.initial_formation(army, int(army["soldiers"]), true)
        if version == 2:
            diplomacy.migrate_legacy_orders(self)
        else:
            diplomacy.restore(saved_wars, saved_truces)
    if version >= 6:
        naval.restore(data["fleets"], int(data["next_fleet_id"]))
        sieges.restore(data["sieges"])
    else:
        naval.fleets.clear()
        naval.next_fleet_id = 1
        sieges.sieges.clear()
    if source_based:
        events.restore(data["event_state"])
    treaties.clear()
    living_ai.goals.clear()
    if version >= 7:
        treaties.restore(data["treaties"])
        living_ai.restore(data["ai_goals"])
    values_changed.emit()
    return true


func _saved_armies_valid(saved: Variant, saved_provinces: Dictionary, raw_next_id: Variant, version: int) -> bool:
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
        var embarked: String = str(army.get("embarked_on", "")) if version >= 6 else ""
        if (
            not countries.has(owner)
            or not provinces.has(location)
            or (str(saved_provinces[location]["owner"]) != owner and embarked == "")
            or (occupied.has(location) and embarked == "")
            or not _valid_int(army.get("soldiers", null), 1, 10000000)
            or not (destination is String)
            or (version >= 6 and not MilitaryDirector.valid_formation(army))
            or (embarked != "" and not naval.ports.has(location))
        ):
            return false
        if embarked == "":
            occupied[location] = true
        var days: Variant = army.get("days_left", null)
        if destination == "":
            if not _valid_int(days, 0, 0):
                return false
        else:
            if embarked != "" or not provinces.has(destination):
                return false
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
        var balance: Dictionary = monthly_balance(id, true, diagnostics != null)
        if diagnostics != null:
            diagnostics.monthly_budget(self, id, balance)
        _set_treasury(id, snappedf(float(country["treasury"]) + float(balance["net"]), 0.1), "monthly_budget")
        var rate: int = int(country["tax_rate"])
        var stability_delta: float = 0.08 if rate <= 30 else -0.08 * float(rate - 30)
        if rate <= 20:
            stability_delta = 0.35
        # Paid civil service stabilizes the country; it never manufactures
        # monthly money. The upkeep is in the same live budget above.
        stability_delta += float(country["administration"]) * 0.10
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
        if not armies.has(army_id):
            continue
        var factor: float = army_supply(army_id)
        var army: Dictionary = armies[army_id]
        MilitaryDirector.recover(army, factor)
        if factor >= 0.999:
            continue
        var loss: int = mini(int(army["soldiers"]), ceili(float(army["soldiers"]) * (1.0 - factor) * 0.06))
        MilitaryDirector.apply_losses(army, loss)
        if str(army["owner"]) == player_country_id:
            last_monthly_report["attrition"] = int(last_monthly_report["attrition"]) + loss
        if int(army["soldiers"]) == 0:
            var siege_target: String = sieges.target_of_army(army_id)
            if siege_target != "":
                sieges.cancel(self, siege_target, "starved")
            var carrier: String = str(army["embarked_on"])
            if naval.fleets.has(carrier):
                naval.fleets[carrier]["cargo"] = ""
            armies.erase(army_id)
    diplomacy.recruit_monthly(self)
    NavalAIDirector.ai_monthly(self, naval)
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
