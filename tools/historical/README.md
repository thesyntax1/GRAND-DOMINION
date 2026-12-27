# Reproducible Boğazlar atlas (offline build only)

This *optional* atlas is a derivative of **Seshat Global History Databank / Cliopatria contributors, v0.2.2, CC BY 4.0** ([source](https://github.com/Seshat-Global-History-Databank/cliopatria), [license](https://creativecommons.org/licenses/by/4.0/)). It filters the inclusive 1444 polity periods, clips them to the window and modern physical land, intersects modern Natural Earth 10m ADM1 reference cells, audits disconnected European/Asian components and simplifies the coverage. **It is not a 1444 administrative-boundary or population reconstruction.** Natural Earth Vector data is public domain and represents *modern* land, ADM1 and physical seas. Neither source asserts the exact 1444 city boundary. See `docs/HISTORICAL-WORLD-FOUNDATION.md` for limitations and the coverage gaps.

A pinned source is never fetched by the game. To reproduce the committed ~regional atlas, install build-only dependencies in a disposable virtual environment and download these four blobs from the two original GitHub repositories to `.local/historical` (Git-ignored). `gh` must have normal GitHub access; **the script verifies each Git blob SHA-1 before using it**:

| File in `.local/historical/` | Repo | Git blob SHA-1 |
| --- | --- | --- |
| `cliopatria-v0.2.2.zip` | `Seshat-Global-History-Databank/cliopatria` (v0.2.2) | `9957104d328475236a292584349d7170aba016d4` |
| `ne_10m_admin_1_states_provinces.geojson` | `nvkelso/natural-earth-vector` | `4a8438f98ac7dfec7dc1739b1eaf91398ad33f22` |
| `ne_10m_land.geojson` | `nvkelso/natural-earth-vector` | `2d76878175b8054acd9c5a52917ee9ea59a36fc5` |
| `ne_10m_geography_marine_polys.geojson` | `nvkelso/natural-earth-vector` | `bea6b3567d415123ca75123c2aa1619076bf2250` |

For example, from the repository root (repeat with each table row's repo/SHA and output filename):

```bash
mkdir -p .local/historical
python3 -m pip install --target .local/maptools -r tools/historical/requirements.txt
# Cliopatria ZIP; replace the owner/repo and SHA for the other rows:
gh api repos/Seshat-Global-History-Databank/cliopatria/git/blobs/9957104d328475236a292584349d7170aba016d4 --jq '.content' \
  | base64 -d > .local/historical/cliopatria-v0.2.2.zip
PYTHONPATH=.local/maptools python3 tools/historical/build_marmara.py
PYTHONPATH=.local/maptools python3 tools/historical/build_marmara.py --check
```

`marmara_config.json` contains explicitly reviewed component IDs and their expected representative-point locations; do not silently reassign IDs, continent or owners if inputs change. Components <0.01 square degrees and all non-selected polity/ADM1 areas are **excluded, not allocated to a neighbor**. The source also has **Republic of Genoa (1440–1449)** in the window: the builder checks that this excluded third polygon does not overlap the two selected political extents, records it in `sources.excluded_polities`, and never reallocates it. Geometry is generated from the inclusive source period, but treasury, army strengths, production, cities and population are illustrative game parameters. The document and generated atlas preserve the full attribution, license link, source hashes, modifications and uncertainty. Only the three derived regional atlas/scenario JSONs and the separately authored example-events JSON ship with the game; the 47MB raw ZIP and world GeoJSONs do not.
