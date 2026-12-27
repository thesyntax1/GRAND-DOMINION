extends SceneTree
## Render an actual Godot scene in a graphical session for visual review.
## Examples (Linux with Xvfb):
##   godot --path . --resolution 1280x720 --script res://tools/visual_capture.gd -- game
##   godot --path . --resolution 1366x768 --script res://tools/visual_capture.gd -- city
## The snapshots are generated under build/ and never used as a substitute for gameplay tests.

const GAME = preload("res://scenes/world_map/game_screen.tscn")
const MENU = preload("res://scenes/main_menu/main_menu.tscn")


func _initialize() -> void:
    call_deferred("_capture")


func _capture() -> void:
    var args: PackedStringArray = OS.get_cmdline_user_args()
    var view: String = args[0] if not args.is_empty() else "game"
    if (
        view
        not in [
            "game",
            "city",
            "menu",
            "economy",
            "naval",
            "historical-game",
            "historical-city",
            "historical-menu",
            "historical-event",
            "historical-naval",
            "historical-siege",
            "balance-west",
            "balance-marmara",
            "living-west",
            "living-marmara",
            "living-budget",
            "britain-game",
            "britain-menu",
            "britain-city"
        ]
    ):
        push_error("Unknown visual snapshot: " + view)
        quit(1)
        return
    var requested := Vector2i.ZERO
    if args.size() > 1:
        var dimensions: PackedStringArray = args[1].split("x")
        if dimensions.size() != 2 or not dimensions[0].is_valid_int() or not dimensions[1].is_valid_int():
            push_error("Invalid capture resolution: " + args[1])
            quit(1)
            return
        requested = Vector2i(int(dimensions[0]), int(dimensions[1]))
        if requested.x < 640 or requested.y < 480:
            push_error("Capture resolution is too small: " + args[1])
            quit(1)
            return
        # Godot's default keep-aspect scaling rounds 1366 down to 1365.
        # Matching the actual window dimensions makes pixel and layout tests
        # honest without resampling or padding the rendered frame.
        root.content_scale_size = requested

    var source_based: bool = view.begins_with("historical-") or view in ["balance-marmara", "living-marmara"]
    var scenario_id: String = (
        ScenarioCatalog.BRITAIN_ID if view.begins_with("britain-")
        else (ScenarioCatalog.MARMARA_ID if source_based else ScenarioCatalog.DEFAULT_ID)
    )
    var state := WorldState.new()
    var country: String = (
        "scotland" if view == "britain-city"
        else ("england" if view.begins_with("britain-") or view in ["naval", "balance-west", "living-west", "living-budget"]
            else "ottomans")
    )
    if view == "balance-marmara":
        country = "byzantium"
    if not state.load_campaign(ScenarioCatalog.path_for(scenario_id)) or not state.choose_country(country):
        push_error("The requested campaign could not be opened for the screenshot.")
        quit(1)
        return
    var prepared: Dictionary = _prepare_visual_state(state, view)
    if not prepared["ready"]:
        quit(1)
        return

    if view in ["menu", "historical-menu", "britain-menu"]:
        var menu: MainMenu = MENU.instantiate() as MainMenu
        menu.configure(state)
        root.add_child(menu)
        if view in ["historical-menu", "britain-menu"]:
            menu._country_option.select(1)
            menu._on_country_selected(1)
    else:
        var screen: GameScreen = GAME.instantiate() as GameScreen
        screen.configure(state)
        root.add_child(screen)
        await process_frame
        await process_frame
        if not _configure_drawer(screen, state, view, str(prepared.get("living_target", ""))):
            quit(1)
            return

    # The dummy headless renderer never emits frame_post_draw. Allow a fixture
    # check for the new views, but never mistake that for a real screenshot.
    if DisplayServer.get_name() == "headless":
        if view.begins_with("living-") or view.begins_with("britain-"):
            print("VISUAL FIXTURE: PASS (state/UI only; no rendered screenshot)")
            quit(0)
            return
        push_error("Visual capture needs a graphical Godot session, not --headless.")
        quit(1)
        return
    # Deferred focus, font imports and the map draw must all complete first.
    for frame in range(4):
        await process_frame
    await RenderingServer.frame_post_draw
    var texture: ViewportTexture = root.get_texture()
    if texture == null:
        push_error("The graphical renderer did not provide a screenshot texture.")
        quit(1)
        return
    var image: Image = texture.get_image()
    if image == null or image.is_empty():
        push_error("The graphical renderer returned an empty screenshot.")
        quit(1)
        return
    if requested != Vector2i.ZERO and Vector2i(image.get_width(), image.get_height()) != requested:
        push_error(
            (
                "Captured %dx%d instead of %dx%d pixels."
                % [image.get_width(), image.get_height(), requested.x, requested.y]
            )
        )
        quit(1)
        return
    var directory: String = ProjectSettings.globalize_path("res://build/visual")
    DirAccess.make_dir_recursive_absolute(directory)
    var path: String = directory.path_join("%s_%dx%d.png" % [view, image.get_width(), image.get_height()])
    var result: Error = image.save_png(path)
    if result != OK:
        push_error("Screenshot write failed: %s (%d)" % [path, result])
        quit(1)
        return
    print("VISUAL CAPTURE: ", path, " (", image.get_width(), "x", image.get_height(), ")")
    quit(0)


func _prepare_visual_state(state: WorldState, view: String) -> Dictionary:
    var living_target: String = ""
    if view in ["balance-west", "balance-marmara"]:
        if not _prepare_balance_snapshot(state, view):
            return {"ready": false}
    elif view == "living-west":
        living_target = _prepare_living_west(state)
        if living_target == "":
            return {"ready": false}
    elif view == "living-budget":
        if not _advance_to_anniversary(state, 20) or not state.choose_country("ottomans"):
            push_error("Could not inspect the 20-year passive English campaign's Ottoman budget.")
            return {"ready": false}
    elif view == "living-marmara":
        # An explicit two-envoy player fixture, not the passive historical
        # audit. The two gifts pay 15 D each and meet the same trust threshold.
        if not state.strategy.send_gift(state, "byzantium") or not _advance_passive_days(state, 90):
            push_error("Could not prepare the player's two-envoy diplomacy fixture.")
            return {"ready": false}
        if not state.strategy.send_gift(state, "byzantium"):
            push_error("The second paid envoy was not available after its cooldown.")
            return {"ready": false}
    elif view == "historical-event":
        state.advance_days(2)  # The explicitly fictional supply decision is pending.
    elif view == "naval":
        for i in range(3):
            state.naval.build_ship(state, "england", "london", "transports")
        state.naval.build_ship(state, "england", "london", "galleys")
    elif view == "historical-naval":
        state.naval.build_ship(state, "ottomans", "bursa_ot", "galleys")
        state.naval.build_ship(state, "ottomans", "bursa_ot", "transports")
    elif view == "historical-siege":
        if not _prepare_historical_siege(state):
            return {"ready": false}
    return {"ready": true, "living_target": living_target}


func _configure_drawer(screen: GameScreen, state: WorldState, view: String, living_target: String) -> bool:
    if view in ["city", "historical-city", "britain-city"]:
        screen._context_dock.select("cities")
        if view == "britain-city":
            screen._map.zoom = 1.25
            screen._map.focus_on_province("scotland_main")
    elif view in ["economy", "balance-west", "balance-marmara"]:
        if view == "balance-west":
            screen._map.select_province("lothian")
            screen._map.focus_on_province("lothian")
        elif view == "balance-marmara":
            screen._map.select_province("istanbul_byz")
            screen._map.focus_on_province("istanbul_byz")
        screen._context_dock.select("economy")
    elif view in ["naval", "historical-naval"]:
        if view == "historical-naval":
            screen._map.select_province("bursa_ot")
            screen._map.focus_on_province("bursa_ot")
        screen._context_dock.select("naval")
    elif view == "historical-siege":
        screen._map.select_province("istanbul_eu_ot")
        screen._select_local_army()
        screen._map.select_province("istanbul_byz")
        screen._context_dock.select("army")
    elif view == "living-west":
        screen._map.select_province(living_target)
        screen._map.focus_on_province(living_target)
        screen._context_dock.select("diplomacy")
        if not screen._diplomacy_card.treaty_summary.text.contains("İTTİFAK") or not screen._declare_button.disabled:
            push_error("The displayed AI–AI alliance does not enforce the player's war preview.")
            return false
    elif view == "living-marmara":
        screen._map.select_province("istanbul_byz")
        screen._map.focus_on_province("istanbul_byz")
        screen._context_dock.select("diplomacy")
        if screen._trade_button.disabled or screen._diplomacy_card.treaty_actions["nonaggression"].disabled:
            push_error("Paid player treaties are not available in the screenshot fixture.")
            return false
        screen._trade_button.pressed.emit()
        screen._diplomacy_card.treaty_actions["nonaggression"].pressed.emit()
        if (
            not state.strategy.trade_pacts.has(WarDirector.pair_key("ottomans", "byzantium"))
            or not state.treaties.protected("ottomans", "byzantium")
            or not screen._declare_button.disabled
            or not screen._diplomacy_card.treaty_summary.text.contains("SALDIRMAZLIK")
            or not screen._status_label.text.contains("Saldırmazlık: imzalandı")
        ):
            push_error("The trade/NAP buttons did not change real state and the war gate.")
            return false
    elif view == "living-budget":
        screen._map.select_province("edirne")
        screen._map.focus_on_province("edirne")
        screen._context_dock.select("economy")
        if float(state.countries["ottomans"]["treasury"]) < 1000.0:
            push_error("The passive 20-year Ottoman treasury did not match the audit's surplus risk.")
            return false
    return true


func _advance_passive_days(state: WorldState, days: int) -> bool:
    for _day in range(days):
        state.advance_day()
        if state.events.pending_id != "" and not state.events.choose(state, "decline"):
            push_error("The visual probe could not decline its pending fictional decision.")
            return false
    return true


func _advance_to_anniversary(state: WorldState, years: int) -> bool:
    # Same passive observer/fictional-decline policy and exact anniversary as
    # balance_audit.gd. The later UI-only perspective switch is documented.
    var target_year: int = state.year + years
    var target_month: int = state.month
    var target_day: int = state.day
    for _step in range(years * 366 + 1):
        if state.year == target_year and state.month == target_month and state.day == target_day:
            return true
        if not _advance_passive_days(state, 1):
            return false
    push_error("The visual probe did not reach its exact anniversary.")
    return false


func _prepare_balance_snapshot(state: WorldState, view: String) -> bool:
    if not _advance_to_anniversary(state, 10):
        return false
    var inspected_country: String = "scotland" if view == "balance-west" else "ottomans"
    if not state.choose_country(inspected_country):
        push_error("The balance screen's inspected country did not survive the decade.")
        return false
    return true


func _prepare_living_west(state: WorldState) -> String:
    if not _advance_to_anniversary(state, 1):
        return ""
    var keys: Array = state.treaties.alliances.keys()
    keys.sort()
    for key in keys:
        var pair: PackedStringArray = str(key).split("|")
        if "england" in pair or state.active_capital(pair[0]) == "" or state.active_capital(pair[1]) == "":
            continue
        if state.choose_country(pair[0]):
            print("LIVING VISUAL: England was passive for one year; inspecting AI alliance ", key)
            return state.active_capital(pair[1])
    push_error("The passive English campaign did not produce an inspectable AI–AI alliance.")
    return ""


func _prepare_historical_siege(state: WorldState) -> bool:
    var army_id: String = state._create_army("ottomans", "istanbul_eu_ot", 4000)
    if not state.diplomacy.declare_war(state, "byzantium") or not state.issue_order(army_id, "istanbul_byz"):
        push_error("The historical siege could not begin a real land war.")
        return false
    state.advance_days(int(state.armies[army_id]["days_left"]))
    if state.events.pending_id != "":
        state.events.choose(state, "decline")  # Explicitly dismiss the fictional supply option.
    if not state.sieges.sieges.has("istanbul_byz"):
        push_error("The historical siege did not start a real siege.")
        return false
    # Show actual progress, equipment and sea blockade, not a freshly begun 0%.
    if not state.sieges.equip_siege(state, army_id):
        push_error("Could not equip the active siege for visual review.")
        return false
    if not state.naval.build_ship(state, "ottomans", "bursa_ot", "galleys"):
        push_error("Could not build a real blockade galley for visual review.")
        return false
    var fleet_id: String = state.naval.fleet_for_port(state, "bursa_ot", "ottomans")
    if not state.naval.order_patrol(state, fleet_id):
        push_error("Could not sortie the galley for visual review.")
        return false
    state.advance_days(6)
    if (
        not state.sieges.sieges.has("istanbul_byz")
        or int(state.sieges.sieges["istanbul_byz"]["progress"]) <= 0
        or state.naval.blockade(state, "istanbul_byz") <= 0.0
    ):
        push_error("The displayed siege and blockade did not actually advance.")
        return false
    return true
