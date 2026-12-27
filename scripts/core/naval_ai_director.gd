class_name NavalAIDirector
extends RefCounted
## Monthly shipbuilding and weekly fleet orders, with strategic home-port resupply.


static func ai_monthly(world: WorldState, naval: NavalDirector) -> void:
    for country_id in world.country_order:
        if country_id == world.player_country_id or world.active_capital(country_id) == "":
            continue
        var enemy: bool = false
        for war in world.diplomacy.wars.values():
            if country_id in [str(war["attacker"]), str(war["defender"])]:
                enemy = true
                break
        var treasury: float = float(world.countries[country_id]["treasury"])
        var mood: Dictionary = world.living_ai.situation(world, country_id)
        var net: float = float(world.monthly_balance(country_id)["net"])
        if enemy:
            if treasury < NavalDirector.SHIP_COST["galleys"] + 70 or net < 0.0:
                continue
        elif treasury < 220.0 or net < 1.0:
            continue
        var existing: int = 0
        for fleet in naval.fleets.values():
            if fleet["owner"] == country_id:
                existing += int(fleet["ships"]["galleys"])
        # A naval/commercial government can fund a *second* real escort when
        # trade actually exists. Land-focused governments keep one; wars can
        # justify three. All ships pay the regular price and monthly upkeep.
        var trade_exposure: float = world.strategy.trade_income(world, country_id)
        var peacetime_cap: int = (
            2 if mood["naval"] >= 4.0 and trade_exposure >= 5.0 and treasury >= 300.0 and net >= 2.0 else 1
        )
        if existing >= (3 if enemy else peacetime_cap):
            continue
        for province_id in world.province_order:
            if not naval.ports.has(province_id):
                continue
            if naval.has_access(world, province_id, str(naval.ports[province_id]["zones"][0]), country_id):
                naval.build_ship(world, country_id, province_id, "galleys")
                break


static func ai_weekly(world: WorldState, naval: NavalDirector) -> void:
    if world.elapsed_days % 7 != 0:
        return
    for country_id in world.country_order:
        if country_id == world.player_country_id:
            continue
        for id in naval.fleets.keys():
            var fleet_id: String = str(id)
            if (
                not naval.fleets.has(fleet_id)
                or naval.fleets[fleet_id]["owner"] != country_id
                or naval.fleets[fleet_id]["destination"] != ""
                or naval.fleets[fleet_id]["destination_port"] != ""
            ):
                continue
            var fleet: Dictionary = naval.fleets[fleet_id]
            var recovering: bool = int(fleet["sea_days"]) >= 45
            var at_war: bool = false
            for war in world.diplomacy.wars.values():
                if country_id in [str(war["attacker"]), str(war["defender"])]:
                    at_war = true
                    break
            if recovering or not at_war:
                var home: String = _nearest_owned_port(world, naval, country_id, str(fleet["zone"]))
                if home != "" and str(fleet["berth"]) != home:
                    var home_zone: String = str(naval.ports[home]["zones"][0])
                    for candidate in naval.ports[home]["zones"]:
                        if (
                            _route_distance(naval, str(fleet["zone"]), str(candidate))
                            < _route_distance(naval, str(fleet["zone"]), home_zone)
                        ):
                            home_zone = str(candidate)
                    if home_zone == fleet["zone"]:
                        naval.order_approach(world, fleet_id, home, country_id)
                    else:
                        naval.order_sail(world, fleet_id, naval.next_step(str(fleet["zone"]), home_zone), country_id)
                break
            var nearest: String = ""
            var distance: int = 100000
            for province_id in world.province_order:
                if not naval.ports.has(province_id) or int(world.provinces[province_id]["port"]) == 0:
                    continue
                if not world.diplomacy.is_at_war(country_id, str(world.provinces[province_id]["owner"])):
                    continue
                for zone in naval.ports[province_id]["zones"]:
                    var step: String = naval.next_step(str(fleet["zone"]), zone)
                    if zone != fleet["zone"] and step == "":
                        continue
                    var breadth: int = _route_distance(naval, str(fleet["zone"]), zone)
                    if breadth < distance:
                        nearest = zone
                        distance = breadth
            if nearest == "":
                continue
            if str(fleet["zone"]) != nearest:
                naval.order_sail(world, fleet_id, naval.next_step(str(fleet["zone"]), nearest), country_id)
            elif str(fleet["berth"]) != "":
                naval.order_patrol(world, fleet_id, country_id)
            # In target water an idle galley fleet automatically blockades.
            break


static func _nearest_owned_port(
    world: WorldState, naval: NavalDirector, country_id: String, from_zone: String
) -> String:
    var best: String = ""
    var distance: int = 100000
    for province_id in world.province_order:
        if not naval.ports.has(province_id) or world.provinces[province_id]["owner"] != country_id:
            continue
        for zone_id in naval.ports[province_id]["zones"]:
            var steps: int = _route_distance(naval, from_zone, str(zone_id))
            if steps < distance:
                distance = steps
                best = province_id
    return best


static func _route_distance(naval: NavalDirector, origin: String, target: String) -> int:
    if origin == target:
        return 0
    var queue: Array[String] = [origin]
    var visited: Dictionary = {origin: 0}
    var index: int = 0
    while index < queue.size():
        var at: String = queue[index]
        index += 1
        for neighbor in naval.links[at]:
            if visited.has(neighbor):
                continue
            visited[neighbor] = int(visited[at]) + 1
            if neighbor == target:
                return int(visited[neighbor])
            queue.append(neighbor)
    return 100000
