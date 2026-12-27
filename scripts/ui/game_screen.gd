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
var _province_population: Label
var _province_production: Label
var _province_infrastructure: Label
var _province_terrain: Label
var _province_defense: Label
var _province_unrest: Label
var _province_fort: Label
var _invest_button: Button
var _fort_button: Button
var _relief_button: Button
var _army_summary: Label
var _order_hint: Label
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
var _map_mode_button: Button
var _status_label: Label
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
    _build_time_bar()
    _build_military_panel()
    _build_diplomacy_panel()
    _build_strategy_panel()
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
    _map.province_selected.connect(_on_province_selected)
    _map.province_hovered.connect(_on_province_hovered)
    selected_province_id = str(world.player_country()["capital"])
    _map.select_province(selected_province_id)
    call_deferred("_focus_start")
    _refresh_values()
    _set_speed(0)
    if world.active_capital(world.player_country_id) == "":
        _show_status("Devletin topraksız kaldı. Ana menüden yeni sefer başlatabilirsin.")


func _process(delta: float) -> void:
    if speed == 0:
        return
    _day_fraction += minf(delta, 0.25) * float(speed) * 1.25
    var days: int = mini(int(_day_fraction), 20)
    _day_fraction -= float(days)
    for i in range(days):
        world.advance_day()


func _unhandled_key_input(event: InputEvent) -> void:
    if not (event is InputEventKey) or not event.pressed or event.echo:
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
    var bar: PanelContainer = UIStyle.panel(Color(0.055, 0.12, 0.16, 0.97), 12)
    bar.anchor_left = 0.0
    bar.anchor_right = 1.0
    bar.offset_left = 16
    bar.offset_right = -16
    bar.offset_top = 12
    bar.offset_bottom = 77
    add_child(bar)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 18)
    bar.add_child(row)

    var brand: Label = UIStyle.label("G / D", 19, UIStyle.GOLD, true)
    brand.custom_minimum_size = Vector2(72, 0)
    row.add_child(brand)
    var identity := VBoxContainer.new()
    identity.add_theme_constant_override("separation", 0)
    row.add_child(identity)
    identity.add_child(UIStyle.label("YÖNETİLEN DEVLET", 10, UIStyle.MUTED))
    _country_title = UIStyle.label("", 15, UIStyle.TEXT, true)
    identity.add_child(_country_title)

    var expand := Control.new()
    expand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(expand)
    _date_label = _top_metric(row, "TARİH")
    _treasury_label = _top_metric(row, "HAZİNE")
    _population_label = _top_metric(row, "NÜFUS")
    _map_mode_button = UIStyle.button("HUZUR HARİTASI")
    _map_mode_button.add_theme_font_size_override("font_size", 11)
    _map_mode_button.pressed.connect(_toggle_map_mode)
    row.add_child(_map_mode_button)
    _strategy_toggle = UIStyle.button("DİVAN")
    _strategy_toggle.pressed.connect(_toggle_strategy)
    row.add_child(_strategy_toggle)
    var save: Button = UIStyle.button("KAYDET")
    save.pressed.connect(_save_game)
    row.add_child(save)
    var menu: Button = UIStyle.button("MENÜ")
    menu.pressed.connect(_go_to_menu)
    row.add_child(menu)


func _top_metric(row: HBoxContainer, title: String) -> Label:
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 0)
    row.add_child(column)
    column.add_child(UIStyle.label(title, 10, UIStyle.MUTED))
    var value: Label = UIStyle.label("—", 13, UIStyle.TEXT)
    column.add_child(value)
    return value


func _build_country_panel() -> void:
    var card: PanelContainer = UIStyle.panel(Color(0.06, 0.13, 0.17, 0.96), 15)
    card.anchor_bottom = 1.0
    card.offset_left = 16
    card.offset_right = 252
    card.offset_top = 90
    card.offset_bottom = -90
    add_child(card)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 7)
    card.add_child(column)
    column.add_child(UIStyle.label("DEVLET DİVANI", 11, UIStyle.GOLD))
    _country_full_name = UIStyle.label("", 18, UIStyle.TEXT, true)
    _country_full_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_country_full_name)
    _country_government = UIStyle.label("", 12, UIStyle.MUTED)
    column.add_child(_country_government)
    _capital_label = UIStyle.label("", 11, UIStyle.MUTED)
    column.add_child(_capital_label)
    column.add_child(UIStyle.divider())
    _stability_label = UIStyle.label("", 12, UIStyle.MUTED)
    column.add_child(_stability_label)
    _stability_bar = ProgressBar.new()
    _stability_bar.custom_minimum_size = Vector2(0, 8)
    _stability_bar.show_percentage = false
    _stability_bar.max_value = 100
    _stability_bar.add_theme_stylebox_override("background", UIStyle.box(UIStyle.INK, Color.TRANSPARENT, 4, 0))
    _stability_bar.add_theme_stylebox_override("fill", UIStyle.box(UIStyle.GOLD_SOFT, Color.TRANSPARENT, 4, 0))
    column.add_child(_stability_bar)
    _exhaustion_label = UIStyle.label("", 11, UIStyle.MUTED)
    column.add_child(_exhaustion_label)
    column.add_child(UIStyle.spacer(5))
    column.add_child(UIStyle.label("AYLIK BÜTÇE", 11, UIStyle.GOLD))
    _income_value = _stat_row(column, "Vergi")
    _trade_value = _stat_row(column, "Ticaret")
    _expenses_value = _stat_row(column, "Giderler")
    column.add_child(UIStyle.divider())
    _net_value = _stat_row(column, "Bilanço")
    column.add_child(UIStyle.spacer(8))
    column.add_child(UIStyle.label("VERGİ ORANI", 11, UIStyle.GOLD))
    _tax_value = UIStyle.label("", 16, UIStyle.TEXT)
    column.add_child(_tax_value)
    _tax_slider = HSlider.new()
    _tax_slider.min_value = 10
    _tax_slider.max_value = 45
    _tax_slider.step = 5
    _tax_slider.custom_minimum_size = Vector2(0, 22)
    _tax_slider.value_changed.connect(_on_tax_changed)
    column.add_child(_tax_slider)
    _tax_hint = UIStyle.label("", 11, UIStyle.MUTED)
    _tax_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_tax_hint)
    var spacer := Control.new()
    spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(spacer)
    var tip: Label = UIStyle.label(
        "Düşük vergi istikrarı güçlendirir. Yüksek vergi geliri artırır; huzuru aşındırır.", 11, UIStyle.MUTED
    )
    tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(tip)


func _build_province_panel() -> void:
    var card: PanelContainer = UIStyle.panel(Color(0.06, 0.13, 0.17, 0.96), 16)
    card.anchor_left = 1.0
    card.anchor_right = 1.0
    card.anchor_bottom = 1.0
    card.offset_left = -320
    card.offset_right = -16
    card.offset_top = 90
    card.offset_bottom = -90
    add_child(card)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    scroll.follow_focus = true
    card.add_child(scroll)
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 7)
    scroll.add_child(column)
    column.add_child(UIStyle.label("EYALET KAYDI", 11, UIStyle.GOLD))
    _province_title = UIStyle.label("", 22, UIStyle.TEXT, true)
    _province_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_province_title)
    _province_owner = UIStyle.label("", 12, UIStyle.GOLD)
    _province_owner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_province_owner)
    column.add_child(UIStyle.divider())
    _province_population = _stat_row(column, "Nüfus")
    _province_production = _stat_row(column, "Üretim")
    _province_infrastructure = _stat_row(column, "Altyapı")
    _province_terrain = _stat_row(column, "Arazi")
    _province_defense = _stat_row(column, "Yerel savunma")
    _province_defense.tooltip_text = "Arazi, altyapı, kale ve askerî teknoloji savunmayı etkiler."
    _province_unrest = _stat_row(column, "Huzursuzluk")
    _province_fort = _stat_row(column, "Kale")
    var explanation: Label = UIStyle.label(
        "Altyapı geliri, kale savunmayı; yardım halkın huzurunu artırır.", 11, UIStyle.MUTED
    )
    explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(explanation)
    _invest_button = UIStyle.button("ALTYAPI YATIRIMI", true)
    _invest_button.pressed.connect(_invest_selected)
    column.add_child(_invest_button)
    _fort_button = UIStyle.button("KALE İNŞA ET")
    _fort_button.pressed.connect(_fort_selected)
    column.add_child(_fort_button)
    _relief_button = UIStyle.button("HALKA YARDIM")
    _relief_button.pressed.connect(_relieve_selected)
    column.add_child(_relief_button)
    column.add_child(UIStyle.divider())
    var hint: Label = UIStyle.label(
        "Ordu seç: kendi eyaletine tıkla\nHedef seç: komşu eyalete tıkla\nKaydır: sürükle  ·  Yakınlaştır: teker",
        11,
        UIStyle.MUTED
    )
    column.add_child(hint)


func _build_time_bar() -> void:
    var bar: PanelContainer = UIStyle.panel(Color(0.055, 0.12, 0.16, 0.97), 9)
    bar.anchor_left = 0.0
    bar.anchor_right = 1.0
    bar.anchor_top = 1.0
    bar.anchor_bottom = 1.0
    bar.offset_left = 264
    bar.offset_right = -332
    bar.offset_top = -76
    bar.offset_bottom = -12
    add_child(bar)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 5)
    bar.add_child(row)
    for step in [0, 1, 2, 3, 5]:
        var caption: String = "DUR" if step == 0 else "%dx" % step
        var control: Button = UIStyle.button(caption)
        control.custom_minimum_size = Vector2(52 if step == 0 else 40, 36)
        control.pressed.connect(_set_speed.bind(step))
        row.add_child(control)
        _speed_buttons[step] = control
    var expand := Control.new()
    expand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(expand)
    var minus: Button = UIStyle.button("−")
    minus.custom_minimum_size = Vector2(35, 36)
    minus.pressed.connect(func() -> void: _map.zoom_at_cursor(1.0 / 1.2, _map.size * 0.5))
    row.add_child(minus)
    var plus: Button = UIStyle.button("+")
    plus.custom_minimum_size = Vector2(35, 36)
    plus.pressed.connect(func() -> void: _map.zoom_at_cursor(1.2, _map.size * 0.5))
    row.add_child(plus)
    _status_label = UIStyle.label("", 11, UIStyle.MUTED)
    _status_label.anchor_right = 1.0
    _status_label.anchor_top = 1.0
    _status_label.anchor_bottom = 1.0
    _status_label.offset_left = 274
    _status_label.offset_right = -332
    _status_label.offset_top = -103
    _status_label.offset_bottom = -79
    _status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    add_child(_status_label)
    _clear_status()


func _build_military_panel() -> void:
    var card: PanelContainer = UIStyle.panel(Color(0.055, 0.12, 0.16, 0.97), 12)
    card.anchor_left = 0.0
    card.anchor_right = 1.0
    card.anchor_top = 1.0
    card.anchor_bottom = 1.0
    card.offset_left = 264
    card.offset_right = -332
    card.offset_top = -235
    card.offset_bottom = -113
    add_child(card)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 5)
    card.add_child(column)
    var heading := HBoxContainer.new()
    column.add_child(heading)
    heading.add_child(UIStyle.label("ORDU EMİRLERİ", 11, UIStyle.GOLD))
    _army_summary = UIStyle.label("", 11, UIStyle.MINT)
    _army_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _army_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _army_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    heading.add_child(_army_summary)
    _order_hint = UIStyle.label("", 11, UIStyle.MUTED)
    _order_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    column.add_child(_order_hint)
    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 8)
    column.add_child(actions)
    _recruit_button = UIStyle.button("%d ASKER TOPLA  ·  %d DUKA" % [WorldState.RECRUIT_SIZE, WorldState.RECRUIT_COST])
    _recruit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _recruit_button.pressed.connect(_recruit_selected)
    actions.add_child(_recruit_button)
    _order_button = UIStyle.button("HEDEF SEÇ", true)
    _order_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _order_button.pressed.connect(_order_selected)
    actions.add_child(_order_button)


func _build_diplomacy_panel() -> void:
    var card: PanelContainer = UIStyle.panel(Color(0.055, 0.12, 0.16, 0.97), 10)
    card.anchor_right = 1.0
    card.offset_left = 264
    card.offset_right = -332
    card.offset_top = 90
    card.offset_bottom = 266
    add_child(card)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 4)
    card.add_child(column)
    var heading := HBoxContainer.new()
    column.add_child(heading)
    heading.add_child(UIStyle.label("DİPLOMASİ", 11, UIStyle.GOLD))
    _war_summary = UIStyle.label("", 11, UIStyle.MUTED)
    _war_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _war_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _war_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    heading.add_child(_war_summary)
    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 8)
    column.add_child(actions)
    _declare_button = UIStyle.button("SAVAŞ İLAN ET")
    _declare_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _declare_button.pressed.connect(_declare_selected_war)
    actions.add_child(_declare_button)
    _peace_button = UIStyle.button("BARIŞ YAP", true)
    _peace_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _peace_button.pressed.connect(_offer_selected_peace)
    actions.add_child(_peace_button)
    _peace_hint = UIStyle.label("", 10, UIStyle.MUTED)
    _peace_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    column.add_child(_peace_hint)
    var exchanges := HBoxContainer.new()
    exchanges.add_theme_constant_override("separation", 8)
    column.add_child(exchanges)
    _gift_button = UIStyle.button("ELÇİ GÖNDER  ·  15 D")
    _gift_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _gift_button.pressed.connect(_send_gift)
    exchanges.add_child(_gift_button)
    _trade_button = UIStyle.button("TİCARET ANLAŞMASI  ·  20 D", true)
    _trade_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _trade_button.pressed.connect(_sign_trade)
    exchanges.add_child(_trade_button)
    _trade_hint = UIStyle.label("", 10, UIStyle.MUTED)
    _trade_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    column.add_child(_trade_hint)


func _build_strategy_panel() -> void:
    _strategy_panel = StrategyPanel.new()
    _strategy_panel.configure(world)
    _strategy_panel.anchor_right = 1.0
    _strategy_panel.offset_left = 264
    _strategy_panel.offset_right = -332
    _strategy_panel.offset_top = 276
    _strategy_panel.offset_bottom = 475
    _strategy_panel.visible = false
    _strategy_panel.close_requested.connect(_toggle_strategy)
    add_child(_strategy_panel)


func _stat_row(column: VBoxContainer, title: String) -> Label:
    var row := HBoxContainer.new()
    column.add_child(row)
    var key: Label = UIStyle.label(title, 12, UIStyle.MUTED)
    row.add_child(key)
    var value: Label = UIStyle.label("—", 12, UIStyle.TEXT)
    value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    row.add_child(value)
    return value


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
    _country_full_name.text = str(country["name"])
    _country_government.text = str(country["government"])
    var hub: String = world.active_capital(world.player_country_id)
    _capital_label.text = (
        ("Başkent: " if hub == str(country["capital"]) else "Geçici merkez: ") + str(world.provinces[hub]["name"])
        if hub != ""
        else "Yönetim merkezi yok"
    )
    _treasury_label.text = "%.1f duka" % float(country["treasury"])
    _population_label.text = UIStyle.format_number(world.country_population(world.player_country_id))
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
    _province_title.text = str(province["name"])
    _province_owner.text = (
        str(owner["name"])
        + (
            ("  •  BAŞKENT" if str(owner["capital"]) == capital else "  •  MERKEZ")
            if capital == selected_province_id
            else ""
        )
    )
    _province_population.text = UIStyle.format_number(int(province["population"]))
    _province_production.text = (
        "%.1f" % (float(province["production"]) * (1.0 + float(province["infrastructure"]) * 0.18))
    )
    _province_infrastructure.text = "%d / 5" % int(province["infrastructure"])
    _province_fort.text = "%d / %d" % [int(province["fort"]), StrategyDirector.MAX_FORT]
    var unrest: float = float(province["unrest"])
    _province_unrest.text = "%d / 100" % roundi(unrest)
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
    _invest_button.text = "ALTYAPI AZAMİ" if cost < 0 else "YATIRIM YAP  ·  %d DUKA" % cost
    if not owned:
        _invest_button.tooltip_text = "Yalnızca kendi eyaletlerinize yatırım yapabilirsiniz."
    elif _invest_button.disabled and cost >= 0:
        _invest_button.tooltip_text = "Bu yatırım için hazineniz yetersiz."
    else:
        _invest_button.tooltip_text = "Altyapı, aylık üretimi artırır."
    var fort_cost: int = world.strategy.fort_cost(province)
    _fort_button.disabled = not owned or fort_cost < 0 or float(world.player_country()["treasury"]) < fort_cost
    _fort_button.text = "KALE AZAMİ" if fort_cost < 0 else "KALE KUR  ·  %d DUKA" % fort_cost
    _fort_button.tooltip_text = (
        "Her seviye +300 yerel savunma, +%22 savunma; aylık 0,5 duka bakım. " + "Yalnız kendi eyaletinde."
    )
    _relief_button.disabled = not world.strategy.can_relieve(world, selected_province_id)
    _relief_button.text = "HALKA YARDIM  ·  %d DUKA" % int(StrategyDirector.RELIEF_COST)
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


func _refresh_diplomacy() -> void:
    var target: String = diplomatic_country_id
    if target == "" or not world.countries.has(target) or world.active_capital(target) == "":
        _war_summary.text = "Yabancı bir eyalet seç."
        _war_summary.tooltip_text = _war_summary.text
        _declare_button.disabled = true
        _peace_button.disabled = true
        _peace_button.text = "BARIŞ YAP"
        _declare_button.tooltip_text = "Savaş ilanı için sınır komşusu bir devlet seç."
        _peace_button.tooltip_text = "Barış için savaşta olduğun bir devlet seç."
        _peace_hint.text = "Savaş olmadan yabancı eyalete saldırı emri verilemez."
        _peace_hint.tooltip_text = _peace_hint.text
        _gift_button.disabled = true
        _trade_button.disabled = true
        _gift_button.tooltip_text = "Bir yabancı devlet seç."
        _trade_button.tooltip_text = "Ticaret için yabancı komşu seç."
        _trade_hint.text = "Elçi: ilişki +20  ·  anlaşma: 360 gün gelir."
        _trade_hint.tooltip_text = _trade_hint.text
        return
    var name: String = str(world.countries[target]["name"])
    var declaration: Dictionary = world.diplomacy.war_preview(world, target)
    var peace: Dictionary = world.diplomacy.peace_preview(world, target)
    _declare_button.disabled = not declaration["allowed"]
    _declare_button.tooltip_text = str(declaration["reason"]) if _declare_button.disabled else "Bu devletle savaşa gir."
    _peace_button.disabled = not peace["allowed"]
    _peace_button.text = "BARIŞ YAP"
    _peace_button.tooltip_text = str(peace["reason"])
    if world.diplomacy.is_at_war(world.player_country_id, target):
        var war: Dictionary = world.diplomacy.wars[WarDirector.pair_key(world.player_country_id, target)]
        var score: int = world.diplomacy.war_score_for(world.player_country_id, target)
        var days_at_war: int = world.elapsed_days - int(war["start_day"])
        _war_summary.text = "SAVAŞ: %s  ·  Puan %s  ·  %d gün" % [name, "%+d" % score, days_at_war]
        if peace["allowed"]:
            _peace_hint.text = "Fetihler kalır; %d gün ateşkes." % WarDirector.TRUCE_DAYS
            if score < 0:
                _peace_button.text = "TESLİM OL  ·  %.0f DUKA" % peace["tribute"]
                _peace_hint.text += " Bedel: %.0f duka, %.0f istikrar." % [peace["tribute"], peace["stability_cost"]]
            else:
                _peace_hint.text += " Kazanan taraftan bedel alınmaz."
        else:
            _peace_hint.text = (
                "Barış için %d gün bekle; fetihler kalır, %d gün ateşkes olur."
                % [WarDirector.MIN_PEACE_DAYS - days_at_war, WarDirector.TRUCE_DAYS]
            )
    else:
        var truce_days: int = (
            int(world.diplomacy.truces.get(WarDirector.pair_key(world.player_country_id, target), 0))
            - world.elapsed_days
        )
        _war_summary.text = ("ATEŞKES: %s  ·  %d gün" % [name, truce_days] if truce_days > 0 else "BARIŞ: %s" % name)
        _peace_hint.text = (
            "Ateşkes sürüyor; yeniden savaş ilanı için %d gün bekle." % truce_days
            if truce_days > 0
            else ("Sınır komşusu: savaş ilan edebilirsin." if declaration["allowed"] else str(declaration["reason"]))
        )
    _war_summary.tooltip_text = _war_summary.text
    _peace_hint.tooltip_text = _peace_hint.text
    var gift: Dictionary = world.strategy.gift_preview(world, target)
    var trade: Dictionary = world.strategy.trade_preview(world, target)
    _gift_button.disabled = not gift["allowed"]
    _trade_button.disabled = not trade["allowed"]
    _gift_button.tooltip_text = str(gift["reason"])
    _trade_button.tooltip_text = str(trade["reason"])
    _trade_hint.text = "İlişki %+d  ·  %s" % [world.strategy.relation(world.player_country_id, target), trade["reason"]]
    _trade_hint.tooltip_text = _trade_hint.text + " Elçi: " + str(gift["reason"])


func _on_province_selected(id: String) -> void:
    selected_province_id = id
    if str(world.provinces[id]["owner"]) == world.player_country_id:
        selected_army_id = world.army_at(id)
    else:
        diplomatic_country_id = str(world.provinces[id]["owner"])
    _refresh_province()
    _refresh_military()
    _refresh_diplomacy()
    _show_status(str(world.provinces[id]["name"]) + " seçildi.")


func _on_province_hovered(id: String) -> void:
    if _status_timer != null and not _status_timer.is_stopped():
        return
    if id == "":
        _clear_status()
    else:
        var province: Dictionary = world.provinces[id]
        _status_label.text = "%s  ·  %s" % [province["name"], world.countries[province["owner"]]["name"]]


func _on_month_advanced() -> void:
    var report: Dictionary = world.last_monthly_report
    if not report.is_empty():
        var message: String = (
            "Aylık bilanço: %+.1f duka  ·  İstikrar: %+.2f" % [report["net"], report["stability_delta"]]
        )
        if int(report.get("attrition", 0)) > 0:
            message += "  ·  İkmal kaybı: %d" % report["attrition"]
        if report.get("revolts", []).size() > 0:
            message += "  ·  Ayaklanma: %d eyalet" % report["revolts"].size()
        message += "  ·  Ticaret: +%.1f  ·  Yorgunluk: %.0f" % [report["trade"], report["exhaustion"]]
        _show_status(message)


func _on_military_event(report: Dictionary) -> void:
    if selected_army_id == str(report["army_id"]):
        selected_army_id = str(report["result_army_id"])
    var place: String = str(world.provinces[report["target"]]["name"])
    match str(report["outcome"]):
        "move":
            if selected_army_id == str(report["result_army_id"]):
                _show_status("Ordu %s eyaletine ulaştı." % place)
        "halted":
            _show_status("%s emri durdu: hedefle artık savaş yok." % place)
        "captured":
            if str(report["attacker_country"]) != world.player_country_id:
                _show_status("%s kaybedildi! Savunan kaybı: %d asker." % [place, report["defender_losses"]])
            else:
                var message: String = (
                    "%s ele geçirildi! Kayıp: %d asker · Savunan ordu: %d"
                    % [place, report["attacker_losses"], report["defender_losses"]]
                )
                if str(report["defender_retreat"]) != "":
                    message += " · Çekildi: %s" % world.provinces[report["defender_retreat"]]["name"]
                _show_status(message)
        "repelled":
            if str(report["attacker_country"]) == world.player_country_id:
                _show_status("%s saldırısı püskürtüldü. Kayıp: %d asker." % [place, report["attacker_losses"]])
            else:
                _show_status("%s savunuldu! Düşman kaybı: %d asker." % [place, report["attacker_losses"]])


func _on_war_event(report: Dictionary) -> void:
    var target: String = str(report["target"])
    match str(report["type"]):
        "declared":
            var message: String = (
                "%s ile savaş başladı. Sınırdaki ordular karşı hamle yapabilir." % world.countries[target]["name"]
            )
            if bool(report.get("broke_pact", false)):
                message += " Ticaret bozuldu: −5 istikrar."
            _show_status(message)
        "peace":
            _show_status(
                (
                    "%s ile barış yapıldı. Fetihler kalır; %d gün ateşkes. Bedel: %.0f duka, %.0f istikrar."
                    % [
                        world.countries[target]["name"],
                        WarDirector.TRUCE_DAYS,
                        report["tribute"],
                        report["stability_cost"]
                    ]
                )
            )
        "eliminated":
            if target == world.player_country_id:
                _set_speed(0)
                _show_status("Devletin topraksız kaldı. Seferi menüden yeniden başlatabilirsin.")
            else:
                _show_status("%s devleti topraksız kaldı; savaş sona erdi." % world.countries[target]["name"])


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


func _toggle_strategy() -> void:
    _strategy_panel.visible = not _strategy_panel.visible
    UIStyle.style_button(_strategy_toggle, _strategy_panel.visible)
    _show_status(
        (
            "Strateji divanı açık: araştırma ve politika kararları."
            if _strategy_panel.visible
            else "Strateji divanı kapatıldı."
        )
    )


func _toggle_map_mode() -> void:
    _map.set_view_mode("unrest" if _map.view_mode == "political" else "political")
    _map_mode_button.text = "SİYASİ HARİTA" if _map.view_mode == "unrest" else "HUZUR HARİTASI"
    UIStyle.style_button(_map_mode_button, _map.view_mode == "unrest")
    _map_mode_button.add_theme_font_size_override("font_size", 11)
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
        _status_label.text = "1444 • şematik atlas   ·   F: divan   ·   M: huzur haritası   ·   BOŞLUK: duraklat"
        _status_label.tooltip_text = _status_label.text


func _focus_start() -> void:
    var capital: String = str(world.player_country()["capital"])
    _map.focus_on_province(capital)
