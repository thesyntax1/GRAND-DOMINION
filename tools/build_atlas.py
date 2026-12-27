#!/usr/bin/env python3
"""Generate the lightweight, deliberately schematic 1444 theatre map.

Requires `pip install shapely==2.1.2` for authoring only. The game itself uses
only Godot/GDScript and the generated JSON. Coastlines/lakes are Natural Earth
110m public-domain data in tools/source; internal borders are Voronoi cells
from our own scenario seeds, NOT reconstructed historical borders.
"""

from __future__ import annotations

import json
from itertools import combinations
from pathlib import Path

from shapely.geometry import MultiPoint, Point, Polygon, box, shape
from shapely.ops import unary_union, voronoi_diagram

ROOT = Path(__file__).resolve().parents[1]
MAP_WIDTH = 1600
MAP_HEIGHT = 880
WEST, EAST, SOUTH, NORTH = -18.0, 62.0, 22.0, 66.0
THEATRE = box(-11.5, 28.0, 43.5, 59.0).difference(box(4.5, 56.0, 31.0, 66.0))


def to_pixels(lon: float, lat: float) -> list[float]:
    return [round((lon - WEST) * MAP_WIDTH / (EAST - WEST), 1), round((NORTH - lat) * MAP_HEIGHT / (NORTH - SOUTH), 1)]


def polygons(geometry):
    if geometry.is_empty:
        return
    if geometry.geom_type == "Polygon":
        yield geometry
    elif hasattr(geometry, "geoms"):
        for part in geometry.geoms:
            yield from polygons(part)


def paths(geometry, minimum_area: float = 0.02) -> list[list[list[float]]]:
    result = []
    for part in polygons(geometry):
        if part.area < minimum_area:
            continue
        simplified = part.simplify(0.035, preserve_topology=True)
        exterior = [to_pixels(x, y) for x, y in list(simplified.exterior.coords)[:-1]]
        if len(exterior) >= 3:
            result.append(exterior)
    return result


def frontier_paths(geometry) -> list[list[list[float]]]:
    """Retain shared Voronoi edges so the renderer can distinguish changing owners."""
    if geometry.is_empty:
        return []
    if geometry.geom_type == "LineString":
        simplified = geometry.simplify(0.025, preserve_topology=True)
        if simplified.length < 0.05:
            return []
        return [[to_pixels(x, y) for x, y in simplified.coords]]
    if hasattr(geometry, "geoms"):
        return [path for part in geometry.geoms for path in frontier_paths(part)]
    return []


def feature_union(filename: str):
    payload = json.loads((ROOT / "tools" / "source" / filename).read_text(encoding="utf-8"))
    return unary_union([shape(feature["geometry"]) for feature in payload["features"]])


def main() -> None:
    scenario = json.loads((ROOT / "data" / "scenarios" / "1444.json").read_text(encoding="utf-8"))
    seeds = scenario["provinces"]
    land = feature_union("ne_110m_land.geojson")
    lakes = feature_union("ne_110m_lakes.geojson")
    world_box = box(WEST, SOUTH, EAST, NORTH)
    active_land = land.intersection(THEATRE).difference(lakes)

    # Islands with no province seed remain neutral land, not annexed across water.
    seeded_parts = []
    for part in polygons(active_land):
        if any(part.buffer(0.12).covers(Point(seed["lon"], seed["lat"])) for seed in seeds):
            seeded_parts.append(part)
    active_land = unary_union(seeded_parts)

    sites = MultiPoint([Point(seed["lon"], seed["lat"]) for seed in seeds])
    cells = list(polygons(voronoi_diagram(sites, envelope=world_box)))
    province_paths = {}
    province_geometries = {}
    for cell in cells:
        members = [seed for seed in seeds if cell.buffer(1e-7).covers(Point(seed["lon"], seed["lat"]))]
        if len(members) != 1:
            raise ValueError(f"Expected one seed in each Voronoi cell, got {len(members)}")
        clipped = cell.intersection(active_land)
        province_geometries[members[0]["id"]] = clipped
        seed_point = Point(members[0]["lon"], members[0]["lat"])
        # Coarse coastlines can put a real coastal city a few pixels at sea.
        label_point = seed_point if clipped.contains(seed_point) else clipped.representative_point()
        province_paths[members[0]["id"]] = {
            "id": members[0]["id"],
            "anchor": to_pixels(label_point.x, label_point.y),
            "parts": paths(clipped),
        }

    if len(province_paths) != len(seeds) or any(not shape_data["parts"] for shape_data in province_paths.values()):
        empty = [seed["id"] for seed in seeds if not province_paths.get(seed["id"], {}).get("parts")]
        raise ValueError(f"Missing province geometry: {empty}")

    # Only actual shared polygon edges: no guessed historical lines or state
    # snapshots. Ownership is checked each frame, so conquests redraw borders.
    frontiers = []
    for first, second in combinations(seeds, 2):
        a, b = first["id"], second["id"]
        first_geometry, second_geometry = province_geometries[a], province_geometries[b]
        if not first_geometry.envelope.intersects(second_geometry.envelope):
            continue
        shared = first_geometry.boundary.intersection(second_geometry.boundary)
        shared_paths = frontier_paths(shared)
        if shared_paths:
            frontiers.append({"a": a, "b": b, "paths": shared_paths})

    data = {
        "schema_version": 1,
        "bounds": [MAP_WIDTH, MAP_HEIGHT],
        "land": paths(land.intersection(world_box), 0.05),
        "lakes": paths(lakes.intersection(world_box), 0.03),
        "provinces": [province_paths[seed["id"]] for seed in seeds],
        "frontiers": frontiers,
    }
    target = ROOT / "data" / "maps" / "atlas_1444.json"
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"Generated {len(seeds)} provinces, {len(data['land'])} land shapes, {target.stat().st_size:,} bytes")


if __name__ == "__main__":
    main()
