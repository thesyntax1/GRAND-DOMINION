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
            "balance-marmara"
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

    var source_based: bool = view.begins_with("historical-") or view == "balance-marmara"
    var scenario_id: String = ScenarioCatalog.MARMARA_ID if source_based else ScenarioCatalog.DEFAULT_ID
    var state := WorldState.new()
    var country: String = "england" if view in ["naval", "balance-west"] else "ottomans"
    if view == "balance-marmara":
        country = "byzantium"
    if not state.load_campaign(ScenarioCatalog.path_for(scenario_id)) or not state.choose_country(country):
        push_error("The requested campaign could not be opened for the screenshot.")
        quit(1)
        return
    if view in ["balance-west", "balance-marmara"]:
        if not _prepare_balance_snapshot(state, view):
            quit(1)
            return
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
            quit(1)
            return

    if view in ["menu", "historical-menu"]:
        var menu: MainMenu = MENU.instantiate() as MainMenu
        menu.configure(state)
        root.add_child(menu)
        if view == "historical-menu":
            menu._country_option.select(1)
            menu._on_country_selected(1)
    else:
        var screen: GameScreen = GAME.instantiate() as GameScreen
        screen.configure(state)
        root.add_child(screen)
        await process_frame
        await process_frame
        if view in ["city", "historical-city"]:
            screen._context_dock.select("cities")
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


func _prepare_balance_snapshot(state: WorldState, view: String) -> bool:
    # Exactly the same passive policy and 10-year horizon as balance_audit.gd.
    # Switching country AFTER the run only changes which economy the UI shows.
    var target_year: int = state.year + 10
    var target_month: int = state.month
    var target_day: int = state.day
    for _step in range(10 * 366 + 1):
        if state.year == target_year and state.month == target_month and state.day == target_day:
            break
        state.advance_day()
        if state.events.pending_id != "" and not state.events.choose(state, "decline"):
            push_error("Cannot dismiss the fictional balance-screen event.")
            return false
    if state.year != target_year or state.month != target_month or state.day != target_day:
        push_error("The balance screen did not reach its exact decade anniversary.")
        return false
    var inspected_country: String = "scotland" if view == "balance-west" else "ottomans"
    if not state.choose_country(inspected_country):
        push_error("The balance screen's inspected country did not survive the decade.")
        return false
    return true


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
