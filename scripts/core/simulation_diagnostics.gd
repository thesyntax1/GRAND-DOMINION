class_name SimulationDiagnostics
extends RefCounted
## Optional, read-only measurement of the *actual* planner and treasury writes.
## Never saved; neither the simulation nor its game rules depend on these rows.
## Money is reconciled in integer 1/10000-ducat units (army upkeep has 4 decimals).

const SCALE := 10000.0

var months: Array[Dictionary] = []
var war_evaluations: Array[Dictionary] = []
var planner_passes: Array[Dictionary] = []
var declaration_attempts: Array[Dictionary] = []
var declarations: Array[Dictionary] = []
var errors: Array[String] = []
var _current: Dictionary = {}
var _tracked: Dictionary = {}
var _pending_budget: Dictionary = {}


static func _units(value: float) -> int:
    return roundi(value * SCALE)


static func _ducats(value: int) -> float:
    return float(value) / SCALE


static func _date(world: WorldState) -> String:
    return "%04d-%02d-%02d" % [world.year, world.month, world.day]


func begin(world: WorldState) -> void:
    assert(_current.is_empty() and _tracked.is_empty())
    for id in world.country_order:
        _tracked[id] = _units(float(world.countries[id]["treasury"]))
    _open_month(world)


func _open_month(world: WorldState) -> void:
    var by_country: Dictionary = {}
    for id in world.country_order:
        by_country[id] = {
            "opening": int(_tracked[id]), "income": {}, "outgo": {}, "entries": [], "budget_ticks": 0
        }
    _current = {
        "year": world.year, "month": world.month, "from": _date(world),
        "countries": by_country
    }


func _add(row: Dictionary, side: String, category: String, amount: float) -> void:
    var value: int = _units(amount)
    if value != 0:
        var components: Dictionary = row[side]
        components[category] = int(components.get(category, 0)) + value


func monthly_budget(world: WorldState, id: String, balance: Dictionary) -> void:
    if _pending_budget.has(id):
        errors.append("Budget was charged twice before reconciliation: %s at %s" % [id, _date(world)])
    var row: Dictionary = _current["countries"][id]
    var income: float = float(balance["income"])
    var expenses: float = float(balance["expenses"])
    _add(row, "income", "tax", float(balance["tax"]))
    _add(row, "income", "trade", float(balance["trade"]))
    _add(row, "income", "tribute_received", float(balance["tribute_received"]))
    var income_gap: float = income - float(balance["tax"]) - float(balance["trade"]) - float(balance["tribute_received"])
    if absf(income_gap) > 0.00005:
        errors.append("Unclassified budget INCOME for %s at %s: %s" % [id, _date(world), income_gap])
    _add(row, "income", "income_rounding", income_gap)
    var details: Dictionary = balance.get("expenses_detail", {})
    if absf(float(details.get("expense_rounding", 0.0))) > 0.0501:
        errors.append("Budget expense gap exceeds one legitimate snap for %s at %s" % [id, _date(world)])
    var itemized: float = 0.0
    for category in details:
        _add(row, "outgo", str(category), float(details[category]))
        itemized += float(details[category])
    if details.is_empty() and expenses != 0.0:
        errors.append("Nonzero budget without itemization: %s at %s" % [id, _date(world)])
    _add(row, "outgo", "unitemized_expense", expenses - itemized)
    var net_gap: float = income - expenses - float(balance["net"])
    if absf(net_gap) > 0.0501:
        errors.append("Budget net gap exceeds one legitimate snap for %s at %s" % [id, _date(world)])
    _add(row, "outgo", "net_rounding", net_gap)
    row["budget_ticks"] = int(row["budget_ticks"]) + 1
    _pending_budget[id] = _units(float(balance["net"]))


func treasury_change(world: WorldState, id: String, before: float, category: String) -> void:
    var previous: int = _units(before)
    var after: int = _units(float(world.countries[id]["treasury"]))
    if previous != int(_tracked[id]):
        errors.append("Unobserved treasury write BEFORE %s/%s at %s: tracked %s, actual %s" % [id, category, _date(world), _ducats(int(_tracked[id])), _ducats(previous)])
    var delta: int = after - previous
    _tracked[id] = after
    if category == "monthly_budget":
        if not _pending_budget.has(id) or delta != int(_pending_budget[id]):
            errors.append("Monthly budget differs from actual debit: %s at %s" % [id, _date(world)])
        _pending_budget.erase(id)
    elif delta != 0:
        var row: Dictionary = _current["countries"][id]
        _add(row, "income" if delta > 0 else "outgo", category, absf(_ducats(delta)))
        row["entries"].append({"day": world.elapsed_days, "category": category, "delta": _ducats(delta)})


func roll_month(world: WorldState) -> void:
    # Called at midnight on the 1st, before WorldState._apply_monthly_change().
    # A new month's payroll and daily event choices belong to that new month.
    for id in world.country_order:
        if int(_tracked[id]) != _units(float(world.countries[id]["treasury"])):
            errors.append("Unobserved write BEFORE month rollover %s for %s" % [_date(world), id])
    _close_month(world, str(_current["from"]).ends_with("-01"))
    _open_month(world)


func after_day(world: WorldState) -> void:
    if world.year != int(_current["year"]) or world.month != int(_current["month"]):
        errors.append("Missing calendar-month rollover at %s" % _date(world))
    for id in world.country_order:
        if int(_tracked[id]) != _units(float(world.countries[id]["treasury"])):
            errors.append("Unobserved treasury write AFTER day %s for %s" % [_date(world), id])
        if _pending_budget.has(id):
            errors.append("Budget entry not charged at %s for %s" % [_date(world), id])


func finish(world: WorldState) -> Dictionary:
    after_day(world)
    # The horizon may stop on the 1st: include that day's actual payroll in
    # a clearly marked partial final month instead of losing it.
    _close_month(world, false)
    return {
        "months": months,
        "war_evaluations": war_evaluations,
        "planner_passes": planner_passes,
        "declaration_attempts": declaration_attempts,
        "declarations": declarations,
        "errors": errors
    }


func _close_month(world: WorldState, complete: bool) -> void:
    var closed: Dictionary = {
        "year": _current["year"], "month": _current["month"],
        "from": _current["from"], "through": _date(world), "complete": complete,
        "countries": {}
    }
    for id in world.country_order:
        var row: Dictionary = _current["countries"][id]
        var income: Dictionary = {}
        var outgo: Dictionary = {}
        var in_units: int = 0
        var out_units: int = 0
        for category in row["income"]:
            var amount: int = int(row["income"][category])
            income[category] = _ducats(amount)
            in_units += amount
        for category in row["outgo"]:
            var amount: int = int(row["outgo"][category])
            outgo[category] = _ducats(amount)
            out_units += amount
        var closing: int = _units(float(world.countries[id]["treasury"]))
        var difference: int = int(row["opening"]) + in_units - out_units - closing
        if difference != 0:
            errors.append("Unreconciled %s %s: opening %s + %s - %s != %s (difference %s)" % [
                id, str(_current["from"]), _ducats(int(row["opening"])),
                _ducats(in_units), _ducats(out_units), _ducats(closing), _ducats(difference)
            ])
        closed["countries"][id] = {
            "opening": _ducats(int(row["opening"])), "income": income,
            "outgo": outgo, "entries": row["entries"],
            "budget_ticks": row["budget_ticks"], "closing": _ducats(closing),
            "reconciliation_error": _ducats(difference)
        }
    months.append(closed)


func war_evaluation(world: WorldState, actor: String, target: String, option: Dictionary, mood: Dictionary) -> void:
    var own: float = float(option["own_strength"]) if option.has("own_strength") else WarDirector.field_strength(world, actor)
    var target_strength: float = (
        float(option["target_strength"]) if option.has("target_strength") else WarDirector.field_strength(world, target)
    )
    var country: Dictionary = world.countries[actor]
    var conditions: Array[String] = []
    if float(country["stability"]) < 50.0:
        conditions.append("stability")
    if float(country["treasury"]) < 75.0:
        conditions.append("treasury")
    if float(country["exhaustion"]) > 35.0:
        conditions.append("exhaustion")
    var key: String = WarDirector.pair_key(actor, target)
    var last_war: int = int(world.treaties.war_memory.get(key, -TreatyDirector.WAR_MEMORY_DAYS))
    if last_war + TreatyDirector.WAR_MEMORY_DAYS > world.elapsed_days:
        conditions.append("war_memory")
    if option["gate"] == "declaration_rule":
        conditions.append("declaration_rule:" + str(option["rule"]))
    war_evaluations.append({
        "day": world.elapsed_days, "actor": actor, "target": target,
        "gate": option.get("gate", "unmeasured"), "rule": option.get("rule", ""),
        "score": option["score"], "threshold": world.living_ai.war_threshold,
        "own_strength": own, "target_strength": target_strength,
        "basic_military_ratio": own / maxf(700.0, target_strength),
        "commitment_strength": option.get("commitment_strength", null),
        "strategic_ratio": option.get("strategic_ratio", null),
        "best_local_ratio": option.get("best_local_ratio", null),
        "local_candidates": option.get("local_candidates", 0),
        "threat": int(world.treaties.threat.get(target, 0)),
        "pressure": mood["pressure"], "coexisting_conditions": conditions,
        "province": option["province"]
    })


func planner_pass(world: WorldState, actor: String, status: String, plan: Dictionary = {},
        actual_action: String = "", actual_target: String = "", declaration_succeeded: bool = false) -> void:
    var record: Dictionary = {"day": world.elapsed_days, "actor": actor, "status": status}
    if not plan.is_empty():
        var diplomacy: Array[Dictionary] = plan["diplomacy"]
        record["best_war_score"] = plan["war"]["score"]
        record["best_diplomacy_score"] = diplomacy[0]["score"] if not diplomacy.is_empty() else -100.0
        record["preferred_action"] = plan["choice"]["kind"]
        record["preferred_target"] = plan["choice"]["target"]
        record["actual_action"] = actual_action
        record["actual_target"] = actual_target
        record["declaration_succeeded"] = declaration_succeeded
    planner_passes.append(record)


func declaration_attempt(world: WorldState, attacker: String, target: String, cause: String, preview: Dictionary) -> void:
    declaration_attempts.append({
        "day": world.elapsed_days, "attacker": attacker, "target": target, "cause": cause,
        "allowed": preview["allowed"], "rule": preview["code"]
    })


func declaration(world: WorldState, attacker: String, target: String, cause: String) -> void:
    declarations.append({"day": world.elapsed_days, "attacker": attacker, "target": target, "cause": cause})
