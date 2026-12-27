class_name NavalSaveValidator
extends RefCounted
## Reject cross-references before WorldState mutates a loaded campaign.


static func validate(
    world: WorldState,
    naval: NavalDirector,
    raw_fleets: Variant,
    raw_next: Variant,
    raw_provinces: Dictionary,
    raw_armies: Dictionary,
    raw_wars: Dictionary
) -> bool:
    if not (raw_fleets is Dictionary) or not WorldState._valid_int(raw_next, 1, 1000000000):
        return false
    var highest: int = 0
    var cargo_used: Dictionary = {}
    for id in raw_fleets:
        if not (id is String) or not id.begins_with("f") or not id.substr(1).is_valid_int():
            return false
        var serial: int = int(id.substr(1))
        if serial <= 0 or not (raw_fleets[id] is Dictionary):
            return false
        highest = maxi(highest, serial)
        var fleet: Dictionary = raw_fleets[id]
        var owner: String = str(fleet.get("owner", ""))
        var zone: String = str(fleet.get("zone", ""))
        var destination: Variant = fleet.get("destination", null)
        var berth: Variant = fleet.get("berth", null)
        var destination_port: Variant = fleet.get("destination_port", null)
        var ships: Variant = fleet.get("ships", null)
        var cargo: Variant = fleet.get("cargo", null)
        if (
            not world.countries.has(owner)
            or not naval.zones.has(zone)
            or not (berth is String)
            or not (destination_port is String)
            or not (ships is Dictionary)
            or ships.size() != 2
            or not WorldState._valid_int(ships.get("galleys", null), 0, NavalDirector.MAX_SHIPS)
            or not WorldState._valid_int(ships.get("transports", null), 0, NavalDirector.MAX_SHIPS)
            or int(ships["galleys"]) + int(ships["transports"]) == 0
            or not WorldState._valid_number(fleet.get("morale", null), 0.0, 100.0)
            or not WorldState._valid_int(fleet.get("sea_days", null), 0, 10000)
            or not (destination is String)
            or not (cargo is String)
        ):
            return false
        if (
            berth != ""
            and (
                not _port_valid_for_fleet(naval, berth, zone, owner, raw_provinces, raw_wars)
                or destination != ""
                or destination_port != ""
            )
        ):
            return false
        if (
            destination_port != ""
            and (
                berth != ""
                or destination != ""
                or not _port_valid_for_fleet(naval, destination_port, zone, owner, raw_provinces, raw_wars)
            )
        ):
            return false
        if destination == "" and destination_port == "":
            if not WorldState._valid_int(fleet.get("days_left", null), 0, 0):
                return false
        elif destination_port != "" or destination == zone:
            if not WorldState._valid_int(fleet.get("days_left", null), 1, NavalDirector.PORT_APPROACH_DAYS):
                return false
        elif (
            destination not in naval.links[zone]
            or not WorldState._valid_int(fleet.get("days_left", null), 1, NavalDirector.VOYAGE_DAYS)
        ):
            return false
        if destination != "" and berth != "":
            return false
        if cargo == "":
            continue
        if (
            cargo_used.has(cargo)
            or not raw_armies.has(cargo)
            or not (raw_armies[cargo] is Dictionary)
            or raw_armies[cargo].get("embarked_on", "") != id
            or raw_armies[cargo].get("owner", "") != owner
            or not naval.ports.has(str(raw_armies[cargo].get("province", "")))
            or int(ships["transports"]) * NavalDirector.TRANSPORT_CAPACITY < int(raw_armies[cargo]["soldiers"])
        ):
            return false
        cargo_used[cargo] = true
    for id in raw_armies:
        var embarked: String = str(raw_armies[id].get("embarked_on", ""))
        if embarked != "" and (not raw_fleets.has(embarked) or raw_fleets[embarked]["cargo"] != id):
            return false
    for province in world.province_order:
        if (
            not WorldState._valid_int(raw_provinces[province].get("port", null), 0, NavalDirector.MAX_PORT)
            or (not naval.ports.has(province) and int(raw_provinces[province]["port"]) != 0)
            or (naval.ports.has(province) and int(raw_provinces[province]["port"]) < 1)
        ):
            return false
    return int(raw_next) > highest


static func _port_valid_for_fleet(
    naval: NavalDirector,
    province_id: String,
    zone_id: String,
    owner: String,
    raw_provinces: Dictionary,
    raw_wars: Dictionary
) -> bool:
    if not naval.ports.has(province_id):
        return false
    var port_owner: String = str(raw_provinces[province_id]["owner"])
    return (
        zone_id in naval.ports[province_id]["zones"]
        and int(raw_provinces[province_id]["port"]) > 0
        and (port_owner == owner or raw_wars.has(WarDirector.pair_key(owner, port_owner)))
    )
