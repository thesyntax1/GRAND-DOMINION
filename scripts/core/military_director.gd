class_name MilitaryDirector
extends RefCounted
## Small aggregate formations; no unit nodes. Composition, morale, discipline
## and commander traits affect the same real battle/march/siege calculations.

const TYPES := ["infantry", "cavalry", "artillery"]
const RECRUITS := {
    "infantry": {"soldiers": 1000, "cost": 20},
    "cavalry": {"soldiers": 500, "cost": 26},
    "artillery": {"soldiers": 200, "cost": 34}
}
const TRAITS := ["maneuver", "shock", "siege"]
const MAX_TRAIT := 3


static func initial_formation(army: Dictionary, soldiers: int, legacy: bool = false) -> void:
    var cavalry: int = 0 if legacy else soldiers / 6
    army["composition"] = {"infantry": soldiers - cavalry, "cavalry": cavalry, "artillery": 0}
    army["morale"] = 100.0
    army["discipline"] = 1.0
    army["commander"] = {"maneuver": 0, "shock": 0, "siege": 0}
    army["embarked_on"] = ""


static func effective_soldiers(army: Dictionary, terrain: String, fort: int, attack: bool) -> float:
    var troops: Dictionary = army["composition"]
    var cavalry_factor: float = (
        0.80 if terrain in ["mountains", "forest", "urban"] else (1.30 if terrain in ["plains", "coast"] else 1.1)
    )
    var artillery_factor: float = 1.55 if fort > 0 else 1.20
    var weighted: float = (
        float(troops["infantry"])
        + float(troops["cavalry"]) * cavalry_factor
        + float(troops["artillery"]) * artillery_factor
    )
    var morale_factor: float = 0.55 + 0.45 * float(army["morale"]) / 100.0
    var shock: float = (
        1.0 + (0.05 * int(army["commander"]["shock"]) if attack else 0.03 * int(army["commander"]["shock"]))
    )
    return weighted * morale_factor * float(army["discipline"]) * shock


static func apply_losses(army: Dictionary, amount: int) -> int:
    var before: int = int(army["soldiers"])
    var losses: int = clampi(amount, 0, before)
    if losses == 0:
        return 0
    var remaining: int = before - losses
    var troops: Dictionary = army["composition"]
    var original: Dictionary = troops.duplicate()
    var distributed: int = 0
    for kind in TYPES:
        var count: int = int(original[kind])
        var survivor: int = (count * remaining) / before
        troops[kind] = survivor
        distributed += survivor
    # Remainders are at most two. Never create a troop type that did not exist.
    for kind in TYPES:
        if distributed >= remaining:
            break
        if int(original[kind]) > 0:
            troops[kind] = int(troops[kind]) + 1
            distributed += 1
    if distributed < remaining:
        for kind in TYPES:
            if int(original[kind]) > 0:
                troops[kind] = int(troops[kind]) + remaining - distributed
                break
    army["soldiers"] = remaining
    army["morale"] = snappedf(maxf(0.0, float(army["morale"]) - 6.0 - float(losses) / before * 45.0), 0.01)
    return losses


static func merge(target: Dictionary, incoming: Dictionary) -> void:
    var a: int = int(target["soldiers"])
    var b: int = int(incoming["soldiers"])
    if a + b <= 0:
        return
    target["morale"] = snappedf((float(target["morale"]) * a + float(incoming["morale"]) * b) / (a + b), 0.01)
    target["discipline"] = snappedf(
        (float(target["discipline"]) * a + float(incoming["discipline"]) * b) / (a + b), 0.01
    )
    for kind in TYPES:
        target["composition"][kind] = int(target["composition"][kind]) + int(incoming["composition"][kind])
    for skill in TRAITS:
        target["commander"][skill] = maxi(int(target["commander"][skill]), int(incoming["commander"][skill]))
    target["soldiers"] = a + b


static func recover(army: Dictionary, supply: float) -> void:
    var gain: float = 9.0 * supply if supply >= 0.65 else -3.0
    army["morale"] = snappedf(clampf(float(army["morale"]) + gain, 0.0, 100.0), 0.01)


static func training_cost(army: Dictionary, skill: String) -> int:
    if skill not in TRAITS or int(army["commander"][skill]) >= MAX_TRAIT:
        return -1
    return 16 + 10 * int(army["commander"][skill])


static func train_commander(world: WorldState, army_id: String, skill: String) -> bool:
    if not world.armies.has(army_id) or str(world.armies[army_id]["owner"]) != world.player_country_id:
        return false
    var army: Dictionary = world.armies[army_id]
    var price: int = training_cost(army, skill)
    if price < 0 or float(world.player_country()["treasury"]) < price or str(army["embarked_on"]) != "":
        return false
    world._set_treasury(world.player_country_id, snappedf(float(world.player_country()["treasury"]) - price, 0.1), "military_training")
    army["commander"][skill] = int(army["commander"][skill]) + 1
    world.values_changed.emit()
    return true


static func can_recruit(world: WorldState, country_id: String, province_id: String, kind: String = "infantry") -> bool:
    if not world.countries.has(country_id) or not world.provinces.has(province_id) or kind not in RECRUITS:
        return false
    if str(world.provinces[province_id]["owner"]) != country_id:
        return false
    if kind == "artillery" and world.strategy.tech(world.countries[country_id], "military") < 1:
        return false
    var count: int = int(RECRUITS[kind]["soldiers"])
    var cost: int = int(RECRUITS[kind]["cost"])
    var stationed: String = world.army_at(province_id)
    return (
        int(world.provinces[province_id]["population"]) >= count * 3
        and float(world.countries[country_id]["treasury"]) >= cost
        and (
            stationed == ""
            or (
                int(world.armies[stationed]["days_left"]) == 0
                and world.sieges.target_of_army(stationed) == ""
                and int(world.armies[stationed]["soldiers"]) + count <= 200000
            )
        )
    )


static func recruit(
    world: WorldState, country_id: String, province_id: String, notify: bool = true, kind: String = "infantry"
) -> bool:
    if not can_recruit(world, country_id, province_id, kind):
        return false
    var count: int = int(RECRUITS[kind]["soldiers"])
    var cost: int = int(RECRUITS[kind]["cost"])
    var province: Dictionary = world.provinces[province_id]
    var stationed: String = world.army_at(province_id)
    world._set_treasury(country_id, snappedf(float(world.countries[country_id]["treasury"]) - cost, 0.1), "military_recruitment")
    var before: int = int(province["population"])
    province["population"] = before - count
    world.cities.rescale_population(province_id, before, int(province["population"]))
    if stationed == "":
        var new_id: String = world._create_army(country_id, province_id, count)
        for troop_type in TYPES:
            world.armies[new_id]["composition"][troop_type] = count if troop_type == kind else 0
    else:
        world.armies[stationed]["soldiers"] = int(world.armies[stationed]["soldiers"]) + count
        world.armies[stationed]["composition"][kind] = int(world.armies[stationed]["composition"][kind]) + count
    if notify:
        world.values_changed.emit()
    return true


static func save_composition(army: Dictionary) -> Dictionary:
    var composition: Dictionary = {}
    for kind in TYPES:
        composition[kind] = int(army["composition"][kind])
    return composition


static func save_commander(army: Dictionary) -> Dictionary:
    var commander: Dictionary = {}
    for skill in TRAITS:
        commander[skill] = int(army["commander"][skill])
    return commander


static func valid_formation(army: Dictionary) -> bool:
    var troops: Variant = army.get("composition", null)
    var commander: Variant = army.get("commander", null)
    if (
        not (troops is Dictionary)
        or troops.size() != TYPES.size()
        or not (commander is Dictionary)
        or commander.size() != TRAITS.size()
        or not WorldState._valid_number(army.get("morale", null), 0.0, 100.0)
        or not WorldState._valid_number(army.get("discipline", null), 0.8, 1.25)
        or not (army.get("embarked_on", null) is String)
    ):
        return false
    var total: int = 0
    for kind in TYPES:
        if not WorldState._valid_int(troops.get(kind, null), 0, 10000000):
            return false
        total += int(troops[kind])
    for skill in TRAITS:
        if not WorldState._valid_int(commander.get(skill, null), 0, MAX_TRAIT):
            return false
    return total == int(army["soldiers"])
