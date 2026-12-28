extends SceneTree
## Audit-only regression: recorded decisions, budget itemization and detection
## of an uninstrumented write. Run headlessly after project import.

var failures: int = 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    _test_britain_planner_and_months()
    _test_gate_reasons_and_observer_role()
    _test_nonbudget_sources_and_actual_declaration()
    _test_unknown_write_is_not_silently_attributed_to_tax()
    print("SIMULATION DIAGNOSTICS TESTS: ", "PASS" if failures == 0 else "%d FAILED" % failures)
    quit(0 if failures == 0 else 1)


func _world(observer: String, scenario_id: String = ScenarioCatalog.BRITAIN_ID) -> WorldState:
    var state := WorldState.new()
    _check(state.load_campaign(ScenarioCatalog.path_for(scenario_id)), "scenario loads")
    _check(state.choose_country(observer), "passive observer selects country")
    return state


func _attach(state: WorldState) -> SimulationDiagnostics:
    var probe := SimulationDiagnostics.new()
    state.diagnostics = probe
    probe.begin(state)
    return probe


func _days(state: WorldState, probe: SimulationDiagnostics, count: int) -> void:
    for _index in range(count):
        state.advance_day()
        _check(state.events.pending_id == "", "the tested Britain has no pending events")
        probe.after_day(state)


func _test_britain_planner_and_months() -> void:
    var state: WorldState = _world("england")
    var probe: SimulationDiagnostics = _attach(state)
    var opening: Dictionary = state.monthly_balance("scotland", true, true)
    _check(opening.has("expenses_detail") and opening["expenses_detail"].has("army_upkeep"),
        "optional real-budget expense breakdown includes military upkeep")
    _days(state, probe, 91)
    var data: Dictionary = probe.finish(state)
    _check(data["errors"].is_empty() and data["months"].size() == 4
        and not data["months"][3]["complete"],
        "three complete and one partial calendar month reconcile for both countries")
    var second: Dictionary = data["months"][1]["countries"]["scotland"]
    _check(second["budget_ticks"] == 1 and second["income"].has("tax")
        and second["income"].has("trade") and second["outgo"].has("army_upkeep")
        and second["reconciliation_error"] == 0.0,
        "budget tax, trade, army and closing treasury are itemized and exactly equal")
    _check(data["war_evaluations"].size() == 1 and data["planner_passes"].size() == 2,
        "one Scottish war evaluation and one explicitly skipped English player at day 91")
    var option: Dictionary = data["war_evaluations"][0]
    _check(option["actor"] == "scotland" and option["target"] == "england"
        and option["basic_military_ratio"] > 0.0 and option["threat"] >= 0
        and option["gate"] != "unmeasured", "real candidate exposes ratio, threat and a named gate")
    _check(data["planner_passes"][0]["status"] == "observer"
        and data["planner_passes"][1]["actor"] == "scotland",
        "player role never masquerades as a war refusal")
    _check(data["declaration_attempts"].is_empty() and data["declarations"].is_empty(),
        "one quarter did not make an AI declaration attempt")


func _test_gate_reasons_and_observer_role() -> void:
    var state: WorldState = _world("england")
    var actor: String = "scotland"
    var target: String = "england"
    var key: String = WarDirector.pair_key(actor, target)
    var country: Dictionary = state.countries[actor]
    country["stability"] = 49.0
    _check(state.living_ai.war_option(state, actor, target)["gate"] == "stability",
        "low stability is named, not recorded as a low desire score")
    country["stability"] = 71.0
    country["treasury"] = 74.0
    _check(state.living_ai.war_option(state, actor, target)["gate"] == "treasury",
        "cash gate is distinguished from a declaration rule")
    country["treasury"] = 108.0
    country["exhaustion"] = 36.0
    _check(state.living_ai.war_option(state, actor, target)["gate"] == "exhaustion",
        "exhaustion gate is recorded separately")
    country["exhaustion"] = 0.0
    state.treaties.war_memory[key] = state.elapsed_days
    _check(state.living_ai.war_option(state, actor, target)["gate"] == "war_memory",
        "recent-frontier memory blocks renewed aggression before scoring")
    state.treaties.war_memory.erase(key)
    state.treaties.nonaggression[key] = {"since": 0, "until": 365}
    var blocked: Dictionary = state.living_ai.war_option(state, actor, target)
    _check(blocked["gate"] == "declaration_rule" and blocked["rule"] == "protected",
        "legal pact is not misreported as AI unwillingness")
    var opposite: WorldState = _world("scotland")
    var probe: SimulationDiagnostics = _attach(opposite)
    _days(opposite, probe, 91)
    var sample: Dictionary = probe.finish(opposite)
    _check(sample["errors"].is_empty() and sample["war_evaluations"].size() == 1
        and sample["war_evaluations"][0]["actor"] == "england"
        and sample["planner_passes"][1]["status"] == "observer",
        "changing the passive observer changes which country evaluates war")


func _test_nonbudget_sources_and_actual_declaration() -> void:
    var state: WorldState = _world("england")
    var probe: SimulationDiagnostics = _attach(state)
    _check(state.invest_in_province("england_main"), "player pays for real road")
    _check(state.strategy.send_gift(state, "scotland"), "player pays for diplomatic gift")
    _check(state.strategy.sign_trade(state, "scotland"), "both sides pay real diplomatic trade fee")
    _days(state, probe, 31)
    var first: Dictionary = probe.months[0]["countries"]["england"]
    var partner: Dictionary = probe.months[0]["countries"]["scotland"]
    _check(first["outgo"].has("investment_infrastructure") and first["outgo"].has("diplomatic_gift")
        and first["outgo"].has("diplomatic_trade_fee")
        and partner["outgo"].has("diplomatic_trade_fee")
        and first["reconciliation_error"] == 0.0 and partner["reconciliation_error"] == 0.0,
        "investments and diplomatic payments belong to the real country, not estimated tax")
    _check(state.diplomacy._declare_for(state, "england", "scotland"), "real land declaration is allowed")
    _check(not state.diplomacy._declare_for(state, "england", "scotland"), "second declaration is rejected")
    _check(probe.declaration_attempts.size() == 2 and probe.declarations.size() == 1
        and probe.declaration_attempts[1]["rule"] == "already_at_war",
        "positive attempt, real declaration, and later rule refusal are separate")
    probe.after_day(state)
    _check(probe.errors.is_empty(), "all money writes during declaration were observed")


func _test_unknown_write_is_not_silently_attributed_to_tax() -> void:
    var state: WorldState = _world("scotland")
    var probe: SimulationDiagnostics = _attach(state)
    state.countries["england"]["treasury"] += 1.0  # Deliberately bypass the only instrumented setter.
    state.advance_day()
    probe.after_day(state)
    _check(not probe.errors.is_empty() and probe.errors[0].contains("Unobserved treasury write"),
        "unexpected direct changes fail the audit rather than becoming unexplained income")


func _check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        push_error("SIMULATION DIAGNOSTICS: " + label)
