#!/usr/bin/env python3
"""Independent topology/ownership checks for the small committed source atlas.

Requires build-time Shapely, but NOT the large original sources. For full
reproduction/sha checks, run build_marmara.py --check with pinned inputs too.
"""

import json
from itertools import combinations
from pathlib import Path

from shapely import coverage_is_valid
from shapely.geometry import Point, Polygon
from shapely.ops import unary_union

ROOT = Path(__file__).resolve().parents[2]


def load(name):
    return json.loads((ROOT / name).read_text(encoding="utf-8"))


def check_naval_graph(scenario, atlas, filename):
    """Audit the extra SEA graph, never turn old sea_links into land routes."""
    naval = load(filename)
    assert naval["schema_version"] == 1 and naval["scenario_id"] == scenario["id"]
    assert scenario["naval_map"] == "res://" + filename
    assert "NOT" in naval["scope_note"].upper()
    zones = {zone["id"]: zone for zone in naval["zones"]}
    assert len(zones) == len(naval["zones"]) and len(zones) >= 5
    links = set()
    neighbors = {zone_id: set() for zone_id in zones}
    for a, b in naval["links"]:
        key = frozenset((a, b))
        assert a != b and a in zones and b in zones and key not in links
        links.add(key)
        neighbors[a].add(b)
        neighbors[b].add(a)
    seen, pending = set(), [next(iter(zones))]
    while pending:
        current = pending.pop()
        if current in seen:
            continue
        seen.add(current)
        pending.extend(neighbors[current] - seen)
    assert seen == set(zones), "No unreachable sea zones"
    ports = {entry["province"]: entry for entry in naval["ports"]}
    assert len(ports) == len(naval["ports"])
    cells = {cell["id"]: cell for cell in atlas["provinces"]}
    for entry in ports.values():
        assert entry["province"] in cells and 1 <= entry["initial_level"] <= 3
        assert entry["zones"] and len(entry["zones"]) == len(set(entry["zones"]))
        assert all(zone_id in zones for zone_id in entry["zones"])
    bounds = atlas["bounds"]
    for entry in zones.values():
        x, y = entry["anchor"]
        assert 0 <= x <= bounds[0] and 0 <= y <= bounds[1]
    # On the small source atlas, independently check physical adjacency and
    # shore access. The *schematic* Western Eurasia graph has no such proof.
    if atlas.get("sea_zones", []):
        physical = {
            z["id"]: unary_union([Polygon(part) for part in z["parts"]])
            for z in atlas["sea_zones"]
        }
        assert set(zones) == set(physical)
        for zone_id, entry in zones.items():
            assert physical[zone_id].covers(Point(entry["anchor"]))
        for a, b in naval["links"]:
            assert physical[a].distance(physical[b]) < 0.2, (a, b)
        for entry in ports.values():
            cell = unary_union([Polygon(part) for part in cells[entry["province"]]["parts"]])
            for zone_id in entry["zones"]:
                assert cell.distance(physical[zone_id]) < 0.2, (entry["province"], zone_id)
        land = {frozenset(edge) for edge in scenario["land_routes"]}
        for link in atlas["sea_links"]:
            assert not link["navigable"] and frozenset((link["a"], link["b"])) not in land
    print(f"NAVAL GRAPH: PASS ({len(zones)} strategic zones, {len(links)} links, {len(ports)} authored ports; "
          f"physical shore audit: {'yes' if atlas.get('sea_zones') else 'schematic / NOT VERIFIED'})")


def main():
    atlas = load("data/maps/atlas_marmara_1444.json")
    scenario = load("data/scenarios/marmara_1444.json")
    cities = load("data/scenarios/marmara_1444_cities.json")
    assert atlas["schema_version"] == scenario["schema_version"] == 2
    assert atlas["id"] == scenario["id"] == "marmara_source_1444"
    assert len(atlas["provinces"]) == len(scenario["provinces"]) == len(cities["provinces"]) == 11
    assert atlas["sources"]["cliopatria"]["license"] == "CC BY 4.0"
    assert atlas["sources"]["cliopatria"]["license_url"] == "https://creativecommons.org/licenses/by/4.0/"
    assert atlas["sources"]["excluded_polities"] == [{
        "name": "Republic of Genoa", "period": [1440, 1449],
        "note": "outside the two-country playable slice; not reassigned"}]
    assert set(atlas["continents"]) == {"europe", "asia"}
    assert set(atlas["sources"]["git_blobs"]) == {
        "cliopatria-v0.2.2.zip", "ne_10m_admin_1_states_provinces.geojson",
        "ne_10m_geography_marine_polys.geojson", "ne_10m_land.geojson"}
    country_sources = {c["id"]: c["source_polity"] for c in scenario["countries"]}
    owners = {p["id"]: p for p in scenario["provinces"]}
    shapes = {}
    overview_shapes = {}
    for cell in atlas["provinces"]:
        cell_id = cell["id"]
        assert cell_id not in shapes and cell_id in owners
        assert len(cell["parts"]) == len(cell["overview_parts"]) == 1
        high, low = Polygon(cell["parts"][0]), Polygon(cell["overview_parts"][0])
        assert high.is_valid and low.is_valid and high.area > 0 and low.area > 0
        assert high.contains(Point(cell["anchor"]))
        assert abs(high.area - low.area) / high.area < 0.02
        assert cell["continent"] in atlas["continents"]
        assert cell["source"]["period"][0] <= 1444 <= cell["source"]["period"][1]
        assert cell["source"]["political_name"] == country_sources[owners[cell_id]["owner"]]
        assert owners[cell_id]["administrative_status"] == "modern_reference_cell_not_1444_province"
        assert owners[cell_id]["source_cell"] == cell_id
        assert len(cities["provinces"][cell_id]) == 2
        shapes[cell_id], overview_shapes[cell_id] = high, low
    assert set(shapes) == set(owners)
    assert coverage_is_valid(list(shapes.values()))
    assert coverage_is_valid(list(overview_shapes.values()))

    # Recompute *all* projected polygon pair adjacencies; do not trust a
    # hand-authored graph or only compare route JSON to atlas JSON.
    computed = {}
    for (a, ga), (b, gb) in combinations(shapes.items(), 2):
        assert ga.intersection(gb).area < 1e-5, f"Overlapping cells: {a}, {b}"
        shared = ga.boundary.intersection(gb.boundary).length
        if shared > 1.0:  # 0.005 degrees at 200px/degree
            computed[frozenset((a, b))] = shared
            ca = next(e["continent"] for e in atlas["provinces"] if e["id"] == a)
            cb = next(e["continent"] for e in atlas["provinces"] if e["id"] == b)
            assert ca == cb, f"Cross-water land edge: {a}, {b}"
    declared = {frozenset((e["a"], e["b"])) for e in atlas["land_edges"]}
    routes = {frozenset(pair) for pair in scenario["land_routes"]}
    frontiers = {frozenset((e["a"], e["b"])) for e in atlas["frontiers"]}
    assert len(computed) == len(declared) == len(routes) == len(frontiers) == 10
    assert declared == routes == frontiers == set(computed), "Graph must equal independently computed geometry"
    zones = {zone["id"] for zone in atlas["sea_zones"]}
    assert len(zones) == 5
    for link in atlas["sea_links"]:
        assert link["zone"] in zones and not link["navigable"]
        assert frozenset((link["a"], link["b"])) not in declared
        assert shapes[link["a"]].intersection(shapes[link["b"]]).area == 0
    assert frozenset(("istanbul_byz", "istanbul_as_ot")) not in declared
    assert frozenset(("canakkale_eu_ot", "canakkale_as_ot")) not in declared
    # A real-world city marker lies outside the coarse dated political
    # coverage; the hole is not painted with invented political ownership.
    missing_city = Point((28.9784 - 25) * 200, (42.5 - 41.0082) * 200)
    assert all(not geometry.covers(missing_city) for geometry in shapes.values())
    check_naval_graph(scenario, atlas, "data/naval/marmara_source_1444.json")
    check_naval_graph(
        load("data/scenarios/1444.json"), load("data/maps/atlas_1444.json"),
        "data/naval/western_eurasia_1444.json"
    )
    print("HISTORICAL ATLAS TOPOLOGY: PASS (11 cells, 10 geometric land edges, 3 distinct sea links)")


if __name__ == "__main__":
    main()
