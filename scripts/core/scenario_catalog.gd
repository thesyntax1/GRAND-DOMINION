class_name ScenarioCatalog
extends RefCounted
## Closed registry: a save can never choose an arbitrary resource path.

const DEFAULT_ID := "western_eurasia_1444"
const MARMARA_ID := "marmara_source_1444"
const BRITAIN_ID := "britain_polity_1444"
const SCENARIOS := {
    DEFAULT_ID: "res://data/scenarios/1444.json",
    MARMARA_ID: "res://data/scenarios/marmara_1444.json",
    BRITAIN_ID: "res://data/scenarios/britain_1444.json"
}


static func path_for(id: String) -> String:
    return str(SCENARIOS.get(id, ""))


static func ids() -> Array[String]:
    return [DEFAULT_ID, MARMARA_ID, BRITAIN_ID]
