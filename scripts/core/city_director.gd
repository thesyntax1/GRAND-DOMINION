class_name CityDirector
extends RefCounted
## Two named settlements inside each coarse province. City inhabitants are a
## subset of province population, never a second population added to it.

const MAX_MARKET := 3
const ROLE_NAMES := {"town": "Kent", "market": "Ticaret kenti", "port": "Liman"}
const ROLE_BONUS := {"town": 1.0, "market": 1.15, "port": 1.25}

var cities: Dictionary = {}  # stable province:0 / province:1 -> static identity + mutable population, market
var by_province: Dictionary = {}  # province id -> [city ids in scenario order]


func load_catalog(world: WorldState, source: Dictionary) -> bool:
    if int(source.get("schema_version", 0)) != 1 or not (source.get("provinces") is Dictionary):
        return false
    var entries: Dictionary = source["provinces"]
    if entries.size() != world.provinces.size():
        return false
    cities.clear()
    by_province.clear()
    for province_id in world.province_order:
        if not entries.has(province_id) or not (entries[province_id] is Array) or entries[province_id].size() != 2:
            return false
        var ids: Array[String] = []
        var names: Dictionary = {}
        for i in range(2):
            var raw: Variant = entries[province_id][i]
            if not (raw is Array) or raw.size() != 3:
                return false
            if (
                not (raw[0] is String)
                or raw[0].strip_edges() == ""
                or names.has(raw[0])
                or not (raw[1] is String)
                or not ROLE_NAMES.has(raw[1])
                or not WorldState._valid_int(raw[2], 0, MAX_MARKET)
            ):
                return false
            names[raw[0]] = true
            var id: String = "%s:%d" % [province_id, i]
            ids.append(id)
            cities[id] = {
                "id": id,
                "name": raw[0],
                "province": province_id,
                "role": raw[1],
                "center": i == 0,
                "initial_market": int(raw[2]),
                "market": int(raw[2]),
                "population": 0
            }
        by_province[province_id] = ids
    seed_populations(world)
    return true


func seed_populations(world: WorldState) -> void:
    # Used both at campaign start and when upgrading a save made before cities
    # existed. Shares are deliberate scenario estimates, not historical counts.
    for province_id in world.province_order:
        var province: Dictionary = world.provinces[province_id]
        var total: int = int(province["population"])
        var share: float = 0.20 if province["terrain"] == "urban" else 0.17
        var ids: Array = by_province[province_id]
        cities[ids[0]]["population"] = roundi(float(total) * share)
        cities[ids[1]]["population"] = roundi(float(total) * 0.07)
        for id in ids:
            cities[id]["market"] = int(cities[id]["initial_market"])


func rescale_population(province_id: String, old_total: int, new_total: int) -> void:
    # Recruitment, monthly growth and revolts affect the same people shown in
    # the city tab. Rounding is bounded so settlements cannot exceed the province.
    var remaining: int = maxi(0, new_total)
    for id in by_province[province_id]:
        var old_city: int = int(cities[id]["population"])
        var scaled: int = roundi(float(old_city) * float(new_total) / float(old_total)) if old_total > 0 else 0
        var updated: int = clampi(scaled, 0, remaining)
        cities[id]["population"] = updated
        remaining -= updated


func market_cost(city_id: String) -> int:
    if not cities.has(city_id):
        return -1
    var level: int = int(cities[city_id]["market"])
    return -1 if level >= MAX_MARKET else 30 + 20 * level


func build_market(world: WorldState, city_id: String) -> bool:
    if not cities.has(city_id):
        return false
    var city: Dictionary = cities[city_id]
    var province: Dictionary = world.provinces[city["province"]]
    var cost: int = market_cost(city_id)
    if (
        province["owner"] != world.player_country_id
        or cost < 0
        or float(world.player_country()["treasury"]) < float(cost)
    ):
        return false
    world._set_treasury(world.player_country_id, snappedf(float(world.player_country()["treasury"]) - cost, 0.1), "investment_market")
    city["market"] = int(city["market"]) + 1
    world.strategy_event.emit({"type": "market", "city": city_id, "level": city["market"]})
    world.values_changed.emit()
    return true


func trade_base(city_id: String, province: Dictionary) -> float:
    return float(cities[city_id]["market"]) * market_gain_base(city_id, province)


func market_gain_base(city_id: String, province: Dictionary) -> float:
    var city: Dictionary = cities[city_id]
    return (
        (0.45 + float(city["population"]) / 50000.0)
        * float(ROLE_BONUS[city["role"]])
        * (1.0 - float(province["unrest"]) * 0.005)
    )


func province_trade_base(province_id: String, province: Dictionary) -> float:
    var total: float = 0.0
    for id in by_province[province_id]:
        total += trade_base(id, province)
    return total


func save_data() -> Dictionary:
    var changes: Dictionary = {}
    for id in cities:
        changes[id] = {"population": int(cities[id]["population"]), "market": int(cities[id]["market"])}
    return changes


func validate_save(saved: Variant, saved_provinces: Dictionary) -> bool:
    if not (saved is Dictionary) or saved.size() != cities.size():
        return false
    for province_id in by_province:
        var city_total: int = 0
        for id in by_province[province_id]:
            if not saved.has(id) or not (saved[id] is Dictionary):
                return false
            var change: Dictionary = saved[id]
            if (
                not WorldState._valid_int(change.get("population", null), 0, 1000000000)
                or not WorldState._valid_int(change.get("market", null), 0, MAX_MARKET)
            ):
                return false
            city_total += int(change["population"])
        if city_total > int(saved_provinces[province_id]["population"]):
            return false
    return true


func restore(saved: Dictionary) -> void:
    for id in cities:
        cities[id]["population"] = int(saved[id]["population"])
        cities[id]["market"] = int(saved[id]["market"])
