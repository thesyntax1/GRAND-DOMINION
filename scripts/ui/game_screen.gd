class_name GameScreen
extends Control
## A thin UI over one map canvas and one data-oriented WorldState.

signal return_to_menu

var world: WorldState
var selected_province_id: String = ""
var selected_army_id: String = ""
var diplomatic_country_id: String = ""
var speed: int = 0
var _last_speed: int = 1
var _day_fraction: float = 0.0

var _map: MapCanvas
var _date_label: Label
var _treasury_label: Label
var _top_income: Label
var _top_expenses: Label
var _knowledge_label: Label
var _country_banner: PanelContainer
var _population_label: Label
var _country_title: Label
var _country_full_name: Label
var _country_government: Label
var _capital_label: Label
var _stability_label: Label
var _stability_bar: ProgressBar
var _income_value: Label
var _trade_value: Label
var _exhaustion_label: Label
var _expenses_value: Label
var _net_value: Label
var _tax_slider: HSlider
var _tax_value: Label
var _tax_hint: Label
var _province_title: Label
var _province_owner: Label
var _province_income: Label
var _province_population: Label
var _province_production: Label
var _province_infrastructure: Label
var _province_terrain: Label
var _province_defense: Label
var _province_unrest: Label
var _province_fort: Label
var _province_neighbors: Label
var _province_cities: Label
var _invest_button: Button
var _fort_button: Button
var _relief_button: Button
var _army_summary: Label
var _order_hint: Label
var _route_list: VBoxContainer
var _route_source: String = ""
var _select_army_button: Button
var _recruit_button: Button
var _order_button: Button
var _war_summary: Label
var _peace_hint: Label
var _trade_hint: Label
var _declare_button: Button
var _peace_button: Button
var _gift_button: Button
var _trade_button: Button
var _strategy_panel: StrategyPanel
var _strategy_toggle: Button
var _country_toggle: Button
var _country_card: CountryLedger
var _province_card: ProvincePanel
var _military_card: PanelContainer
var _diplomacy_card: DiplomacyPanel
var _economy_panel: EconomyPanel
var _city_panel: CityPanel
var _context_dock: ContextDock
var _map_mode_button: Button
var _status_label: Label
var _event_overlay: EventPanel
var _speed_buttons: Dictionary = {}
var _status_timer: Timer


func configure(state: WorldState) -> void:
    world = state


func _ready() -> void:
    if world == null:
        push_error("Oyun durumu yüklenmeden ekran açıldı.")
        return
    _build_map()
    _build_top_bar()
    _build_country_panel()
    _build_province_panel()
    _build_city_panel()
    _build_military_panel()
    _build_diplomacy_panel()
    _build_economy_panel()
    _build_strategy_panel()
    _build_context_dock()
    _build_time_bar()
    _build_event_panel()
    _status_timer = Timer.new()
    _status_timer.one_shot = true
    _status_timer.wait_time = 3.0
    _status_timer.timeout.connect(_clear_status)
    add_child(_status_timer)

    world.day_advanced.connect(_on_day_advanced)
    world.month_advanced.connect(_on_month_advanced)
    world.values_changed.connect(_refresh_values)
    world.military_event.connect(_on_military_event)
    world.war_event.connect(_on_war_event)
    world.strategy_event.connect(_on_strategy_event)
    world.events.offered.connect(_on_event_offered)
    _map.province_selected.connect(_on_province_selected)
    _map.province_hovered.connect(_on_province_hovered)
    _map.city_selected.connect(_on_city_selected)
    _city_panel.city_chosen.connect(_map.select_city)
    selected_province_id = world.active_capital(world.player_country_id)
    if selected_province_id == "":
        selected_province_id = str(world.player_country()["capital"])
    _map.select_province(selected_province_id)
    call_deferred("_focus_start")
    _refresh_values()
    _set_speed(0)
    if world.active_capital(world.player_country_id) == "":
        _show_status("Devletin topraksız kaldı. Ana menüden yeni sefer başlatabilirsin.")
    if world.events.pending_id != "":
        _show_event()


func _process(delta: float) -> void:
    if speed == 0:
        return
    _day_fraction += minf(delta, 0.25) * float(speed) * 1.25
    var days: int = mini(int(_day_fraction), 20)
    _day_fraction -= float(days)
    for i in range(days):
        world.advance_day()
        if world.events.pending_id != "":
            _day_fraction = 0.0
            break  # Do not skip over an unresolved player decision at 5x speed.


func _unhandled_key_input(event: InputEvent) -> void:
    if not (event is InputEventKey) or not event.pressed or event.echo:
        return
    if _event_overlay != null and _event_overlay.visible:
        return
    match event.keycode:
        KEY_SPACE:
            _set_speed(_last_speed if speed == 0 else 0)
        KEY_1:
            _set_speed(1)
        KEY_2:
            _set_speed(2)
        KEY_3:
            _set_speed(3)
        KEY_5:
            _set_speed(5)
        KEY_ESCAPE:
            _set_speed(0)
            _show_status("Oyun duraklatıldı. Menüye dönmek için üstteki düğmeyi kullan.")
        KEY_TAB, KEY_F:
            _toggle_strategy()
        KEY_M:
            _toggle_map_mode()
        KEY_LEFT, KEY_A:
            _map.pan_by(Vector2(55, 0))
        KEY_RIGHT, KEY_D:
            _map.pan_by(Vector2(-55, 0))
        KEY_UP, KEY_W:
            _map.pan_by(Vector2(0, 55))
        KEY_DOWN, KEY_S:
            _map.pan_by(Vector2(0, -55))
        _:
            return
    get_viewport().set_input_as_handled()


func _build_map() -> void:
    _map = MapCanvas.new()
    _map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_map)
    _map.configure(world)


func _build_top_bar() -> void:
    var bar: PanelContainer = UIStyle.panel(UIStyle.INK, 8)
    bar.anchor_right = 1.0
    bar.offset_left = 12
    bar.offset_right = -12
    bar.offset_top = 8
    bar.offset_bottom = 78
    add_child(bar)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 7)
    bar.add_child(row)

    _country_banner = UIStyle.panel(Color("#a35a4b"), 4)
    _country_banner.custom_minimum_size = Vector2(42, 42)
    _country_banner.tooltip_text = "Temsili devlet sancağı; tarihsel 1444 bayrağı değildir."
    row.add_child(_country_banner)
    var sigil := TextureRect.new()
    sigil.texture = preload("res://assets/icons/sigil.svg")
    sigil.custom_minimum_size = Vector2(31, 31)
    sigil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    sigil.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    _country_banner.add_child(sigil)
    var identity := VBoxContainer.new()
    identity.alignment = BoxContainer.ALIGNMENT_CENTER
    identity.custom_minimum_size.x = 126
    identity.add_theme_constant_override("separation", 0)
    row.add_child(identity)
    identity.add_child(
        UIStyle.label(
            "1444 / BOĞAZLAR" if int(world.scenario.get("schema_version", 1)) == 2 else "1444  /  BATI AVRASYA",
            10,
            UIStyle.GOLD_SOFT
        )
    )
    _country_title = UIStyle.label("", 18, UIStyle.TEXT, true)
    _country_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    identity.add_child(_country_title)
    _country_toggle = UIStyle.button("DEVLET")
    _country_toggle.add_theme_font_size_override("font_size", 12)
    _country_toggle.tooltip_text = "Ülke bütçesi, istikrar ve vergi oranı."
    _country_toggle.pressed.connect(_toggle_country)
    row.add_child(_country_toggle)

    var expand := Control.new()
    expand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(expand)
    _date_label = UIStyle.top_metric(row, "TARİH", 110)
    _treasury_label = UIStyle.top_metric(row, "HAZİNE", 85)
    _top_income = UIStyle.top_metric(row, "GELİR / AY", 76, UIStyle.MINT)
    _top_expenses = UIStyle.top_metric(row, "GİDER / AY", 76, UIStyle.RED)
    _population_label = UIStyle.top_metric(row, "NÜFUS", 86)
    _knowledge_label = UIStyle.top_metric(row, "BİLGİ", 78, UIStyle.GOLD)
    _knowledge_label.tooltip_text = "Biriken bilgi puanı. Araştırmayı DİVAN'dan yönet."
    var controls := Control.new()
    controls.custom_minimum_size.x = 7
    row.add_child(controls)
    _map_mode_button = UIStyle.button("HARİTA: HUZUR")
    _map_mode_button.add_theme_font_size_override("font_size", 12)
    _map_mode_button.pressed.connect(_toggle_map_mode)
    row.add_child(_map_mode_button)
    _strategy_toggle = UIStyle.button("DİVAN")
    _strategy_toggle.add_theme_font_size_override("font_size", 12)
    _strategy_toggle.pressed.connect(_toggle_strategy)
    row.add_child(_strategy_toggle)
    var save: Button = UIStyle.button("KAYDET")
    save.add_theme_font_size_override("font_size", 12)
    save.pressed.connect(_save_game)
    row.add_child(save)
    var menu: Button = UIStyle.button("MENÜ")
    menu.add_theme_font_size_override("font_size", 12)
    menu.pressed.connect(_go_to_menu)
    row.add_child(menu)


func _build_country_panel() -> void:
    _country_card = CountryLedger.new()
    _country_card.offset_left = 12
    _country_card.offset_right = 300
    _country_card.offset_top = 88
    _country_card.offset_bottom = 580
    _country_card.visible = false
    add_child(_country_card)
    _country_full_name = _country_card.full_name
    _country_government = _country_card.government
    _capital_label = _country_card.capital
    _stability_label = _country_card.stability
    _stability_bar = _country_card.stability_bar
    _exhaustion_label = _country_card.exhaustion
    _income_value = _country_card.tax
    _trade_value = _country_card.trade
    _expenses_value = _country_card.expenses
    _net_value = _country_card.net
    _tax_value = _country_card.tax_value
    _tax_slider = _country_card.tax_slider
    _tax_slider.value_changed.connect(_on_tax_changed)
    _tax_hint = _country_card.tax_hint


func _build_province_panel() -> void:
    _province_card = ProvincePanel.new()
    _place_context_page(_province_card)
    add_child(_province_card)
    _province_title = _province_card.title
    _province_owner = _province_card.owner_label
    _province_income = _province_card.income
    _province_population = _province_card.population
    _province_production = _province_card.production
    _province_infrastructure = _province_card.infrastructure
    _province_terrain = _province_card.terrain
    _province_defense = _province_card.defense
    _province_unrest = _province_card.unrest
    _province_fort = _province_card.fort
    _province_cities = _province_card.cities
    _province_neighbors = _province_card.neighbors
    _invest_button = _province_card.invest_button
    _fort_button = _province_card.fort_button
    _relief_button = _province_card.relief_button
    _invest_button.pressed.connect(_invest_selected)
    _fort_button.pressed.connect(_fort_selected)
    _relief_button.pressed.connect(_relieve_selected)


func _place_context_page(page: Control) -> void:
    page.anchor_left = 1.0
    page.anchor_right = 1.0
    page.anchor_bottom = 1.0
    page.offset_left = -396
    page.offset_right = -12
    page.offset_top = 132
    page.offset_bottom = -74
    page.visible = false


func _build_city_panel() -> void:
    _city_panel = CityPanel.new()
    _city_panel.configure(world)
    _place_context_page(_city_panel)
    add_child(_city_panel)


func _build_time_bar() -> void:
    var feedback: PanelContainer = UIStyle.panel(UIStyle.INK, 8)
    feedback.anchor_right = 1.0
    feedback.anchor_top = 1.0
    feedback.anchor_bottom = 1.0
    feedback.offset_left = 12
    feedback.offset_right = -456
    feedback.offset_top = -70
    feedback.offset_bottom = -12
    add_child(feedback)
    var messages := VBoxContainer.new()
    messages.alignment = BoxContainer.ALIGNMENT_CENTER
    messages.add_theme_constant_override("separation", 2)
    feedback.add_child(messages)
    messages.add_child(UIStyle.label("SEFER GÜNLÜĞÜ", 10, UIStyle.GOLD_SOFT))
    _status_label = UIStyle.label("", 14, UIStyle.TEXT)
    _status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    messages.add_child(_status_label)
    _clear_status()

    var bar: PanelContainer = UIStyle.panel(UIStyle.INK, 7)
    bar.anchor_left = 1.0
    bar.anchor_right = 1.0
    bar.anchor_top = 1.0
    bar.anchor_bottom = 1.0
    bar.offset_left = -444
    bar.offset_right = -12
    bar.offset_top = -70
    bar.offset_bottom = -12
    add_child(bar)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 5)
    bar.add_child(row)
    for step in [0, 1, 2, 3, 5]:
        var caption: String = "DURAKLAT" if step == 0 else "%dx" % step
        var control: Button = UIStyle.button(caption)
        control.custom_minimum_size = Vector2(86 if step == 0 else 40, 38)
        control.add_theme_font_size_override("font_size", 12 if step == 0 else 14)
        control.pressed.connect(_set_speed.bind(step))
        row.add_child(control)
        _speed_buttons[step] = control
    var expand := Control.new()
    expand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(expand)
    var minus: Button = UIStyle.button("−")
    minus.custom_minimum_size = Vector2(33, 38)
    minus.tooltip_text = "Haritadan uzaklaş"
    minus.pressed.connect(func() -> void: _map.zoom_at_cursor(1.0 / 1.2, _map.size * 0.5))
    row.add_child(minus)
    var plus: Button = UIStyle.button("+")
    plus.custom_minimum_size = Vector2(33, 38)
    plus.tooltip_text = "Haritaya yakınlaş"
    plus.pressed.connect(func() -> void: _map.zoom_at_cursor(1.2, _map.size * 0.5))
    row.add_child(plus)


func _build_event_panel() -> void:
    if int(world.scenario.get("schema_version", 1)) != 2:
        return
    _event_overlay = EventPanel.new()
    _event_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _event_overlay.visible = false
    _event_overlay.option_chosen.connect(_choose_event)
    add_child(_event_overlay)


func _on_event_offered(_event_id: String) -> void:
    _set_speed(0)
    _show_event()


func _show_event() -> void:
    var pending: Dictionary = world.events.pending()
    if _event_overlay == null or pending.is_empty():
        return
    _event_overlay.show_event(pending)
    _show_status("Karar bekleniyor: %s. Bu kurgusal bir simülasyon seçeneğidir." % pending["title"])


func _choose_event(option_id: String) -> void:
    if not world.events.choose(world, option_id):
        _show_status("Karar uygulanamadı: durum değişmiş olabilir. Diğer seçeneği deneyin.")
        return
    _event_overlay.visible = false
    _show_status("Karar uygulandı; değişiklikler bütçe, eyalet ve diplomaside görülebilir.")


func _build_military_panel() -> void:
    var card: PanelContainer = UIStyle.panel(UIStyle.PANEL, 15)
    _place_context_page(card)
    _military_card = card
    add_child(card)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    scroll.follow_focus = true
    card.add_child(scroll)
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 8)
    scroll.add_child(column)
    column.add_child(UIStyle.label("SEFER EMİRLERİ  /  EYALET YOLLARI", 11, UIStyle.GOLD))
    _army_summary = UIStyle.label("", 16, UIStyle.TEXT, true)
    _army_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_army_summary)
    _order_hint = UIStyle.label("", 12, UIStyle.MUTED)
    _order_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_order_hint)
    _select_army_button = UIStyle.button("BURADAKİ ORDUYU SEÇ")
    _select_army_button.pressed.connect(_select_local_army)
    column.add_child(_select_army_button)
    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 8)
    column.add_child(actions)
    _recruit_button = UIStyle.button("1.000 ASKER  ·  20 D")
    _recruit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _recruit_button.pressed.connect(_recruit_selected)
    actions.add_child(_recruit_button)
    _order_button = UIStyle.button("HEDEF SEÇ", true)
    _order_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _order_button.pressed.connect(_order_selected)
    actions.add_child(_order_button)
    column.add_child(UIStyle.divider())
    column.add_child(UIStyle.label("KOMŞU HEDEFLER  ·  TIKLAYIP EMİR VER", 11, UIStyle.GOLD))
    _route_list = VBoxContainer.new()
    _route_list.add_theme_constant_override("separation", 4)
    column.add_child(_route_list)


func _build_diplomacy_panel() -> void:
    _diplomacy_card = DiplomacyPanel.new()
    _diplomacy_card.configure(world)
    _place_context_page(_diplomacy_card)
    add_child(_diplomacy_card)
    _war_summary = _diplomacy_card.war_summary
    _peace_hint = _diplomacy_card.peace_hint
    _trade_hint = _diplomacy_card.trade_hint
    _declare_button = _diplomacy_card.declare_button
    _peace_button = _diplomacy_card.peace_button
    _gift_button = _diplomacy_card.gift_button
    _trade_button = _diplomacy_card.trade_button
    _declare_button.pressed.connect(_declare_selected_war)
    _peace_button.pressed.connect(_offer_selected_peace)
    _gift_button.pressed.connect(_send_gift)
    _trade_button.pressed.connect(_sign_trade)


func _build_economy_panel() -> void:
    _economy_panel = EconomyPanel.new()
    _economy_panel.configure(world)
    _place_context_page(_economy_panel)
    add_child(_economy_panel)
    _economy_panel.tax_changed.connect(
        func(rate: int) -> void: _show_status("Vergi oranı %%%d oldu; yeni aylık bilanço hesaplandı." % rate)
    )


func _build_strategy_panel() -> void:
    _strategy_panel = StrategyPanel.new()
    _strategy_panel.configure(world)
    _strategy_panel.offset_left = 12
    _strategy_panel.offset_right = 604
    _strategy_panel.offset_top = 88
    _strategy_panel.offset_bottom = 300
    _strategy_panel.visible = false
    _strategy_panel.close_requested.connect(_toggle_strategy)
    add_child(_strategy_panel)


func _build_context_dock() -> void:
    _context_dock = ContextDock.new()
    _context_dock.configure(
        {
            "province": _province_card,
            "cities": _city_panel,
            "army": _military_card,
            "diplomacy": _diplomacy_card,
            "economy": _economy_panel
        }
    )
    _context_dock.anchor_left = 1.0
    _context_dock.anchor_right = 1.0
    _context_dock.offset_left = -396
    _context_dock.offset_right = -12
    _context_dock.offset_top = 88
    _context_dock.offset_bottom = 126
    add_child(_context_dock)


func _refresh_date() -> void:
    _date_label.text = world.date_text()


func _on_day_advanced() -> void:
    _refresh_date()
    # A 14-day peace timer and truce countdown must stay usable even when no
    # army or economy value changes on that day.
    _refresh_diplomacy()
    if world.active_capital(world.player_country_id) == "":
        _set_speed(0)
        _show_status("Devletin topraksız kaldı. Ana menüden yeni sefer başlatabilirsin.")


func _refresh_values() -> void:
    if _country_title == null:
        return
    var country: Dictionary = world.player_country()
    var balance: Dictionary = world.monthly_balance(world.player_country_id)
    _country_title.text = str(country["short_name"])
    _country_title.tooltip_text = str(country["name"])
    _country_banner.add_theme_stylebox_override(
        "panel", UIStyle.box(Color(str(country["color"])).darkened(0.12), UIStyle.GOLD_SOFT, 4, 4)
    )
    _country_full_name.text = str(country["name"])
    _country_government.text = str(country["government"])
    var hub: String = world.active_capital(world.player_country_id)
    _capital_label.text = (
        ("Başkent: " if hub == str(country["capital"]) else "Geçici merkez: ") + str(world.provinces[hub]["name"])
        if hub != ""
        else "Yönetim merkezi yok"
    )
    _treasury_label.text = "%.1f D" % float(country["treasury"])
    _top_income.text = "+%.1f D" % float(balance["income"])
    _top_income.tooltip_text = "+%.1f vergi  +%.1f ticaret (aylık)" % [balance["tax"], balance["trade"]]
    _top_expenses.text = "−%.1f D" % float(balance["expenses"])
    _top_expenses.tooltip_text = "Yönetim, ordu ve kale giderleri (aylık)."
    _population_label.text = UIStyle.format_number(world.country_population(world.player_country_id))
    _knowledge_label.text = "%d / 100" % roundi(float(country["knowledge"]))
    _refresh_date()
    _stability_label.text = "İstikrar  %d / 100" % roundi(float(country["stability"]))
    _stability_bar.value = float(country["stability"])
    _exhaustion_label.text = "Savaş yorgunluğu  %d / 100" % roundi(float(country["exhaustion"]))
    _exhaustion_label.tooltip_text = (
        "Savaş ve kayıplar yorgunluk biriktirir; barışta azalır. " + "Gelir, huzur ve ordu gücünü etkiler."
    )
    _income_value.text = "+%.1f" % float(balance["tax"])
    _trade_value.text = "+%.1f" % float(balance["trade"])
    _expenses_value.text = "−%.1f" % float(balance["expenses"])
    _net_value.text = "%+.1f duka" % float(balance["net"])
    var rate: int = int(country["tax_rate"])
    _tax_slider.set_value_no_signal(rate)
    _tax_value.text = "%%%d" % rate
    _tax_hint.text = (
        "Gelir yüksek, istikrar her ay düşer."
        if rate > 30
        else ("İstikrar her ay toparlanır." if rate <= 20 else "Dengeli bir vergi politikası.")
    )
    _refresh_province()
    _refresh_military()
    _refresh_diplomacy()


func _refresh_province() -> void:
    if selected_province_id == "" or not world.provinces.has(selected_province_id):
        return
    var province: Dictionary = world.provinces[selected_province_id]
    var owner: Dictionary = world.countries[province["owner"]]
    var capital: String = world.active_capital(str(province["owner"]))
    _province_card.owner_mark.color = Color(str(owner["color"]))
    _province_title.text = str(province["name"])
    _province_owner.text = (
        str(owner["name"])
        + (
            ("  •  BAŞKENT" if str(owner["capital"]) == capital else "  •  MERKEZ")
            if capital == selected_province_id
            else ""
        )
    )
    _province_card.show_source_metadata(world, selected_province_id)
    var local: Dictionary = world.strategy.province_income_estimate(world, selected_province_id)
    _province_income.text = "+%.1f vergi  ·  +%.1f ticaret / ay" % [local["tax"], local["trade"]]
    _province_population.text = UIStyle.format_number(int(province["population"]))
    _province_production.text = (
        "%.1f" % (float(province["production"]) * (1.0 + float(province["infrastructure"]) * 0.18))
    )
    _province_infrastructure.text = "%d / 5" % int(province["infrastructure"])
    _province_fort.text = "%d / %d" % [int(province["fort"]), StrategyDirector.MAX_FORT]
    _province_cities.text = str(world.cities.by_province[selected_province_id].size())
    var neighbors: Array[String] = world.neighbors_of(selected_province_id)
    _province_neighbors.text = str(neighbors.size())
    var names := PackedStringArray()
    for id in neighbors:
        names.append(str(world.provinces[id]["name"]))
    _province_neighbors.tooltip_text = "Bağlantılar: " + ", ".join(names)
    var unrest: float = float(province["unrest"])
    _province_unrest.text = "%d / 100" % roundi(unrest)
    _province_card.unrest_bar.value = unrest
    _province_unrest.tooltip_text = (
        "75 puanda yerel ayaklanma: nüfus, altyapı ve istikrar kaybı. "
        + "Huzursuzluk vergiyi ve nüfus artışını da azaltır."
    )
    var terrain: Dictionary = {
        "urban": "Kent",
        "plains": "Ova",
        "hills": "Tepe",
        "mountains": "Dağ",
        "coast": "Kıyı",
        "forest": "Orman",
        "desert": "Çöl"
    }
    _province_terrain.text = str(terrain.get(str(province["terrain"]), province["terrain"]))
    _province_defense.text = (
        "%s  ·  x%.2f"
        % [
            UIStyle.format_number(world.local_defense(selected_province_id)),
            world.defense_multiplier(selected_province_id)
        ]
    )
    var cost: int = world.investment_cost(selected_province_id)
    var owned: bool = str(province["owner"]) == world.player_country_id
    _invest_button.disabled = not owned or cost < 0 or float(world.player_country()["treasury"]) < float(cost)
    _invest_button.text = (
        "ALTYAPI AZAMİ" if cost < 0 else "ALTYAPI +%.1f ÜRETİM  ·  %d D" % [float(province["production"]) * 0.18, cost]
    )
    if not owned:
        _invest_button.tooltip_text = "Yalnızca kendi eyaletlerinize yatırım yapabilirsiniz."
    elif _invest_button.disabled and cost >= 0:
        _invest_button.tooltip_text = "Bu yatırım için hazineniz yetersiz."
    else:
        _invest_button.tooltip_text = "Altyapı, aylık üretimi artırır."
    var fort_cost: int = world.strategy.fort_cost(province)
    _fort_button.disabled = not owned or fort_cost < 0 or float(world.player_country()["treasury"]) < fort_cost
    _fort_button.text = "KALE AZAMİ" if fort_cost < 0 else "KALE KUR  ·  %d D" % fort_cost
    _fort_button.tooltip_text = (
        "Her seviye +300 yerel savunma, +%22 savunma; aylık 0,5 duka bakım. " + "Yalnız kendi eyaletinde."
    )
    _relief_button.disabled = not world.strategy.can_relieve(world, selected_province_id)
    _relief_button.text = "YARDIM  ·  %d D" % int(StrategyDirector.RELIEF_COST)
    _relief_button.tooltip_text = "15+ huzursuzlukta −32 puan; ayaklanma sonrası beklemeyi bitirir."


func _refresh_military() -> void:
    if (
        not world.armies.has(selected_army_id)
        or str(world.armies[selected_army_id]["owner"]) != world.player_country_id
    ):
        selected_army_id = ""
        if (
            world.provinces.has(selected_province_id)
            and str(world.provinces[selected_province_id]["owner"]) == world.player_country_id
        ):
            selected_army_id = world.army_at(selected_province_id)
    var source: String = ""
    if selected_army_id != "":
        var army: Dictionary = world.armies[selected_army_id]
        source = str(army["province"])
        var count: String = "%.1f bin" % (float(army["soldiers"]) / 1000.0)
        _army_summary.text = (
            "%s  ·  %s asker  ·  İkmal %d%%"
            % [world.provinces[source]["name"], count, roundi(world.army_supply(selected_army_id) * 100.0)]
        )
        if int(army["days_left"]) > 0:
            _army_summary.text = (
                "%s  →  %s  ·  %d gün"
                % [world.provinces[source]["name"], world.provinces[army["destination"]]["name"], army["days_left"]]
            )
    else:
        _army_summary.text = "Seçili ordu yok"
    _army_summary.tooltip_text = _army_summary.text
    if _map.command_source_id != source:
        _map.set_command_source(source)
    var local_army: String = world.army_at(selected_province_id)
    _select_army_button.disabled = (
        local_army == ""
        or str(world.armies[local_army]["owner"]) != world.player_country_id
        or local_army == selected_army_id
    )
    _select_army_button.text = (
        "BURADAKİ ORDU SEÇİLİ" if local_army == selected_army_id and local_army != "" else "BURADAKİ ORDUYU SEÇ"
    )
    if _route_source != source:
        _route_source = source
        _show_routes(source)

    _recruit_button.disabled = not world.can_recruit_in_province(selected_province_id)
    _recruit_button.tooltip_text = (
        (
            "Kendi eyaletinde %d nüfus ve %d duka karşılığında asker topla. Aylık bakım gideri artar."
            % [WorldState.RECRUIT_SIZE, WorldState.RECRUIT_COST]
        )
        if not _recruit_button.disabled
        else "Yalnızca kendi eyaletinde; yeterli hazine/nüfusla ve ordu yolda değilken asker toplayabilirsin."
    )
    var preview: Dictionary = world.order_preview(selected_army_id, selected_province_id)
    _order_button.disabled = not preview["allowed"]
    if preview["allowed"]:
        var crossing: String = "boğaz geçidi" if preview["route"] == "strait" else "kara yolu"
        var destination: Dictionary = world.provinces[selected_province_id]
        _order_button.text = ("SALDIR" if preview["kind"] == "attack" else "YÜRÜ") + "  ·  %d GÜN" % preview["days"]
        _order_hint.text = "%s → %s  ·  %s" % [world.provinces[source]["name"], destination["name"], crossing]
        if preview["kind"] == "attack":
            var defender_id: String = world.army_at(selected_province_id)
            var troops: int = int(world.armies[defender_id]["soldiers"]) if defender_id != "" else 0
            var forecast: Dictionary = world.battle_forecast(selected_army_id, selected_province_id)
            _order_button.tooltip_text = (
                (
                    "Şimdiki tahmin: saldırı %.0f / savunma %.0f; savunan %d asker + %d yerel, "
                    + "arazi/kale/teknoloji x%.2f. Varışa kadar güçler değişebilir."
                )
                % [
                    forecast["attack_power"],
                    forecast["defense_power"],
                    troops,
                    world.local_defense(selected_province_id),
                    world.defense_multiplier(selected_province_id)
                ]
            )
        else:
            _order_button.tooltip_text = "Dost eyalete varınca ordular birleşir."
    else:
        _order_button.text = "HEDEF SEÇ"
        _order_hint.text = str(preview["reason"])
        _order_button.tooltip_text = _order_hint.text
    _order_hint.tooltip_text = _order_button.tooltip_text


func _show_routes(source: String) -> void:
    for item in _route_list.get_children():
        item.queue_free()
    if source == "":
        _route_list.add_child(UIStyle.label("Önce kendi eyaletindeki bir orduyu seç.", 12, UIStyle.MUTED))
        return
    for id in world.neighbors_of(source):
        var route: String = "boğaz" if world.route_type(source, id) == "strait" else "kara"
        var button: Button = UIStyle.button("→  %s  ·  %s" % [world.provinces[id]["name"], route])
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        button.add_theme_font_size_override("font_size", 12)
        button.pressed.connect(_select_route.bind(id))
        _route_list.add_child(button)


func _refresh_diplomacy() -> void:
    _diplomacy_card.refresh(diplomatic_country_id)


func _on_province_selected(id: String) -> void:
    selected_province_id = id
    if str(world.provinces[id]["owner"]) == world.player_country_id:
        # Keep the previously chosen source when clicking an empty friendly
        # destination; another army can be selected explicitly in the army tab.
        if selected_army_id == "":
            selected_army_id = world.army_at(id)
    else:
        diplomatic_country_id = str(world.provinces[id]["owner"])
    _city_panel.select_province(id)
    _economy_panel.select_province(id)
    _context_dock.select("province")
    _refresh_province()
    _refresh_military()
    _refresh_diplomacy()
    _show_status(str(world.provinces[id]["name"]) + " seçildi; ayrıntı ve şehirler sağda.")


func _on_city_selected(id: String) -> void:
    _city_panel.select_city(id)
    _context_dock.select("cities")
    _show_status("%s yerleşimi seçildi." % world.cities.cities[id]["name"])


func _on_province_hovered(id: String) -> void:
    if _status_timer != null and not _status_timer.is_stopped():
        return
    if id == "":
        _clear_status()
    else:
        var province: Dictionary = world.provinces[id]
        _status_label.text = "%s  ·  %s" % [province["name"], world.countries[province["owner"]]["name"]]


func _on_month_advanced() -> void:
    var message: String = CampaignFeedback.monthly(world.last_monthly_report)
    if message != "":
        _show_status(message)


func _on_military_event(report: Dictionary) -> void:
    if selected_army_id == str(report["army_id"]):
        selected_army_id = str(report["result_army_id"])
    var message: String = CampaignFeedback.military(world, report, selected_army_id)
    if message != "":
        _show_status(message)


func _on_war_event(report: Dictionary) -> void:
    if report["type"] == "eliminated" and report["target"] == world.player_country_id:
        _set_speed(0)
    var message: String = CampaignFeedback.war(world, report)
    if message != "":
        _show_status(message)


func _on_strategy_event(report: Dictionary) -> void:
    var message: String = StrategyPanel.event_message(world, report)
    if message != "":
        _show_status(message)


func _on_tax_changed(value: float) -> void:
    if world.set_tax_rate(world.player_country_id, int(value)):
        _show_status("Vergi oranı %%%d oldu; yeni aylık bilanço hesaplandı." % int(value))


func _invest_selected() -> void:
    if world.invest_in_province(selected_province_id):
        _show_status("%s eyaletinde altyapı geliştirildi." % world.provinces[selected_province_id]["name"])


func _fort_selected() -> void:
    world.strategy.build_fort(world, selected_province_id)


func _relieve_selected() -> void:
    world.strategy.relieve(world, selected_province_id)


func _select_local_army() -> void:
    var id: String = world.army_at(selected_province_id)
    if id == "" or str(world.armies[id]["owner"]) != world.player_country_id:
        return
    selected_army_id = id
    _refresh_military()
    _show_status(
        "%s ordusu seçildi; sağdaki komşu hedeflerden birine tıkla." % world.provinces[selected_province_id]["name"]
    )


func _select_route(province_id: String) -> void:
    _map.select_province(province_id)
    _context_dock.select("army")


func _recruit_selected() -> void:
    if world.recruit_in_province(selected_province_id):
        selected_army_id = world.army_at(selected_province_id)
        _refresh_military()
        _show_status(
            (
                "%s: %d asker toplandı; %d duka ve %d nüfus harcandı."
                % [
                    world.provinces[selected_province_id]["name"],
                    WorldState.RECRUIT_SIZE,
                    WorldState.RECRUIT_COST,
                    WorldState.RECRUIT_SIZE
                ]
            )
        )


func _order_selected() -> void:
    var preview: Dictionary = world.order_preview(selected_army_id, selected_province_id)
    if world.issue_order(selected_army_id, selected_province_id):
        var action: String = "Saldırı" if preview["kind"] == "attack" else "Yürüyüş"
        _show_status(
            "%s emri verildi: %s · %d gün." % [action, world.provinces[selected_province_id]["name"], preview["days"]]
        )


func _declare_selected_war() -> void:
    if world.diplomacy.declare_war(world, diplomatic_country_id):
        _refresh_diplomacy()
        _refresh_military()


func _offer_selected_peace() -> void:
    if world.diplomacy.offer_peace(world, diplomatic_country_id):
        _refresh_diplomacy()
        _refresh_military()


func _send_gift() -> void:
    world.strategy.send_gift(world, diplomatic_country_id)


func _sign_trade() -> void:
    world.strategy.sign_trade(world, diplomatic_country_id)


func _toggle_country() -> void:
    _country_card.visible = not _country_card.visible
    if _country_card.visible:
        _strategy_panel.visible = false
        UIStyle.style_button(_strategy_toggle)
        _strategy_toggle.add_theme_font_size_override("font_size", 12)
    UIStyle.style_button(_country_toggle, _country_card.visible)
    _country_toggle.add_theme_font_size_override("font_size", 12)


func _toggle_strategy() -> void:
    _strategy_panel.visible = not _strategy_panel.visible
    if _strategy_panel.visible:
        _country_card.visible = false
        UIStyle.style_button(_country_toggle)
        _country_toggle.add_theme_font_size_override("font_size", 12)
    UIStyle.style_button(_strategy_toggle, _strategy_panel.visible)
    _strategy_toggle.add_theme_font_size_override("font_size", 12)
    _show_status(
        (
            "Strateji divanı açık: araştırma ve politika kararları."
            if _strategy_panel.visible
            else "Strateji divanı kapatıldı."
        )
    )


func _toggle_map_mode() -> void:
    _map.set_view_mode("unrest" if _map.view_mode == "political" else "political")
    _map_mode_button.text = "HARİTA: SİYASİ" if _map.view_mode == "unrest" else "HARİTA: HUZUR"
    UIStyle.style_button(_map_mode_button, _map.view_mode == "unrest")
    _map_mode_button.add_theme_font_size_override("font_size", 12)
    _show_status(
        (
            "Huzursuzluk haritası: açık yeşil sakin, koyu kırmızı isyan riski."
            if _map.view_mode == "unrest"
            else "Siyasi haritaya dönüldü."
        )
    )


func _set_speed(value: int) -> void:
    speed = value
    if value != 0:
        _last_speed = value
    _day_fraction = 0.0
    for step in _speed_buttons:
        UIStyle.style_button(_speed_buttons[step], int(step) == speed)
    if value != 0:
        _show_status("Zaman %dx hızında ilerliyor." % value)
    else:
        _show_status("Zaman duraklatıldı.")


func _save_game() -> void:
    if SaveManager.save_campaign(world):
        _show_status("Sefer kaydedildi. Ana menüden devam edebilirsin.")
    else:
        _show_status("Kayıt başarısız! Depolama alanını kontrol et.")


func _go_to_menu() -> void:
    _set_speed(0)
    if not SaveManager.save_campaign(world):
        _show_status("Kayıt başarısız; ilerlemeyi korumak için oyunda kalındı.")
        return
    return_to_menu.emit()


func _show_status(message: String) -> void:
    if _status_label == null:
        return
    _status_label.text = message
    _status_label.tooltip_text = message
    if _status_timer != null:
        _status_timer.start()


func _clear_status() -> void:
    if _status_label != null:
        _status_label.text = (
            "KAYNAK DİLİMİ · Dönemsel yayılım / modern hücre · sınır ve nüfus yaklaşık; deniz kara yolu değil"
            if int(world.scenario.get("schema_version", 1)) == 2
            else "Haritayı sürükle · noktaya tıkla: şehir · F: divan · M: huzur · BOŞLUK: duraklat"
        )
        _status_label.tooltip_text = _status_label.text


func _focus_start() -> void:
    if str(world.scenario.get("id", "")) == ScenarioCatalog.MARMARA_ID:
        _map.frame_source_theatre()
        return
    _map.zoom = maxf(_map.zoom, 1.25)
    _map.focus_on_province(selected_province_id)
