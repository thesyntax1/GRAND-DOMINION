extends SceneTree
## Read-only, deterministic simulation audit. No map, feature toggles or player orders.
## godot --headless --path . --script res://tools/balance_audit.gd -- \
##   before western_eurasia_1444 england 10
##   campaign britain_polity_1444 scotland 50
## Writes aggregate evidence to ignored build/balance/. The observer is passive;
## run more than one observer to avoid attributing player inactivity to AI.
## A monthly balance is the game's pre-tick budget, not a list of every expense.

var world: WorldState
var phase: String
var observer: String
var scenario_id: String
var countries: Dictionary = {}
var active_wars: Dictionary = {}
var completed_wars: Array[Dictionary] = []
var declarations: Array[Dictionary] = []
var treaty_events: Array[Dictionary] = []
var sieges_open: Dictionary = {}
var siege_history: Array[Dictionary] = []
var navy_events: Dictionary = {}
var battles: Dictionary = {"captured": 0, "repelled": 0, "siege_started": 0}
var battle_losses: Dictionary = {"attacker": 0, "defender": 0}
var years: Array[Dictionary] = []
var extinct: Dictionary = {}
var old_provinces: Dictionary = {}
var old_markets: Dictionary = {}
var total_days: int = 0
var start_year: int = 0
var start_month: int = 0
var start_day: int = 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var args: PackedStringArray = OS.get_cmdline_user_args()
    if args.size() != 4 or args[0] not in ["before", "after", "campaign"] or not args[3].is_valid_int():
        push_error("Usage: -- before|after|campaign scenario_id passive_observer years")
        quit(1)
        return
    phase = args[0]
    scenario_id = args[1]
    observer = args[2]
    var campaign_years: int = int(args[3])
    if campaign_years < 10 or campaign_years > 50 or scenario_id not in ScenarioCatalog.SCENARIOS:
        push_error("Balance audit requires a registered scenario and 10–50 years.")
        quit(1)
        return
    world = WorldState.new()
    if not world.load_campaign(ScenarioCatalog.path_for(scenario_id)) or not world.choose_country(observer):
        push_error("Could not open the scenario and passive observer.")
        quit(1)
        return
    start_year = world.year
    start_month = world.month
    start_day = world.day
    _initialize_metrics()
    world.war_event.connect(_on_war)
    world.military_event.connect(_on_military)
    world.naval_event.connect(_on_naval)
    world.siege_event.connect(_on_siege)
    world.strategy_event.connect(_on_strategy)
    world.treaty_event.connect(_on_treaty)
    _snapshot_year(0)
    var started_ms: int = Time.get_ticks_msec()
    var mid_save_ok: bool = false
    var late_save_ok: bool = false
    for _day_index in range(campaign_years * 366 + 1):
        if world.year == start_year + campaign_years and world.month == start_month and world.day == start_day:
            break
        var monthly: Dictionary = {}
        if world.day == WorldState._days_in_month(world.year, world.month):
            monthly = _pre_monthly_balances()
        var old_orders: Dictionary = _orders_before_day()
        var old_siege_supply: Dictionary = _siege_supply_before_day()
        world.advance_day()
        if world.events.pending_id != "" and not world.events.choose(world, "decline"):
            push_error("The audit cannot silently skip a pending fictional decision.")
            quit(1)
            return
        _record_orders(old_orders)
        _record_convoys(old_siege_supply)
        _sample_daily_fleets_and_blockades()
        if not monthly.is_empty():
            _sample_month(monthly)
        if world.month == start_month and world.day == start_day and world.year > start_year:
            var anniversary: int = world.year - start_year
            _snapshot_year(anniversary)
            if anniversary == 5:
                mid_save_ok = _check_disk_continuation()
            if anniversary == 25:
                late_save_ok = _check_disk_continuation()
        total_days += 1
    if world.year != start_year + campaign_years or world.month != start_month or world.day != start_day:
        push_error("Audit ended before the exact ten-year anniversary.")
        quit(1)
        return
    var result: Dictionary = {
        "phase": phase,
        "audit_version": 4 if phase == "campaign" else 3,
        "save_version": WorldState.SAVE_VERSION,
        "scenario_id": scenario_id,
        "observer": observer,
        "passive_player": true,
        "fictional_event_choice": "decline",
        "years": campaign_years,
        "days": total_days,
        "start": "%04d-%02d-%02d" % [start_year, start_month, start_day],
        "end": "%04d-%02d-%02d" % [world.year, world.month, world.day],
        "headless_audit_ms": Time.get_ticks_msec() - started_ms,
        "linux_headless_peak_rss_kb": _linux_peak_rss_kb(),
        "disk_reload_and_60_day_continuation": mid_save_ok,
        "year_25_disk_reload_and_60_day_continuation": late_save_ok if campaign_years >= 25 else null,
        "summary": _summarize(),
        "countries": countries,
        "annual": years,
        "wars": completed_wars + _unfinished_wars(),
        "treaty_events": treaty_events,
        "sieges": siege_history,
        "naval_events": navy_events,
        "battles": battles,
        "battle_losses": battle_losses,
        "extinctions": extinct
    }
    if not mid_save_ok or (campaign_years >= 25 and not late_save_ok):
        push_error("Disk save/reload diverged at the five- or twenty-five-year checkpoint.")
        quit(1)
        return
    var folder: String = ProjectSettings.globalize_path("res://build/balance")
    if DirAccess.make_dir_recursive_absolute(folder) != OK:
        push_error("Cannot create the ignored audit output directory.")
        quit(1)
        return
    # Keep the old before/after filenames byte-for-byte compatible with the
    # archived Living World evidence. A distinct phase AND horizon-specific
    # name prevent the 50-year campaign probe from replacing its 10-year run.
    var output_name: String = "%s-%s-%s.json" % [phase, scenario_id, observer]
    if phase == "campaign":
        output_name = "campaign-%s-%s-%dy.json" % [scenario_id, observer, campaign_years]
    var file := FileAccess.open(folder.path_join(output_name), FileAccess.WRITE)
    if file == null:
        push_error("Cannot write the audit output.")
        quit(1)
        return
    file.store_string(JSON.stringify(result, "  ") + "\n")
    file.close()
    print("BALANCE AUDIT: PASS: ", result["summary"])
    print("AUDIT FILE: ", folder.path_join(output_name))
    quit(0)


func _initialize_metrics() -> void:
    for id in world.country_order:
        var country: Dictionary = world.countries[id]
        countries[id] = {
            "name": country["short_name"],
            "initial_treasury": country["treasury"],
            "treasury": country["treasury"],
            "min_treasury": country["treasury"],
            "max_treasury": country["treasury"],
            "months": 0,
            "alive_months": 0,
            "negative_months": 0,
            "at_war_months": 0,
            "tax_sum": 0.0,
            "trade_sum": 0.0,
            "expenses_sum": 0.0,
            "army_upkeep_sum": 0.0,
            "naval_upkeep_sum": 0.0,
            "fort_upkeep_sum": 0.0,
            "port_upkeep_sum": 0.0,
            "net_sum": 0.0,
            "war_net_sum": 0.0,
            "peace_net_sum": 0.0,
            "non_budget_change_sum": 0.0,
            "investment_spend": 0.0,
            "army_months_low_supply": 0,
            "army_months_below_full_supply": 0,
            "infantry_months": 0,
            "cavalry_months": 0,
            "artillery_months": 0,
            "forts_built": 0,
            "infrastructure_built": 0,
            "markets_built": 0,
            "supply_convoys": 0,
            "revolts": 0,
            "attack_orders": 0,
            "maneuvers": 0,
            "fleet_days_at_sea": 0,
            "blockaded_port_days": 0,
            "galley_stock": 0,
            "transport_stock": 0,
            "provinces": world.get_country_provinces(id).size(),
            "stability": country["stability"],
            "tax_rate": country["tax_rate"]
        }
    for id in world.province_order:
        var province: Dictionary = world.provinces[id]
        old_provinces[id] = {
            "owner": province["owner"], "fort": province["fort"], "infrastructure": province["infrastructure"]
        }
    for id in world.cities.cities:
        old_markets[id] = world.cities.cities[id]["market"]


func _pre_monthly_balances() -> Dictionary:
    var snapshot: Dictionary = {}
    for id in world.country_order:
        var balance: Dictionary = world.monthly_balance(id)
        var upkeep: float = 0.0
        for army in world.armies.values():
            if army["owner"] == id:
                upkeep += float(army["soldiers"]) / 1000.0 * WorldState.ARMY_UPKEEP_PER_THOUSAND
        var forts: float = 0.0
        var ports: float = 0.0
        for province in world.get_country_provinces(id):
            forts += float(province["fort"]) * 0.5
            ports += float(province["port"]) * 0.2
        var fighting: bool = false
        for war in world.diplomacy.wars.values():
            if id in [war["attacker"], war["defender"]]:
                fighting = true
                break
        snapshot[id] = {
            "tax": balance["tax"],
            "trade": balance["trade"],
            "expenses": balance["expenses"],
            "net": balance["net"],
            "treasury_before": world.countries[id]["treasury"],
            "fighting": fighting,
            "army_upkeep": upkeep,
            "naval_upkeep": world.naval.monthly_upkeep(id),
            "fort_upkeep": forts,
            "port_upkeep": ports
        }
    return snapshot


func _sample_month(snapshot: Dictionary) -> void:
    for id in world.country_order:
        var totals: Dictionary = countries[id]
        var observed: Dictionary = snapshot[id]
        var country: Dictionary = world.countries[id]
        totals["months"] = int(totals["months"]) + 1
        for key in ["tax", "trade", "expenses", "net", "army_upkeep", "naval_upkeep", "fort_upkeep", "port_upkeep"]:
            totals[key + "_sum"] = snappedf(float(totals[key + "_sum"]) + float(observed[key]), 0.01)
        if observed["fighting"]:
            totals["at_war_months"] = int(totals["at_war_months"]) + 1
            totals["war_net_sum"] = snappedf(float(totals["war_net_sum"]) + float(observed["net"]), 0.01)
        else:
            totals["peace_net_sum"] = snappedf(float(totals["peace_net_sum"]) + float(observed["net"]), 0.01)
        # Positive residual is an outlay beyond the recurring budget (including
        # purchases, treaty fees or shocks); negative residual is a windfall.
        var residual: float = float(observed["treasury_before"]) + float(observed["net"]) - float(country["treasury"])
        totals["non_budget_change_sum"] = snappedf(float(totals["non_budget_change_sum"]) + residual, 0.1)
        totals["treasury"] = country["treasury"]
        totals["stability"] = country["stability"]
        totals["tax_rate"] = country["tax_rate"]
        totals["min_treasury"] = minf(float(totals["min_treasury"]), float(country["treasury"]))
        totals["max_treasury"] = maxf(float(totals["max_treasury"]), float(country["treasury"]))
        totals["provinces"] = world.get_country_provinces(id).size()
        if world.active_capital(id) != "":
            totals["alive_months"] = int(totals["alive_months"]) + 1
            if float(country["treasury"]) < 0.0:
                totals["negative_months"] = int(totals["negative_months"]) + 1
    _count_investments()
    for id in world.armies:
        var army: Dictionary = world.armies[id]
        var totals: Dictionary = countries[army["owner"]]
        var supply: float = world.army_supply(str(id))
        if supply < 0.65:
            totals["army_months_low_supply"] += 1
        if supply < 0.999:
            totals["army_months_below_full_supply"] += 1
        for kind in MilitaryDirector.TYPES:
            totals[kind + "_months"] += int(army["composition"][kind])
    # The ship stock fields represent the current month, not a cumulative total.
    for id in world.country_order:
        var totals: Dictionary = countries[id]
        totals["galley_stock"] = 0
        totals["transport_stock"] = 0
    for fleet in world.naval.fleets.values():
        var totals: Dictionary = countries[fleet["owner"]]
        totals["galley_stock"] = int(totals["galley_stock"]) + int(fleet["ships"]["galleys"])
        totals["transport_stock"] = int(totals["transport_stock"]) + int(fleet["ships"]["transports"])


func _count_investments() -> void:
    for id in world.province_order:
        var province: Dictionary = world.provinces[id]
        var previous: Dictionary = old_provinces[id]
        if previous["owner"] == province["owner"]:
            for kind in ["fort", "infrastructure"]:
                var gained: int = maxi(0, int(province[kind]) - int(previous[kind]))
                var totals: Dictionary = countries[province["owner"]]
                totals["forts_built" if kind == "fort" else "infrastructure_built"] += gained
                for level in range(int(previous[kind]), int(province[kind])):
                    totals["investment_spend"] += 45 + 25 * level if kind == "fort" else 24 + 14 * level
        previous["owner"] = province["owner"]
        previous["fort"] = province["fort"]
        previous["infrastructure"] = province["infrastructure"]
    for id in world.cities.cities:
        var city: Dictionary = world.cities.cities[id]
        var totals: Dictionary = countries[world.provinces[city["province"]]["owner"]]
        var increase: int = maxi(0, int(city["market"]) - int(old_markets[id]))
        totals["markets_built"] += increase
        for level in range(int(old_markets[id]), int(city["market"])):
            totals["investment_spend"] += 30 + 20 * level
        old_markets[id] = city["market"]


func _orders_before_day() -> Dictionary:
    var pending: Dictionary = {}
    for id in world.armies:
        pending[id] = str(world.armies[id]["destination"])
    return pending


func _record_orders(previous: Dictionary) -> void:
    for id in world.armies:
        var army: Dictionary = world.armies[id]
        if army["owner"] == observer or army["destination"] == "" or previous.get(id, "") != "":
            continue
        var totals: Dictionary = countries[army["owner"]]
        if world.provinces[army["destination"]]["owner"] == army["owner"]:
            totals["maneuvers"] = int(totals["maneuvers"]) + 1
        else:
            totals["attack_orders"] = int(totals["attack_orders"]) + 1


func _siege_supply_before_day() -> Dictionary:
    var snapshot: Dictionary = {}
    for target in world.sieges.sieges:
        snapshot[target] = int(world.sieges.sieges[target]["supplies"])
    return snapshot


func _record_convoys(before: Dictionary) -> void:
    for target in world.sieges.sieges:
        var siege: Dictionary = world.sieges.sieges[target]
        if before.has(target) and int(siege["supplies"]) > int(before[target]):
            countries[siege["attacker"]]["supply_convoys"] += 1


func _sample_daily_fleets_and_blockades() -> void:
    for fleet in world.naval.fleets.values():
        if fleet["berth"] == "":
            countries[fleet["owner"]]["fleet_days_at_sea"] += 1
    for port_id in world.naval.ports:
        if world.naval.blockade(world, port_id) > 0.0:
            var owner: String = str(world.provinces[port_id]["owner"])
            countries[owner]["blockaded_port_days"] += 1


func _on_war(report: Dictionary) -> void:
    var a: String = str(report["attacker"])
    var b: String = str(report["defender"])
    var key: String = WarDirector.pair_key(a, b)
    if report["type"] == "declared":
        var record: Dictionary = {
            "attacker": a,
            "defender": b,
            "day": world.elapsed_days,
            "cause": report.get("cause", "offensive"),
            "attacker_treasury": world.countries[a]["treasury"],
            "defender_treasury": world.countries[b]["treasury"],
            "attacker_land": world.get_country_provinces(a).size(),
            "defender_land": world.get_country_provinces(b).size(),
            "captures_by_attacker": 0,
            "captures_by_defender": 0,
            "field_battles": 0,
            "sieges_started": 0,
            "attacker_losses": 0,
            "defender_losses": 0
        }
        active_wars[key] = record
        declarations.append(
            {"day": world.elapsed_days, "attacker": a, "defender": b, "cause": report.get("cause", "offensive")}
        )
        return
    if not active_wars.has(key):
        return
    var ended: Dictionary = active_wars[key]
    ended["end_day"] = world.elapsed_days
    ended["duration_days"] = world.elapsed_days - int(ended["day"])
    ended["end_reason"] = report["type"]
    ended["score"] = report["score"]
    ended["attacker_land_end"] = world.get_country_provinces(a).size()
    ended["defender_land_end"] = world.get_country_provinces(b).size()
    completed_wars.append(ended.duplicate(true))
    active_wars.erase(key)


func _on_military(report: Dictionary) -> void:
    var result: String = str(report.get("outcome", ""))
    if result not in battles:
        return
    battles[result] = int(battles[result]) + 1
    battle_losses["attacker"] += int(report["attacker_losses"])
    battle_losses["defender"] += int(report["defender_losses"])
    var aggressor: String = str(report["attacker_country"])
    var defender: String = str(report["former_owner"])
    var key: String = WarDirector.pair_key(aggressor, defender)
    if active_wars.has(key):
        var record: Dictionary = active_wars[key]
        if result == "siege_started":
            record["sieges_started"] = int(record["sieges_started"]) + 1
        else:
            record["field_battles"] = int(record["field_battles"]) + 1
        if aggressor == record["attacker"]:
            record["attacker_losses"] += int(report["attacker_losses"])
            record["defender_losses"] += int(report["defender_losses"])
            if result == "captured":
                record["captures_by_attacker"] += 1
        else:
            record["defender_losses"] += int(report["attacker_losses"])
            record["attacker_losses"] += int(report["defender_losses"])
            if result == "captured":
                record["captures_by_defender"] += 1
    if result == "captured" and world.active_capital(defender) == "" and not extinct.has(defender):
        extinct[defender] = world.elapsed_days


func _on_siege(report: Dictionary) -> void:
    var target: String = str(report["target"])
    var kind: String = str(report["type"])
    if kind == "started":
        sieges_open[target] = {
            "target": target, "start_day": world.elapsed_days, "attacker": world.armies[report["army"]]["owner"]
        }
    elif kind == "progress":
        if sieges_open.has(target):
            sieges_open[target]["highest_progress"] = report["progress"]
    elif sieges_open.has(target):
        var result: Dictionary = sieges_open[target]
        result["end_day"] = world.elapsed_days
        result["duration_days"] = world.elapsed_days - int(result["start_day"])
        result["outcome"] = kind
        siege_history.append(result.duplicate(true))
        sieges_open.erase(target)


func _on_naval(report: Dictionary) -> void:
    var kind: String = str(report["type"])
    navy_events[kind] = int(navy_events.get(kind, 0)) + 1


func _on_strategy(report: Dictionary) -> void:
    if report.get("type", "") == "revolt":
        countries[report["owner"]]["revolts"] += 1


func _on_treaty(report: Dictionary) -> void:
    treaty_events.append(report.duplicate(true))


func _snapshot_year(anniversary: int) -> void:
    var alive: int = 0
    var insolvent: int = 0
    var active: int = 0
    var ships: int = 0
    var treasury_by_country: Dictionary = {}
    var treasuries: Array[float] = []
    for id in world.country_order:
        var country: Dictionary = world.countries[id]
        var treasury: float = float(country["treasury"])
        treasury_by_country[id] = {
            "treasury": treasury,
            "stability": country["stability"],
            "exhaustion": country["exhaustion"],
            "land": world.get_country_provinces(id).size(),
            "tax_rate": country["tax_rate"],
            "budget_net": world.monthly_balance(id)["net"],
            "army_soldiers": 0,
            "galley_ships": 0,
            "transport_ships": 0,
            "overlord": world.treaties.overlord_of(id),
            "allies": 0,
            "coalition_memberships": 0
        }
        if world.active_capital(id) == "":
            continue
        alive += 1
        treasuries.append(treasury)
        if treasury < 0.0:
            insolvent += 1
    for war in world.diplomacy.wars.values():
        active += 1
    for army in world.armies.values():
        treasury_by_country[army["owner"]]["army_soldiers"] += int(army["soldiers"])
    for fleet in world.naval.fleets.values():
        var galleys: int = int(fleet["ships"]["galleys"])
        var transports: int = int(fleet["ships"]["transports"])
        ships += galleys + transports
        treasury_by_country[fleet["owner"]]["galley_ships"] += galleys
        treasury_by_country[fleet["owner"]]["transport_ships"] += transports
    for key in world.treaties.alliances:
        var pair: PackedStringArray = str(key).split("|")
        treasury_by_country[pair[0]]["allies"] += 1
        treasury_by_country[pair[1]]["allies"] += 1
    var coalition_members: int = 0
    for members in world.treaties.coalitions.values():
        coalition_members += members.size()
        for member in members:
            treasury_by_country[member]["coalition_memberships"] += 1
    treasuries.sort()
    # Archived v3 before/after snapshots used the upper middle for even-sized
    # sets (two surviving countries yielded the larger treasury). Preserve
    # those files, but use the mathematical median for the new v4 campaign
    # baseline; all per-country amounts remain independently available.
    var median: float = 0.0 if treasuries.is_empty() else treasuries[treasuries.size() / 2]
    if phase == "campaign" and treasuries.size() > 0 and treasuries.size() % 2 == 0:
        var middle: int = treasuries.size() / 2
        median = (treasuries[middle - 1] + treasuries[middle]) * 0.5
    years.append(
        {
            "year": anniversary,
            "date": "%04d-%02d-%02d" % [world.year, world.month, world.day],
            "alive": alive,
            "insolvent": insolvent,
            "active_wars": active,
            "ships": ships,
            "median_treasury": snappedf(median, 0.1),
            "trade_pacts": world.strategy.trade_pacts.size(),
            "alliances": world.treaties.alliances.size(),
            "nonaggression": world.treaties.nonaggression.size(),
            "vassals": world.treaties.vassals.size(),
            "coalition_groups": world.treaties.coalitions.size(),
            "coalition_members": coalition_members,
            "countries": treasury_by_country,
            "declared_total": declarations.size(),
            "ended_total": completed_wars.size()
        }
    )


func _check_disk_continuation() -> bool:
    var save_path: String = "user://tests/balance_%s_%s.json" % [scenario_id, observer]
    var saved: bool = SaveManager.save_campaign(world, save_path)
    var restored: WorldState = SaveManager.load_campaign(save_path) if saved else null
    var equal: bool = restored != null and world.to_save_data() == restored.to_save_data()
    if equal:
        var mirror := WorldState.new()
        equal = (
            mirror.load_campaign(ScenarioCatalog.path_for(scenario_id)) and mirror.apply_save_data(world.to_save_data())
        )
        if equal:
            mirror.advance_days(60)
            restored.advance_days(60)
            equal = mirror.to_save_data() == restored.to_save_data()
    DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path.get_basename() + ".backup.json"))
    return equal


func _unfinished_wars() -> Array[Dictionary]:
    var unresolved: Array[Dictionary] = []
    for record in active_wars.values():
        var copy: Dictionary = record.duplicate(true)
        copy["end_day"] = -1
        copy["duration_days"] = world.elapsed_days - int(copy["day"])
        copy["end_reason"] = "active_at_horizon"
        copy["score"] = world.diplomacy.war_score_for(str(copy["attacker"]), str(copy["defender"]))
        unresolved.append(copy)
    return unresolved


func _linux_peak_rss_kb() -> int:
    var status := FileAccess.open("/proc/self/status", FileAccess.READ)
    if status == null:
        return -1
    while not status.eof_reached():
        var line: String = status.get_line()
        if line.begins_with("VmHWM:"):
            return int(line.replace("VmHWM:", "").replace("kB", "").strip_edges())
    return -1


func _summarize() -> Dictionary:
    var result: Dictionary = {
        "declared": declarations.size(),
        "resolved": completed_wars.size(),
        "active_at_horizon": active_wars.size(),
        "total_war_days": 0,
        "attacker_wins": 0,
        "attacker_losses": 0,
        "draws": 0,
        "no_capture_peaces": 0,
        "over_180d_without_capture": 0,
        "repeat_pairs": 0,
        "sieges_started": siege_history.size() + sieges_open.size(),
        "sieges_surrendered": 0,
        "sieges_starved": 0,
        "mean_surrender_days": 0.0,
        "extinct": extinct.size(),
        "negative_alive_country_months": 0,
        "blockaded_port_days": 0,
        "fleet_days_at_sea": 0,
        "offensive_declarations": 0,
        "defensive_declarations": 0,
        "treaty_signed": {},
        "treaty_expired": {},
        "treaty_broken": {},
        "treaty_upgraded": {},
        "defensive_joins": 0,
        "defensive_aid_ducats": 0.0,
        "unfulfilled_guarantees": 0,
        "peaceful_independence": 0,
        "armed_independence": 0
    }
    for declaration in declarations:
        var cause: String = str(declaration.get("cause", "offensive"))
        if cause in ["offensive", "independence"]:
            result["offensive_declarations"] += 1
        else:
            result["defensive_declarations"] += 1
    for event in treaty_events:
        var kind: String = str(event["kind"])
        match str(event["type"]):
            "signed":
                result["treaty_signed"][kind] = int(result["treaty_signed"].get(kind, 0)) + 1
            "expired":
                result["treaty_expired"][kind] = int(result["treaty_expired"].get(kind, 0)) + 1
            "upgraded":
                result["treaty_upgraded"][kind] = int(result["treaty_upgraded"].get(kind, 0)) + 1
            "broken", "release", "independence", "leave_coalition":
                result["treaty_broken"][kind] = int(result["treaty_broken"].get(kind, 0)) + 1
                if event["type"] == "independence":
                    var field: String = (
                        "peaceful_independence" if event.get("peaceful", false) else "armed_independence"
                    )
                    result[field] += 1
            "joined":
                result["defensive_joins"] += 1
            "aid":
                result["defensive_aid_ducats"] = snappedf(
                    float(result["defensive_aid_ducats"]) + float(event["amount"]), 0.1
                )
            "unfulfilled":
                result["unfulfilled_guarantees"] += 1
    var pairs: Dictionary = {}
    for record in completed_wars + _unfinished_wars():
        var key: String = WarDirector.pair_key(str(record["attacker"]), str(record["defender"]))
        pairs[key] = int(pairs.get(key, 0)) + 1
        result["total_war_days"] += int(record["duration_days"])
        var captures: int = int(record["captures_by_attacker"]) + int(record["captures_by_defender"])
        if captures == 0 and int(record["duration_days"]) >= 180:
            result["over_180d_without_capture"] += 1
        if record["end_reason"] == "active_at_horizon":
            continue
        if captures == 0:
            result["no_capture_peaces"] += 1
        if int(record["score"]) > 0:
            result["attacker_wins"] += 1
        elif int(record["score"]) < 0:
            result["attacker_losses"] += 1
        else:
            result["draws"] += 1
    for n in pairs.values():
        if int(n) > 1:
            result["repeat_pairs"] += 1
    var siege_days: int = 0
    for siege in siege_history:
        if siege["outcome"] == "surrender":
            result["sieges_surrendered"] += 1
            siege_days += int(siege["duration_days"])
        elif siege["outcome"] == "starved":
            result["sieges_starved"] += 1
    if int(result["sieges_surrendered"]) > 0:
        result["mean_surrender_days"] = snappedf(float(siege_days) / int(result["sieges_surrendered"]), 0.1)
    for country in countries.values():
        result["negative_alive_country_months"] += int(country["negative_months"])
        result["blockaded_port_days"] += int(country["blockaded_port_days"])
        result["fleet_days_at_sea"] += int(country["fleet_days_at_sea"])
    return result
