class_name MapCanvas
extends Control
## One CanvasItem draws the whole atlas. No node/scene is created per province.

signal province_selected(province_id: String)
signal province_hovered(province_id: String)

const UI_FONT = preload("res://assets/fonts/Manrope.ttf")
const TITLE_FONT = preload("res://assets/fonts/Cinzel.ttf")
const SEA := Color("#112c3a")
const GRID := Color(0.59, 0.70, 0.68, 0.08)
const COAST := Color("#91a6a0")
const NEUTRAL_LAND := Color("#455957")
const INK := Color("#172f3b")
const GOLD := Color("#f1d79d")
const MIN_ZOOM := 0.46
const MAX_ZOOM := 3.2

var state: WorldState
var interactive: bool = true
var preview_mode: bool = false
var focus_country_id: String = ""
var selected_id: String = ""
var hovered_id: String = ""
var command_source_id: String = ""
var view_mode: String = "political"  # political | unrest; preview map always remains political
var zoom: float = 1.0
var pan: Vector2 = Vector2.ZERO

var _world_size: Vector2 = Vector2(1600, 880)
var _land: Array[PackedVector2Array] = []
var _lakes: Array[PackedVector2Array] = []
var _shapes: Array[Dictionary] = []
var _shapes_by_id: Dictionary = {}
var _view_ready: bool = false
var _left_pressed: bool = false
var _is_dragging: bool = false
var _middle_pressed: bool = false
var _press_position: Vector2 = Vector2.ZERO


func _ready() -> void:
    clip_contents = true
    mouse_filter = Control.MOUSE_FILTER_STOP if interactive else Control.MOUSE_FILTER_IGNORE
    resized.connect(_on_resized)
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
    _shapes_by_id.clear()
    for path in state.atlas.get("land", []):
        _land.append(_to_path(path))
    for path in state.atlas.get("lakes", []):
        _lakes.append(_to_path(path))
    for entry in state.atlas.get("provinces", []):
        var shape_data: Dictionary = {
            "id": str(entry["id"]),
            "anchor": Vector2(float(entry["anchor"][0]), float(entry["anchor"][1])),
            "parts": [],
            "rects": []
        }
        for raw in entry.get("parts", []):
            var path: PackedVector2Array = _to_path(raw)
            shape_data["parts"].append(path)
            shape_data["rects"].append(_bounds_of(path))
        _shapes.append(shape_data)
        _shapes_by_id[shape_data["id"]] = shape_data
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
    selected_id = province_id
    province_selected.emit(province_id)
    queue_redraw()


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
            var id: String = province_at(event.position)
            if id != hovered_id:
                hovered_id = id
                province_hovered.emit(id)
                mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if id != "" else Control.CURSOR_ARROW
                queue_redraw()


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

    for land in _land:
        draw_colored_polygon(land, NEUTRAL_LAND)
    for shape_data in _shapes:
        var id: String = shape_data["id"]
        var province: Dictionary = state.provinces[id]
        var country: Dictionary = state.countries[province["owner"]]
        var color: Color = Color(str(country["color"]))
        var fill: Color = color.darkened(0.16)
        if preview_mode and str(province["owner"]) != focus_country_id:
            fill = fill.darkened(0.42)
        elif not preview_mode and view_mode == "unrest":
            fill = Color("#508e79").lerp(Color("#b54443"), float(province["unrest"]) / 100.0)
        elif not preview_mode and str(province["owner"]) == state.player_country_id:
            fill = fill.lightened(0.08)
        if id == hovered_id or id == selected_id:
            fill = fill.lightened(0.22)
        for part in shape_data["parts"]:
            draw_colored_polygon(part, fill)

    # Draw boundaries after fills so adjacent countries cannot paint over them.
    for shape_data in _shapes:
        var id: String = shape_data["id"]
        var province: Dictionary = state.provinces[id]
        var highlight: bool = id == selected_id or id == hovered_id
        var source: bool = not preview_mode and id == command_source_id
        var neighbor: bool = not preview_mode and state.route_type(command_source_id, id) != ""
        var hostile: bool = (
            not preview_mode and state.diplomacy.is_at_war(state.player_country_id, str(province["owner"]))
        )
        var border: Color = (
            GOLD
            if highlight
            else (UIStyle.MINT if source else (UIStyle.GOLD_SOFT if neighbor else (UIStyle.RED if hostile else INK)))
        )
        var width: float = (2.5 if highlight or source else (1.8 if neighbor or hostile else 1.3)) / zoom
        for part in shape_data["parts"]:
            _outline(part, border, width)
    for land in _land:
        _outline(land, COAST.darkened(0.25), 1.4 / zoom)
    for lake in _lakes:
        draw_colored_polygon(lake, SEA)
        _outline(lake, COAST.darkened(0.15), 1.2 / zoom)
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    _draw_map_labels()
    if not preview_mode:
        _draw_armies()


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
        var badge := Rect2(point - Vector2(24, 11), Vector2(48, 21))
        draw_rect(badge, UIStyle.INK)
        draw_rect(badge, UIStyle.MINT if is_player else UIStyle.RED, false, 1.4)
        var soldiers: int = int(army["soldiers"])
        var caption: String = "%.1f B" % (float(soldiers) / 1000.0) if soldiers >= 1000 else str(soldiers)
        draw_string(UI_FONT, point + Vector2(-24, 4), caption, HORIZONTAL_ALIGNMENT_CENTER, 48, 10, UIStyle.TEXT)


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
                14,
                Color(0.69, 0.79, 0.78, 0.4)
            )

    var occupied: Array[Rect2] = []
    for country_id in state.country_order:
        var country: Dictionary = state.countries[country_id]
        var capital_id: String = state.active_capital(country_id)
        if not _shapes_by_id.has(capital_id):
            continue
        var point: Vector2 = world_to_screen(_shapes_by_id[capital_id]["anchor"])
        if not _on_screen(point):
            continue
        draw_circle(point, 4.5, INK)
        var highlighted_country: String = focus_country_id if preview_mode else state.player_country_id
        draw_circle(point, 2.3, GOLD if country_id == highlighted_country else UIStyle.TEXT)
        if zoom < 0.67:
            continue
        var label_rect := Rect2(point + Vector2(-67, 5), Vector2(134, 22))
        var overlaps: bool = false
        for used in occupied:
            if label_rect.intersects(used):
                overlaps = true
                break
        if overlaps and country_id != highlighted_country:
            continue
        occupied.append(label_rect)
        var label_color: Color = GOLD if country_id == highlighted_country else UIStyle.TEXT
        draw_string(
            UI_FONT,
            point + Vector2(-67, 20),
            str(country["short_name"]),
            HORIZONTAL_ALIGNMENT_CENTER,
            134,
            11,
            label_color
        )

    var target_id: String = hovered_id if hovered_id != "" else selected_id
    if target_id != "" and _shapes_by_id.has(target_id):
        var point: Vector2 = world_to_screen(_shapes_by_id[target_id]["anchor"])
        if _on_screen(point):
            draw_string(
                UI_FONT,
                point + Vector2(-80, -12),
                str(state.provinces[target_id]["name"]),
                HORIZONTAL_ALIGNMENT_CENTER,
                160,
                15,
                GOLD
            )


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
