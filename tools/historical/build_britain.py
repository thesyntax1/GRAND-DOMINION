#!/usr/bin/env python3
"""Build the optional 1444 Great Britain mainland polity slice, offline.

Inputs are pinned Git blobs in .local/historical; no source dataset or GIS
library is read by the game at runtime. See tools/historical/README.md.
"""

import argparse
import json
from itertools import combinations
from pathlib import Path
from zipfile import ZipFile

import ijson
from shapely import coverage_is_valid, coverage_simplify
from shapely.geometry import Point, box, shape
from shapely.ops import unary_union

from build_marmara import git_blob_sha, lines, polygons

ROOT = Path(__file__).resolve().parents[2]
CONFIG = Path(__file__).with_name("britain_config.json")
SOURCES = {
    "cliopatria-v0.2.2.zip": "9957104d328475236a292584349d7170aba016d4",
    "ne_10m_land.geojson": "2d76878175b8054acd9c5a52917ee9ea59a36fc5",
    "ne_10m_geography_marine_polys.geojson": "bea6b3567d415123ca75123c2aa1619076bf2250",
    "ne_10m_populated_places.geojson": "376fb028c390a7a23213800ae4babaa6f534a0f3",
}
# A multi-polygon polity can include tiny disconnected GIS slivers. Omit,
# explicitly record and NEVER reallocate them to another owner.
MIN_COMPONENT_AREA = 0.001  # square degrees, not sq km


def build(config, source_dir):
    for filename, expected in SOURCES.items():
        path = source_dir / filename
        assert path.is_file(), f"Missing {path}; see tools/historical/README.md"
        assert git_blob_sha(path) == expected, f"Wrong Git blob: {filename}"
    extent = config["extent"]
    window = box(*extent)
    width, height = config["bounds"]
    assert config["source_year"] == config["start_date"]["year"] == 1444
    assert set(c["id"] for c in config["countries"]) == {"england", "scotland"}
    assert set(c["id"] for c in config["provinces"]) == {"england_main", "scotland_main"}

    def pixel(coords):
        lon, lat = coords
        return [round((lon - extent[0]) * width / (extent[2] - extent[0]), 1),
                round((extent[3] - lat) * height / (extent[3] - extent[1]), 1)]

    def path(coords, minimum=3):
        result = []
        for coords_pair in coords:
            vertex = pixel(coords_pair)
            if not result or vertex != result[-1]:
                result.append(vertex)
        if len(result) > 1 and result[0] == result[-1]:
            result.pop()
        assert len(set(map(tuple, result))) >= minimum, "Geometry collapsed at pixel precision"
        return result

    def drawable(geometry):
        return [path(piece.exterior.coords) for piece in polygons(geometry)
                if piece.area >= MIN_COMPONENT_AREA]

    # Find the largest *single* modern physical land component, not the whole
    # UK, a buffered political boundary or any offshore island.
    with (source_dir / "ne_10m_land.geojson").open("rb") as stream:
        land = unary_union([
            geom.intersection(window)
            for feature in ijson.items(stream, "features.item", use_float=True)
            if (geom := shape(feature["geometry"])).intersects(window)
        ])
    main_island = max(polygons(land), key=lambda part: part.area)
    assert main_island.is_valid and not main_island.interiors
    assert 29.93 < main_island.area < 29.95, "Physical component changed: re-audit"

    countries = {country["source_name"]: country for country in config["countries"]}
    records = {}
    excluded = {}
    with ZipFile(source_dir / "cliopatria-v0.2.2.zip") as archive:
        with archive.open("cliopatria.geojson") as stream:
            for feature in ijson.items(stream, "features.item", use_float=True):
                props = feature["properties"]
                if (props.get("Type") != "POLITY" or
                        not props["FromYear"] <= config["source_year"] <= props["ToYear"]):
                    continue
                geom = shape(feature["geometry"])
                if not geom.intersects(main_island):
                    continue
                geom = geom.intersection(main_island)
                if geom.area <= 0.00001:
                    continue
                name = props["Name"]
                target = records if name in countries else excluded
                assert name not in target, f"Ambiguous source record: {name}"
                target[name] = (props, geom)
    assert set(records) == set(countries), "Source polity missing"
    # Parent explicitly includes England and an Irish component, so assigning
    # both the parent and child to provinces would double-claim the same land.
    assert set(excluded) == {"(Kingdom of England)"}, "Unreviewed polity on main island"
    assert "Kingdom of England" in excluded["(Kingdom of England)"][0]["Components"].split(";")
    assert records["Kingdom of England"][0]["MemberOf"] == "(Kingdom of England)"
    assert excluded["(Kingdom of England)"][1].symmetric_difference(
        records["Kingdom of England"][1]
    ).area < 0.000001, "Parent overlap changed"

    owned = {}
    omitted = {}
    for name, country in countries.items():
        props, political = records[name]
        assert [props["FromYear"], props["ToYear"]] == country["source_period"]
        assert props["MemberOf"] == country["source_member_of"]
        pieces = sorted(polygons(political), key=lambda piece: -piece.area)
        kept = [piece for piece in pieces if piece.area >= MIN_COMPONENT_AREA]
        dropped = [piece for piece in pieces if piece.area < MIN_COMPONENT_AREA]
        assert len(kept) == 1 and all(not piece.interiors for piece in kept), name
        owned[country["id"]] = kept[0]
        omitted[country["id"]] = round(sum(part.area for part in dropped), 8)
    assert coverage_is_valid(list(owned.values()))
    assert owned["england"].intersection(owned["scotland"]).area < 1e-8
    uncovered = main_island.difference(unary_union(list(owned.values())))
    assert 0.37 < uncovered.area < 0.38, "Unowned area changed: re-audit"

    # Include the *unowned* physical remainder in the same coverage while
    # simplifying. Otherwise independently simplified political/shore edges
    # can paint small coloured bands out into the sea (or into neutral land).
    raw = [owned[c["id"]] for c in config["countries"]] + [uncovered]
    assert coverage_is_valid(raw)
    precise = coverage_simplify(raw, 0.002, simplify_boundary=True)
    overview = coverage_simplify(raw, 0.012, simplify_boundary=True)
    for result in (precise, overview):
        assert coverage_is_valid(result)
        for original, piece in zip(raw, result):
            assert piece.is_valid and original.symmetric_difference(piece).area < 0.04, \
                "LOD displaced source too far"
        for piece in result[:2]:
            assert piece.geom_type == "Polygon" and not piece.interiors
        assert unary_union(result).geom_type == "Polygon"
    shared = owned["england"].boundary.intersection(owned["scotland"].boundary)
    assert shared.length > 1.5 and shared.length < 1.55, "Source frontier changed"
    edges = [{"a": "england_main", "b": "scotland_main",
              "shared_length_degrees": round(shared.length, 5)}]
    frontiers = [{"a": edges[0]["a"], "b": edges[0]["b"],
                  "paths": [path(line.coords, 2) for line in lines(shared.simplify(0.002))
                            if line.length >= 0.003],
                  "overview_paths": [path(line.coords, 2) for line in lines(shared.simplify(0.012))
                                     if line.length >= 0.003]}]
    assert frontiers[0]["paths"] and frontiers[0]["overview_paths"]
    assert len({frozenset((edge["a"], edge["b"])) for edge in edges}) == len(edges)

    places_wanted = {entry[3] for province in config["provinces"] for entry in province["cities"]}
    assert places_wanted == {"London", "Edinburgh", "Southampton", "Dundee"}
    places = {}
    with (source_dir / "ne_10m_populated_places.geojson").open("rb") as stream:
        for feature in ijson.items(stream, "features.item", use_float=True):
            props = feature["properties"]
            name = props.get("NAME")
            if name not in places_wanted or props.get("ADM0NAME") != "United Kingdom":
                continue
            assert name not in places and feature["geometry"]["type"] == "Point", name
            places[name] = Point(feature["geometry"]["coordinates"])
    assert set(places) == places_wanted
    for country in config["countries"]:
        assert owned[country["id"]].covers(places[country["capital_place"]])
    for province in config["provinces"]:
        for city in province["cities"]:
            assert owned[province["owner"]].covers(places[city[3]]), (
                city[3], "Outside source political footprint; do not invent ownership"
            )

    marine_source = {}
    wanted_seas = {sea["source_name"] for sea in config["seas"]}
    with (source_dir / "ne_10m_geography_marine_polys.geojson").open("rb") as stream:
        for feature in ijson.items(stream, "features.item", use_float=True):
            name = feature["properties"].get("name")
            if name in wanted_seas:
                assert name not in marine_source
                marine_source[name] = (feature["properties"]["featurecla"],
                                       shape(feature["geometry"]).intersection(window))
    assert set(marine_source) == wanted_seas
    sea_names = {sea["id"]: sea["source_name"] for sea in config["seas"]}
    a, b = [marine_source[sea_names[sea_id]][1] for sea_id in ("english_channel", "north_sea")]
    # Shared water boundary, NOT inferred from administrative border or map labels.
    assert a.distance(b) < 1e-8 and a.boundary.intersection(b.boundary).length > 0.4
    assert a.intersection(b).area < 1e-8
    marine = []
    for sea in config["seas"]:
        kind, geometry = marine_source[sea["source_name"]]
        assert geometry.is_valid and geometry.area > 1
        marine.append({"id": sea["id"], "name": sea["name"], "kind": kind,
                       "anchor": pixel(geometry.representative_point().coords[0]),
                       "parts": drawable(geometry.simplify(0.002, preserve_topology=True))})
    for port in config["ports"]:
        province = next(cell for cell in config["provinces"] if cell["id"] == port["province"])
        city = next(city for city in province["cities"] if city[0] == port["city"])
        point = places[city[3]]
        assert city[1] == "port" and point.distance(main_island.boundary) < 0.05
        assert point.distance(marine_source[sea_names[port["zone"]]][1]) < 0.04, port
        assert port["initial_level"] == 1 and port["historical_evidence"].startswith("https://")
        assert "1444" in port["historical_confidence"], "Declare the limit of the dated port evidence"

    cell_geo = {c["id"]: owned[c["id"]] for c in config["countries"]}
    atlas_cells, scenario_cells, city_catalog, city_points = [], [], {}, []
    for province in config["provinces"]:
        country = next(c for c in config["countries"] if c["id"] == province["owner"])
        id_ = province["id"]
        footprint = cell_geo[country["id"]]
        index = list(c["id"] for c in config["countries"]).index(country["id"])
        drawn = precise[index]
        mini = overview[index]
        anchor = pixel(drawn.representative_point().coords[0])
        assert drawn.buffer(0.001).covers(places[country["capital_place"]])
        atlas_cells.append({
            "id": id_, "anchor": anchor,
            "bbox": [pixel((drawn.bounds[0], drawn.bounds[3])),
                     pixel((drawn.bounds[2], drawn.bounds[1]))],
            "parts": drawable(drawn), "overview_parts": drawable(mini),
            "continent": "europe",
            "source": {
                "political_name": country["source_name"], "period": country["source_period"],
                "land_mask": "Natural Earth 10m modern main island, not 1444 coastline",
                "confidence": "approximate period polity footprint; NOT a 1444 county/admin border"
            }
        })
        scenario_cells.append({
            "id": id_, "name": province["name"], "owner": country["id"],
            "administrative_status": "polity_footprint_not_admin_province", "source_cell": id_,
            **{key: province[key] for key in
               ("population", "production", "terrain", "infrastructure", "fort")},
        })
        assert len(province["cities"]) == 2 and province["cities"][0][1] == "town"
        city_catalog[id_] = [city[:3] for city in province["cities"]]
        for i, city in enumerate(province["cities"]):
            assert footprint.covers(places[city[3]])
            city_points.append({
                "city_id": f"{id_}:{i}", "modern_place": city[3],
                "point": pixel(places[city[3]].coords[0]),
                "coordinate_source": "Natural Earth 10m populated places (modern point)",
                "confidence": "modern geographic point; not 1444 settlement extent or census"
            })

    coast = unary_union(precise)
    coast_overview = unary_union(overview)
    attribution = {
        "cliopatria": {
            "credit": "Seshat Global History Databank / Cliopatria contributors",
            "version": "v0.2.2", "license": "CC BY 4.0",
            "license_url": "https://creativecommons.org/licenses/by/4.0/",
            "url": "https://github.com/Seshat-Global-History-Databank/cliopatria",
            "modifications": "inclusive 1444 POLITY period, excluded composite record, main-island intersection, omitted micro-components, coverage-preserving LOD"
        },
        "natural_earth": {
            "credit": "Natural Earth Vector", "license": "public domain",
            "url": "https://github.com/nvkelso/natural-earth-vector",
            "use": "modern mainland coast, modern city points and physical marine zones; not historical borders"
        },
        "git_blobs": SOURCES,
        "excluded_polities": [{"name": "(Kingdom of England)", "period": [1440, 1449],
                               "reason": "composite contains child Kingdom of England; no double ownership"}],
        "coverage": {"main_island_area_deg2": round(main_island.area, 8),
                     "unowned_area_deg2": round(uncovered.area, 8),
                     "omitted_micro_components_deg2": omitted,
                     "note": "Unclaimed and omitted land remains neutral; degrees squared are not km squared."},
        "capital_evidence": {c["id"]: c["capital_evidence"] for c in config["countries"]},
        "capital_confidence": {c["id"]: c["capital_confidence"] for c in config["countries"]},
        "port_evidence": {p["city"]: p["historical_evidence"] for p in config["ports"]},
        "port_confidence": {p["city"]: p["historical_confidence"] for p in config["ports"]},
        "city_evidence": ({c["capital_city"]: c["capital_evidence"] for c in config["countries"]}
                          | {p["city"]: p["historical_evidence"] for p in config["ports"]}),
        "city_confidence": ({c["capital_city"]: c["capital_confidence"] for c in config["countries"]}
                            | {p["city"]: p["historical_confidence"] for p in config["ports"]})
    }
    atlas = {
        "schema_version": 2, "id": config["id"], "bounds": config["bounds"],
        "coordinate_system": "EPSG:4326 lon/lat -> linear local pixel extent (not equal-area)",
        "world_extent": [-180, -90, 180, 90], "geo_extent": extent,
        "continents": ["europe"], "land": [path(coast.exterior.coords)],
        "land_overview": [path(coast_overview.exterior.coords)],
        "lakes": [], "lod": {"overview_below_zoom": 0.85,
                              "precise_tolerance_deg": 0.002, "overview_tolerance_deg": 0.012},
        "sea_zones": marine, "sea_links": [], "provinces": atlas_cells,
        "city_points": city_points, "frontiers": frontiers, "land_edges": edges,
        "sources": attribution,
    }
    scenario = {
        "schema_version": 2, "id": config["id"], "title": config["title"],
        "description": config["description"], "start_date": config["start_date"],
        "map": "res://data/maps/atlas_britain_1444.json",
        "cities": "res://data/scenarios/britain_1444_cities.json",
        "events": "res://data/events/britain_1444.json",
        "naval_map": "res://data/naval/britain_polity_1444.json",
        "countries": [
            {key: country[key] for key in
             ("id", "name", "short_name", "color", "capital", "capital_city",
              "government", "treasury", "tax_rate", "stability")}
            | {"source_polity": country["source_name"]}
            for country in config["countries"]
        ],
        "provinces": scenario_cells,
        "land_routes": [[e["a"], e["b"]] for e in edges],
        "strait_routes": [], "starting_armies": config["starting_armies"],
        "starting_relations": config["starting_relations"],
        "balance_note": "Population, production, terrain, infrastructure, fort, market levels, treasury and armies are authored game balance, NOT a 1444 census/levy/port inventory. No historical relation score was assigned. Two gameplay provinces depict the approximate polity footprints, NOT historical counties."
    }
    naval = {
        "schema_version": 1, "scenario_id": config["id"],
        "scope_note": "Authored playable English Channel <-> North Sea corridor: physical sea areas share a boundary and Southampton/Dundee have historically documented medieval maritime roles. NOT proof of a specific 1444 voyage, fleet or port capacity; sea graph never grants a land route.",
        "zones": [{"id": zone["id"], "name": zone["name"], "anchor": zone["anchor"]}
                  for zone in marine],
        "links": [["english_channel", "north_sea"]],
        "ports": [{"province": port["province"], "zones": [port["zone"]],
                   "initial_level": port["initial_level"],
                   "historical_evidence": port["historical_evidence"],
                   "historical_confidence": port["historical_confidence"],
                   "accuracy": "medieval maritime role supported or inferred; level is game balance"}
                  for port in config["ports"]]
    }
    return {
        "data/maps/atlas_britain_1444.json": atlas,
        "data/scenarios/britain_1444.json": scenario,
        "data/scenarios/britain_1444_cities.json": {
            "schema_version": 1, "provinces": city_catalog,
            "note": "Named places and modern point positions have sources; all city populations and market levels are game balance."
        },
        "data/naval/britain_polity_1444.json": naval,
        "data/events/britain_1444.json": {"schema_version": 1, "events": []},
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, default=ROOT / ".local/historical")
    parser.add_argument("--check", action="store_true", help="Compare generated data to committed outputs")
    args = parser.parse_args()
    config = json.loads(CONFIG.read_text(encoding="utf-8"))
    for relative, data in build(config, args.source_dir).items():
        destination = ROOT / relative
        rendered = json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n"
        if args.check:
            assert destination.read_text(encoding="utf-8") == rendered, f"Stale {relative}"
        else:
            destination.parent.mkdir(parents=True, exist_ok=True)
            destination.write_text(rendered, encoding="utf-8")
        print(f"{'CHECK' if args.check else 'BUILT'} {relative} ({len(rendered.encode('utf-8'))} bytes)")


if __name__ == "__main__":
    main()
