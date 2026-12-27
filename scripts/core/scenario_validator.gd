class_name ScenarioValidator
extends RefCounted
## Strict metadata checks for optional source-based slices. Geometry coverage
## itself is independently checked offline by tools/historical/test_atlas.py.


static func valid_bounds(atlas: Dictionary) -> bool:
    var bounds: Variant = atlas.get("bounds", null)
    return (
        (bounds is Array)
        and bounds.size() == 2
        and WorldState._valid_number(bounds[0], 1.0, 100000.0)
        and WorldState._valid_number(bounds[1], 1.0, 100000.0)
        and (atlas.get("continents", null) is Array)
    )


static func valid_start_date(source: Dictionary) -> bool:
    var date: Variant = source.get("start_date", null)
    return (
        (date is Dictionary)
        and WorldState._valid_int(date.get("year", null), 1444, 10000)
        and WorldState._valid_int(date.get("month", null), 1, 12)
        and WorldState._valid_int(
            date.get("day", null), 1, WorldState._days_in_month(int(date["year"]), int(date["month"]))
        )
    )


static func valid_source_cell(world: WorldState, geometry: Dictionary, province: Dictionary) -> bool:
    var atlas: Dictionary = world.atlas
    var countries: Dictionary = world.countries
    var start_year: int = int(world.scenario["start_date"]["year"])
    var origin: Variant = geometry.get("source", null)
    var period: Variant = origin.get("period", null) if origin is Dictionary else null
    var anchor: Variant = geometry.get("anchor", null)
    var parts: Variant = geometry.get("parts", null)
    if (
        province.get("administrative_status", "") != "modern_reference_cell_not_1444_province"
        or province.get("source_cell", "") != geometry["id"]
        or not (origin is Dictionary)
        or str(origin.get("political_name", "")) != str(countries[province["owner"]].get("source_polity", ""))
        or not (period is Array)
        or period.size() != 2
        or not WorldState._valid_int(period[0], 1, 10000)
        or not WorldState._valid_int(period[1], 1, 10000)
        or int(period[0]) > start_year
        or int(period[1]) < start_year
        or not (atlas.get("continents", []) is Array)
        or geometry.get("continent", "") not in atlas["continents"]
        or not (anchor is Array)
        or anchor.size() != 2
        or not (parts is Array)
        or parts.is_empty()
        or not WorldState._valid_number(anchor[0], 0.0, float(atlas["bounds"][0]))
        or not WorldState._valid_number(anchor[1], 0.0, float(atlas["bounds"][1]))
    ):
        return false
    var anchor_point := Vector2(float(anchor[0]), float(anchor[1]))
    var inside: bool = false
    for raw in parts:
        if not (raw is Array) or raw.size() < 3:
            return false
        var polygon := PackedVector2Array()
        for point in raw:
            if not (point is Array) or point.size() != 2:
                return false
            if (
                not WorldState._valid_number(point[0], 0.0, float(atlas["bounds"][0]))
                or not WorldState._valid_number(point[1], 0.0, float(atlas["bounds"][1]))
            ):
                return false
            polygon.append(Vector2(float(point[0]), float(point[1])))
        inside = inside or Geometry2D.is_point_in_polygon(anchor_point, polygon)
    return inside


static func valid_starting_metadata(world: WorldState, source: Dictionary) -> bool:
    var atlas: Dictionary = world.atlas
    var countries: Dictionary = world.countries
    var provinces: Dictionary = world.provinces
    if (
        not (source.get("starting_armies", null) is Array)
        or not (source.get("starting_relations", null) is Array)
        or not (atlas.get("land_edges", null) is Array)
        or not (atlas.get("sea_links", null) is Array)
        or not (atlas.get("sea_zones", null) is Array)
        or not (source.get("strait_routes", null) is Array)
        or not source["strait_routes"].is_empty()
        or atlas.get("id", "") != source.get("id", "")
    ):
        return false
    var locations: Dictionary = {}
    for army in source["starting_armies"]:
        if not (army is Dictionary):
            return false
        var province_id: String = str(army.get("province", ""))
        if (
            not countries.has(str(army.get("country", "")))
            or not provinces.has(province_id)
            or provinces[province_id]["owner"] != army["country"]
            or locations.has(province_id)
            or not WorldState._valid_int(army.get("soldiers", null), 1, 10000000)
        ):
            return false
        locations[province_id] = true
    for relation in source["starting_relations"]:
        if not (relation is Dictionary):
            return false
        if (
            not countries.has(str(relation.get("a", "")))
            or not countries.has(str(relation.get("b", "")))
            or relation["a"] == relation["b"]
            or not WorldState._valid_int(relation.get("value", null), -100, 100)
        ):
            return false
    return true


static func valid_route_graph(world: WorldState, source: Dictionary) -> bool:
    var atlas: Dictionary = world.atlas
    var routes: Dictionary = world.routes
    var evidence: Dictionary = {}
    for edge in atlas["land_edges"]:
        if not (edge is Dictionary):
            return false
        var a: String = str(edge.get("a", ""))
        var b: String = str(edge.get("b", ""))
        var key: String = WarDirector.pair_key(a, b)
        if (
            a == b
            or not routes.has(a)
            or not routes.has(b)
            or evidence.has(key)
            or world.route_type(a, b) != "land"
            or not WorldState._valid_number(edge.get("shared_length_degrees", null), 0.005, 360.0)
        ):
            return false
        evidence[key] = true
    if evidence.size() != source["land_routes"].size():
        return false
    var sea_zones: Dictionary = {}
    for zone in atlas["sea_zones"]:
        if not (zone is Dictionary) or sea_zones.has(str(zone.get("id", ""))):
            return false
        sea_zones[str(zone["id"])] = true
    for link in atlas["sea_links"]:
        if not (link is Dictionary):
            return false
        var a: String = str(link.get("a", ""))
        var b: String = str(link.get("b", ""))
        if (
            a == b
            or not routes.has(a)
            or not routes.has(b)
            or not sea_zones.has(str(link.get("zone", "")))
            or world.route_type(a, b) != ""
            or link.get("navigable", null) != false
        ):
            return false
    return true
