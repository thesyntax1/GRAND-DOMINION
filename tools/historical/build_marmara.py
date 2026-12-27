#!/usr/bin/env python3
"""Offline, reproducible source clipping for the optional Boğazlar reference slice.

Sources are pinned Git blobs, not downloaded at runtime. This is deliberately a
regional fixture, not a generator of 1444 administrative boundaries worldwide.
Run: python -m pip install -r tools/historical/requirements.txt
     python tools/historical/build_marmara.py --source-dir .local/historical
"""

import argparse
import hashlib
import json
from itertools import combinations
from pathlib import Path
from zipfile import ZipFile

import ijson
from shapely import coverage_is_valid, coverage_simplify
from shapely.geometry import Point, box, shape
from shapely.ops import unary_union

ROOT = Path(__file__).resolve().parents[2]
CONFIG = Path(__file__).with_name("marmara_config.json")
# Git object hashes, NOT unversioned download URLs. Altering a source requires
# re-auditing the component rules, geography and attribution before rebuilding.
SOURCES = {
    "cliopatria-v0.2.2.zip": "9957104d328475236a292584349d7170aba016d4",
    "ne_10m_admin_1_states_provinces.geojson": "4a8438f98ac7dfec7dc1739b1eaf91398ad33f22",
    "ne_10m_land.geojson": "2d76878175b8054acd9c5a52917ee9ea59a36fc5",
    "ne_10m_geography_marine_polys.geojson": "bea6b3567d415123ca75123c2aa1619076bf2250",
}
MARINE_NAMES = {
    "Black Sea": ("black_sea", "Karadeniz"),
    "Aegean Sea": ("aegean_sea", "Ege Denizi"),
    "Sea of Marmara": ("sea_of_marmara", "Marmara Denizi"),
    "Bosporus": ("bosporus", "Boğaziçi"),
    "Dardanelles": ("dardanelles", "Çanakkale Boğazı"),
}


def git_blob_sha(path):
    h = hashlib.sha1()
    h.update(b"blob %d\0" % path.stat().st_size)
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def polygons(geometry):
    if geometry.is_empty:
        return []
    if geometry.geom_type == "Polygon":
        return [geometry]
    if geometry.geom_type in ("MultiPolygon", "GeometryCollection"):
        return [piece for child in geometry.geoms for piece in polygons(child)]
    return []


def lines(geometry):
    if geometry.is_empty:
        return []
    if geometry.geom_type in ("LineString", "LinearRing"):
        return [geometry]
    if geometry.geom_type in ("MultiLineString", "GeometryCollection"):
        return [piece for child in geometry.geoms for piece in lines(child)]
    return []


def build(config, source_dir):
    for filename, expected in SOURCES.items():
        path = source_dir / filename
        assert path.is_file(), f"Missing {path}; see tools/historical/README.md"
        actual = git_blob_sha(path)
        assert actual == expected, f"Wrong Git blob {filename}: {actual}, expected {expected}"
    extent = config["extent"]
    window = box(*extent)
    width, height = config["bounds"]

    def pixel(point):
        x, y = point
        return [round((x - extent[0]) * width / (extent[2] - extent[0]), 1),
                round((extent[3] - y) * height / (extent[3] - extent[1]), 1)]

    def path(coords, minimum=3):
        vertices = [pixel(point) for point in coords]
        # Godot polygons are open rings. Remove duplicate points after quantizing.
        result = []
        for vertex in vertices:
            if not result or vertex != result[-1]:
                result.append(vertex)
        if len(result) > 1 and result[0] == result[-1]:
            result.pop()
        assert len(set(map(tuple, result))) >= minimum, "Polygon collapsed at atlas precision"
        return result

    def drawable(geometry, tolerance=0.002):
        return [path(p.exterior.coords) for p in polygons(geometry.simplify(tolerance, preserve_topology=True))
                if p.area > 0.00005]

    # Stream the historical ZIP: do not load the world database or ship it in
    # the game. Only records whose inclusive period spans the chosen year count.
    polity = {}
    excluded_polity = {}
    selected_names = {country["source_name"] for country in config["countries"]}
    with ZipFile(source_dir / "cliopatria-v0.2.2.zip") as archive:
        with archive.open("cliopatria.geojson") as stream:
            for feature in ijson.items(stream, "features.item", use_float=True):
                props = feature["properties"]
                if (props.get("Type") != "POLITY" or
                        not props["FromYear"] <= config["source_year"] <= props["ToYear"]):
                    continue
                geometry = shape(feature["geometry"])
                if not geometry.intersects(window):
                    continue
                clipped = geometry.intersection(window)
                if clipped.area < 1e-7:
                    continue
                name = props["Name"]
                destination = polity if name in selected_names else excluded_polity
                assert name not in destination, f"Ambiguous polity record: {name}"
                destination[name] = (clipped, [props["FromYear"], props["ToYear"]])
    assert set(polity) == selected_names, "Missing historical coverage"
    # The third overlapping-period polity in this window is real source data,
    # not a license to claim its pieces for the two playable countries.
    assert set(excluded_polity) == {"Republic of Genoa"}, "Re-audit all excluded polities"
    for (a, (ga, _)), (b, (gb, _)) in combinations(
            list(polity.items()) + list(excluded_polity.items()), 2):
        assert ga.intersection(gb).area < 1e-7, f"Overlapping political sources: {a} / {b}"

    # Modern coastlines only constrain drawing to land; they do NOT expand a
    # polity into unassigned territory or across the waterways.
    with (source_dir / "ne_10m_land.geojson").open("rb") as stream:
        land = unary_union([geom.intersection(window)
                            for feature in ijson.items(stream, "features.item", use_float=True)
                            if (geom := shape(feature["geometry"])).intersects(window)])
    assert land.is_valid and not land.is_empty
    admin = {}
    wanted = {cell["source_name"] for cell in config["admin1"]}
    with (source_dir / "ne_10m_admin_1_states_provinces.geojson").open("rb") as stream:
        for feature in ijson.items(stream, "features.item", use_float=True):
            props = feature["properties"]
            if props.get("admin") == "Turkey" and props.get("name") in wanted:
                name = props["name"]
                assert name not in admin, f"Duplicate modern reference cell: {name}"
                admin[name] = shape(feature["geometry"]).intersection(window)
    assert set(admin) == wanted, "Missing modern reference cells"

    cells = {}
    for region in config["admin1"]:
        for country in config["countries"]:
            polity_geom, years = polity[country["source_name"]]
            clipped = admin[region["source_name"]].intersection(polity_geom).intersection(land)
            if clipped.area < config["minimum_area_deg2"]:
                continue  # micro-overlap omitted, never merged into a different owner
            pieces = sorted((g for g in polygons(clipped) if g.area >= 0.01),
                            key=lambda g: -g.area)
            if not pieces:
                continue
            key = f'{region["id"]}:{country["id"]}'
            rules = config["component_rules"].get(key)
            if rules is None:
                assert len(pieces) == 1 and len(region["continent_ids"]) == 1, key
                rules = [{"id": f'{region["id"]}_{config["id_suffixes"][country["id"]]}',
                          "continent": region["continent_ids"][0], "display": region["display"]}]
            assert len(pieces) == len(rules), f"Re-audit split parts for {key}: {len(pieces)}"
            for piece, rule in zip(pieces, rules):
                if "expected_center" in rule:
                    assert piece.representative_point().distance(Point(*rule["expected_center"])) < 0.15, key
                assert not piece.interiors and piece.is_valid, f"Unhandled geometry hole in {key}"
                assert rule["continent"] in region["continent_ids"], key
                assert rule["id"] not in cells, rule["id"]
                cells[rule["id"]] = dict(geom=piece, country=country, region=region,
                                         rule=rule, period=years)
    assert len(cells) >= 10 and coverage_is_valid([entry["geom"] for entry in cells.values()]), \
        "Cells overlap or are missing; topology needs a source audit"
    # Simplify as ONE coverage so adjacent province edges stay coincident.
    simplified = coverage_simplify([entry["geom"] for entry in cells.values()], 0.002,
                                   simplify_boundary=True)
    for entry, geom in zip(cells.values(), simplified):
        assert geom.is_valid and len(polygons(geom)) == 1 and not polygons(geom)[0].interiors
        entry["draw_geom"] = geom
    assert coverage_is_valid(simplified)
    overview = coverage_simplify([entry["geom"] for entry in cells.values()], 0.012,
                                 simplify_boundary=True)
    assert coverage_is_valid(overview)
    for entry, geom in zip(cells.values(), overview):
        assert geom.is_valid and len(polygons(geom)) == 1 and not polygons(geom)[0].interiors
        entry["overview_geom"] = geom

    edges = []
    frontiers = []
    for (a, ca), (b, cb) in combinations(cells.items(), 2):
        shared = ca["geom"].boundary.intersection(cb["geom"].boundary)
        length = shared.length
        if length < 0.005:  # point contacts / micro-slivers are NOT land routes
            continue
        assert ca["rule"]["continent"] == cb["rule"]["continent"], \
            f"Cross-water land edge: {a} / {b}"
        # The actual geometry, not a distance-only neighbor table, defines the
        # route. Paths are simplified only after testing the real source edge.
        paths = [path(line.coords, minimum=2)
                 for line in lines(shared.simplify(0.002, preserve_topology=True))
                 if line.length >= 0.003]
        assert paths, f"No drawable shared boundary: {a}, {b}"
        edges.append({"a": a, "b": b, "shared_length_degrees": round(length, 5)})
        overview_paths = [path(line.coords, minimum=2)
                          for line in lines(shared.simplify(0.012, preserve_topology=True))
                          if line.length >= 0.003]
        frontiers.append({"a": a, "b": b, "paths": paths, "overview_paths": overview_paths})

    marine = []
    with (source_dir / "ne_10m_geography_marine_polys.geojson").open("rb") as stream:
        for feature in ijson.items(stream, "features.item", use_float=True):
            name = feature["properties"].get("name")
            if name not in MARINE_NAMES:
                continue
            geom = shape(feature["geometry"]).intersection(window)
            if geom.area <= 0.001:
                continue
            zone_id, label = MARINE_NAMES[name]
            anchor = geom.representative_point()
            marine.append({"id": zone_id, "name": label,
                           "kind": feature["properties"]["featurecla"],
                           "anchor": pixel(anchor.coords[0]),
                           "parts": drawable(geom, 0.002)})
    marine.sort(key=lambda z: z["id"])
    assert {m["id"] for m in marine} == {z[0] for z in MARINE_NAMES.values()}

    land_parts = []
    water_holes = []
    for piece in polygons(land.simplify(0.002, preserve_topology=True)):
        if piece.area > 0.0001:
            land_parts.append(path(piece.exterior.coords))
            for hole in piece.interiors:
                water_holes.append(path(hole.coords))

    attribution = {
        "cliopatria": {
            "credit": "Seshat Global History Databank / Cliopatria contributors",
            "version": "v0.2.2", "license": "CC BY 4.0",
            "license_url": "https://creativecommons.org/licenses/by/4.0/",
            "url": "https://github.com/Seshat-Global-History-Databank/cliopatria",
            "modifications": "1444 dönem filtreleme, bölge/kara kesimi, ADM1 referans hücresi ve topoloji sadeleştirmesi"
        },
        "natural_earth": {"credit": "Natural Earth Vector", "license": "public domain",
                          "url": "https://github.com/nvkelso/natural-earth-vector",
                          "use": "modern coast/land, modern ADM1 reference cells, physical marine zones"},
        "git_blobs": SOURCES,
        "excluded_polities": [{"name": name, "period": period,
            "note": "outside the two-country playable slice; not reassigned"}
            for name, (_, period) in excluded_polity.items()],
    }
    atlas_cells = []
    scenario_cells = []
    cities = {}
    balance_overrides = config.get("balance_overrides", {})
    assert set(balance_overrides) <= set(cells), "Balance overrides must refer to existing cells"
    for cell_id, entry in cells.items():
        geom = entry["draw_geom"]
        point = geom.representative_point()
        country = entry["country"]
        region = entry["region"]
        rule = entry["rule"]
        # Economic weights are authored balance values, never inferred from
        # the clipped political polygon's area as historical productivity.
        tuning = balance_overrides.get(cell_id, {})
        production = tuning.get("production", max(2, min(10, round(entry["geom"].area * 11))))
        markets = tuning.get("markets", [1, 0])
        assert isinstance(production, int) and 1 <= production <= 100
        assert isinstance(markets, list) and len(markets) == 2
        assert all(isinstance(level, int) and 0 <= level <= 3 for level in markets)
        atlas_cells.append({
            "id": cell_id, "anchor": pixel(point.coords[0]),
            "bbox": [pixel((geom.bounds[0], geom.bounds[3])), pixel((geom.bounds[2], geom.bounds[1]))],
            "parts": drawable(geom, 0), "overview_parts": drawable(entry["overview_geom"], 0),
            "continent": rule["continent"],
            "source": {"political_name": country["source_name"], "period": entry["period"],
                       "modern_admin1": region["source_name"],
                       "confidence": "approximate period extent; NOT a 1444 administrative border"},
        })
        scenario_cells.append({
            "id": cell_id, "name": rule["display"], "owner": country["id"],
            "administrative_status": "modern_reference_cell_not_1444_province",
            "source_cell": cell_id,
            "population": max(7000, round(entry["geom"].area * 100000)),
            "production": production,
            "terrain": "urban" if cell_id == "istanbul_byz" else "plains",
            "infrastructure": 1, "fort": 1 if cell_id == "istanbul_byz" else 0,
        })
        cities[cell_id] = [
            [rule["display"], "town", markets[0]],
            ["Kırsal yerleşim (temsili)", "town", markets[1]],
        ]
    for country in config["countries"]:
        assert country["capital"] in cells and cells[country["capital"]]["country"]["id"] == country["id"]
    for link in config["sea_links"]:
        assert link["a"] in cells and link["b"] in cells and link["zone"] in {m["id"] for m in marine}
        assert not link["navigable"] and link["a"] != link["b"]
        assert {link["a"], link["b"]} not in [{e["a"], e["b"]} for e in edges], \
            "Sea link must never duplicate a land edge"
    for army in config["starting_armies"]:
        assert army["province"] in cells and cells[army["province"]]["country"]["id"] == army["country"]

    atlas = {
        "schema_version": 2, "id": config["id"], "bounds": config["bounds"],
        "coordinate_system": "EPSG:4326 lon/lat -> linear local pixel extent (not equal-area)",
        "world_extent": [-180, -90, 180, 90], "geo_extent": extent,
        "continents": ["europe", "asia"], "land": land_parts,
        "land_overview": drawable(land, 0.018), "lakes": water_holes,
        "lod": {"overview_below_zoom": 0.85, "precise_tolerance_deg": 0.002,
                "overview_tolerance_deg": 0.012},
        "sea_zones": marine, "sea_links": config["sea_links"],
        "provinces": atlas_cells, "frontiers": frontiers, "land_edges": edges,
        "sources": attribution,
    }
    scenario = {
        "schema_version": 2, "id": config["id"], "title": config["title"],
        "description": config["description"], "start_date": {"year": 1444, "month": 11, "day": 11},
        "map": "res://data/maps/atlas_marmara_1444.json",
        "cities": "res://data/scenarios/marmara_1444_cities.json",
        "events": "res://data/events/marmara_1444.json",
        "naval_map": "res://data/naval/marmara_source_1444.json",
        "countries": [dict({k: v for k, v in country.items() if k != "source_name"},
                           source_polity=country["source_name"])
                      for country in config["countries"]],
        "provinces": scenario_cells,
        "land_routes": [[e["a"], e["b"]] for e in edges],
        "strait_routes": [], "starting_armies": config["starting_armies"],
        "starting_relations": config["starting_relations"],
        "balance_note": "Population, production, market levels, treasury and armies are illustrative game balance, not 1444 census. The small Byzantine capital cell has an authored commercial-city balance override; polygon area is not a productivity measurement.",
    }
    return {
        "data/maps/atlas_marmara_1444.json": atlas,
        "data/scenarios/marmara_1444.json": scenario,
        "data/scenarios/marmara_1444_cities.json": {"schema_version": 1, "provinces": cities,
            "note": "Two representative settlement labels per reference cell; populations are illustrative."},
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, default=ROOT / ".local/historical")
    parser.add_argument("--check", action="store_true", help="Compare regenerated output with committed atlas")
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
