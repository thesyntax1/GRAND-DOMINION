class_name SaveManager
extends RefCounted
## Separate manual/continue slots per whitelisted scenario. The legacy v5
## 1444 slot path and its backup remain unchanged; atlas geometry is never saved.

const SLOT_PATH := "user://saves/campaign_1.json"
const MARMARA_SLOT_PATH := "user://saves/marmara_source_1444.json"
const BRITAIN_SLOT_PATH := "user://saves/britain_polity_1444.json"


static func slot_path(scenario_id: String) -> String:
    if scenario_id == ScenarioCatalog.DEFAULT_ID:
        return SLOT_PATH
    if scenario_id == ScenarioCatalog.MARMARA_ID:
        return MARMARA_SLOT_PATH
    if scenario_id == ScenarioCatalog.BRITAIN_ID:
        return BRITAIN_SLOT_PATH
    return ""


static func has_save(path: String = SLOT_PATH) -> bool:
    return FileAccess.file_exists(path) or FileAccess.file_exists(_backup_path(path))


static func save_campaign(state: WorldState, path: String = "") -> bool:
    if path == "":
        path = slot_path(str(state.scenario.get("id", "")))
    if path == "":
        return false
    var final_path: String = ProjectSettings.globalize_path(path)
    var backup_path: String = ProjectSettings.globalize_path(_backup_path(path))
    var temporary_path: String = final_path + ".tmp"
    if DirAccess.make_dir_recursive_absolute(final_path.get_base_dir()) != OK:
        return false
    var file: FileAccess = FileAccess.open(temporary_path, FileAccess.WRITE)
    if file == null:
        return false
    file.store_string(JSON.stringify(state.to_save_data(), "  ") + "\n")
    file.flush()
    file.close()

    var had_previous: bool = FileAccess.file_exists(final_path)
    var previous_valid: bool = had_previous and _load_candidate(final_path) != null
    if previous_valid:
        if FileAccess.file_exists(backup_path) and DirAccess.remove_absolute(backup_path) != OK:
            DirAccess.remove_absolute(temporary_path)
            return false
        if DirAccess.rename_absolute(final_path, backup_path) != OK:
            DirAccess.remove_absolute(temporary_path)
            return false
    elif had_previous and DirAccess.remove_absolute(final_path) != OK:
        # Do not replace a good backup with a corrupt primary file.
        DirAccess.remove_absolute(temporary_path)
        return false
    if DirAccess.rename_absolute(temporary_path, final_path) != OK:
        if previous_valid:
            DirAccess.rename_absolute(backup_path, final_path)
        return false
    # Keep the last valid save as a real fallback if the new primary is damaged.
    return true


static func load_campaign(path: String = SLOT_PATH) -> WorldState:
    for candidate in [path, _backup_path(path)]:
        var loaded: WorldState = _load_candidate(candidate)
        if loaded != null:
            return loaded
    return null


static func _load_candidate(path: String) -> WorldState:
    if not FileAccess.file_exists(path):
        return null
    var decoder := JSON.new()
    if decoder.parse(FileAccess.get_file_as_string(path)) != OK or not (decoder.data is Dictionary):
        return null
    var scenario_path: String = ScenarioCatalog.path_for(str(decoder.data.get("scenario_id", "")))
    if scenario_path == "":
        return null
    var state: WorldState = WorldState.new()
    if state.load_campaign(scenario_path) and state.apply_save_data(decoder.data):
        return state
    return null


static func _backup_path(path: String) -> String:
    return path.get_basename() + ".backup.json"
