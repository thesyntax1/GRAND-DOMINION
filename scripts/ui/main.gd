extends Control
## Entrypoint: menu and game are separate scenes, sharing the same campaign model.

const MENU_SCENE = preload("res://scenes/main_menu/main_menu.tscn")
const GAME_SCENE = preload("res://scenes/world_map/game_screen.tscn")

var active_screen: Control


func _ready() -> void:
    show_menu()


func show_menu(message: String = "") -> void:
    var preview := WorldState.new()
    if not preview.load_campaign():
        push_error("1444 seferi açılamadı: veri veya harita dosyası geçersiz.")
        return
    _clear_screen()
    var menu: MainMenu = MENU_SCENE.instantiate() as MainMenu
    menu.configure(preview, message)
    menu.campaign_requested.connect(_start_campaign)
    menu.continue_requested.connect(_continue_campaign)
    active_screen = menu
    add_child(menu)


func _start_campaign(country_id: String) -> void:
    var state := WorldState.new()
    if not state.load_campaign() or not state.choose_country(country_id):
        show_menu("Sefer başlatılamadı. Senaryo verisini kontrol et.")
        return
    _open_campaign(state)


func _continue_campaign() -> void:
    var state: WorldState = SaveManager.load_campaign()
    if state == null:
        show_menu("Kayıt yüklenemedi veya sürümü bu oyunla uyumlu değil.")
        return
    _open_campaign(state)


func _open_campaign(state: WorldState) -> void:
    _clear_screen()
    var game: GameScreen = GAME_SCENE.instantiate() as GameScreen
    game.configure(state)
    game.return_to_menu.connect(func() -> void: show_menu())
    active_screen = game
    add_child(game)


func _clear_screen() -> void:
    if active_screen != null:
        remove_child(active_screen)
        active_screen.queue_free()
        active_screen = null
