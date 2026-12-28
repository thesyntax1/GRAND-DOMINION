extends SceneTree
## Paired passive diagnostic, never a gameplay default. Exact same date loop and
## fictional-event refusal as balance_audit.gd; no player commands or RNG.
## godot --headless --path . --script res://tools/simulation_diagnostics.gd -- \
##   britain_polity_1444 england 50 baseline measured
##   britain_polity_1444 england 50 2.0 measured
##   britain_polity_1444 england 50 baseline unmeasured


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var args: PackedStringArray = OS.get_cmdline_user_args()
    if (args.size() != 5 or args[0] not in ScenarioCatalog.SCENARIOS
            or args[2] not in ["10", "50"] or args[4] not in ["measured", "unmeasured"]):
        push_error("Usage: -- scenario_id passive_observer 10|50 baseline|threshold measured|unmeasured")
        quit(1)
        return
    var threshold: float = LivingAIDirector.WAR_THRESHOLD
    var experiment: String = args[3]
    if experiment != "baseline":
        if not experiment.is_valid_float():
            push_error("Threshold must be baseline or a numeric single-variable override.")
            quit(1)
            return
        threshold = float(experiment)
        if threshold <= -100.0 or threshold > 20.0:
            push_error("Threshold outside the supported diagnostic range.")
            quit(1)
            return
    var state := WorldState.new()
    if not state.load_campaign(ScenarioCatalog.path_for(args[0])) or not state.choose_country(args[1]):
        push_error("Scenario or passive observer could not be selected.")
        quit(1)
        return
    var origin: String = "%04d-%02d-%02d" % [state.year, state.month, state.day]
    var first_year: int = state.year
    var first_month: int = state.month
    var first_day: int = state.day
    var starting_digest: String = JSON.stringify(state.to_save_data()).sha256_text()
    state.living_ai.war_threshold = threshold
    var probe: SimulationDiagnostics = null
    if args[4] == "measured":
        probe = SimulationDiagnostics.new()
        state.diagnostics = probe
        probe.begin(state)
    var days: int = 0
    var horizon: int = int(args[2])
    for _index in range(horizon * 366 + 1):
        if state.year == first_year + horizon and state.month == first_month and state.day == first_day:
            break
        state.advance_day()
        if state.events.pending_id != "" and not state.events.choose(state, "decline"):
            push_error("The passive observer must not skip fictional event decisions.")
            quit(1)
            return
        if probe != null:
            probe.after_day(state)
        days += 1
    if state.year != first_year + horizon or state.month != first_month or state.day != first_day:
        push_error("The diagnostic did not reach its exact anniversary.")
        quit(1)
        return
    var measured: Dictionary = probe.finish(state) if probe != null else {}
    if probe != null and not probe.errors.is_empty():
        push_error("Unreconciled ledger or unobserved write: %s" % str(probe.errors.slice(0, 5)))
        quit(1)
        return
    var final_state: Dictionary = {}
    for id in state.country_order:
        final_state[id] = {
            "treasury": WorldState._save_decimal(float(state.countries[id]["treasury"])),
            "land": state.get_country_provinces(id).size()
        }
    var result: Dictionary = {
        "schema_version": 1, "scenario_id": args[0], "observer": args[1],
        "passive_player": true, "fictional_event_choice": "decline", "random_seed": null,
        "rng_note": "No random draw in core simulation; observer assignment changes AI participation.",
        "years": horizon, "days": days, "start": origin,
        "end": "%04d-%02d-%02d" % [state.year, state.month, state.day],
        "single_variable": "LivingAIDirector.war_threshold", "baseline_threshold": LivingAIDirector.WAR_THRESHOLD,
        "threshold": threshold, "instrumented": probe != null,
        "starting_save_sha256": starting_digest,
        "final_save_sha256": JSON.stringify(state.to_save_data()).sha256_text(),
        "final_countries": final_state,
        "diagnostics": measured
    }
    var folder: String = ProjectSettings.globalize_path("res://build/diagnostics")
    if DirAccess.make_dir_recursive_absolute(folder) != OK:
        push_error("Cannot create ignored diagnostic output directory.")
        quit(1)
        return
    var label: String = experiment.replace(".", "p").replace("-", "m")
    var name: String = "diagnostics-%s-%s-%sy-%s-%s.json" % [args[0], args[1], args[2], label, args[4]]
    var file := FileAccess.open(folder.path_join(name), FileAccess.WRITE)
    if file == null:
        push_error("Cannot write the diagnostic output.")
        quit(1)
        return
    file.store_string(JSON.stringify(result) + "\n")
    file.close()
    print("SIMULATION DIAGNOSTICS: PASS: %s, months %d, evaluations %d, declarations %d" % [
        name, measured.get("months", []).size(), measured.get("war_evaluations", []).size(),
        measured.get("declarations", []).size()
    ])
    quit(0)
