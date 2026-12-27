extends SceneTree
## Run with: godot --headless --path . --script res://tests/test_war_ai.gd

const TEST_SAVE := "user://tests/grand_dominion_war.json"
const GAME_SCREEN_SCENE = preload("res://scenes/world_map/game_screen.tscn")
var failures: int = 0


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    _test_declaration_and_elimination()
    _test_weekly_ai_and_peace()
    _test_pathfinding_and_recruitment()
    _test_positive_peace()
    _test_multiwar_elimination()
    _test_war_consistency()
    _test_save_validation_and_migration()
    await _test_diplomacy_screen()
    DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE.get_basename() + ".backup.json"))
    print("GRAND DOMINION WAR/AI TESTS: ", "PASS" if failures == 0 else "%d FAILED" % failures)
    quit(0 if failures == 0 else 1)


func _new_world(country_id: String) -> WorldState:
    var state := WorldState.new()
    _check(state.load_campaign(), "scenario loads for war tests")
    _check(state.choose_country(country_id), "country selection: " + country_id)
    return state


func _test_declaration_and_elimination() -> void:
    var state: WorldState = _new_world("ottomans")
    var id: String = state.army_at("edirne")
    _check(not state.order_preview(id, "constantinople")["allowed"], "attack blocked before declaration")
    _check(not state.issue_order(id, "constantinople"), "no combat order can bypass war gate")
    _check(not state.diplomacy.war_preview(state, "england")["allowed"], "distant state cannot be declared on")
    _check(not state.diplomacy.declare_war(state, "ottomans"), "cannot declare on oneself")
    _check(state.diplomacy.declare_war(state, "byzantium"), "border war declared")
    _check(not state.diplomacy.declare_war(state, "byzantium"), "duplicate war rejected")
    _check(state.diplomacy.is_at_war("byzantium", "ottomans"), "war is symmetric")
    _check(state.diplomacy.war_score_for("ottomans", "byzantium") == 0, "war starts with zero score")
    _check(state.order_preview(id, "constantinople")["allowed"], "war permits attack")
    _check(state.issue_order(id, "constantinople"), "attack begins in declared war")
    state.advance_days(5)
    _check(state.provinces["constantinople"]["owner"] == "ottomans", "battle changes ownership")
    _check(not state.diplomacy.is_at_war("ottomans", "byzantium"), "last province ends the war")
    _check(state.diplomacy.wars.is_empty(), "eliminated enemy leaves no open war")
    _check(state.diplomacy.truces.is_empty(), "eliminated country has no pointless truce")
    _check(float(state.monthly_balance("byzantium")["expenses"]) == 0.0, "eliminated country has no phantom expenses")
    _check(not state.diplomacy.declare_war(state, "byzantium"), "eliminated state cannot be attacked again")
    _check(state.diplomacy.war_preview(state, "hungary")["allowed"], "other neighboring states remain available")

    var idle: WorldState = _new_world("england")
    idle.advance_days(7)
    _check(idle.armies[idle.army_at("lothian")]["destination"] == "", "no AI orders in peacetime")
    _check(idle.provinces["york"]["owner"] == "england", "no undeclared AI attack")


func _test_weekly_ai_and_peace() -> void:
    var state: WorldState = _new_world("england")
    var scottish: String = state.army_at("lothian")
    _check(state.diplomacy.declare_war(state, "scotland"), "England starts border conflict")
    state.advance_days(6)
    _check(state.armies[scottish]["destination"] == "", "AI does not recalculate every day")
    _check(state.provinces["york"]["owner"] == "england", "front stays put before first weekly decision")
    state.advance_day()
    _check(state.armies[scottish]["destination"] == "york", "Scotland makes a concrete weekly attack")
    _check(state.armies[scottish]["days_left"] > 0, "AI attack takes travel time")
    _check(SaveManager.save_campaign(state, TEST_SAVE), "active war and AI march can be saved")
    var resumed: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(resumed != null and resumed.diplomacy.is_at_war("england", "scotland"), "active war restores")
    if resumed == null:
        return
    var remaining: int = int(state.armies[scottish]["days_left"])
    state.advance_days(remaining)
    resumed.advance_days(remaining)
    _check(state.to_save_data() == resumed.to_save_data(), "AI battle matches after reload")
    _check(state.provinces["york"]["owner"] == "scotland", "AI actually conquers a player province")
    _check(state.last_military_report["attacker_country"] == "scotland", "report identifies attacking AI")
    _check(state.diplomacy.war_score_for("england", "scotland") < 0, "AI conquest changes war score")
    _check(SaveManager.save_campaign(state, TEST_SAVE), "nonzero active war score can be saved")
    var scored: WorldState = SaveManager.load_campaign(TEST_SAVE)
    _check(
        scored != null and scored.to_save_data() == state.to_save_data(), "war score and changed border survive reload"
    )
    _check(not state.diplomacy.peace_preview(state, "scotland")["allowed"], "peace cannot be offered immediately")

    state.advance_days(WarDirector.MIN_PEACE_DAYS - state.elapsed_days)
    var peace: Dictionary = state.diplomacy.peace_preview(state, "scotland")
    _check(peace["allowed"] and peace["tribute"] == 20.0, "losing side sees transparent surrender terms")
    var before_treasury: float = float(state.player_country()["treasury"])
    var before_stability: float = float(state.player_country()["stability"])
    var hostile_ordered: bool = false
    for army in state.armies.values():
        if army["owner"] == "scotland" and army["destination"] != "":
            hostile_ordered = true
    _check(hostile_ordered, "AI continues the campaign while war lasts")
    _check(state.diplomacy.offer_peace(state, "scotland"), "player can end a lost war")
    _check(not state.diplomacy.is_at_war("england", "scotland"), "peace ends hostilities")
    _check(state.provinces["york"]["owner"] == "scotland", "peace retains conquered territory")
    _check(float(state.player_country()["treasury"]) == before_treasury - 20.0, "surrender charges treasury")
    _check(float(state.player_country()["stability"]) == before_stability - 5.0, "surrender costs stability")
    var key: String = WarDirector.pair_key("england", "scotland")
    _check(state.diplomacy.truces[key] == state.elapsed_days + WarDirector.TRUCE_DAYS, "peace creates a dated truce")
    _check(not state.diplomacy.declare_war(state, "scotland"), "truce blocks instant redeclaration")
    _check(not state.order_preview(state.army_at("london"), "york")["allowed"], "truce blocks attacks")
    for army in state.armies.values():
        if army["owner"] == "scotland":
            _check(army["destination"] == "" and army["days_left"] == 0, "peace cancels enemy attack in transit")
    _check(SaveManager.save_campaign(state, TEST_SAVE), "peace and truce save")
    resumed = SaveManager.load_campaign(TEST_SAVE)
    _check(resumed != null and resumed.to_save_data() == state.to_save_data(), "peace, score and truce survive reload")
    state.advance_days(WarDirector.TRUCE_DAYS)
    _check(state.diplomacy.war_preview(state, "scotland")["allowed"], "redeclaration possible after truce expires")
    _check(state.provinces["wessex"]["owner"] == "england", "AI does not attack during truce")

    var poor: WorldState = _new_world("england")
    _check(poor.diplomacy.declare_war(poor, "scotland"), "poor defender can start a war")
    poor.advance_days(WarDirector.MIN_PEACE_DAYS)
    _check(poor.diplomacy.war_score_for("england", "scotland") < 0, "test surrender follows an AI conquest")
    poor.player_country()["treasury"] = 5.0
    poor.player_country()["stability"] = 2.0
    var preview: Dictionary = poor.diplomacy.peace_preview(poor, "scotland")
    _check(preview["tribute"] == 5.0 and preview["stability_cost"] == 2.0, "peace displays actual capped costs")
    var results: Array[Dictionary] = []
    poor.war_event.connect(func(event: Dictionary) -> void: results.append(event))
    _check(poor.diplomacy.offer_peace(poor, "scotland"), "player can surrender with low funds")
    _check(
        float(poor.player_country()["treasury"]) == 0.0 and float(poor.player_country()["stability"]) == 0.0,
        "surrender never makes funds or stability more negative"
    )
    _check(results[0]["tribute"] == 5.0 and results[0]["stability_cost"] == 2.0, "event reports actual losses")
    var no_stability: WorldState = _new_world("england")
    _check(no_stability.diplomacy.declare_war(no_stability, "scotland"), "zero-stability surrender needs a war")
    no_stability.advance_days(WarDirector.MIN_PEACE_DAYS)
    no_stability.player_country()["treasury"] = 5.0
    no_stability.player_country()["stability"] = 0.0
    _check(no_stability.diplomacy.offer_peace(no_stability, "scotland"), "zero-stability peace is permitted")
    _check(float(no_stability.player_country()["treasury"]) == 0.0, "tribute still paid when stability is zero")


func _test_pathfinding_and_recruitment() -> void:
    var state: WorldState = _new_world("ottomans")
    _check(state.diplomacy.declare_war(state, "mamluks"), "distant capitals can still share a border")
    var mamluk_army: String = state.army_at("cairo")
    state.advance_days(7)
    _check(state.armies[mamluk_army]["province"] == "cairo", "AI does not teleport to the front")
    _check(state.armies[mamluk_army]["destination"] == "damascus", "AI takes first friendly route toward the front")
    state.advance_days(int(state.armies[mamluk_army]["days_left"]))
    _check(state.armies[mamluk_army]["province"] == "damascus", "first internal march completes")
    state.advance_day()  # The next weekly decision is day 14.
    _check(state.armies[mamluk_army]["destination"] == "aleppo", "AI continues its owned-province route")
    state.advance_days(int(state.armies[mamluk_army]["days_left"]))
    _check(state.armies[mamluk_army]["province"] == "aleppo", "second internal march completes")
    state.advance_days(3)  # Day 21: first decision from the border.
    _check(state.armies[mamluk_army]["destination"] == "ankara", "AI eventually attacks the actual opponent")
    state.advance_days(int(state.armies[mamluk_army]["days_left"]))
    _check(state.provinces["ankara"]["owner"] == "mamluks", "AI can conquer after marching to the front")
    _check(state.provinces["buda"]["owner"] == "hungary", "AI does not attack unrelated neutral countries")

    var reinforced: WorldState = _new_world("england")
    _check(reinforced.diplomacy.declare_war(reinforced, "scotland"), "AI recruitment needs an active war")
    reinforced.advance_days(30)
    var scottish: String = reinforced.army_at("wessex")
    _check(scottish != "", "Scottish counterattack reaches Wessex before monthly recruitment")
    var old_troops: int = int(reinforced.armies[scottish]["soldiers"])
    var treasury_before: float = float(reinforced.countries["scotland"]["treasury"])
    var balance: Dictionary = reinforced.monthly_balance("scotland")
    reinforced.advance_day()
    _check(int(reinforced.armies[scottish]["soldiers"]) == old_troops + 1000, "AI recruits once on the monthly tick")
    _check(
        is_equal_approx(
            float(reinforced.countries["scotland"]["treasury"]), treasury_before + float(balance["net"]) - 20.0
        ),
        "AI recruitment pays treasury after monthly balance"
    )


func _test_positive_peace() -> void:
    var state: WorldState = _new_world("france")
    state.provinces["dijon"]["terrain"] = "plains"  # Isolate the peace rules from a hills combat defeat.
    _check(state.diplomacy.declare_war(state, "burgundy"), "France starts a two-province opponent war")
    var army_id: String = state.army_at("paris")
    var travel: int = int(state.order_preview(army_id, "dijon")["days"])
    _check(state.issue_order(army_id, "dijon"), "attack on Burgundy begins")
    state.advance_days(travel)
    _check(
        state.provinces["dijon"]["owner"] == "france" and state.diplomacy.is_at_war("france", "burgundy"),
        "war continues after a nonfinal conquest"
    )
    _check(state.diplomacy.war_score_for("france", "burgundy") > 0, "province capture awards war score")
    state.advance_days(WarDirector.MIN_PEACE_DAYS - state.elapsed_days)
    var treasury: float = float(state.player_country()["treasury"])
    var stability: float = float(state.player_country()["stability"])
    _check(state.diplomacy.peace_preview(state, "burgundy")["tribute"] == 0.0, "winning peace asks no tribute")
    _check(state.diplomacy.offer_peace(state, "burgundy"), "winning player can make peace")
    _check(state.provinces["dijon"]["owner"] == "france", "winning peace retains conquests")
    _check(
        (
            float(state.player_country()["treasury"]) == treasury
            and float(state.player_country()["stability"]) == stability
        ),
        "winning peace is free"
    )


func _test_multiwar_elimination() -> void:
    var state: WorldState = _new_world("papacy")
    _check(state.diplomacy.declare_war(state, "naples"), "Papal States can fight Naples")
    _check(state.diplomacy.declare_war(state, "venice"), "Papal States can fight Venice at the same time")
    var papal_army: Dictionary = state.armies[state.army_at("rome")]
    papal_army["soldiers"] = 1
    MilitaryDirector.initial_formation(papal_army, 1, true)
    state.advance_days(7)
    var venetian: String = state.army_at("venice")
    _check(state.armies[venetian]["destination"] == "rome", "both enemies can march toward the last province")
    state.advance_days(5)
    _check(state.active_capital("papacy") == "", "player can lose the last province")
    _check(state.diplomacy.wars.is_empty(), "elimination closes all of that country's wars")
    _check(
        state.armies[venetian]["destination"] == "" and state.armies[venetian]["days_left"] == 0,
        "other enemy's stale order is canceled"
    )
    var restored: WorldState = _new_world("papacy")
    _check(restored.apply_save_data(state.to_save_data()), "defeated multiwar state remains saveable")
    _check(restored.to_save_data() == state.to_save_data(), "defeated state round-trips without orphan wars")
    var screen: GameScreen = GAME_SCREEN_SCENE.instantiate() as GameScreen
    screen.configure(restored)
    root.add_child(screen)
    _check(screen._status_label.text.contains("topraksız"), "defeated saved game explicitly warns the player")
    screen.queue_free()


func _test_war_consistency() -> void:
    var scenario: WorldState = _new_world("ottomans")
    for country_id in scenario.country_order:
        var state: WorldState = _new_world(country_id)
        var neighbor: String = ""
        for target_id in scenario.country_order:
            if state.diplomacy.war_preview(state, target_id)["allowed"]:
                neighbor = target_id
                break
        _check(neighbor != "", "at least one reachable neighbor for " + country_id)
        if neighbor == "":
            continue
        _check(state.diplomacy.declare_war(state, neighbor), "simulate border war for " + country_id)
        for turn in range(120):
            state.advance_day()
            if turn % 7 != 0:
                continue
            var snapshot: Dictionary = state.to_save_data()
            var restored := WorldState.new()
            var can_restore: bool = restored.load_campaign() and restored.apply_save_data(snapshot)
            _check(can_restore, "%s: valid after day %d" % [country_id, state.elapsed_days])
            if not can_restore:
                break
            _check(
                restored.to_save_data() == snapshot,
                "%s: all state round-trips after day %d" % [country_id, state.elapsed_days]
            )


func _test_save_validation_and_migration() -> void:
    var state: WorldState = _new_world("france")
    _check(state.diplomacy.declare_war(state, "burgundy"), "start war to validate save")
    var baseline: Dictionary = state.to_save_data()
    var key: String = WarDirector.pair_key("france", "burgundy")
    var malformed: Dictionary = baseline.duplicate(true)
    malformed["wars"][key]["score"] = 1000
    _check(not state.apply_save_data(malformed), "out-of-bounds war score rejected")
    _check(state.to_save_data() == baseline, "invalid war does not alter live campaign")
    malformed = baseline.duplicate(true)
    malformed["wars"][key]["start_day"] = 10
    _check(not state.apply_save_data(malformed), "future war start rejected")
    malformed = baseline.duplicate(true)
    malformed["truces"][key] = state.elapsed_days + 90
    _check(not state.apply_save_data(malformed), "simultaneous truce and war rejected")
    malformed = baseline.duplicate(true)
    malformed["wars"][key]["defender"] = "england"
    _check(not state.apply_save_data(malformed), "war key/participants mismatch rejected")
    _check(state.to_save_data() == baseline, "all malformed war saves are atomic")

    var legacy: Dictionary = _new_world("ottomans").to_save_data()
    legacy["save_version"] = 2
    legacy.erase("wars")
    legacy.erase("truces")
    var army_id: String = "a1"
    legacy["armies"][army_id]["destination"] = "constantinople"
    legacy["armies"][army_id]["days_left"] = 5
    var migrated: WorldState = _new_world("ottomans")
    _check(migrated.apply_save_data(legacy), "version 2 military campaign migrates")
    _check(migrated.to_save_data()["save_version"] == 7, "migrated save upgrades to version 7")
    _check(migrated.diplomacy.is_at_war("ottomans", "byzantium"), "v2 hostile march gains a war instead of being lost")
    migrated.advance_days(5)
    _check(migrated.provinces["constantinople"]["owner"] == "ottomans", "migrated attack still resolves")
    _check(not migrated.diplomacy.is_at_war("ottomans", "byzantium"), "migrated war closes on elimination")


func _test_diplomacy_screen() -> void:
    var state: WorldState = _new_world("england")
    var screen: GameScreen = GAME_SCREEN_SCENE.instantiate() as GameScreen
    screen.configure(state)
    root.add_child(screen)
    await process_frame
    screen._context_dock.select("diplomacy")
    await process_frame
    var cards: Array[PanelContainer] = []
    for child in screen.get_children():
        if child is PanelContainer and child.visible:
            cards.append(child)
            var minimum: Vector2 = child.get_combined_minimum_size()
            _check(child.size.x + 0.5 >= minimum.x and child.size.y + 0.5 >= minimum.y, "war card fits 1280x720")
    for i in range(cards.size()):
        for j in range(i + 1, cards.size()):
            _check(
                not Rect2(cards[i].position, cards[i].size).intersects(Rect2(cards[j].position, cards[j].size)),
                "no UI cards overlap at 1280x720"
            )
    _check(screen._war_summary.size.x > 280.0, "diplomacy summary is visible")
    _check(screen._declare_button.disabled and screen._peace_button.disabled, "diplomacy actions require a target")
    screen._map.select_province("lothian")
    screen._context_dock.select("diplomacy")
    _check(
        screen.diplomatic_country_id == "scotland" and not screen._declare_button.disabled,
        "enemy selection enables declaration"
    )
    screen._declare_selected_war()
    _check(state.diplomacy.is_at_war("england", "scotland"), "UI declares a real war")
    _check(
        screen._declare_button.disabled and screen._peace_button.disabled,
        "duplicate declaration and early peace disabled"
    )
    _check(screen._peace_hint.text.contains("14 gün"), "waiting time shown directly in diplomacy panel")
    state.advance_days(WarDirector.MIN_PEACE_DAYS)
    _check(not screen._peace_button.disabled, "peace button becomes usable after waiting")
    _check(screen._peace_button.text.contains("TESLİM"), "losing-side terms shown in UI")
    _check(screen._peace_hint.text.contains("5 istikrar"), "surrender explains stability cost without tooltip")
    _check(screen._war_summary.text.contains("14 gün"), "war duration reflects actual elapsed days")
    await process_frame
    var diplomacy_card: PanelContainer = screen._diplomacy_card
    var minimum: Vector2 = diplomacy_card.get_combined_minimum_size()
    _check(
        diplomacy_card.size.x + 0.5 >= minimum.x and diplomacy_card.size.y + 0.5 >= minimum.y,
        "war card fits after terms expand"
    )
    screen._offer_selected_peace()
    _check(
        screen._declare_button.disabled and screen._war_summary.text.contains("ATEŞKES"), "UI shows truce after peace"
    )
    _check(screen._status_label.text.contains("barış"), "player receives peace result")
    _check(screen._status_label.tooltip_text.contains("5 istikrar"), "result reports stability actually paid")
    _check(screen._peace_hint.text.contains("90 gün"), "ceasefire duration shown in diplomacy panel")
    state.advance_days(WarDirector.TRUCE_DAYS)
    _check(
        not screen._declare_button.disabled and screen._war_summary.text.contains("BARIŞ"),
        "UI unlocks on exact truce expiry"
    )
    screen.queue_free()
    await process_frame


func _check(ok: bool, description: String) -> void:
    if not ok:
        failures += 1
        printerr("FAIL: ", description)
