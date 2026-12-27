class_name BattleDirector
extends RefCounted
## Pure forecasts and deterministic battle resolution over aggregate state.
## Kept separate from WorldState so sea landings and sieges share the same math.


static func forecast(world: WorldState, army_id: String, target: String, sea_landing: bool = false) -> Dictionary:
    if not world.armies.has(army_id) or not world.provinces.has(target):
        return {"attack_power": 0.0, "defense_power": 0.0}
    var army: Dictionary = world.armies[army_id]
    var route: String = "sea" if sea_landing else world.route_type(str(army["province"]), target)
    if sea_landing:
        var carrier: String = str(army["embarked_on"])
        if (
            not world.naval.fleets.has(carrier)
            or world.naval.fleets[carrier]["cargo"] != army_id
            or world.naval.fleets[carrier]["destination"] != ""
            or world.naval.fleets[carrier]["destination_port"] != ""
            or world.naval.fleets[carrier]["berth"] != target
            or not world.naval.has_access(world, target, str(world.naval.fleets[carrier]["zone"]))
        ):
            route = ""
    if route == "":
        return {"attack_power": 0.0, "defense_power": 0.0}
    var defender_id: String = world.army_at(target)
    var defender_troops: int = int(world.armies[defender_id]["soldiers"]) if defender_id != "" else 0
    var militia: int = world.local_defense(target)
    var terrain: String = str(world.provinces[target]["terrain"])
    var fort: int = int(world.provinces[target]["fort"])
    var attacker: Dictionary = world.countries[army["owner"]]
    var training: float = 1.0 + float(world.strategy.tech(attacker, "military")) * 0.12
    var exhaustion: float = 1.0 - float(attacker["exhaustion"]) * 0.003
    var approach: float = 0.62 if sea_landing else (0.76 if route == "strait" else 0.88)
    var attack_power: float = (
        MilitaryDirector.effective_soldiers(army, terrain, fort, true)
        * world.army_supply(army_id)
        * approach
        * training
        * exhaustion
    )
    var defender_supply: float = world.army_supply(defender_id) if defender_id != "" else 1.0
    var field: float = (
        MilitaryDirector.effective_soldiers(world.armies[defender_id], terrain, fort, false) * defender_supply
        if defender_id != ""
        else 0.0
    )
    var blockade_factor: float = 1.0 - world.naval.blockade(world, target) * 0.18
    var terrain_defense: float = world.defense_multiplier(target) * blockade_factor
    var fortified_power: float = (field + militia) * terrain_defense
    # Surrounding a fort is not storming its walls: defeat the field force and
    # establish a cordon. The garrison keeps the province until surrender.
    var siege_possible: bool = fort > 0 and not sea_landing
    var defense_power: float = (field * 0.6 + militia * 0.25) * terrain_defense if siege_possible else fortified_power
    return {
        "attack_power": attack_power,
        "defense_power": defense_power,
        "fortified_power": fortified_power,
        "siege_possible": siege_possible,
        "militia": militia,
        "defender_troops": defender_troops,
        "route": route
    }


static func resolve(world: WorldState, army_id: String, target: String, sea_landing: bool = false) -> void:
    var army: Dictionary = world.armies[army_id]
    var owner: String = str(army["owner"])
    var defender_owner: String = str(world.provinces[target]["owner"])
    var defender_id: String = world.army_at(target)
    var result: Dictionary = forecast(world, army_id, target, sea_landing)
    var defender_troops: int = int(result["defender_troops"])
    var militia: int = int(result["militia"])
    var attack_power: float = float(result["attack_power"])
    var defense_power: float = float(result["defense_power"])
    var won_field: bool = attack_power > defense_power
    var begin_siege: bool = won_field and int(world.provinces[target]["fort"]) > 0 and not sea_landing
    var attackers: int = int(army["soldiers"])
    var attacker_losses: int = mini(
        attackers - (1 if won_field else 0), roundi(defense_power * (0.28 if won_field else 0.35))
    )
    var defender_losses: int = mini(defender_troops, roundi(attack_power * (0.72 if won_field else 0.24)))
    MilitaryDirector.apply_losses(army, attacker_losses)
    if defender_id != "":
        MilitaryDirector.apply_losses(world.armies[defender_id], defender_losses)
    var defender_retreat: String = ""
    var result_id: String = army_id
    if won_field:
        army["morale"] = minf(100.0, float(army["morale"]) + 6.0)
        army["discipline"] = snappedf(minf(1.25, float(army["discipline"]) + 0.01), 0.01)
        if sea_landing:
            world.naval.fleets[army["embarked_on"]]["cargo"] = ""
            army["embarked_on"] = ""
        if not begin_siege:
            world.provinces[target]["owner"] = owner
        if defender_id != "":
            defender_retreat = world._retreat_army(defender_id, target)
        if begin_siege:
            world.sieges.start(world, army_id, target)
        else:
            result_id = world._relocate_army(army_id, target)
    elif int(army["soldiers"]) == 0:
        if sea_landing:
            world.naval.fleets[army["embarked_on"]]["cargo"] = ""
        world.armies.erase(army_id)
        result_id = ""
    elif defender_id != "" and int(world.armies[defender_id]["soldiers"]) == 0:
        world.armies.erase(defender_id)
    var report: Dictionary = {
        "outcome": "siege_started" if begin_siege else ("captured" if won_field else "repelled"),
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
        "defender_retreat": defender_retreat,
        "landing": sea_landing
    }
    world._publish_military_report(report)
    world.strategy.battle_losses(world, report)
    world.diplomacy.record_battle(world, report)
    world.values_changed.emit()


static func finish_siege(world: WorldState, army_id: String, target: String) -> void:
    if not world.armies.has(army_id):
        return
    var owner: String = str(world.armies[army_id]["owner"])
    var defender: String = str(world.provinces[target]["owner"])
    var garrison: String = world.army_at(target)
    var defender_retreat: String = ""
    if garrison != "" and garrison != army_id:
        # A relief/recruitment army can be in a besieged city at surrender.
        # Evacuate it to its *own* adjacent land (or disband if encircled)
        # BEFORE relocating the besieger; never merge enemy formations.
        defender_retreat = world._retreat_army(garrison, target)
    world.provinces[target]["owner"] = owner
    world.provinces[target]["fort"] = maxi(0, int(world.provinces[target]["fort"]) - 1)
    var result_id: String = world._relocate_army(army_id, target)
    var report: Dictionary = {
        "outcome": "captured",
        "army_id": army_id,
        "result_army_id": result_id,
        "attacker_country": owner,
        "former_owner": defender,
        "target": target,
        "attacker_losses": 0,
        "defender_losses": 0,
        "militia": 0,
        "attack_power": 0.0,
        "defense_power": 0.0,
        "defender_retreat": defender_retreat,
        "siege": true
    }
    world._publish_military_report(report)
    world.siege_event.emit({"type": "surrender", "army": army_id, "target": target})
    world.strategy.battle_losses(world, report)
    world.diplomacy.record_battle(world, report)
    world.values_changed.emit()


static func retreat(world: WorldState, army_id: String, from_id: String) -> String:
    var siege_target: String = world.sieges.target_of_army(army_id)
    if siege_target != "":
        world.sieges.cancel(world, siege_target, "relieved")
    if int(world.armies[army_id]["soldiers"]) <= 0:
        world.armies.erase(army_id)
        return ""
    var owner: String = str(world.armies[army_id]["owner"])
    for neighbor in world.neighbors_of(from_id):
        if str(world.provinces[neighbor]["owner"]) == owner:
            relocate(world, army_id, neighbor)
            return neighbor
    world.armies.erase(army_id)
    return ""


static func relocate(world: WorldState, army_id: String, target: String) -> String:
    var existing: String = world.army_at(target)
    if existing != "" and existing != army_id:
        MilitaryDirector.merge(world.armies[existing], world.armies[army_id])
        world.armies[existing]["destination"] = ""
        world.armies[existing]["days_left"] = 0
        world.armies.erase(army_id)
        return existing
    world.armies[army_id]["province"] = target
    world.armies[army_id]["destination"] = ""
    world.armies[army_id]["days_left"] = 0
    return army_id
