class_name EventDirector
extends RefCounted
## Data-only, allowlisted decisions. JSON is never executable code.
## Offer/choice state is saved; an unresolved choice cannot silently repeat.

signal offered(event_id: String)

var catalog: Dictionary = {}
var order: Array[String] = []
var seen: Array[String] = []
var pending_id: String = ""


func load_catalog(world: WorldState, source: Dictionary) -> bool:
    catalog.clear()
    order.clear()
    seen.clear()
    pending_id = ""
    if not _fields(source, ["schema_version", "events"], ["schema_version", "events"]):
        return false
    if not WorldState._valid_int(source["schema_version"], 1, 1) or not (source["events"] is Array):
        return false
    if source["events"].size() > 256:
        return false
    for raw in source["events"]:
        if not _validate_event(world, raw):
            catalog.clear()
            return false
        var id: String = raw["id"]
        if catalog.has(id):
            catalog.clear()
            return false
        catalog[id] = raw.duplicate(true)
        order.append(id)
    return true


func _validate_event(world: WorldState, raw: Variant) -> bool:
    if not _fields(
        raw,
        ["id", "title", "description", "kind", "date", "conditions", "options"],
        ["id", "title", "description", "kind", "date", "conditions", "options"]
    ):
        return false
    if (
        not _label(raw["id"], 48)
        or not _label(raw["title"], 100)
        or not _label(raw["description"], 400)
        or raw["kind"] != "alternative_simulation"
        or not _valid_date(raw["date"])
        or not (raw["conditions"] is Array)
        or not (raw["options"] is Array)
        or raw["conditions"].size() > 16
        or raw["options"].size() < 2
        or raw["options"].size() > 4
    ):
        return false
    for condition in raw["conditions"]:
        if not _validate_condition(world, condition):
            return false
    var option_ids: Dictionary = {}
    for option in raw["options"]:
        if not _fields(option, ["id", "title", "effects"], ["id", "title", "effects"]):
            return false
        if (
            not _label(option["id"], 40)
            or option_ids.has(option["id"])
            or not _label(option["title"], 120)
            or not (option["effects"] is Array)
            or option["effects"].size() > 16
        ):
            return false
        option_ids[option["id"]] = true
        for effect in option["effects"]:
            if not _validate_effect(world, effect):
                return false
    return true


func _validate_condition(world: WorldState, raw: Variant) -> bool:
    if not (raw is Dictionary) or not (raw.get("type") is String):
        return false
    match raw["type"]:
        "player_is":
            return _fields(raw, ["type", "country"], ["type", "country"]) and _valid_country(world, raw["country"])
        "owner_is":
            return (
                _fields(raw, ["type", "country", "province"], ["type", "country", "province"])
                and _valid_country(world, raw["country"])
                and _valid_province(world, raw["province"])
            )
        "treasury_at_least":
            return (
                _fields(raw, ["type", "country", "amount"], ["type", "country", "amount"])
                and _valid_country(world, raw["country"])
                and WorldState._valid_number(raw["amount"], 0, 1000000)
            )
    return false


func _validate_effect(world: WorldState, raw: Variant) -> bool:
    if not (raw is Dictionary) or not (raw.get("type") is String):
        return false
    match raw["type"]:
        "treasury_delta", "stability_delta":
            return (
                _fields(raw, ["type", "country", "amount"], ["type", "country", "amount"])
                and _valid_country(world, raw["country"])
                and WorldState._valid_number(raw["amount"], -1000, 1000)
            )
        "production_delta", "population_delta":
            return (
                _fields(raw, ["type", "province", "amount"], ["type", "province", "amount"])
                and _valid_province(world, raw["province"])
                and WorldState._valid_int(raw["amount"], -100000, 100000)
            )
        "transfer_province":
            return (
                _fields(raw, ["type", "province", "from", "to"], ["type", "province", "from", "to"])
                and _valid_province(world, raw["province"])
                and _valid_country(world, raw["from"])
                and _valid_country(world, raw["to"])
                and raw["from"] != raw["to"]
            )
        "relation_delta":
            return (
                _fields(raw, ["type", "a", "b", "amount"], ["type", "a", "b", "amount"])
                and _valid_country(world, raw["a"])
                and _valid_country(world, raw["b"])
                and raw["a"] != raw["b"]
                and WorldState._valid_int(raw["amount"], -100, 100)
            )
    return false


func _valid_country(world: WorldState, value: Variant) -> bool:
    return (value is String) and world.countries.has(value)


func _valid_province(world: WorldState, value: Variant) -> bool:
    return (value is String) and world.provinces.has(value)


func _fields(raw: Variant, allowed: Array, required: Array) -> bool:
    if not (raw is Dictionary) or raw.size() < required.size():
        return false
    for key in required:
        if not raw.has(key):
            return false
    for key in raw:
        if not (key is String) or key not in allowed:
            return false
    return true


func _label(value: Variant, maximum: int) -> bool:
    return (value is String) and not value.strip_edges().is_empty() and value.length() <= maximum


func _valid_date(value: Variant) -> bool:
    return (
        _fields(value, ["year", "month", "day"], ["year", "month", "day"])
        and WorldState._valid_int(value["year"], 1444, 10000)
        and WorldState._valid_int(value["month"], 1, 12)
        and WorldState._valid_int(value["day"], 1, WorldState._days_in_month(int(value["year"]), int(value["month"])))
    )


func day_tick(world: WorldState) -> void:
    if pending_id != "":
        return
    for id in order:
        if id in seen:
            continue
        var event: Dictionary = catalog[id]
        var date: Dictionary = event["date"]
        if (
            world.year * 10000 + world.month * 100 + world.day
            < int(date["year"]) * 10000 + int(date["month"]) * 100 + int(date["day"])
        ):
            continue
        if not _conditions_met(world, event["conditions"]):
            continue
        seen.append(id)
        pending_id = id
        offered.emit(id)
        return


func _conditions_met(world: WorldState, conditions: Array) -> bool:
    for condition in conditions:
        match condition["type"]:
            "player_is":
                if world.player_country_id != condition["country"]:
                    return false
            "owner_is":
                if world.provinces[condition["province"]]["owner"] != condition["country"]:
                    return false
            "treasury_at_least":
                if float(world.countries[condition["country"]]["treasury"]) < float(condition["amount"]):
                    return false
    return true


func pending() -> Dictionary:
    return catalog.get(pending_id, {})


func choose(world: WorldState, option_id: String) -> bool:
    if pending_id == "":
        return false
    for option in catalog[pending_id]["options"]:
        if option["id"] != option_id:
            continue
        if not _apply_effects(world, option["effects"]):
            return false
        pending_id = ""
        world.values_changed.emit()
        return true
    return false


func _apply_effects(world: WorldState, effects: Array) -> bool:
    # Project every change first: a late invalid transfer cannot consume money
    # or leave population/city and ownership state half-applied.
    var countries: Dictionary = {}
    var provinces: Dictionary = {}
    var relations: Dictionary = {}
    for effect in effects:
        var kind: String = effect["type"]
        if kind in ["treasury_delta", "stability_delta"]:
            var country_id: String = effect["country"]
            if not countries.has(country_id):
                countries[country_id] = world.countries[country_id].duplicate(true)
            var field: String = "treasury" if kind == "treasury_delta" else "stability"
            var changed: float = float(countries[country_id][field]) + float(effect["amount"])
            if kind == "treasury_delta":
                if changed < -1000000000.0 or changed > 1000000000.0:
                    return false
                countries[country_id][field] = snappedf(changed, 0.1)
            else:
                countries[country_id][field] = snappedf(clampf(changed, 0.0, 100.0), 0.1)
        elif kind in ["production_delta", "population_delta", "transfer_province"]:
            var province_id: String = effect["province"]
            if not provinces.has(province_id):
                provinces[province_id] = world.provinces[province_id].duplicate(true)
            if kind == "transfer_province":
                if (
                    provinces[province_id]["owner"] != effect["from"]
                    or world.army_at(province_id) != ""
                    or world.sieges.sieges.has(province_id)
                    or world.diplomacy.is_at_war(effect["from"], effect["to"])
                ):
                    return false
                for army in world.armies.values():
                    if army["destination"] == province_id:
                        return false
                provinces[province_id]["owner"] = effect["to"]
            else:
                var field: String = "production" if kind == "production_delta" else "population"
                var changed: int = int(provinces[province_id][field]) + int(effect["amount"])
                if (
                    changed < (1 if kind == "production_delta" else 0)
                    or changed > (100 if kind == "production_delta" else 1000000000)
                ):
                    return false
                provinces[province_id][field] = changed
        elif kind == "relation_delta":
            var pair: String = WarDirector.pair_key(effect["a"], effect["b"])
            var current: int = int(relations.get(pair, world.strategy.relation(effect["a"], effect["b"])))
            relations[pair] = clampi(current + int(effect["amount"]), -100, 100)
    for id in countries:
        world._set_treasury(id, countries[id]["treasury"], "event_treasury_delta")
        world.countries[id]["stability"] = countries[id]["stability"]
    for id in provinces:
        var old_total: int = int(world.provinces[id]["population"])
        for field in ["production", "population", "owner"]:
            world.provinces[id][field] = provinces[id][field]
        if old_total != int(provinces[id]["population"]):
            world.cities.rescale_population(id, old_total, int(provinces[id]["population"]))
    for pair in relations:
        world.strategy.relations[pair] = relations[pair]
    return true


func save_data() -> Dictionary:
    return {"seen": seen.duplicate(), "pending": pending_id}


func validate_save(source: Variant) -> bool:
    if not _fields(source, ["seen", "pending"], ["seen", "pending"]):
        return false
    if not (source["seen"] is Array) or not (source["pending"] is String):
        return false
    var unique: Dictionary = {}
    for id in source["seen"]:
        if not (id is String) or not catalog.has(id) or unique.has(id):
            return false
        unique[id] = true
    return source["pending"] == "" or unique.has(source["pending"])


func restore(source: Dictionary) -> void:
    seen.clear()
    for id in source["seen"]:
        seen.append(id)
    pending_id = source["pending"]
