extends Control
## Entrypoint: menu and game are separate scenes, sharing the same campaign model.

const MENU_SCENE = preload("res://scenes/main_menu/main_menu.tscn")
const GAME_SCENE = preload("res://scenes/world_map/game_screen.tscn")

var active_screen: Control


func _ready() -> void:
    show_menu()


func show_menu(message: String = "", scenario_id: String = ScenarioCatalog.DEFAULT_ID) -> void:
    var preview := WorldState.new()
    if not preview.load_campaign(ScenarioCatalog.path_for(scenario_id)):
        push_error("Sefer açılamadı: veri veya harita dosyası geçersiz.")
        return
    _clear_screen()
    var menu: MainMenu = MENU_SCENE.instantiate() as MainMenu
    menu.configure(preview, message)
    menu.campaign_requested.connect(_start_campaign)
    menu.continue_requested.connect(_continue_campaign)
    menu.scenario_requested.connect(func(id: String) -> void: show_menu("", id))
    active_screen = menu
    add_child(menu)


func _current_scenario_id() -> String:
    return str((active_screen as MainMenu).preview_state.scenario["id"])


func _start_campaign(country_id: String) -> void:
    var scenario_id: String = _current_scenario_id()
    var state := WorldState.new()
    if not state.load_campaign(ScenarioCatalog.path_for(scenario_id)) or not state.choose_country(country_id):
        show_menu("Sefer başlatılamadı. Senaryo verisini kontrol et.", scenario_id)
        return
    _open_campaign(state)


func _continue_campaign() -> void:
    var scenario_id: String = _current_scenario_id()
    var state: WorldState = SaveManager.load_campaign(SaveManager.slot_path(scenario_id))
    if state == null or str(state.scenario["id"]) != scenario_id:
        show_menu("Kayıt yüklenemedi veya sürümü bu oyunla uyumlu değil.", scenario_id)
        return
    _open_campaign(state)


func _open_campaign(state: WorldState) -> void:
    _clear_screen()
    var game: GameScreen = GAME_SCENE.instantiate() as GameScreen
    game.configure(state)
    game.return_to_menu.connect(func() -> void: show_menu("", str(state.scenario["id"])))
    active_screen = game
    add_child(game)


func _clear_screen() -> void:
    if active_screen != null:
        remove_child(active_screen)
        active_screen.queue_free()
        active_screen = null
