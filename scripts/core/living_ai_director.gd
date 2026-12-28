class_name LivingAIDirector
extends RefCounted
## One deterministic planning pass every 91 days. Author-tuned personality
## weights only bias live decisions; they never select a scripted scenario fate.
## Weekly battlefield orders remain in WarDirector/NavalAIDirector.

const PROFILE_PATH := "res://data/ai/country_profiles.json"
const TRAITS := ["expansionist", "defensive", "commercial", "naval", "diplomatic", "opportunistic"]
const INTENTS := ["security", "diplomacy", "commerce", "war", "recover"]
const GOAL_DAYS := 730
const WAR_THRESHOLD := 3.4

var profiles: Dictionary = {}  # immutable six-trait starting weights, by polity ID
var goals: Dictionary = {}  # id -> {intent, target, until}; saved, reassessed quarterly
# The shipped rule remains 3.4. Only an explicitly configured diagnostic run
# may override this single threshold for a paired counterfactual experiment.
var war_threshold: float = WAR_THRESHOLD


func configure(world: WorldState) -> bool:
    var source: Dictionary = WorldState._read_json(PROFILE_PATH)
    if (
        source.get("schema_version", 0) != 1
        or source.get("traits", []) != TRAITS
        or not (source.get("countries", null) is Dictionary)
        or not _valid_profile(source.get("default", null))
    ):
        return false
    profiles.clear()
    goals.clear()
    for id in world.country_order:
        var entry: Variant = source["countries"].get(id, source["default"])
        if not _valid_profile(entry):
            return false
        profiles[id] = entry.duplicate(true)
    return true


static func _valid_profile(entry: Variant) -> bool:
    if not (entry is Dictionary) or entry.size() != TRAITS.size():
        return false
    for axis in TRAITS:
        if not entry.has(axis) or not WarDirector._int_in_range(entry[axis], 0, 5):
            return false
    return true


static func _strength(world: WorldState, id: String, strengths: Dictionary) -> float:
    return float(strengths[id]) if strengths.has(id) else WarDirector.field_strength(world, id)


func situation(world: WorldState, id: String, strengths: Dictionary = {}) -> Dictionary:
    # Dynamic values are intentionally large enough to reverse *any* profile
    # when debt, fatigue or a stronger enemy at the actual border demands it.
    var base: Dictionary = profiles[id]
    var own: float = maxf(450.0, _strength(world, id, strengths))
    var pressure: float = 0.0
    var opportunity: float = 0.0
    var maritime: bool = false
    for province in world.get_country_provinces(id):
        if int(province["port"]) > 0:
            maritime = true
        for neighbor in world.neighbors_of(str(province["id"])):
            var other: String = str(world.provinces[neighbor]["owner"])
            if other == id or world.treaties.protected(id, other):
                continue
            var ratio: float = _strength(world, other, strengths) / own
            var distrust: float = clampf(1.0 - float(world.strategy.relation(id, other)) / 80.0, 0.35, 1.5)
            pressure = maxf(pressure, (ratio - 0.8) * distrust + float(world.treaties.threat.get(other, 0)) / 30.0)
            opportunity = maxf(
                opportunity, clampf(own / maxf(450.0, _strength(world, other, strengths)) - 1.0, 0.0, 2.0)
            )
    var budget: Dictionary = world.monthly_balance(id)
    var treasury: float = float(world.countries[id]["treasury"])
    var exhaustion: float = float(world.countries[id]["exhaustion"])
    var poor: float = 1.0 if treasury < 60.0 or float(budget["net"]) < 0.0 else 0.0
    var strained: float = clampf(exhaustion / 30.0, 0.0, 3.0)
    return {
        "expansionist":
        maxf(0.0, float(base["expansionist"]) + opportunity * 0.8 - pressure * 1.2 - strained - poor * 1.5),
        "defensive": float(base["defensive"]) + pressure * 2.2 + strained * 0.8 + poor * 0.8,
        "commercial": float(base["commercial"]) + (1.2 if poor else 0.0) - strained * 0.3,
        "naval": float(base["naval"]) + (0.6 if maritime else -2.0) + pressure * 0.35,
        "diplomatic": float(base["diplomatic"]) + pressure * 1.3 + strained * 0.6,
        "opportunistic": maxf(0.0, float(base["opportunistic"]) + opportunity - pressure - strained - poor),
        "pressure": maxf(0.0, pressure),
        "opportunity": opportunity,
        "poor": poor,
        "strained": strained,
        "maritime": maritime
    }


func war_option(
    world: WorldState, actor: String, target: String, strengths: Dictionary = {}, mood: Dictionary = {}
) -> Dictionary:
    var result: Dictionary = {"score": -100.0, "target": target, "province": "", "gate": "unscored"}
    var permission: Dictionary = world.diplomacy._war_preview_for(world, actor, target)
    result["rule"] = permission["code"]
    if not permission["allowed"]:
        result["gate"] = "declaration_rule"
        return result
    var country: Dictionary = world.countries[actor]
    if float(country["stability"]) < 50.0:
        result["gate"] = "stability"
        return result
    if float(country["treasury"]) < 75.0:
        result["gate"] = "treasury"
        return result
    if float(country["exhaustion"]) > 35.0:
        result["gate"] = "exhaustion"
        return result
    var key: String = WarDirector.pair_key(actor, target)
    var recent: int = int(world.treaties.war_memory.get(key, -TreatyDirector.WAR_MEMORY_DAYS))
    if recent + TreatyDirector.WAR_MEMORY_DAYS > world.elapsed_days:
        result["gate"] = "war_memory"
        return result  # Same political frontier should not repeat after a 90-day truce.
    var own: float = _strength(world, actor, strengths)
    var enemy: float = _strength(world, target, strengths)
    result["own_strength"] = own
    result["target_strength"] = enemy
    var commitment: float = enemy
    for ally in world.country_order:
        if ally == actor or ally == target or world.active_capital(ally) == "":
            continue
        if (
            world.treaties.allied(ally, target)
            or world.treaties.overlord_of(ally) == target
            or world.treaties.overlord_of(target) == ally
        ):
            commitment += (
                _strength(world, ally, strengths) * (0.65 if world.strategy.is_neighbor(world, ally, actor) else 0.15)
            )
        elif (
            world.treaties.coalitions.get(actor, {}).has(target)
            and world.treaties.coalitions[actor].size() >= 2
            and world.treaties.coalitions[actor].has(ally)
        ):
            commitment += _strength(world, ally, strengths) * 0.6
    var ratio: float = own / maxf(700.0, commitment)
    result["commitment_strength"] = commitment
    result["strategic_ratio"] = ratio
    if ratio < 1.05:
        result["gate"] = "strategic_ratio"
        return result
    var disposition: Dictionary = mood if not mood.is_empty() else situation(world, actor, strengths)
    var best_forecast: float = 0.0
    var best_value: float = 0.0
    for army_id in world.armies:
        var army: Dictionary = world.armies[army_id]
        if (
            army["owner"] != actor
            or army["destination"] != ""
            or army["embarked_on"] != ""
            or world.army_supply(str(army_id)) < 0.75
            or world.sieges.target_of_army(str(army_id)) != ""
        ):
            continue
        for province_id in world.neighbors_of(str(army["province"])):
            if str(world.provinces[province_id]["owner"]) != target:
                continue
            var forecast: Dictionary = world.battle_forecast(str(army_id), province_id)
            var local_ratio: float = float(forecast["attack_power"]) / maxf(1.0, float(forecast["defense_power"]))
            result["local_candidates"] = int(result.get("local_candidates", 0)) + 1
            result["best_local_ratio"] = maxf(float(result.get("best_local_ratio", 0.0)), local_ratio)
            if local_ratio <= 1.05:
                continue
            var province: Dictionary = world.provinces[province_id]
            var value: float = (
                clampf(float(province["production"]) / 15.0, 0.0, 1.0) * 0.35
                + clampf(float(province["population"]) / 150000.0, 0.0, 1.0) * 0.25
                + (0.25 if int(province["port"]) > 0 and disposition["naval"] >= 3.0 else 0.0)
                + (0.30 if str(world.countries[target]["capital"]) == province_id else 0.0)
                - float(province["fort"]) * 0.10
            )
            var composite: float = local_ratio * 0.5 + value
            if composite > best_forecast + best_value:
                best_forecast = local_ratio * 0.5
                best_value = value
                result["province"] = province_id
    if result["province"] == "":
        result["gate"] = "local_forecast" if int(result.get("local_candidates", 0)) > 0 else "no_ready_border_army"
        return result
    var relation: int = world.strategy.relation(actor, target)
    var economic_risk: float = 0.0 if float(world.monthly_balance(actor)["net"]) >= 0.0 else 1.0
    var long_goal: float = (
        0.35
        if (
            goals.get(actor, {}).get("intent", "") == "war"
            and goals[actor]["target"] == target
            and int(goals[actor]["until"]) > world.elapsed_days
        )
        else 0.0
    )
    result["score"] = (
        (ratio - 1.0) * 1.4
        + best_forecast
        + best_value
        + float(disposition["expansionist"]) * 0.33
        + float(disposition["opportunistic"]) * 0.20
        + long_goal
        - maxf(0.0, float(relation)) / 20.0
        - economic_risk
        - float(country["exhaustion"]) / 24.0
    )
    result["gate"] = "scored"
    return result


func diplomacy_options(
    world: WorldState,
    actor: String,
    neighbor_ids: Array[String],
    strengths: Dictionary = {},
    disposition: Dictionary = {}
) -> Array[Dictionary]:
    var options: Array[Dictionary] = []
    var mood: Dictionary = disposition if not disposition.is_empty() else situation(world, actor, strengths)
    var ally_count: int = 0
    for other in world.country_order:
        if world.treaties.allied(actor, other):
            ally_count += 1
    for target in neighbor_ids:
        var relation: int = world.strategy.relation(actor, target)
        var other_strength: float = _strength(world, target, strengths)
        var own: float = maxf(450.0, _strength(world, actor, strengths))
        var risk: float = clampf(other_strength / own - 0.7, 0.0, 2.0)
        var threat: int = int(world.treaties.threat.get(target, 0))
        if world.treaties.preview(world, "coalition", actor, target)["allowed"]:
            options.append(
                {
                    "kind": "coalition",
                    "target": target,
                    "score": 2.5 + float(threat) / 18.0 + risk + float(mood["defensive"]) * 0.22
                }
            )
        # AI cannot consent to a voluntary contract on the player's behalf.
        # Unilateral joining of a *coalition against* the player is different.
        if target != world.player_country_id:
            if ally_count < 2 and world.treaties.preview(world, "alliance", actor, target)["allowed"]:
                options.append(
                    {
                        "kind": "alliance",
                        "target": target,
                        "score":
                        (
                            1.4
                            + float(mood["diplomatic"]) * 0.32
                            + float(mood["defensive"]) * 0.13
                            + risk * 0.4
                            + float(relation) / 90.0
                        )
                    }
                )
            if world.treaties.preview(world, "vassalage", actor, target)["allowed"]:
                options.append(
                    {
                        "kind": "vassalage",
                        "target": target,
                        "score":
                        (
                            2.2
                            + float(mood["diplomatic"]) * 0.24
                            + clampf(own / maxf(450.0, other_strength) - 1.0, 0.0, 1.3)
                        )
                    }
                )
            if relation >= 55 and world.treaties.preview(world, "submit", actor, target)["allowed"]:
                # An AI sovereign will not trade independence for first-contact
                # border fear; a voluntary request needs sustained high trust.
                # The player may still submit under the preview's emergency rule.
                options.append(
                    {
                        "kind": "submit",
                        "target": target,
                        "score": 2.0 + float(mood["defensive"]) * 0.20 + risk * 0.9 + float(relation) / 100.0
                    }
                )
            if world.treaties.preview(world, "nonaggression", actor, target)["allowed"]:
                # Peace is not automatic: real border risk, mood and trust matter.
                var peace_score: float = (
                    1.0
                    + float(mood["defensive"]) * 0.29
                    + float(mood["commercial"]) * 0.10
                    + risk * 0.5
                    + float(relation) / 80.0
                )
                options.append({"kind": "nonaggression", "target": target, "score": peace_score})
        if world.treaties.nonaggression.has(WarDirector.pair_key(actor, target)) and (relation < 0 or threat >= 38):
            options.append(
                {
                    "kind": "break_nonaggression",
                    "target": target,
                    "score": 1.3 + float(threat) / 20.0 + float(mood["opportunistic"]) * 0.12
                }
            )
    options.sort_custom(
        func(a: Dictionary, b: Dictionary) -> bool:
            if a["score"] == b["score"]:
                return str(a["target"]) + str(a["kind"]) < str(b["target"]) + str(b["kind"])
            return float(a["score"]) > float(b["score"])
    )
    return options


func plan_for(world: WorldState, actor: String, strengths: Dictionary = {}, border_map: Dictionary = {}) -> Dictionary:
    if strengths.is_empty():
        strengths = world.diplomacy._field_strengths(world)
    if border_map.is_empty():
        border_map = _border_map(world)
    var neighbors: Array[String] = border_map.get(actor, [])
    var mood: Dictionary = situation(world, actor, strengths)
    var diplomacy: Array[Dictionary] = diplomacy_options(world, actor, neighbors, strengths, mood)
    var war: Dictionary = {"score": -100.0, "target": "", "province": ""}
    for id in neighbors:
        var option: Dictionary = war_option(world, actor, id, strengths, mood)
        if world.diagnostics != null:
            world.diagnostics.war_evaluation(world, actor, id, option, mood)
        if float(option["score"]) > float(war["score"]):
            war = option
    var best_diplomacy: Dictionary = (
        diplomacy[0] if not diplomacy.is_empty() else {"score": -100.0, "kind": "", "target": ""}
    )
    var priority: String = "recover" if mood["poor"] > 0.0 else ("security" if mood["pressure"] > 0.5 else "commerce")
    var chosen: Dictionary = {"kind": "", "target": "", "score": -100.0}
    if float(war["score"]) >= war_threshold and float(war["score"]) > float(best_diplomacy["score"]):
        chosen = {"kind": "war", "target": str(war["target"]), "score": war["score"], "province": war["province"]}
        priority = "war"
    elif float(best_diplomacy["score"]) >= 2.35:
        chosen = best_diplomacy
        priority = "security" if best_diplomacy["kind"] == "coalition" else "diplomacy"
    return {"choice": chosen, "war": war, "diplomacy": diplomacy, "mood": mood, "priority": priority}


static func _border_map(world: WorldState) -> Dictionary:
    var result: Dictionary = {}
    for id in world.country_order:
        var neighbors: Array[String] = []
        result[id] = neighbors
    for province_id in world.province_order:
        var a: String = str(world.provinces[province_id]["owner"])
        for neighbor in world.neighbors_of(province_id):
            var b: String = str(world.provinces[neighbor]["owner"])
            if a != b and b not in result[a]:
                result[a].append(b)
    for id in result:
        result[id].sort()
    return result


func run_quarterly(world: WorldState) -> void:
    if world.elapsed_days < 91 or world.elapsed_days % 91 != 0:
        return
    var strengths: Dictionary = world.diplomacy._field_strengths(world)
    var border_map: Dictionary = _border_map(world)
    var new_war: bool = false
    for actor in world.country_order:
        if actor == world.player_country_id or world.active_capital(actor) == "":
            if world.diagnostics != null:
                world.diagnostics.planner_pass(world, actor, "observer" if actor == world.player_country_id else "extinct")
            goals.erase(actor)
            continue
        var enemy: String = world.diplomacy._opponent(actor)
        if enemy != "":
            if world.diagnostics != null:
                world.diagnostics.planner_pass(world, actor, "already_at_war")
            _set_goal(world, actor, "security", enemy)
            continue
        var overlord: String = world.treaties.overlord_of(actor)
        if overlord != "":
            if world.diagnostics != null:
                world.diagnostics.planner_pass(world, actor, "subject_independence_branch")
            var release: Dictionary = world.treaties.preview(world, "independence", actor, overlord)
            var ratio: float = float(strengths[actor]) / maxf(450.0, float(strengths[overlord]))
            var peaceful_choice: bool = (
                release.get("peaceful", false) and ratio >= 0.95 and world.treaties.threatened(world, actor) == ""
            )
            var armed_choice: bool = (
                not release.get("peaceful", false)
                and ratio >= 0.8
                and world.strategy.relation(actor, overlord) < 35
                and float(world.countries[actor]["treasury"]) >= 90.0
                and float(world.countries[actor]["exhaustion"]) < 20.0
            )
            # An amicable vassal does not declare independence merely because
            # three calendar years passed; it needs the strength to defend it.
            if release["allowed"] and (peaceful_choice or armed_choice):
                world.treaties.apply(world, "independence", actor, overlord)
            _set_goal(world, actor, "security", overlord)
            continue
        var plan: Dictionary = plan_for(world, actor, strengths, border_map)
        var choice: Dictionary = plan["choice"]
        var kind: String = str(choice["kind"])
        var target: String = str(choice["target"])
        var status: String = "no_action"
        var succeeded: bool = false
        if kind == "war" and new_war:
            status = "global_quarterly_cap"
            # One global offensive start per quarter. Others can still negotiate.
            var alternatives: Array[Dictionary] = plan["diplomacy"]
            choice = alternatives[0] if not alternatives.is_empty() else {"kind": "", "target": ""}
            kind = str(choice["kind"])
            target = str(choice["target"])
        if kind == "war":
            succeeded = world.diplomacy._declare_for(world, actor, target)
            status = "declared" if succeeded else "declaration_refused"
            if succeeded:
                new_war = true
        elif kind != "":
            world.treaties.apply(world, kind, actor, target)
            if status != "global_quarterly_cap":
                status = "other_action"
        if world.diagnostics != null:
            world.diagnostics.planner_pass(world, actor, status, plan, kind, target, succeeded)
        _set_goal(world, actor, str(plan["priority"]), target if target != "" else world.active_capital(actor))


func _set_goal(world: WorldState, id: String, intent: String, target: String) -> void:
    if (
        goals.get(id, {}).get("intent", "") == intent
        and goals[id]["target"] == target
        and int(goals[id]["until"]) > world.elapsed_days
    ):
        return
    goals[id] = {"intent": intent, "target": target, "until": world.elapsed_days + GOAL_DAYS}


func validate_save(world: WorldState, raw: Variant, elapsed: int) -> bool:
    if not (raw is Dictionary):
        return false
    for id in raw:
        if not (id is String) or not world.countries.has(id) or not (raw[id] is Dictionary) or raw[id].size() != 3:
            return false
        var entry: Dictionary = raw[id]
        if (
            entry.get("intent", null) not in INTENTS
            or not (entry.get("target", null) is String)
            or not world.countries.has(entry["target"]) and not world.provinces.has(entry["target"])
            or not WarDirector._int_in_range(entry.get("until", null), 0, elapsed + GOAL_DAYS)
        ):
            return false
    return true


func restore(raw: Dictionary) -> void:
    goals = raw.duplicate(true)
    for goal in goals.values():
        goal["until"] = int(goal["until"])
