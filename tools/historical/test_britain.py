#!/usr/bin/env python3
"""Independent checks of the shipped 1444 Britain political/sea atlas.

Works without large original inputs in CI. For source-SHA and full
reconstruction, also run build_britain.py --check with pinned Git blobs.
"""

import json
from pathlib import Path

from shapely import coverage_is_valid
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union

ROOT = Path(__file__).resolve().parents[2]


def load(relative):
    return json.loads((ROOT / relative).read_text(encoding="utf-8"))


def shapes(entries, key):
    return {entry["id"]: unary_union([Polygon(part) for part in entry[key]]) for entry in entries}


def main():
    scenario = load("data/scenarios/britain_1444.json")
    atlas = load("data/maps/atlas_britain_1444.json")
    cities = load("data/scenarios/britain_1444_cities.json")
    naval = load("data/naval/britain_polity_1444.json")
    events = load("data/events/britain_1444.json")
    index = load("data/historical/campaign_index.json")
    assert scenario["id"] == atlas["id"] == naval["scenario_id"] == "britain_polity_1444"
    assert scenario["schema_version"] == atlas["schema_version"] == 2
    assert scenario["start_date"] == {"year": 1444, "month": 1, "day": 1}
    assert len(index["snapshots"]) == 2 and {s["id"] for s in index["snapshots"]} == {
        "marmara_source_1444", "britain_polity_1444"
    }
    snapshot = next(s for s in index["snapshots"] if s["id"] == scenario["id"])
    assert snapshot["date"] == scenario["start_date"]
    assert snapshot["atlas"] == scenario["map"]
    assert snapshot["scenario"] == "res://data/scenarios/britain_1444.json"
    assert events == {"schema_version": 1, "events": []}, "No invented historical event"
    assert {c["id"]: c["capital"] for c in scenario["countries"]} == snapshot["capitals"]
    assert {p["id"]: p["owner"] for p in scenario["provinces"]} == snapshot["initial_owners"]
    assert set(snapshot["initial_owners"]) == {"england_main", "scotland_main"}
    assert all(p["administrative_status"] == "polity_footprint_not_admin_province"
               for p in scenario["provinces"])
    assert [entry["source"]["period"] for entry in atlas["provinces"]] == [[1440, 1449], [1344, 1474]]
    assert [entry["source"]["political_name"] for entry in atlas["provinces"]] == [
        "Kingdom of England", "Kingdom of Scotland"
    ]
    credit = atlas["sources"]
    assert credit["cliopatria"]["license"] == "CC BY 4.0"
    assert credit["cliopatria"]["license_url"] == "https://creativecommons.org/licenses/by/4.0/"
    assert "Seshat" in credit["cliopatria"]["credit"] and credit["natural_earth"]["license"] == "public domain"
    assert len(credit["git_blobs"]) == 4 and all(len(sha) == 40 for sha in credit["git_blobs"].values())
    assert credit["excluded_polities"] == [{"name": "(Kingdom of England)", "period": [1440, 1449],
                                             "reason": "composite contains child Kingdom of England; no double ownership"}]
    assert 0.37 < credit["coverage"]["unowned_area_deg2"] < 0.38
    assert sum(credit["coverage"]["omitted_micro_components_deg2"].values()) < 0.001

    precise = shapes(atlas["provinces"], "parts")
    overview = shapes(atlas["provinces"], "overview_parts")
    assert set(precise) == set(overview) == set(snapshot["initial_owners"])
    for cells in (precise, overview):
        assert coverage_is_valid(list(cells.values()))
        assert all(cell.is_valid and cell.geom_type == "Polygon" for cell in cells.values())
        assert cells["england_main"].intersection(cells["scotland_main"]).area < 0.0001
        assert cells["england_main"].boundary.intersection(cells["scotland_main"].boundary).length > 125
    land = Polygon(atlas["land"][0])
    land_overview = Polygon(atlas["land_overview"][0])
    assert land.is_valid and land_overview.is_valid
    assert 232000 < land.area < 237000  # pixel², not historical surface area
    assert 2500 < land.difference(unary_union(list(precise.values()))).area < 3400
    assert unary_union(list(precise.values())).difference(land).area < 0.1
    assert unary_union(list(overview.values())).difference(land_overview).area < 0.1
    assert abs(precise["england_main"].area - overview["england_main"].area) < 500
    assert abs(precise["scotland_main"].area - overview["scotland_main"].area) < 500
    assert len(atlas["land_edges"]) == len(atlas["frontiers"]) == len(scenario["land_routes"]) == 1
    pair = frozenset(scenario["land_routes"][0])
    assert pair == frozenset(("england_main", "scotland_main"))
    edge = atlas["land_edges"][0]
    frontier = atlas["frontiers"][0]
    assert pair == frozenset((edge["a"], edge["b"])) == frozenset((frontier["a"], frontier["b"]))
    assert 1.5 < edge["shared_length_degrees"] < 1.55
    drawn_frontier = unary_union([LineString(path) for path in frontier["paths"]])
    shared = precise["england_main"].boundary.intersection(precise["scotland_main"].boundary)
    assert drawn_frontier.hausdorff_distance(shared) < 0.2, "Drawn border must follow actual shared polygon edge"

    assert len(atlas["city_points"]) == 4 and set(cities["provinces"]) == set(precise)
    expected_modern = {"London": (-0.118668, 51.501941),
                       "Southampton": (-1.399977, 50.900031),
                       "Edinburgh": (-3.219091, 55.948328),
                       "Dundee": (-3.000008, 56.470389)}
    places = {entry["modern_place"]: entry for entry in atlas["city_points"]}
    assert set(places) == set(expected_modern)
    assert {c["capital_city"] for c in scenario["countries"]} == {"Londra", "Edinburgh"}
    west, south, east, north = atlas["geo_extent"]
    width, height = atlas["bounds"]
    for name, (lon, lat) in expected_modern.items():
        entry = places[name]
        px, py = entry["point"]
        assert abs(px - (lon - west) * width / (east - west)) < 0.06
        assert abs(py - (north - lat) * height / (north - south)) < 0.06
        province, index_str = entry["city_id"].split(":")
        assert index_str in ("0", "1") and precise[province].contains(Point(px, py))
        assert land.covers(Point(px, py))
        assert "modern" in entry["confidence"].lower()
        evidence_name = "Londra" if name == "London" else name
        assert credit["city_evidence"][evidence_name].startswith("https://")
        assert credit["city_confidence"][evidence_name]
    assert cities["provinces"]["england_main"] == [["Londra", "town", 1], ["Southampton", "port", 1]]
    assert cities["provinces"]["scotland_main"] == [["Edinburgh", "town", 1], ["Dundee", "port", 1]]

    sea = shapes(atlas["sea_zones"], "parts")
    assert set(sea) == {"english_channel", "north_sea"}
    assert sea["english_channel"].is_valid and sea["north_sea"].is_valid
    assert sea["english_channel"].distance(sea["north_sea"]) < 0.2
    assert not atlas["sea_links"], "There is a land edge; no false strait or duplicate sea land pair"
    assert naval["links"] == [["english_channel", "north_sea"]]
    assert {z["id"] for z in naval["zones"]} == set(sea)
    assert len(naval["ports"]) == 2 and set(p["province"] for p in naval["ports"]) == set(precise)
    for port in naval["ports"]:
        zone_id = port["zones"][0]
        city_name = "Southampton" if port["province"] == "england_main" else "Dundee"
        assert zone_id == ("english_channel" if city_name == "Southampton" else "north_sea")
        assert Point(places[city_name]["point"]).distance(sea[zone_id]) < 5
        assert port["initial_level"] == 1 and "game balance" in port["accuracy"]
        assert port["historical_confidence"] == credit["port_confidence"][city_name]
        assert port["historical_evidence"] == credit["port_evidence"][city_name]
    assert (ROOT / "data/maps/atlas_britain_1444.json").stat().st_size < 350_000
    print("BRITAIN TOPOLOGY: PASS (2 period polity footprints; 0 overlaps; neutral gaps; "
          "4 sourced modern points; 1 land border; 2 adjacent seas/ports; two LODs; no runtime GIS)")


if __name__ == "__main__":
    main()
