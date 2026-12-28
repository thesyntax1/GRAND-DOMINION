class_name NavalDirector
extends RefCounted
## Authored SEA graph, independent of provincial land/legacy strait routes.
## Coordinates are static markers, fleets and port levels are compact state.

const SHIP_COST := {"galleys": 24, "transports": 18}
const TRANSPORT_CAPACITY := 2500
const MAX_SHIPS := 200
const MAX_PORT := 3
const VOYAGE_DAYS := 5
const PORT_APPROACH_DAYS := 2

var zones: Dictionary = {}  # id -> {name, anchor}
var links: Dictionary = {}  # id -> [neighbor ids]
var ports: Dictionary = {}  # province -> {zones, initial_level}
var zone_ports: Dictionary = {}  # zone -> [province ids]
var fleets: Dictionary = {}  # fN -> owner, zone, berth, ships, destination(_port), cargo, morale, days
var next_fleet_id: int = 1


func configure(world: WorldState, raw: Dictionary) -> bool:
    if (
        raw.get("schema_version", null) != 1
        or raw.get("scenario_id", "") != world.scenario.get("id", "")
        or not (raw.get("scope_note", null) is String)
        or not (raw.get("zones", null) is Array)
        or not (raw.get("links", null) is Array)
        or not (raw.get("ports", null) is Array)
        or raw["zones"].is_empty()
    ):
        return false
    zones.clear()
    links.clear()
    ports.clear()
    zone_ports.clear()
    fleets.clear()
    next_fleet_id = 1
    var physical: Dictionary = {}
    for zone in world.atlas.get("sea_zones", []):
        physical[str(zone["id"])] = true
    for zone in raw["zones"]:
        if not (zone is Dictionary):
            return false
        var id: String = str(zone.get("id", ""))
        var anchor: Variant = zone.get("anchor", null)
        if (
            id == ""
            or zones.has(id)
            or not (zone.get("name", null) is String)
            or not (anchor is Array)
            or anchor.size() != 2
            or not WorldState._valid_number(anchor[0], 0.0, float(world.atlas["bounds"][0]))
            or not WorldState._valid_number(anchor[1], 0.0, float(world.atlas["bounds"][1]))
            or (int(world.scenario.get("schema_version", 1)) == 2 and not physical.has(id))
        ):
            return false
        zones[id] = {"name": zone["name"], "anchor": anchor}
        links[id] = []
        zone_ports[id] = []
    if not physical.is_empty() and physical.size() != zones.size():
        return false
    var edges: Dictionary = {}
    for entry in raw["links"]:
        if not (entry is Array) or entry.size() != 2 or not (entry[0] is String) or not (entry[1] is String):
            return false
        var a: String = entry[0]
        var b: String = entry[1]
        var key: String = WarDirector.pair_key(a, b)
        if a == b or not zones.has(a) or not zones.has(b) or edges.has(key):
            return false
        edges[key] = true
        links[a].append(b)
        links[b].append(a)
    for id in zones:
        links[id].sort()
        if links[id].is_empty():
            return false
    for port in raw["ports"]:
        if not (port is Dictionary):
            return false
        var province: String = str(port.get("province", ""))
        var accesses: Variant = port.get("zones", null)
        if (
            not world.provinces.has(province)
            or ports.has(province)
            or not (accesses is Array)
            or accesses.is_empty()
            or not WorldState._valid_int(port.get("initial_level", null), 1, MAX_PORT)
        ):
            return false
        var seen: Dictionary = {}
        for zone_id in accesses:
            if not (zone_id is String) or not zones.has(zone_id) or seen.has(zone_id):
                return false
            seen[zone_id] = true
            zone_ports[zone_id].append(province)
        ports[province] = {"zones": accesses.duplicate(), "initial_level": int(port["initial_level"])}
    # A sea_links entry is an explicitly NON-navigable land pair. Naval links
    # may reference the same named water but never write into world.routes.
    for province in world.province_order:
        world.provinces[province]["port"] = int(ports[province]["initial_level"]) if ports.has(province) else 0
    return true


func has_access(world: WorldState, province_id: String, zone_id: String, owner: String = "") -> bool:
    return (
        ports.has(province_id)
        and zones.has(zone_id)
        and zone_id in ports[province_id]["zones"]
        and int(world.provinces[province_id]["port"]) > 0
        and (owner == "" or str(world.provinces[province_id]["owner"]) == owner)
    )


func fleet_for_port(world: WorldState, province_id: String, owner: String, zone_id: String = "") -> String:
    if not ports.has(province_id):
        return ""
    for id in fleets:
        var fleet: Dictionary = fleets[id]
        if (
            fleet["owner"] == owner
            and (zone_id == "" or fleet["zone"] == zone_id)
            and fleet["berth"] == province_id
            and fleet["destination"] == ""
            and fleet["destination_port"] == ""
            and has_access(world, province_id, str(fleet["zone"]), owner)
        ):
            return str(id)
    return ""


func can_build_ship(world: WorldState, country_id: String, province_id: String, kind: String) -> bool:
    if kind not in SHIP_COST or not ports.has(province_id) or not world.countries.has(country_id):
        return false
    var zone_id: String = str(ports[province_id]["zones"][0])
    var fleet_id: String = fleet_for_port(world, province_id, country_id, zone_id)
    return (
        has_access(world, province_id, zone_id, country_id)
        and float(world.countries[country_id]["treasury"]) >= int(SHIP_COST[kind])
        and (fleet_id == "" or int(fleets[fleet_id]["ships"][kind]) < MAX_SHIPS)
    )


func build_ship(world: WorldState, country_id: String, province_id: String, kind: String) -> bool:
    if not can_build_ship(world, country_id, province_id, kind):
        return false
    var zone_id: String = str(ports[province_id]["zones"][0])
    var fleet_id: String = fleet_for_port(world, province_id, country_id, zone_id)
    world._set_treasury(
        country_id, snappedf(float(world.countries[country_id]["treasury"]) - int(SHIP_COST[kind]), 0.1),
        "investment_ship"
    )
    if fleet_id == "":
        fleet_id = "f%d" % next_fleet_id
        next_fleet_id += 1
        fleets[fleet_id] = {
            "owner": country_id,
            "zone": zone_id,
            "berth": province_id,
            "ships": {"galleys": 0, "transports": 0},
            "destination": "",
            "destination_port": "",
            "days_left": 0,
            "morale": 100.0,
            "cargo": "",
            "sea_days": 0
        }
    fleets[fleet_id]["ships"][kind] = int(fleets[fleet_id]["ships"][kind]) + 1
    _resolve_encounters(world, zone_id)
    world.values_changed.emit()
    return true


func port_cost(world: WorldState, province_id: String) -> int:
    if not ports.has(province_id) or int(world.provinces[province_id]["port"]) >= MAX_PORT:
        return -1
    return 40 + int(world.provinces[province_id]["port"]) * 25


func can_build_port(world: WorldState, province_id: String) -> bool:
    var cost: int = port_cost(world, province_id)
    return (
        cost > 0
        and world.provinces[province_id]["owner"] == world.player_country_id
        and float(world.player_country()["treasury"]) >= cost
    )


func build_port(world: WorldState, province_id: String) -> bool:
    if not can_build_port(world, province_id):
        return false
    var level: int = int(world.provinces[province_id]["port"])
    var cost: int = port_cost(world, province_id)
    world._set_treasury(world.player_country_id, snappedf(float(world.player_country()["treasury"]) - cost, 0.1), "investment_port")
    world.provinces[province_id]["port"] = level + 1
    world.values_changed.emit()
    return true


func can_sail(world: WorldState, fleet_id: String, destination: String, country_id: String = "") -> bool:
    if country_id == "":
        country_id = world.player_country_id
    if not fleets.has(fleet_id) or str(fleets[fleet_id]["owner"]) != country_id:
        return false
    var fleet: Dictionary = fleets[fleet_id]
    return (
        str(fleet["destination"]) == ""
        and str(fleet["destination_port"]) == ""
        and destination in links.get(str(fleet["zone"]), [])
    )


func order_sail(world: WorldState, fleet_id: String, destination: String, country_id: String = "") -> bool:
    if not can_sail(world, fleet_id, destination, country_id):
        return false
    fleets[fleet_id]["berth"] = ""
    fleets[fleet_id]["destination"] = destination
    fleets[fleet_id]["days_left"] = VOYAGE_DAYS
    world.values_changed.emit()
    return true


func can_patrol(world: WorldState, fleet_id: String, country_id: String = "") -> bool:
    if country_id == "":
        country_id = world.player_country_id
    return (
        fleets.has(fleet_id)
        and fleets[fleet_id]["owner"] == country_id
        and fleets[fleet_id]["berth"] != ""
        and fleets[fleet_id]["destination"] == ""
        and fleets[fleet_id]["destination_port"] == ""
    )


func order_patrol(world: WorldState, fleet_id: String, country_id: String = "") -> bool:
    if not can_patrol(world, fleet_id, country_id):
        return false
    var fleet: Dictionary = fleets[fleet_id]
    fleet["berth"] = ""
    fleet["destination"] = fleet["zone"]
    fleet["days_left"] = PORT_APPROACH_DAYS
    world.values_changed.emit()
    return true


func can_approach(world: WorldState, fleet_id: String, province_id: String, country_id: String = "") -> bool:
    if country_id == "":
        country_id = world.player_country_id
    if not fleets.has(fleet_id):
        return false
    var fleet: Dictionary = fleets[fleet_id]
    return (
        fleet["owner"] == country_id
        and fleet["berth"] != province_id
        and fleet["destination"] == ""
        and fleet["destination_port"] == ""
        and has_access(world, province_id, str(fleet["zone"]))
        and (
            world.provinces[province_id]["owner"] == country_id
            or world.diplomacy.is_at_war(country_id, str(world.provinces[province_id]["owner"]))
        )
    )


func order_approach(world: WorldState, fleet_id: String, province_id: String, country_id: String = "") -> bool:
    if not can_approach(world, fleet_id, province_id, country_id):
        return false
    var fleet: Dictionary = fleets[fleet_id]
    fleet["berth"] = ""
    fleet["destination_port"] = province_id
    fleet["days_left"] = PORT_APPROACH_DAYS
    world.values_changed.emit()
    return true


func can_embark(world: WorldState, army_id: String, fleet_id: String, country_id: String = "") -> bool:
    if country_id == "":
        country_id = world.player_country_id
    if not world.armies.has(army_id) or not fleets.has(fleet_id):
        return false
    var army: Dictionary = world.armies[army_id]
    var fleet: Dictionary = fleets[fleet_id]
    return (
        str(army["owner"]) == country_id
        and str(fleet["owner"]) == country_id
        and str(army["embarked_on"]) == ""
        and int(army["days_left"]) == 0
        and str(fleet["berth"]) == str(army["province"])
        and str(fleet["destination"]) == ""
        and str(fleet["destination_port"]) == ""
        and str(fleet["cargo"]) == ""
        and int(fleet["ships"]["transports"]) * TRANSPORT_CAPACITY >= int(army["soldiers"])
        and has_access(world, str(army["province"]), str(fleet["zone"]), country_id)
        and hostile_fleet_in(world, str(fleet["zone"]), country_id) == ""
        and world.sieges.target_of_army(army_id) == ""
    )


func embark(world: WorldState, army_id: String, fleet_id: String, country_id: String = "") -> bool:
    if not can_embark(world, army_id, fleet_id, country_id):
        return false
    var army: Dictionary = world.armies[army_id]
    var fleet: Dictionary = fleets[fleet_id]
    army["embarked_on"] = fleet_id
    fleet["cargo"] = army_id
    world.naval_event.emit({"type": "embarked", "fleet": fleet_id, "army": army_id, "zone": fleet["zone"]})
    world.values_changed.emit()
    return true


func can_disembark(world: WorldState, fleet_id: String, province_id: String, country_id: String = "") -> bool:
    if country_id == "":
        country_id = world.player_country_id
    if not fleets.has(fleet_id):
        return false
    var fleet: Dictionary = fleets[fleet_id]
    var army_id: String = str(fleet["cargo"])
    if (
        str(fleet["owner"]) != country_id
        or str(fleet["berth"]) != province_id
        or str(fleet["destination"]) != ""
        or str(fleet["destination_port"]) != ""
        or not world.armies.has(army_id)
        or not has_access(world, province_id, str(fleet["zone"]))
        or hostile_fleet_in(world, str(fleet["zone"]), country_id) != ""
    ):
        return false
    var army: Dictionary = world.armies[army_id]
    if (
        str(army["embarked_on"]) != fleet_id
        or int(fleet["ships"]["transports"]) * TRANSPORT_CAPACITY < int(army["soldiers"])
    ):
        return false
    var defender: String = str(world.provinces[province_id]["owner"])
    return (
        defender == country_id
        or (
            world.diplomacy.is_at_war(country_id, defender)
            and float(army["morale"]) >= 25.0
            and int(world.provinces[province_id]["fort"]) == 0
            and not world.sieges.sieges.has(province_id)
            and float(world.battle_forecast(army_id, province_id, true)["attack_power"]) > 0.0
        )
    )


func disembark(world: WorldState, fleet_id: String, province_id: String, country_id: String = "") -> bool:
    if not can_disembark(world, fleet_id, province_id, country_id):
        return false
    var fleet: Dictionary = fleets[fleet_id]
    var army_id: String = str(fleet["cargo"])
    if str(world.provinces[province_id]["owner"]) != str(fleet["owner"]):
        world._resolve_battle(army_id, province_id, true)
        world.naval_event.emit({"type": "landing", "fleet": fleet_id, "army": army_id, "zone": fleet["zone"]})
    else:
        world.armies[army_id]["embarked_on"] = ""
        fleet["cargo"] = ""
        world._relocate_army(army_id, province_id)
        world.naval_event.emit({"type": "landed", "fleet": fleet_id, "army": army_id, "zone": fleet["zone"]})
    world.values_changed.emit()
    return true


func cease_hostilities(world: WorldState, a: String, b: String) -> void:
    for fleet in fleets.values():
        if fleet["owner"] not in [a, b]:
            continue
        var port_id: String = str(fleet["destination_port"])
        if port_id != "" and world.provinces[port_id]["owner"] != fleet["owner"]:
            fleet["destination_port"] = ""
            fleet["days_left"] = 0
        port_id = str(fleet["berth"])
        if port_id != "" and world.provinces[port_id]["owner"] != fleet["owner"]:
            fleet["berth"] = ""


func hostile_fleet_in(world: WorldState, zone_id: String, owner: String) -> String:
    for id in fleets:
        var fleet: Dictionary = fleets[id]
        if (
            fleet["zone"] == zone_id
            and fleet["berth"] == ""
            and fleet["destination"] == ""
            and fleet["destination_port"] == ""
            and int(fleet["ships"]["galleys"]) > 0
            and world.diplomacy.is_at_war(owner, str(fleet["owner"]))
        ):
            return str(id)
    return ""


func blockade(world: WorldState, province_id: String) -> float:
    if not ports.has(province_id) or int(world.provinces[province_id]["port"]) == 0:
        return 0.0
    var defender: String = str(world.provinces[province_id]["owner"])
    var hostile: int = 0
    var guarding: int = 0
    for zone_id in ports[province_id]["zones"]:
        for fleet in fleets.values():
            if (
                fleet["zone"] != zone_id
                or fleet["destination"] != ""
                or fleet["destination_port"] != ""
                or (fleet["berth"] != "" and fleet["berth"] != province_id)
            ):
                continue
            if fleet["owner"] == defender:
                guarding += int(fleet["ships"]["galleys"])
            elif world.diplomacy.is_at_war(defender, str(fleet["owner"])):
                hostile += int(fleet["ships"]["galleys"])
    return clampf(float(hostile - guarding) / (1.0 + float(world.provinces[province_id]["port"]) * 0.5), 0.0, 1.0)


func _ship_power(world: WorldState, fleet: Dictionary) -> float:
    var level: int = world.strategy.tech(world.countries[fleet["owner"]], "military")
    return (
        (float(fleet["ships"]["galleys"]) + float(fleet["ships"]["transports"]) * 0.15)
        * (0.45 + 0.55 * float(fleet["morale"]) / 100.0)
        * (1.0 + level * 0.12)
    )


func _resolve_encounters(world: WorldState, zone_id: String) -> void:
    var ids: Array = fleets.keys()
    ids.sort()
    for i in range(ids.size()):
        for j in range(i + 1, ids.size()):
            var a: String = str(ids[i])
            var b: String = str(ids[j])
            if not fleets.has(a) or not fleets.has(b):
                continue
            if (
                fleets[a]["zone"] == zone_id
                and fleets[b]["zone"] == zone_id
                and fleets[a]["destination"] == ""
                and fleets[b]["destination"] == ""
                and fleets[a]["destination_port"] == ""
                and fleets[b]["destination_port"] == ""
                and fleets[a]["berth"] == ""
                and fleets[b]["berth"] == ""
                and world.diplomacy.is_at_war(str(fleets[a]["owner"]), str(fleets[b]["owner"]))
            ):
                _resolve_battle(world, a, b)


func resolve_all_encounters(world: WorldState) -> void:
    for zone_id in zones:
        _resolve_encounters(world, str(zone_id))


func _resolve_battle(world: WorldState, a: String, b: String) -> void:
    var left: Dictionary = fleets[a]
    var right: Dictionary = fleets[b]
    var left_power: float = _ship_power(world, left)
    var right_power: float = _ship_power(world, right)
    var winner_id: String = a if left_power >= right_power else b
    var loser_id: String = b if winner_id == a else a
    var winner: Dictionary = fleets[winner_id]
    var loser: Dictionary = fleets[loser_id]
    var loser_galleys: int = int(loser["ships"]["galleys"])
    var winner_galleys: int = int(winner["ships"]["galleys"])
    loser["ships"]["galleys"] = maxi(0, loser_galleys - maxi(1, ceili(float(winner_galleys) * 0.7)))
    loser["ships"]["transports"] = maxi(0, int(loser["ships"]["transports"]) - 1)
    winner["ships"]["galleys"] = maxi(0, winner_galleys - floori(float(loser_galleys) * 0.25))
    loser["morale"] = snappedf(maxf(0.0, float(loser["morale"]) - 35.0), 0.01)
    winner["morale"] = snappedf(maxf(0.0, float(winner["morale"]) - 10.0), 0.01)
    var escape: String = ""
    for neighbor in links[str(loser["zone"])]:
        for province in zone_ports[neighbor]:
            if (
                has_access(world, province, neighbor, str(loser["owner"]))
                and hostile_fleet_in(world, str(neighbor), str(loser["owner"])) == ""
            ):
                escape = neighbor
                break
        if escape != "":
            break
    if (
        escape == ""
        or _ship_count(loser) == 0
        or (
            str(loser["cargo"]) != ""
            and int(loser["ships"]["transports"]) * TRANSPORT_CAPACITY < int(world.armies[loser["cargo"]]["soldiers"])
        )
    ):
        _sink(world, loser_id)
    else:
        loser["zone"] = escape
        loser["berth"] = ""
        loser["destination"] = ""
        loser["destination_port"] = ""
        loser["days_left"] = 0
    world.naval_event.emit(
        {"type": "battle", "zone": winner["zone"], "winner": winner["owner"], "loser": loser["owner"]}
    )
    world.values_changed.emit()


func _sink(world: WorldState, fleet_id: String) -> void:
    if not fleets.has(fleet_id):
        return
    var cargo: String = str(fleets[fleet_id]["cargo"])
    if cargo != "":
        world.armies.erase(cargo)
    fleets.erase(fleet_id)


func _ship_count(fleet: Dictionary) -> int:
    return int(fleet["ships"]["galleys"]) + int(fleet["ships"]["transports"])


func advance_day(world: WorldState) -> void:
    var changed: bool = false
    for id in fleets.keys():
        if not fleets.has(id):
            continue
        var fleet: Dictionary = fleets[id]
        if str(fleet["destination"]) != "":
            fleet["days_left"] = int(fleet["days_left"]) - 1
            if int(fleet["days_left"]) == 0:
                changed = true
                fleet["zone"] = fleet["destination"]
                fleet["destination"] = ""
                world.naval_event.emit({"type": "arrived", "fleet": id, "zone": fleet["zone"]})
                _resolve_encounters(world, str(fleet["zone"]))
        elif str(fleet["destination_port"]) != "":
            fleet["days_left"] = int(fleet["days_left"]) - 1
            if int(fleet["days_left"]) == 0:
                changed = true
                var port_id: String = str(fleet["destination_port"])
                fleet["destination_port"] = ""
                if (
                    world.provinces[port_id]["owner"] == fleet["owner"]
                    or world.diplomacy.is_at_war(str(fleet["owner"]), str(world.provinces[port_id]["owner"]))
                ):
                    fleet["berth"] = port_id
                    world.naval_event.emit({"type": "berthed", "fleet": id, "zone": fleet["zone"], "port": port_id})
                _resolve_encounters(world, str(fleet["zone"]))
        if not fleets.has(id):
            continue
        fleet = fleets[id]
        var berth: String = str(fleet["berth"])
        var supplied: bool = (
            berth != ""
            and str(fleet["destination"]) == ""
            and str(fleet["destination_port"]) == ""
            and has_access(world, berth, str(fleet["zone"]), str(fleet["owner"]))
            and blockade(world, berth) == 0.0
        )
        fleet["sea_days"] = 0 if supplied else mini(10000, int(fleet["sea_days"]) + 1)
        if supplied and int(fleet["sea_days"]) == 0 and float(fleet["morale"]) < 100.0:
            fleet["morale"] = snappedf(minf(100.0, float(fleet["morale"]) + 0.1), 0.01)
        if int(fleet["sea_days"]) > 60 and int(fleet["sea_days"]) % 30 == 0:
            changed = true
            fleet["morale"] = snappedf(maxf(0.0, float(fleet["morale"]) - 5.0), 0.01)
            var cargo_id: String = str(fleet["cargo"])
            if cargo_id != "" and world.armies.has(cargo_id):
                MilitaryDirector.apply_losses(
                    world.armies[cargo_id], maxi(1, int(world.armies[cargo_id]["soldiers"]) / 100)
                )
                if int(world.armies[cargo_id]["soldiers"]) == 0:
                    world.armies.erase(cargo_id)
                    fleet["cargo"] = ""
            if int(fleet["ships"]["galleys"]) > 0:
                fleet["ships"]["galleys"] = int(fleet["ships"]["galleys"]) - 1
            elif int(fleet["ships"]["transports"]) > 0:
                fleet["ships"]["transports"] = int(fleet["ships"]["transports"]) - 1
            if (
                _ship_count(fleet) == 0
                or (
                    str(fleet["cargo"]) != ""
                    and (
                        int(fleet["ships"]["transports"]) * TRANSPORT_CAPACITY
                        < int(world.armies[fleet["cargo"]]["soldiers"])
                    )
                )
            ):
                _sink(world, str(id))
    # Keep UI/map snapshots current without a full refresh for every fleet.
    if changed or (world.elapsed_days % 7 == 0 and not fleets.is_empty()):
        world.values_changed.emit()


func monthly_upkeep(country_id: String) -> float:
    var total: float = 0.0
    for fleet in fleets.values():
        if fleet["owner"] == country_id:
            total += float(fleet["ships"]["galleys"]) * 0.4 + float(fleet["ships"]["transports"]) * 0.2
    return total


func next_step(origin: String, target: String) -> String:
    if not zones.has(origin) or not zones.has(target) or origin == target:
        return ""
    var queue: Array[String] = [origin]
    var first: Dictionary = {origin: ""}
    var index: int = 0
    while index < queue.size():
        var current: String = queue[index]
        index += 1
        for neighbor in links[current]:
            if first.has(neighbor):
                continue
            first[neighbor] = neighbor if current == origin else first[current]
            if neighbor == target:
                return str(first[neighbor])
            queue.append(neighbor)
    return ""


func save_data() -> Dictionary:
    var result: Dictionary = {}
    for id in fleets:
        var fleet: Dictionary = fleets[id]
        result[id] = {
            "owner": str(fleet["owner"]),
            "zone": str(fleet["zone"]),
            "berth": str(fleet["berth"]),
            "ships": {"galleys": int(fleet["ships"]["galleys"]), "transports": int(fleet["ships"]["transports"])},
            "destination": str(fleet["destination"]),
            "destination_port": str(fleet["destination_port"]),
            "days_left": int(fleet["days_left"]),
            "morale": WorldState._save_decimal(float(fleet["morale"])),
            "cargo": str(fleet["cargo"]),
            "sea_days": int(fleet["sea_days"])
        }
    return result


func restore(raw_fleets: Dictionary, raw_next: int) -> void:
    fleets = raw_fleets.duplicate(true)
    next_fleet_id = raw_next
