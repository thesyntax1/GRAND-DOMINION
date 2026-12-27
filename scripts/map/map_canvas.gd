class_name MapCanvas
extends Control
## One CanvasItem draws the whole atlas. No node/scene is created per province.

signal province_selected(province_id: String)
signal province_hovered(province_id: String)
signal city_selected(city_id: String)

const UI_FONT = preload("res://assets/fonts/Manrope.ttf")
const TITLE_FONT = preload("res://assets/fonts/Cinzel.ttf")
const SEA := Color("#102d3a")
const SHELF := Color("#1f4853")
const GRID := Color(0.73, 0.81, 0.78, 0.055)
const COAST := Color("#b0bbae")
const NEUTRAL_LAND := Color("#576963")
const INK := Color("#162a34")
const GOLD := Color("#f6d493")
const FRONTIER := Color("#e4cfaa")
const MIN_ZOOM := 0.46
const MAX_ZOOM := 3.2

var state: WorldState
var interactive: bool = true
var preview_mode: bool = false
var focus_country_id: String = ""
var selected_id: String = ""
var selected_city_id: String = ""
var hovered_id: String = ""
var hovered_city_id: String = ""
var command_source_id: String = ""
var view_mode: String = "political"  # political | unrest; preview map always remains political
var zoom: float = 1.0
var pan: Vector2 = Vector2.ZERO

var _world_size: Vector2 = Vector2(1600, 880)
var _land: Array[PackedVector2Array] = []
var _lakes: Array[PackedVector2Array] = []
var _shapes: Array[Dictionary] = []
var _frontiers: Array[Dictionary] = []  # shared edges; owners are read live, not frozen at 1444
var _shapes_by_id: Dictionary = {}
var _city_points: Dictionary = {}  # city id -> atlas point, computed once per scenario
var _view_ready: bool = false
var _left_pressed: bool = false
var _is_dragging: bool = false
var _middle_pressed: bool = false
var _press_position: Vector2 = Vector2.ZERO


func _ready() -> void:
    clip_contents = true
    mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
    resized.connect(_on_resized)
    mouse_exited.connect(_on_mouse_exited)
    call_deferred("_fit_initial_view")


func configure(world: WorldState, is_preview: bool = false) -> void:
    if state != null and state.values_changed.is_connected(queue_redraw):
        state.values_changed.disconnect(queue_redraw)
    state = world
    state.values_changed.connect(queue_redraw)
    preview_mode = is_preview
    interactive = not is_preview
    _world_size = Vector2(float(state.atlas["bounds"][0]), float(state.atlas["bounds"][1]))
    _land.clear()
    _lakes.clear()
    _shapes.clear()
    _frontiers.clear()
    _shapes_by_id.clear()
    _city_points.clear()
    for path in state.atlas.get("land", []):
        _land.append(_to_path(path))
    for path in state.atlas.get("lakes", []):
        _lakes.append(_to_path(path))
    for entry in state.atlas.get("provinces", []):
        var shape_data: Dictionary = {
            "id": str(entry["id"]),
            "anchor": Vector2(float(entry["anchor"][0]), float(entry["anchor"][1])),
            "parts": [],
            "rects": [],
            "terrain_marks": PackedVector2Array()
        }
        for raw in entry.get("parts", []):
            var path: PackedVector2Array = _to_path(raw)
            shape_data["parts"].append(path)
            shape_data["rects"].append(_bounds_of(path))
        # Sparse scenario-terrain marks are computed once, not on every frame.
        # They are stylized cartography, NOT a real-world elevation raster.
        shape_data["terrain_marks"] = _make_terrain_marks(shape_data)
        _shapes.append(shape_data)
        _shapes_by_id[shape_data["id"]] = shape_data
    for entry in state.atlas.get("frontiers", []):
        var edges: Array[PackedVector2Array] = []
        for raw in entry["paths"]:
            edges.append(_to_path(raw))
        _frontiers.append({"a": str(entry["a"]), "b": str(entry["b"]), "paths": edges})
    # The atlas intentionally has coarse province polygons. These are settlement
    # *points*, not invented city boundaries. Keep both dots within their region.
    for province_id in state.province_order:
        var ids: Array = state.cities.by_province[province_id]
        var shape: Dictionary = _shapes_by_id[province_id]
        _city_points[ids[0]] = shape["anchor"]
        _city_points[ids[1]] = _nearby_point_inside(shape)
    if is_inside_tree():
        mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
        call_deferred("_fit_initial_view")
        queue_redraw()


func set_focus_country(country_id: String) -> void:
    focus_country_id = country_id
    queue_redraw()


func set_view_mode(mode: String) -> void:
    if mode not in ["political", "unrest"]:
        return
    view_mode = mode
    queue_redraw()


func select_province(province_id: String) -> void:
    if not state.provinces.has(province_id):
        return
    if selected_id != province_id:
        selected_city_id = str(state.cities.by_province[province_id][0])
    selected_id = province_id
    province_selected.emit(province_id)
    queue_redraw()


func select_city(city_id: String, notify: bool = false) -> void:
    if not state.cities.cities.has(city_id):
        return
    selected_city_id = city_id
    queue_redraw()
    if notify:
        city_selected.emit(city_id)


func city_at(screen_point: Vector2) -> String:
    if preview_mode or zoom < 1.05:
        return ""
    var nearest: String = ""
    var distance: float = 10.0
    for id in _city_points:
        var point: Vector2 = world_to_screen(_city_points[id])
        var candidate: float = point.distance_to(screen_point)
        if candidate < distance:
            nearest = str(id)
            distance = candidate
    return nearest


func set_command_source(province_id: String) -> void:
    command_source_id = province_id if state.provinces.has(province_id) else ""
    queue_redraw()


func focus_on_province(province_id: String) -> void:
    if not _shapes_by_id.has(province_id):
        return
    var point: Vector2 = _shapes_by_id[province_id]["anchor"]
    pan = (_world_size * 0.5 - point) * zoom
    queue_redraw()


func zoom_at_cursor(factor: float, at: Vector2) -> void:
    var world_point: Vector2 = screen_to_world(at)
    zoom = clampf(zoom * factor, MIN_ZOOM, MAX_ZOOM)
    pan = at - size * 0.5 - (world_point - _world_size * 0.5) * zoom
    queue_redraw()


func pan_by(delta: Vector2) -> void:
    pan += delta
    queue_redraw()


func screen_to_world(screen_point: Vector2) -> Vector2:
    return (screen_point - size * 0.5 - pan) / zoom + _world_size * 0.5


func world_to_screen(world_point: Vector2) -> Vector2:
    return (world_point - _world_size * 0.5) * zoom + size * 0.5 + pan


func province_at(screen_point: Vector2) -> String:
    var point: Vector2 = screen_to_world(screen_point)
    for lake in _lakes:
        if Geometry2D.is_point_in_polygon(point, lake):
            return ""
    for shape_data in _shapes:
        var parts: Array = shape_data["parts"]
        var rects: Array = shape_data["rects"]
        for i in range(parts.size()):
            if rects[i].has_point(point) and Geometry2D.is_point_in_polygon(point, parts[i]):
                return shape_data["id"]
    return ""


func _input(event: InputEvent) -> void:
    # A drag can end over a sidebar (outside this control's GUI input region).
    if event is InputEventMouseButton and not event.pressed:
        if event.button_index == MOUSE_BUTTON_LEFT:
            _left_pressed = false
        elif event.button_index == MOUSE_BUTTON_MIDDLE or event.button_index == MOUSE_BUTTON_RIGHT:
            _middle_pressed = false


func _gui_input(event: InputEvent) -> void:
    if not interactive:
        return
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
            zoom_at_cursor(1.15, event.position)
            accept_event()
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
            zoom_at_cursor(1.0 / 1.15, event.position)
            accept_event()
        elif event.button_index == MOUSE_BUTTON_LEFT:
            _left_pressed = event.pressed
            if event.pressed:
                _press_position = event.position
                _is_dragging = false
            elif not _is_dragging:
                var city: String = city_at(event.position)
                if city != "":
                    select_province(str(state.cities.cities[city]["province"]))
                    select_city(city, true)
                else:
                    var id: String = province_at(event.position)
                    if id != "":
                        select_province(id)
            accept_event()
        elif event.button_index == MOUSE_BUTTON_MIDDLE or event.button_index == MOUSE_BUTTON_RIGHT:
            _middle_pressed = event.pressed
            accept_event()
    elif event is InputEventMouseMotion:
        if _left_pressed and (_is_dragging or event.position.distance_to(_press_position) > 6.0):
            _is_dragging = true
            pan_by(event.relative)
        elif _middle_pressed:
            pan_by(event.relative)
        else:
            var city: String = city_at(event.position)
            var id: String = str(state.cities.cities[city]["province"]) if city != "" else province_at(event.position)
            tooltip_text = (
                "%s · %s kentli" % [state.cities.cities[city]["name"], state.cities.cities[city]["population"]]
                if city != ""
                else ""
            )
            if city != hovered_city_id:
                hovered_city_id = city
                queue_redraw()
            if id != hovered_id:
                hovered_id = id
                province_hovered.emit(id)
                mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if id != "" else Control.CURSOR_ARROW
                queue_redraw()


func _on_mouse_exited() -> void:
    if not interactive:
        return
    hovered_id = ""
    hovered_city_id = ""
    tooltip_text = ""
    mouse_default_cursor_shape = Control.CURSOR_ARROW
    province_hovered.emit("")
    queue_redraw()


func _make_terrain_marks(shape_data: Dictionary) -> PackedVector2Array:
    var marks := PackedVector2Array()
    var terrain: String = str(state.provinces[shape_data["id"]]["terrain"])
    if terrain not in ["hills", "mountains", "forest", "desert"]:
        return marks
    for part in shape_data["parts"]:
        var bounds: Rect2 = _bounds_of(part)
        for y in range(ceili(bounds.position.y / 40.0) * 40, floori(bounds.end.y), 40):
            for x in range(ceili(bounds.position.x / 40.0) * 40, floori(bounds.end.x), 40):
                var point := Vector2(x + 8 * (int(y / 40) % 2), y)
                if Geometry2D.is_point_in_polygon(point, part):
                    marks.append(point)
    return marks


func _draw_terrain(shape_data: Dictionary) -> void:
    var marks: PackedVector2Array = shape_data["terrain_marks"]
    var terrain: String = str(state.provinces[shape_data["id"]]["terrain"])
    for point in marks:
        match terrain:
            "forest":
                draw_circle(point, 1.5 / zoom, Color(0.07, 0.20, 0.18, 0.3))
            "desert":
                draw_circle(point, 1.2 / zoom, Color(1.0, 0.91, 0.70, 0.24))
            "hills", "mountains":
                draw_line(point + Vector2(-4, 2), point + Vector2(1, -3), Color(0.09, 0.19, 0.21, 0.34), 1.4 / zoom)
                if terrain == "mountains":
                    draw_line(point + Vector2(1, -3), point + Vector2(5, 1), Color(0.09, 0.19, 0.21, 0.34), 1.4 / zoom)


func _draw() -> void:
    draw_rect(Rect2(Vector2.ZERO, size), SEA)
    if state == null:
        return
    var offset: Vector2 = size * 0.5 + pan - _world_size * 0.5 * zoom
    draw_set_transform(offset, 0.0, Vector2.ONE * zoom)
    for x in range(0, int(_world_size.x), 100):
        draw_line(Vector2(x, 0), Vector2(x, _world_size.y), GRID, 1.0 / zoom)
    for y in range(0, int(_world_size.y), 100):
        draw_line(Vector2(0, y), Vector2(_world_size.x, y), GRID, 1.0 / zoom)

    # A double-width vector shelf is drawn UNDER Natural Earth land. Only the
    # seaward half remains visible; there is no texture, blur or extra scene.
    for land in _land:
        _outline(land, SHELF, 17.0 / zoom)
        _outline(land, Color("#315d66"), 7.0 / zoom)
        draw_colored_polygon(land, NEUTRAL_LAND)
    for shape_data in _shapes:
        var id: String = shape_data["id"]
        var province: Dictionary = state.provinces[id]
        var country: Dictionary = state.countries[province["owner"]]
        var color: Color = Color(str(country["color"]))
        var fill: Color = color.darkened(0.12)
        if preview_mode and str(province["owner"]) != focus_country_id:
            fill = fill.darkened(0.40)
        elif not preview_mode and view_mode == "unrest":
            fill = Color("#508e79").lerp(Color("#b54443"), float(province["unrest"]) / 100.0)
        elif not preview_mode and str(province["owner"]) == state.player_country_id:
            fill = fill.lightened(0.07)
        if id == hovered_id or id == selected_id:
            fill = fill.lightened(0.17)
        for part in shape_data["parts"]:
            draw_colored_polygon(part, fill)
        if not preview_mode:
            _draw_terrain(shape_data)

    # Three independent scales: fine province seam, live national frontier,
    # then selection / orders. The shared edges change owner after a conquest.
    for shape_data in _shapes:
        for part in shape_data["parts"]:
            _outline(part, INK, 0.95 / zoom)
    for frontier in _frontiers:
        if not _is_country_frontier(frontier):
            continue
        for path in frontier["paths"]:
            draw_polyline(path, INK, 4.2 / zoom, true)
            draw_polyline(path, FRONTIER, 1.6 / zoom, true)
    for shape_data in _shapes:
        var id: String = shape_data["id"]
        var province: Dictionary = state.provinces[id]
        var source: bool = not preview_mode and id == command_source_id
        var neighbor: bool = not preview_mode and state.route_type(command_source_id, id) != ""
        var hostile: bool = (
            not preview_mode and state.diplomacy.is_at_war(state.player_country_id, str(province["owner"]))
        )
        if id == selected_id:
            for part in shape_data["parts"]:
                _outline(part, GOLD, 2.5 / zoom)
        elif id == hovered_id or source or neighbor or hostile:
            var accent: Color = (
                UIStyle.TEXT
                if id == hovered_id
                else (UIStyle.MINT if source else (UIStyle.GOLD_SOFT if neighbor else UIStyle.RED))
            )
            var width: float = (1.9 if source or id == hovered_id else 1.5) / zoom
            for part in shape_data["parts"]:
                _outline(part, accent, width)
    for land in _land:
        _outline(land, COAST, 1.3 / zoom)
    for lake in _lakes:
        draw_colored_polygon(lake, SEA)
        _outline(lake, COAST, 1.0 / zoom)
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    _draw_map_labels()
    if not preview_mode:
        _draw_cities()
        _draw_armies()


func _draw_cities() -> void:
    if zoom < 1.05:
        return
    var occupied: Array[Rect2] = []
    for id in _city_points:
        var city: Dictionary = state.cities.cities[id]
        var point: Vector2 = world_to_screen(_city_points[id])
        if not _on_screen(point):
            continue
        var chosen: bool = id == selected_city_id
        var hovered: bool = id == hovered_city_id
        var owner: String = str(state.provinces[city["province"]]["owner"])
        var player: bool = owner == state.player_country_id
        var capital_city: bool = bool(city["center"]) and state.active_capital(owner) == str(city["province"])
        var tint: Color = GOLD if chosen else (UIStyle.MINT if hovered or player else UIStyle.TEXT)
        # The capital diamond already marks its central city. Do not cover it
        # with a second dot; keep its existing city_at() hit target intact.
        if not capital_city:
            draw_circle(point, 4.3 if chosen or hovered else 2.8, INK)
            draw_circle(point, 2.8 if chosen or hovered else 1.5, tint)
        elif chosen or hovered:
            draw_circle(point, 1.6, INK)
        if chosen or hovered or (zoom >= 1.9 and bool(city["center"])):
            var rect := Rect2(point + Vector2(10, -12), Vector2(117, 20))
            if chosen or hovered or not _label_overlaps(rect, occupied):
                occupied.append(rect)
                draw_string(
                    UI_FONT, point + Vector2(12, 3), str(city["name"]), HORIZONTAL_ALIGNMENT_LEFT, 115, 12, tint
                )


func _label_overlaps(rect: Rect2, occupied: Array[Rect2]) -> bool:
    for used in occupied:
        if rect.intersects(used):
            return true
    return false


func _nearby_point_inside(shape: Dictionary) -> Vector2:
    var origin: Vector2 = shape["anchor"]
    for offset in [
        Vector2(-21, 16),
        Vector2(22, 15),
        Vector2(-18, -17),
        Vector2(20, -17),
        Vector2(-12, 10),
        Vector2(12, 10),
        Vector2(-11, 3),
        Vector2(11, 3),
        Vector2(-10, 0),
        Vector2(10, 0),
        Vector2(0, 9)
    ]:
        var candidate: Vector2 = origin + offset
        for part in shape["parts"]:
            if Geometry2D.is_point_in_polygon(candidate, part):
                return candidate
    return origin


func _draw_armies() -> void:
    if zoom < 0.65:
        return
    var chosen_army: String = state.army_at(command_source_id)
    if chosen_army != "" and str(state.armies[chosen_army]["destination"]) != "":
        var from: Vector2 = world_to_screen(_shapes_by_id[command_source_id]["anchor"])
        var to_id: String = str(state.armies[chosen_army]["destination"])
        var to: Vector2 = world_to_screen(_shapes_by_id[to_id]["anchor"])
        draw_line(from, to, GOLD, 2.0, true)
        draw_circle(to, 4, GOLD)

    for id in state.armies:
        var army: Dictionary = state.armies[id]
        var location: String = str(army["province"])
        if not _shapes_by_id.has(location):
            continue
        var point: Vector2 = world_to_screen(_shapes_by_id[location]["anchor"]) + Vector2(0, -23)
        if not _on_screen(point):
            continue
        var is_player: bool = str(army["owner"]) == state.player_country_id
        var is_hostile: bool = state.diplomacy.is_at_war(state.player_country_id, str(army["owner"]))
        # Strategic zoom keeps the player's forces, opponents at war, and the
        # selected province readable; all armies reappear on tactical zoom.
        if zoom < 1.45 and not is_player and not is_hostile and location != selected_id:
            continue
        var badge := Rect2(point - Vector2(23, 11), Vector2(46, 20))
        draw_rect(badge, Color("#10202b"))
        draw_rect(Rect2(badge.position, Vector2(3, badge.size.y)), UIStyle.MINT if is_player else UIStyle.RED)
        draw_rect(badge, Color("#597077"), false, 1.0)
        var soldiers: int = int(army["soldiers"])
        var caption: String = "%.1fk" % (float(soldiers) / 1000.0) if soldiers >= 1000 else str(soldiers)
        draw_string(UI_FONT, point + Vector2(-18, 4), caption, HORIZONTAL_ALIGNMENT_CENTER, 39, 11, UIStyle.TEXT)


func _is_country_frontier(frontier: Dictionary) -> bool:
    return str(state.provinces[frontier["a"]]["owner"]) != str(state.provinces[frontier["b"]]["owner"])


func _draw_capital(point: Vector2, highlighted: bool) -> void:
    var tint: Color = GOLD if highlighted else UIStyle.TEXT
    draw_circle(point, 7.4, INK)
    draw_colored_polygon(
        PackedVector2Array(
            [point + Vector2(0, -6), point + Vector2(6, 0), point + Vector2(0, 6), point + Vector2(-6, 0)]
        ),
        tint
    )
    draw_circle(point, 1.5, INK)


func _draw_map_labels() -> void:
    var seas: Array = [
        [Vector2(155, 432), "ATLANTİK"],
        [Vector2(795, 615), "AKDENİZ"],
        [Vector2(1015, 390), "KARADENİZ"],
    ]
    for entry in seas:
        var point: Vector2 = world_to_screen(entry[0])
        if _on_screen(point):
            draw_string(
                TITLE_FONT,
                point - Vector2(90, 0),
                entry[1],
                HORIZONTAL_ALIGNMENT_CENTER,
                180,
                15,
                Color(0.73, 0.83, 0.82, 0.48)
            )

    var highlighted_country: String = focus_country_id if preview_mode else state.player_country_id
    var occupied: Array[Rect2] = []
    for country_id in state.country_order:
        var country: Dictionary = state.countries[country_id]
        var capital_id: String = state.active_capital(country_id)
        if not _shapes_by_id.has(capital_id):
            continue
        var point: Vector2 = world_to_screen(_shapes_by_id[capital_id]["anchor"])
        if not _on_screen(point):
            continue
        _draw_capital(point, country_id == highlighted_country)
        if zoom < 0.65 or zoom >= 1.48:
            continue
        # The selected capital's province name is shown instead of a duplicate
        # national label. Other capitals lead the political overview.
        if not preview_mode and capital_id == selected_id:
            continue
        var rect := Rect2(point + Vector2(-72, 8), Vector2(144, 25))
        if _label_overlaps(rect, occupied) and country_id != highlighted_country:
            continue
        occupied.append(rect)
        var text: String = str(country["short_name"])
        var color: Color = GOLD if country_id == highlighted_country else UIStyle.TEXT
        draw_string(TITLE_FONT, point + Vector2(-72, 26), text, HORIZONTAL_ALIGNMENT_CENTER, 144, 12, INK)
        draw_string(TITLE_FONT, point + Vector2(-72, 25), text, HORIZONTAL_ALIGNMENT_CENTER, 144, 12, color)

    if preview_mode or zoom < 0.65:
        return
    # At strategic zoom only the selected / hovered province is named. Zooming
    # in replaces national labels with local names (plus settlement names).
    for shape_data in _shapes:
        var id: String = shape_data["id"]
        var highlight: bool = id == selected_id or id == hovered_id
        if zoom < 1.48 and not highlight:
            continue
        var point: Vector2 = world_to_screen(shape_data["anchor"])
        if not _on_screen(point):
            continue
        var rect := Rect2(point + Vector2(-70, 14), Vector2(140, 23))
        if not highlight and _label_overlaps(rect, occupied):
            continue
        occupied.append(rect)
        if highlight:
            var plate := Rect2(point + Vector2(-67, 15), Vector2(134, 22))
            draw_rect(plate, Color(0.06, 0.15, 0.20, 0.86))
            draw_rect(Rect2(plate.position, Vector2(2, plate.size.y)), GOLD)
        var text: String = str(state.provinces[id]["name"])
        var tint: Color = GOLD if highlight else UIStyle.TEXT
        draw_string(UI_FONT, point + Vector2(-67, 32), text, HORIZONTAL_ALIGNMENT_CENTER, 134, 13, INK)
        draw_string(UI_FONT, point + Vector2(-67, 31), text, HORIZONTAL_ALIGNMENT_CENTER, 134, 13, tint)


func _outline(path: PackedVector2Array, color: Color, width: float) -> void:
    if path.size() < 3:
        return
    var closed: PackedVector2Array = path.duplicate()
    closed.append(path[0])
    draw_polyline(closed, color, width, true)


func _on_screen(point: Vector2) -> bool:
    return point.x >= -100 and point.x <= size.x + 100 and point.y >= -50 and point.y <= size.y + 50


func _fit_initial_view() -> void:
    if state == null or size.x < 10 or size.y < 10 or _view_ready:
        return
    zoom = clampf(minf(size.x / _world_size.x, size.y / _world_size.y) * 1.13, MIN_ZOOM, MAX_ZOOM)
    # Focus the playable theatre rather than empty eastern land.
    pan = Vector2(65, 0)
    _view_ready = true
    queue_redraw()


func _on_resized() -> void:
    if not _view_ready:
        _fit_initial_view()
    queue_redraw()


static func _to_path(raw: Array) -> PackedVector2Array:
    var path := PackedVector2Array()
    for point in raw:
        path.append(Vector2(float(point[0]), float(point[1])))
    return path


static func _bounds_of(path: PackedVector2Array) -> Rect2:
    var minimum: Vector2 = path[0]
    var maximum: Vector2 = path[0]
    for point in path:
        minimum = minimum.min(point)
        maximum = maximum.max(point)
    return Rect2(minimum, maximum - minimum)
