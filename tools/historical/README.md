# Reproducible regional atlases (offline build only)

## Existing Boğazlar reference-cell slice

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

## 1444 Great Britain main-island polity pilot

**Read first:** [`docs/HISTORICAL-CAMPAIGN-PLAN.md`](../../docs/HISTORICAL-CAMPAIGN-PLAN.md) records the sources, accuracy grades, attribution and geography limitations. This is a **separate scenario**: `britain_polity_1444`. Two playable *game provinces* are the approximate `Kingdom of England` (1440–1449) and `Kingdom of Scotland` (1344–1474) **POLITY footprints** clipped to the single largest modern Natural Earth 10m British land component. They are **not historical counties, 1444 day-specific boundaries or a complete British Isles map**. The overlapping Cliopatria parent `(Kingdom of England)` is explicitly excluded, not treated as an additional owner. Approx. 0.373 square degrees of main-island land (including omitted GIS micro-components) is unclaimed in the source; it remains neutral. The selected Scottish modern Aberdeen point falls just outside the Scottish political polygon and was **not** moved or assigned to Scotland; instead, the Scottish port is the in-polygon Dundee point, supported—with stated uncertainty—by Dundee City Archives. The other named places are London, Edinburgh and Southampton. Natural Earth city coordinates and coast are **modern**, not 1444 urban/cadastral outlines.

**Credits/license and modifications:** Seshat Global History Databank / Cliopatria contributors, **v0.2.2, CC BY 4.0** ([source](https://github.com/Seshat-Global-History-Databank/cliopatria), [license](https://creativecommons.org/licenses/by/4.0/)). We filter inclusive 1444 source intervals, exclude a composite political parent and disconnected sub-0.001°² components, intersect the main island, preserve neutral land in a common coverage during two LOD simplifications and derive only actual shared-border land links. **Natural Earth Vector** is [public domain](https://github.com/nvkelso/natural-earth-vector); its modern land, sea zones and city points are not historical ownership. Historic England, Edinburgh City Council and Dundee City Archives are *factual citations*, not reproduced text/images. Individual periods, city sources, capital/port evidence, uncertainty grades, source hashes and exclusions are embedded in the generated atlas and shown in relevant game tooltips. Population, markets, production, terrain effects, treasury, troops and port levels are explicitly authored **game balance** (not a 1444 census/inventory); the date **1 January** is a game opening, not evidence of that day's precise borders.

To reproduce this data, install `tools/historical/requirements.txt` outside the game and supply these **four** Git-ignored files in `.local/historical/` (SHA-1 is the Git **blob** ID; the builder checks the actual bytes). Three files are shared with the Boğazlar builder above; the fourth is the new populated-places input:

| File | GitHub repo | pinned Git blob SHA-1 |
| --- | --- | --- |
| `cliopatria-v0.2.2.zip` | `Seshat-Global-History-Databank/cliopatria` | `9957104d328475236a292584349d7170aba016d4` |
| `ne_10m_land.geojson` | `nvkelso/natural-earth-vector` | `2d76878175b8054acd9c5a52917ee9ea59a36fc5` |
| `ne_10m_geography_marine_polys.geojson` | `nvkelso/natural-earth-vector` | `bea6b3567d415123ca75123c2aa1619076bf2250` |
| `ne_10m_populated_places.geojson` | `nvkelso/natural-earth-vector` | `376fb028c390a7a23213800ae4babaa6f534a0f3` |

(The Britain builder needs these four blobs, not the modern ADM1 file; the separate provenance CI job also downloads ADM1 for the older atlas.) For example, to fetch the new populated-places blob and validate both derived atlas and topology:

```bash
mkdir -p .local/historical
# Fetch all four rows with gh api as shown in the earlier Boğazlar example.
gh api repos/nvkelso/natural-earth-vector/git/blobs/376fb028c390a7a23213800ae4babaa6f534a0f3 --jq '.content' \
  | base64 -d > .local/historical/ne_10m_populated_places.geojson
PYTHONPATH=.local/maptools python3 tools/historical/build_britain.py --check
PYTHONPATH=.local/maptools python3 tools/historical/test_britain.py
```

`build_britain.py` (without `--check`) regenerates the five small derived JSON resources: atlas, scenario, cities, naval graph and the **empty** event list (no undocumented historical events). `test_britain.py` independently checks the shipped land/sea and city topology even when raw downloads are unavailable; `--check` additionally verifies the input blobs and exact regenerated output. The `historical-source-rebuild` CI job runs **both** full rebuild checks. Ships never use a province land link as a sea shortcut; `english_channel` and `north_sea` physically meet, while the navigable strategic route is clearly labeled as an authored, plausible corridor—not a documented 1444 voyage. Only the derived regional 153 KB atlas is opened by the game. No full world source data, Python package or browser call is required at runtime.
