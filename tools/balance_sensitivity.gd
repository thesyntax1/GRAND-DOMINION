extends SceneTree
## Reproducible sensitivity checks on the existing armies, routes, cities and sea
## graph. Counterfactual formation/terrain edits live only in isolated worlds;
## this does not add scenario content or claim historical soldier estimates.
## godot --headless --path . --script res://tools/balance_sensitivity.gd -- before


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var args: PackedStringArray = OS.get_cmdline_user_args()
    if args.size() != 1 or args[0] not in ["before", "after"]:
        push_error("Usage: -- before|after")
        quit(1)
        return
    var output: Dictionary = {"phase": args[0], "scenarios": {}}
    # Controlled Ottoman/Byzantine comparisons were authored for the original
    # two scenarios, not for the independently tested Britain polity pilot.
    for scenario_id in [ScenarioCatalog.DEFAULT_ID, ScenarioCatalog.MARMARA_ID]:
        var source_based: bool = scenario_id == ScenarioCatalog.MARMARA_ID
        var base: WorldState = _world(scenario_id)
        if base == null:
            quit(1)
            return
        var origin: String = "istanbul_eu_ot" if source_based else "edirne"
        var target: String = "istanbul_byz" if source_based else "constantinople"
        var army_id: String = base.army_at("edirne_ot" if source_based else origin)
        # The historical slice starts one route behind the frontier. Reposition
        # only this forecast fixture onto its own adjacent province.
        base.armies[army_id]["province"] = origin
        var army: Dictionary = base.armies[army_id]
        var starting_terrain: String = str(base.provinces[target]["terrain"])
        var starting_fort: int = int(base.provinces[target]["fort"])
        var initial: Dictionary = base.to_save_data()
        var forecasts: Dictionary = {}
        for condition in [
            "baseline",
            "infantry_only",
            "cavalry_twenty_percent",
            "artillery_twenty_percent",
            "morale_fifty",
            "discipline_eighty_five",
            "discipline_one_fifteen",
            "commander_shock_two",
            "negative_treasury",
            "plains",
            "hills",
            "mountains",
            "fort_one"
        ]:
            if not base.apply_save_data(initial):
                push_error("Could not reset the controlled battle: " + condition)
                quit(1)
                return
            base.provinces[target]["terrain"] = starting_terrain
            base.provinces[target]["fort"] = starting_fort
            army = base.armies[army_id]
            var soldiers: int = int(army["soldiers"])
            match condition:
                "infantry_only":
                    army["composition"] = {"infantry": soldiers, "cavalry": 0, "artillery": 0}
                "cavalry_twenty_percent":
                    var cavalry: int = roundi(float(soldiers) * 0.2)
                    army["composition"] = {"infantry": soldiers - cavalry, "cavalry": cavalry, "artillery": 0}
                "artillery_twenty_percent":
                    var artillery: int = roundi(float(soldiers) * 0.2)
                    army["composition"] = {"infantry": soldiers - artillery, "cavalry": 0, "artillery": artillery}
                "morale_fifty":
                    army["morale"] = 50.0
                "discipline_eighty_five":
                    army["discipline"] = 0.85
                "discipline_one_fifteen":
                    army["discipline"] = 1.15
                "commander_shock_two":
                    army["commander"]["shock"] = 2
                "negative_treasury":
                    base.countries["ottomans"]["treasury"] = -5.0
                "plains", "hills", "mountains":
                    base.provinces[target]["terrain"] = condition
                "fort_one":
                    base.provinces[target]["fort"] = 1
            var forecast: Dictionary = base.battle_forecast(army_id, target)
            forecasts[condition] = {
                "attack": snappedf(float(forecast["attack_power"]), 0.1),
                "defense": snappedf(float(forecast["defense_power"]), 0.1),
                "fortified": snappedf(float(forecast["fortified_power"]), 0.1),
                "supply": snappedf(base.army_supply(army_id), 0.001),
                "wins_field": float(forecast["attack_power"]) > float(forecast["defense_power"])
            }
        var siege_trials: Dictionary = {}
        for condition in ["baseline", "artillery_200", "siege_commander_two", "equipment_one", "galley_blockade"]:
            var outcome: Dictionary = _siege_trial(scenario_id, origin, target, condition)
            if not outcome["started"]:
                push_error("Could not start the controlled siege: %s %s" % [scenario_id, condition])
                quit(1)
                return
            siege_trials[condition] = outcome
        output["scenarios"][scenario_id] = {
            "attacker": "ottomans",
            "defender": "byzantium",
            "origin": origin,
            "target": target,
            "counterfactual_soldiers": int(army["soldiers"]),
            "forecasts": forecasts,
            "siege_trials": siege_trials
        }
    var folder: String = ProjectSettings.globalize_path("res://build/balance")
    if DirAccess.make_dir_recursive_absolute(folder) != OK:
        push_error("Cannot create sensitivity output directory.")
        quit(1)
        return
    var path: String = folder.path_join("%s-sensitivity.json" % args[0])
    var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        push_error("Could not write sensitivity output.")
        quit(1)
        return
    file.store_string(JSON.stringify(output, "  ") + "\n")
    file.close()
    print("SENSITIVITY: PASS: ", path)
    quit(0)


func _world(scenario_id: String) -> WorldState:
    var state := WorldState.new()
    if not state.load_campaign(ScenarioCatalog.path_for(scenario_id)) or not state.choose_country("ottomans"):
        push_error("Cannot load the controlled scenario: " + scenario_id)
        return null
    return state


func _siege_trial(scenario_id: String, origin: String, target: String, condition: String) -> Dictionary:
    var state: WorldState = _world(scenario_id)
    var army_id: String = state.army_at("edirne_ot" if scenario_id == ScenarioCatalog.MARMARA_ID else origin)
    var army: Dictionary = state.armies[army_id]
    army["province"] = origin
    state.provinces[target]["fort"] = 1
    if condition == "artillery_200":
        army["composition"]["artillery"] = 200
        army["composition"]["infantry"] = int(army["composition"]["infantry"]) - 200
    elif condition == "siege_commander_two":
        army["commander"]["siege"] = 2
    if not state.diplomacy.declare_war(state, "byzantium"):
        return {"started": false}
    var fleet_id: String = ""
    if condition == "galley_blockade":
        var port: String = "bursa_ot" if scenario_id == ScenarioCatalog.MARMARA_ID else "bursa"
        if not state.naval.build_ship(state, "ottomans", port, "galleys"):
            return {"started": false}
        fleet_id = state.naval.fleet_for_port(state, port, "ottomans")
        if not state.naval.order_patrol(state, fleet_id):
            return {"started": false}
    if not state.issue_order(army_id, target):
        return {"started": false}
    var travel: int = int(army["days_left"])
    for _step in range(travel):
        state.advance_day()
        _decline_event(state)
    if not state.sieges.sieges.has(target):
        return {"started": false}
    if condition == "equipment_one" and not state.sieges.equip_siege(state, army_id):
        return {"started": false}
    var start_day: int = state.elapsed_days
    var initial_treasury: float = float(state.countries["ottomans"]["treasury"])
    var min_supplies: int = 100
    var blockaded_days: int = 0
    for _step in range(90):
        state.advance_day()
        _decline_event(state)
        if state.naval.blockade(state, target) > 0.0:
            blockaded_days += 1
        if state.sieges.sieges.has(target):
            min_supplies = mini(min_supplies, int(state.sieges.sieges[target]["supplies"]))
        else:
            break
    return {
        "started": true,
        "surrendered": state.provinces[target]["owner"] == "ottomans",
        "days_after_field_victory": state.elapsed_days - start_day,
        "min_supplies": min_supplies,
        "blockaded_days": blockaded_days,
        "treasury_after_field_victory": initial_treasury,
        "treasury_at_end": state.countries["ottomans"]["treasury"],
        "fleet_retained": fleet_id != "" and state.naval.fleets.has(fleet_id)
    }


func _decline_event(state: WorldState) -> void:
    if state.events.pending_id != "":
        state.events.choose(state, "decline")
