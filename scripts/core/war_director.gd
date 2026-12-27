class_name WarDirector
extends RefCounted
## The explicit border-war layer. No alliances, negotiated peace or autonomous
## declarations: the player starts a war and the opponent's weekly AI reacts.
## WorldState is passed to each operation so neither RefCounted owns the other.

const MIN_PEACE_DAYS := 14
const TRUCE_DAYS := 90
const SURRENDER_COST := 20.0
const SURRENDER_STABILITY := 5.0
const CAPTURE_SCORE := 20
const CAPITAL_SCORE := 10
const REPEL_SCORE := 3

var wars: Dictionary = {}  # sorted country pair -> {attacker, defender, start_day, score}
var truces: Dictionary = {}  # sorted country pair -> elapsed day when truce ends


static func pair_key(a: String, b: String) -> String:
    return "%s|%s" % [a, b] if a < b else "%s|%s" % [b, a]


func is_at_war(a: String, b: String) -> bool:
    return a != b and wars.has(pair_key(a, b))


func war_score_for(country_id: String, opponent_id: String) -> int:
    var war: Dictionary = wars.get(pair_key(country_id, opponent_id), {})
    if war.is_empty():
        return 0
    return int(war["score"]) * (1 if str(war["attacker"]) == country_id else -1)


func war_preview(world: WorldState, target_id: String) -> Dictionary:
    var preview: Dictionary = {"allowed": false, "reason": "Savaş ilanı için komşu bir yabancı devlet seç."}
    var player: String = world.player_country_id
    if not world.countries.has(target_id) or target_id == player or world.active_capital(target_id) == "":
        return preview
    if is_at_war(player, target_id):
        preview["reason"] = "Bu devletle zaten savaştasın."
        return preview
    var remaining: int = int(truces.get(pair_key(player, target_id), 0)) - world.elapsed_days
    if remaining > 0:
        preview["reason"] = "Ateşkesin bitmesine %d gün var." % remaining
        return preview
    if world.active_capital(player) == "":
        preview["reason"] = "Toprağı olmayan devlet savaş ilan edemez."
        return preview
    for province in world.get_country_provinces(player):
        for neighbor in world.neighbors_of(str(province["id"])):
            if str(world.provinces[neighbor]["owner"]) == target_id:
                preview["allowed"] = true
                preview["reason"] = ""
                return preview
    preview["reason"] = "Bu devletle doğrudan kara yolu veya tanımlı boğaz geçidi yok."
    return preview


func declare_war(world: WorldState, target_id: String) -> bool:
    if not war_preview(world, target_id)["allowed"]:
        return false
    var player: String = world.player_country_id
    var key: String = pair_key(player, target_id)
    truces.erase(key)
    wars[key] = {"attacker": player, "defender": target_id, "start_day": world.elapsed_days, "score": 0}
    var broke_pact: bool = world.strategy.war_declared(world, player, target_id)
    world.war_event.emit(
        {"type": "declared", "target": target_id, "attacker": player, "defender": target_id, "broke_pact": broke_pact}
    )
    world.values_changed.emit()
    return true


func peace_preview(world: WorldState, target_id: String) -> Dictionary:
    var preview: Dictionary = {
        "allowed": false, "reason": "Barış için savaşta olduğun bir devlet seç.", "tribute": 0.0, "stability_cost": 0.0
    }
    var player: String = world.player_country_id
    if not is_at_war(player, target_id):
        return preview
    var war: Dictionary = wars[pair_key(player, target_id)]
    var remaining: int = MIN_PEACE_DAYS - (world.elapsed_days - int(war["start_day"]))
    if remaining > 0:
        preview["reason"] = "Barış önerisi için %d gün daha bekle." % remaining
        return preview
    preview["allowed"] = true
    preview["reason"] = "Alınan eyaletler kalır; %d gün ateşkes başlar." % TRUCE_DAYS
    if war_score_for(player, target_id) < 0:
        preview["tribute"] = minf(SURRENDER_COST, maxf(0.0, float(world.player_country()["treasury"])))
        preview["stability_cost"] = minf(SURRENDER_STABILITY, float(world.player_country()["stability"]))
        preview["reason"] += " Bedel: %.0f duka ve %.0f istikrar." % [preview["tribute"], preview["stability_cost"]]
    return preview


func offer_peace(world: WorldState, target_id: String) -> bool:
    var preview: Dictionary = peace_preview(world, target_id)
    if not preview["allowed"]:
        return false
    var tribute: float = float(preview["tribute"])
    var is_losing: bool = war_score_for(world.player_country_id, target_id) < 0
    var player: Dictionary = world.player_country()
    var stability_cost: float = float(preview["stability_cost"])
    if is_losing:
        player["treasury"] = snappedf(float(player["treasury"]) - tribute, 0.1)
        player["stability"] = snappedf(float(player["stability"]) - stability_cost, 0.01)
    _close_war(world, world.player_country_id, target_id, "peace", target_id, tribute, stability_cost)
    return true


func record_battle(world: WorldState, report: Dictionary) -> void:
    if str(report["outcome"]) not in ["captured", "repelled"]:
        return
    var aggressor: String = str(report["attacker_country"])
    var victim: String = str(report["former_owner"])
    var key: String = pair_key(aggressor, victim)
    if not wars.has(key):
        return
    var war: Dictionary = wars[key]
    var delta: int = CAPTURE_SCORE if report["outcome"] == "captured" else -REPEL_SCORE
    if report["outcome"] == "captured" and str(world.countries[victim]["capital"]) == str(report["target"]):
        delta += CAPITAL_SCORE
    war["score"] = clampi(int(war["score"]) + (delta if str(war["attacker"]) == aggressor else -delta), -100, 100)
    if report["outcome"] == "captured" and world.active_capital(victim) == "":
        # A player may be fighting several states. Losing the last province
        # closes every one of those wars, not just the battle's pair.
        for other_key in wars.keys():
            var other_war: Dictionary = wars[other_key]
            if str(other_war["attacker"]) == victim or str(other_war["defender"]) == victim:
                _close_war(world, str(other_war["attacker"]), str(other_war["defender"]), "eliminated", victim)


func _close_war(
    world: WorldState,
    a: String,
    b: String,
    outcome: String,
    target_id: String,
    tribute: float = 0.0,
    stability_cost: float = 0.0
) -> void:
    var key: String = pair_key(a, b)
    if not wars.has(key):
        return
    var war: Dictionary = wars[key]
    var score: int = int(war["score"])
    wars.erase(key)
    for id in world.armies:
        var army: Dictionary = world.armies[id]
        var owner: String = str(army["owner"])
        var destination: String = str(army["destination"])
        if destination == "" or owner not in [a, b]:
            continue
        var target_owner: String = str(world.provinces[destination]["owner"])
        if target_owner != owner and not is_at_war(owner, target_owner):
            army["destination"] = ""
            army["days_left"] = 0
    var until: int = 0
    if outcome == "peace":
        until = world.elapsed_days + TRUCE_DAYS
        truces[key] = until
    world.strategy.war_finished(world, a, b, outcome)
    world.war_event.emit(
        {
            "type": outcome,
            "target": target_id,
            "attacker": war["attacker"],
            "defender": war["defender"],
            "score": score,
            "tribute": tribute,
            "stability_cost": stability_cost,
            "truce_until": until
        }
    )
    world.values_changed.emit()


func expire_truces(world: WorldState) -> void:
    var changed: bool = false
    for key in truces.keys():
        if int(truces[key]) <= world.elapsed_days:
            truces.erase(key)
            changed = true
    if changed:
        world.values_changed.emit()


func run_weekly_ai(world: WorldState) -> void:
    if world.elapsed_days % 7 != 0:
        return
    var player: String = world.player_country_id
    for country_id in world.country_order:
        if country_id == player or not is_at_war(country_id, player):
            continue
        # At most one order per state per week. No daily strategic pathfinding.
        for id in world.armies.keys():
            var army: Dictionary = world.armies[id]
            if str(army["owner"]) != country_id or int(army["days_left"]) > 0:
                continue
            var army_id: String = str(id)
            var location: String = str(army["province"])
            var attack: String = _best_attack(world, army_id, player)
            if attack != "":
                world._issue_order_for(army_id, attack, country_id)
                break
            var march: String = _step_to_front(world, location, country_id, player)
            if march != "":
                world._issue_order_for(army_id, march, country_id)
                break


func recruit_monthly(world: WorldState) -> void:
    var player: String = world.player_country_id
    for country_id in world.country_order:
        if country_id == player or not is_at_war(country_id, player) or world.active_capital(country_id) == "":
            continue
        var location: String = world.active_capital(country_id)
        for id in world.armies:
            var army: Dictionary = world.armies[id]
            if str(army["owner"]) == country_id and int(army["days_left"]) == 0:
                location = str(army["province"])
                if _has_front(world, location, player):
                    break
        world._recruit_for_country(country_id, location, false)


func _best_attack(world: WorldState, army_id: String, player: String) -> String:
    var best: String = ""
    var best_ratio: float = 1.05
    var location: String = str(world.armies[army_id]["province"])
    for neighbor in world.neighbors_of(location):
        if str(world.provinces[neighbor]["owner"]) != player:
            continue
        var forecast: Dictionary = world.battle_forecast(army_id, neighbor)
        var ratio: float = float(forecast["attack_power"]) / maxf(1.0, float(forecast["defense_power"]))
        if ratio > best_ratio:
            best = neighbor
            best_ratio = ratio
    return best


func _step_to_front(world: WorldState, origin: String, country_id: String, player: String) -> String:
    if _has_front(world, origin, player):
        return ""
    var pending: Array[String] = [origin]
    var first_step: Dictionary = {origin: ""}
    var index: int = 0
    while index < pending.size():
        var current: String = pending[index]
        index += 1
        for neighbor in world.neighbors_of(current):
            if first_step.has(neighbor) or str(world.provinces[neighbor]["owner"]) != country_id:
                continue
            first_step[neighbor] = neighbor if current == origin else first_step[current]
            if _has_front(world, neighbor, player):
                return str(first_step[neighbor])
            pending.append(neighbor)
    return ""


func _has_front(world: WorldState, location: String, opponent: String) -> bool:
    for neighbor in world.neighbors_of(location):
        if str(world.provinces[neighbor]["owner"]) == opponent:
            return true
    return false


func save_wars() -> Dictionary:
    var result: Dictionary = {}
    for key in wars:
        var war: Dictionary = wars[key]
        result[key] = {
            "attacker": str(war["attacker"]),
            "defender": str(war["defender"]),
            "start_day": int(war["start_day"]),
            "score": int(war["score"])
        }
    return result


func save_truces() -> Dictionary:
    var result: Dictionary = {}
    for key in truces:
        result[key] = int(truces[key])
    return result


func validate_save(
    world: WorldState,
    raw_wars: Variant,
    raw_truces: Variant,
    saved_provinces: Dictionary,
    elapsed: int,
    saved_player: String
) -> bool:
    if not (raw_wars is Dictionary) or not (raw_truces is Dictionary):
        return false
    for key in raw_wars:
        if not (key is String) or not (raw_wars[key] is Dictionary):
            return false
        var war: Dictionary = raw_wars[key]
        var a: String = str(war.get("attacker", ""))
        var b: String = str(war.get("defender", ""))
        if (
            a == b
            or not world.countries.has(a)
            or not world.countries.has(b)
            or key != pair_key(a, b)
            or (a != saved_player and b != saved_player)
            or raw_truces.has(key)
            or not _int_in_range(war.get("start_day", null), 0, elapsed)
            or not _int_in_range(war.get("score", null), -100, 100)
            or not _has_saved_land(world, saved_provinces, a)
            or not _has_saved_land(world, saved_provinces, b)
        ):
            return false
    for key in raw_truces:
        if not (key is String):
            return false
        var pair: PackedStringArray = key.split("|")
        if (
            pair.size() != 2
            or pair[0] >= pair[1]
            or not world.countries.has(pair[0])
            or not world.countries.has(pair[1])
            or raw_wars.has(key)
            or not _int_in_range(raw_truces[key], 0, elapsed + TRUCE_DAYS)
        ):
            return false
    return true


func restore(raw_wars: Dictionary, raw_truces: Dictionary) -> void:
    wars = raw_wars.duplicate(true)
    truces = raw_truces.duplicate(true)


func migrate_legacy_orders(world: WorldState) -> void:
    wars.clear()
    truces.clear()
    for army in world.armies.values():
        var destination: String = str(army["destination"])
        if destination == "":
            continue
        var owner: String = str(army["owner"])
        var victim: String = str(world.provinces[destination]["owner"])
        if owner != victim and not is_at_war(owner, victim):
            wars[pair_key(owner, victim)] = {
                "attacker": owner, "defender": victim, "start_day": world.elapsed_days, "score": 0
            }


static func _has_saved_land(world: WorldState, saved_provinces: Dictionary, country_id: String) -> bool:
    for id in world.province_order:
        if str(saved_provinces[id]["owner"]) == country_id:
            return true
    return false


static func _int_in_range(value: Variant, minimum: int, maximum: int) -> bool:
    return (
        (value is int or value is float)
        and float(value) >= float(minimum)
        and float(value) <= float(maximum)
        and float(value) == floorf(float(value))
    )
