class_name SiegeDirector
extends RefCounted
## Fortified provinces hold their owner until a supplied, guarded siege ends.
## A besieging army stays on its own adjacent land; no siege nodes/timers.

const TICK_DAYS := 3
const SUPPLIES_COST := 12
const EQUIPMENT_COST := 20
const MAX_EQUIPMENT := 3

var sieges: Dictionary = {}  # target -> {army, attacker, defender, progress, supplies, morale, equipment, start_day}


func target_of_army(army_id: String) -> String:
    for target in sieges:
        if sieges[target]["army"] == army_id:
            return str(target)
    return ""


func start(world: WorldState, army_id: String, target: String) -> bool:
    if not world.armies.has(army_id) or not world.provinces.has(target) or sieges.has(target):
        return false
    var army: Dictionary = world.armies[army_id]
    var attacker: String = str(army["owner"])
    var defender: String = str(world.provinces[target]["owner"])
    if (
        target_of_army(army_id) != ""
        or int(world.provinces[target]["fort"]) == 0
        or not world.diplomacy.is_at_war(attacker, defender)
        or str(army["embarked_on"]) != ""
        or world.route_type(str(army["province"]), target) == ""
        or str(world.provinces[army["province"]]["owner"]) != attacker
        or int(army["days_left"]) > 0
    ):
        return false
    sieges[target] = {
        "army": army_id,
        "attacker": attacker,
        "defender": defender,
        "progress": 0,
        "supplies": 100,
        "morale": 100,
        "equipment": 0,
        "start_day": world.elapsed_days
    }
    world.siege_event.emit({"type": "started", "army": army_id, "target": target})
    world.values_changed.emit()
    return true


func can_supply(world: WorldState, army_id: String, country_id: String = "") -> bool:
    if country_id == "":
        country_id = world.player_country_id
    var target: String = target_of_army(army_id)
    return (
        target != ""
        and world.armies.has(army_id)
        and world.armies[army_id]["owner"] == country_id
        and int(sieges[target]["supplies"]) < 90
        and world.army_supply(army_id) >= 0.5
        and float(world.countries[country_id]["treasury"]) >= SUPPLIES_COST
    )


func supply_siege(world: WorldState, army_id: String, country_id: String = "") -> bool:
    if country_id == "":
        country_id = world.player_country_id
    if not can_supply(world, army_id, country_id):
        return false
    var siege: Dictionary = sieges[target_of_army(army_id)]
    world._set_treasury(
        country_id, snappedf(float(world.countries[country_id]["treasury"]) - SUPPLIES_COST, 0.1),
        "war_siege_supplies"
    )
    siege["supplies"] = mini(100, int(siege["supplies"]) + 35)
    world.values_changed.emit()
    return true


func can_equip(world: WorldState, army_id: String, country_id: String = "") -> bool:
    if country_id == "":
        country_id = world.player_country_id
    var target: String = target_of_army(army_id)
    return (
        target != ""
        and world.armies.has(army_id)
        and world.armies[army_id]["owner"] == country_id
        and int(sieges[target]["equipment"]) < MAX_EQUIPMENT
        and float(world.countries[country_id]["treasury"]) >= EQUIPMENT_COST
    )


func equip_siege(world: WorldState, army_id: String, country_id: String = "") -> bool:
    if country_id == "":
        country_id = world.player_country_id
    if not can_equip(world, army_id, country_id):
        return false
    var siege: Dictionary = sieges[target_of_army(army_id)]
    world._set_treasury(
        country_id, snappedf(float(world.countries[country_id]["treasury"]) - EQUIPMENT_COST, 0.1),
        "war_siege_equipment"
    )
    siege["equipment"] = int(siege["equipment"]) + 1
    world.values_changed.emit()
    return true


func can_withdraw(world: WorldState, army_id: String) -> bool:
    return (
        target_of_army(army_id) != ""
        and world.armies.has(army_id)
        and world.armies[army_id]["owner"] == world.player_country_id
    )


func withdraw(world: WorldState, army_id: String) -> bool:
    if not can_withdraw(world, army_id):
        return false
    cancel(world, target_of_army(army_id), "withdrawn")
    return true


func cancel(world: WorldState, target: String, cause: String) -> void:
    if not sieges.has(target):
        return
    var army_id: String = str(sieges[target]["army"])
    sieges.erase(target)
    world.siege_event.emit({"type": cause, "army": army_id, "target": target})
    world.values_changed.emit()


func cancel_war(world: WorldState, a: String, b: String) -> void:
    for target in sieges.keys():
        if (
            WarDirector.pair_key(str(sieges[target]["attacker"]), str(sieges[target]["defender"]))
            == WarDirector.pair_key(a, b)
        ):
            cancel(world, str(target), "peace")


func advance_day(world: WorldState) -> void:
    if world.elapsed_days % TICK_DAYS != 0:
        return
    for target_id in sieges.keys():
        var target: String = str(target_id)
        if not sieges.has(target):
            continue
        var siege: Dictionary = sieges[target]
        var army_id: String = str(siege["army"])
        if (
            not world.armies.has(army_id)
            or world.provinces[target]["owner"] != siege["defender"]
            or not world.diplomacy.is_at_war(str(siege["attacker"]), str(siege["defender"]))
            or world.armies[army_id]["owner"] != siege["attacker"]
            or world.provinces[world.armies[army_id]["province"]]["owner"] != siege["attacker"]
        ):
            cancel(world, target, "interrupted")
            continue
        var army: Dictionary = world.armies[army_id]
        var supply: float = world.army_supply(army_id)
        var fort: int = int(world.provinces[target]["fort"])
        var artillery: int = int(army["composition"]["artillery"])
        var pressure: float = world.naval.blockade(world, target)
        var strong_enough: bool = (
            int(army["soldiers"]) >= maxi(500, fort * 400) and float(army["morale"]) >= 15.0 and supply >= 0.35
        )
        var progress: int = 0
        if strong_enough:
            progress = maxi(
                2,
                roundi(
                    (
                        (
                            9.0
                            + float(artillery) / 60.0
                            + int(army["commander"]["siege"]) * 3.0
                            + int(siege["equipment"]) * 3.0
                            + pressure * 5.0
                            - fort * 2.0
                        )
                        * supply
                    )
                )
            )
        siege["progress"] = clampi(int(siege["progress"]) + (progress if strong_enough else -3), 0, 100)
        siege["morale"] = clampi(
            (
                int(siege["morale"]) - roundi(4.0 + progress * 0.45 + pressure * 7.0)
                if strong_enough
                else int(siege["morale"]) + 2
            ),
            0,
            100
        )
        siege["supplies"] = maxi(0, int(siege["supplies"]) - 5 - fort - (3 if supply < 0.65 else 0))
        if int(siege["supplies"]) == 0:
            MilitaryDirector.apply_losses(army, maxi(1, ceili(float(army["soldiers"]) * 0.02)))
            if int(army["soldiers"]) == 0:
                world.armies.erase(army_id)
            cancel(world, target, "starved")
            continue
        if int(siege["progress"]) >= 100 or int(siege["morale"]) == 0:
            sieges.erase(target)
            world._finish_siege(army_id, target)
        else:
            world.siege_event.emit(
                {"type": "progress", "army": army_id, "target": target, "progress": siege["progress"]}
            )
            world.values_changed.emit()


func ai_weekly(world: WorldState) -> void:
    if world.elapsed_days % 7 != 0:
        return
    var ordered: Dictionary = {}
    for target in sieges:
        var siege: Dictionary = sieges[target]
        var country_id: String = str(siege["attacker"])
        if country_id == world.player_country_id or ordered.has(country_id):
            continue
        var army_id: String = str(siege["army"])
        if (
            int(siege["supplies"]) <= 45
            and float(world.countries[country_id]["treasury"]) >= SUPPLIES_COST + 25
            and can_supply(world, army_id, country_id)
        ):
            supply_siege(world, army_id, country_id)
            ordered[country_id] = true
        elif (
            int(world.provinces[target]["fort"]) >= 2
            and int(siege["equipment"]) < 2
            and float(world.countries[country_id]["treasury"]) >= EQUIPMENT_COST + 80
            and can_equip(world, army_id, country_id)
        ):
            equip_siege(world, army_id, country_id)
            ordered[country_id] = true


func save_data() -> Dictionary:
    var result: Dictionary = {}
    for target in sieges:
        var siege: Dictionary = sieges[target]
        result[target] = {
            "army": str(siege["army"]),
            "attacker": str(siege["attacker"]),
            "defender": str(siege["defender"]),
            "progress": int(siege["progress"]),
            "supplies": int(siege["supplies"]),
            "morale": int(siege["morale"]),
            "equipment": int(siege["equipment"]),
            "start_day": int(siege["start_day"])
        }
    return result


func validate_save(
    world: WorldState,
    raw: Variant,
    raw_armies: Dictionary,
    raw_provinces: Dictionary,
    raw_wars: Dictionary,
    elapsed: int
) -> bool:
    if not (raw is Dictionary):
        return false
    var armies_used: Dictionary = {}
    for target in raw:
        if not (target is String) or not world.provinces.has(target) or not (raw[target] is Dictionary):
            return false
        var siege: Dictionary = raw[target]
        var army_id: String = str(siege.get("army", ""))
        var attacker: String = str(siege.get("attacker", ""))
        var defender: String = str(siege.get("defender", ""))
        if (
            armies_used.has(army_id)
            or not raw_armies.has(army_id)
            or not world.countries.has(attacker)
            or not world.countries.has(defender)
            or attacker == defender
            or raw_armies[army_id]["owner"] != attacker
            or raw_armies[army_id]["embarked_on"] != ""
            or raw_armies[army_id]["destination"] != ""
            or int(raw_armies[army_id]["days_left"]) != 0
            or raw_provinces[target]["owner"] != defender
            or int(raw_provinces[target]["fort"]) <= 0
            or raw_provinces[raw_armies[army_id]["province"]]["owner"] != attacker
            or world.route_type(str(raw_armies[army_id]["province"]), target) == ""
            or not raw_wars.has(WarDirector.pair_key(attacker, defender))
            or not WorldState._valid_int(siege.get("progress", null), 0, 99)
            or not WorldState._valid_int(siege.get("supplies", null), 1, 100)
            or not WorldState._valid_int(siege.get("morale", null), 1, 100)
            or not WorldState._valid_int(siege.get("equipment", null), 0, MAX_EQUIPMENT)
            or not WorldState._valid_int(siege.get("start_day", null), 0, elapsed)
        ):
            return false
        armies_used[army_id] = true
    return true


func restore(raw: Dictionary) -> void:
    sieges = raw.duplicate(true)
