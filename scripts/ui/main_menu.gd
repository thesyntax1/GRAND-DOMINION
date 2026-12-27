class_name MainMenu
extends Control

signal campaign_requested(country_id: String)
signal continue_requested
signal scenario_requested(scenario_id: String)

var preview_state: WorldState
var status_message: String = ""

var _map: MapCanvas
var _selected_country_id: String = ""
var _country_option: OptionButton
var _scenario_option: OptionButton
var _country_name: Label
var _country_info: Label
var _country_color: ColorRect
var _continue_button: Button
var _play_button: Button
var _status: Label


func configure(state: WorldState, message: String = "") -> void:
    preview_state = state
    status_message = message
    _selected_country_id = state.country_order[0]


func _ready() -> void:
    if preview_state == null:
        preview_state = WorldState.new()
        if not preview_state.load_campaign():
            push_error("Sefer verisi yüklenemedi.")
            return
        _selected_country_id = preview_state.country_order[0]
    _build_background()
    _build_left_panel()
    _build_country_panel()
    _update_selection()
    call_deferred("_focus_selected_country")


func _build_background() -> void:
    _map = MapCanvas.new()
    _map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_map)
    _map.configure(preview_state, true)
    _map.set_focus_country(_selected_country_id)

    var dim := ColorRect.new()
    dim.color = Color(0.03, 0.08, 0.11, 0.45)
    dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(dim)


func _build_left_panel() -> void:
    var card: PanelContainer = UIStyle.panel(Color(0.055, 0.12, 0.16, 0.95), 26)
    card.anchor_left = 0.0
    card.anchor_right = 0.0
    card.anchor_top = 0.0
    card.anchor_bottom = 1.0
    card.offset_left = 40
    card.offset_right = 498
    card.offset_top = 42
    card.offset_bottom = -42
    add_child(card)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 8)
    card.add_child(column)

    column.add_child(UIStyle.label("GRAND DOMINION  /  %d" % preview_state.year, 11, UIStyle.GOLD))
    column.add_child(UIStyle.spacer(10))
    var sigil := TextureRect.new()
    sigil.texture = preload("res://assets/icons/sigil.svg")
    sigil.custom_minimum_size = Vector2(68, 68)
    sigil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    sigil.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    sigil.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    column.add_child(sigil)
    var title: Label = UIStyle.label("GRAND\nDOMINION", 46, UIStyle.TEXT, true)
    title.add_theme_constant_override("line_spacing", -8)
    column.add_child(title)
    var rule: ColorRect = ColorRect.new()
    rule.color = UIStyle.GOLD
    rule.custom_minimum_size = Vector2(66, 2)
    rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
    column.add_child(rule)
    column.add_child(UIStyle.spacer(8))
    column.add_child(UIStyle.label("Shape History. Rule the World.", 15, UIStyle.GOLD))
    column.add_child(UIStyle.spacer(15))

    var intro_text: String = (
        "Bir devletin kaderi, verdiğin kararlarda şekillenir. "
        + "Hazineni koru, eyaletlerini geliştir, ordunu sevk et ve zamanın akışını yönet."
    )
    var intro: Label = UIStyle.label(intro_text, 15, UIStyle.TEXT)
    intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(intro)
    var filler := Control.new()
    filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
    filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_child(filler)
    column.add_child(UIStyle.divider())
    column.add_child(UIStyle.spacer(5))
    var source_based: bool = int(preview_state.scenario.get("schema_version", 1)) == 2
    var britain: bool = str(preview_state.scenario["id"]) == ScenarioCatalog.BRITAIN_ID
    var counts: String = (
        "%d DEVLET   /   %d SİYASİ OYUN EYALETİ   /   %d KAYNAKLI KENT"
        if britain
        else (
            "%d DEVLET   /   %d REFERANS HÜCRESİ   /   %d TEMSİLİ YERLEŞİM"
            if source_based
            else "23 DEVLET   /   50 EYALET   /   100 YERLEŞİM"
        )
    )
    column.add_child(
        UIStyle.label(
            (
                (
                    counts
                    % [
                        preview_state.countries.size(),
                        preview_state.provinces.size(),
                        preview_state.cities.cities.size()
                    ]
                )
                if source_based
                else counts
            ),
            12,
            UIStyle.GOLD
        )
    )
    var scope: Label = UIStyle.label(
        (
            (
                "Dönemsel Cliopatria siyasi yayılımı + bugünkü Natural Earth ana ada kıyısı. "
                + "İki oyun eyaleti county değildir; boşluklar atanmadı. Kent noktaları modern, nüfus ve ordu oyun dengesidir. CC BY 4.0."
                if britain
                else (
                    "Kaynak dilimi: dönemsel Cliopatria yayılımı + bugünkü Natural Earth hücreleri. "
                    + "Boşluklar atanmadı; 1444 idari sınırları ve nüfus sayımı değildir. CC BY 4.0."
                )
            )
            if source_based
            else "Bu bölgesel dilimde eyalet sınırları ve kent nüfusları şematiktir; 1444 tarihsel sayımı değildir."
        ),
        12,
        UIStyle.MUTED
    )
    scope.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(scope)


func _build_country_panel() -> void:
    var card: PanelContainer = UIStyle.panel(Color(0.065, 0.13, 0.18, 0.97), 24)
    card.anchor_left = 1.0
    card.anchor_right = 1.0
    card.anchor_top = 0.0
    card.anchor_bottom = 1.0
    card.offset_left = -422
    card.offset_right = -40
    card.offset_top = 42
    card.offset_bottom = -42
    add_child(card)

    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 8)
    card.add_child(column)
    column.add_child(UIStyle.label("SEFER HAZIRLIĞI", 11, UIStyle.GOLD))
    column.add_child(UIStyle.label("Devletini seç", 25, UIStyle.TEXT, true))
    column.add_child(UIStyle.label(str(preview_state.scenario["title"]).to_upper(), 11, UIStyle.MUTED))
    _scenario_option = OptionButton.new()
    UIStyle.style_button(_scenario_option)
    _scenario_option.custom_minimum_size = Vector2(0, 38)
    _scenario_option.tooltip_text = "Üç ayrı sefer ve kayıt. Diğer başlangıç tarihleri henüz kaynaklı/doğrulanmış değil."
    for id in ScenarioCatalog.ids():
        var label: String = "Batı Avrasya · şematik"
        if id == ScenarioCatalog.MARMARA_ID:
            label = "Boğazlar · kaynak dilimi"
        elif id == ScenarioCatalog.BRITAIN_ID:
            label = "Britanya ana ada · 1444 siyasi pilot"
        _scenario_option.add_item(label)
    _scenario_option.select(ScenarioCatalog.ids().find(str(preview_state.scenario["id"])))
    _scenario_option.item_selected.connect(_on_scenario_selected)
    column.add_child(_scenario_option)

    _country_option = OptionButton.new()
    UIStyle.style_button(_country_option)
    _country_option.custom_minimum_size = Vector2(0, 42)
    for id in preview_state.country_order:
        _country_option.add_item(str(preview_state.countries[id]["name"]))
    _country_option.item_selected.connect(_on_country_selected)
    column.add_child(_country_option)

    var profile: PanelContainer = UIStyle.panel(UIStyle.PANEL_RAISED, 15)
    profile.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(profile)
    var profile_column := VBoxContainer.new()
    profile_column.add_theme_constant_override("separation", 10)
    profile.add_child(profile_column)
    var identity := HBoxContainer.new()
    identity.add_theme_constant_override("separation", 12)
    profile_column.add_child(identity)
    _country_color = ColorRect.new()
    _country_color.custom_minimum_size = Vector2(28, 28)
    identity.add_child(_country_color)
    _country_name = UIStyle.label("", 17, UIStyle.TEXT, true)
    _country_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _country_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    identity.add_child(_country_name)
    profile_column.add_child(UIStyle.divider())
    _country_info = UIStyle.label("", 14, UIStyle.MUTED)
    _country_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    profile_column.add_child(_country_info)

    _play_button = UIStyle.button("SEFERE BAŞLA  →", true)
    _play_button.custom_minimum_size = Vector2(0, 48)
    _play_button.pressed.connect(func() -> void: campaign_requested.emit(_selected_country_id))
    column.add_child(_play_button)
    _continue_button = UIStyle.button("KAYDI SÜRDÜR")
    _continue_button.disabled = not SaveManager.has_save(SaveManager.slot_path(str(preview_state.scenario["id"])))
    _continue_button.pressed.connect(func() -> void: continue_requested.emit())
    column.add_child(_continue_button)
    var exit: Button = UIStyle.button("ÇIKIŞ")
    exit.pressed.connect(func() -> void: get_tree().quit())
    column.add_child(exit)

    _status = UIStyle.label(status_message, 11, UIStyle.RED if status_message != "" else UIStyle.MUTED)
    _status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _status.text = status_message if status_message != "" else "Seçtiğin devletin toprakları haritada vurgulanır."
    column.add_child(_status)


func _on_scenario_selected(index: int) -> void:
    var id: String = ScenarioCatalog.ids()[index]
    if id != str(preview_state.scenario["id"]):
        scenario_requested.emit(id)


func _on_country_selected(index: int) -> void:
    _selected_country_id = preview_state.country_order[index]
    _update_selection()
    _focus_selected_country()


func _focus_selected_country() -> void:
    if _map != null:
        _map.focus_on_province(str(preview_state.countries[_selected_country_id]["capital"]))


func _update_selection() -> void:
    var country: Dictionary = preview_state.countries[_selected_country_id]
    _country_name.text = str(country["name"])
    _country_color.color = Color(str(country["color"]))
    var capital: Dictionary = preview_state.provinces[country["capital"]]
    _country_info.text = (
        "%s\n\nBaşkent  %s\nEyalet  %d\nNüfus  %s\nHazine  %.0f duka"
        % [
            country["government"],
            country.get("capital_city", capital["name"]),
            preview_state.get_country_provinces(_selected_country_id).size(),
            UIStyle.format_number(preview_state.country_population(_selected_country_id)),
            float(country["treasury"])
        ]
    )
    _map.set_focus_country(_selected_country_id)
