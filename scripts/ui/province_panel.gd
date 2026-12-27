class_name ProvincePanel
extends PanelContainer
## Readable province inspector with fixed, always reachable action footer.
## The simulation and validation stay in WorldState/StrategyDirector.

var title: Label
var owner_label: Label
var owner_mark: ColorRect
var source_note: Label
var income: Label
var population: Label
var production: Label
var infrastructure: Label
var terrain: Label
var defense: Label
var unrest: Label
var unrest_bar: ProgressBar
var fort: Label
var port: Label
var siege: Label
var cities: Label
var neighbors: Label
var invest_button: Button
var fort_button: Button
var relief_button: Button


func _ready() -> void:
    add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PANEL, UIStyle.BORDER, 7, 15))
    var frame := VBoxContainer.new()
    frame.add_theme_constant_override("separation", 6)
    add_child(frame)
    frame.add_child(UIStyle.section("EYALET  /  YÖNETİM"))
    title = UIStyle.label("", 23, UIStyle.TEXT, true)
    title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    frame.add_child(title)
    var identity := HBoxContainer.new()
    identity.add_theme_constant_override("separation", 7)
    frame.add_child(identity)
    owner_mark = ColorRect.new()
    owner_mark.custom_minimum_size = Vector2(8, 8)
    owner_mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    identity.add_child(owner_mark)
    owner_label = UIStyle.label("", 12, UIStyle.GOLD)
    owner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    owner_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    identity.add_child(owner_label)
    source_note = UIStyle.label("", 11, UIStyle.GOLD_SOFT)
    source_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    source_note.visible = false  # The default schematic campaign retains its original hierarchy.
    frame.add_child(source_note)
    income = UIStyle.label("", 13, UIStyle.MINT)
    income.tooltip_text = "Yerel aylık vergi/ticaret tahmini; ülke geneli anlaşmalar hariç."
    frame.add_child(income)
    frame.add_child(UIStyle.spacer(1))

    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    scroll.follow_focus = true
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    frame.add_child(scroll)
    var details := VBoxContainer.new()
    details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    details.add_theme_constant_override("separation", 5)
    scroll.add_child(details)
    details.add_child(UIStyle.section("HALK VE ÜRETİM"))
    var highlights := HBoxContainer.new()
    highlights.add_theme_constant_override("separation", 8)
    details.add_child(highlights)
    population = _metric(highlights, "NÜFUS")
    production = _metric(highlights, "ÜRETİM")
    details.add_child(UIStyle.spacer(2))
    details.add_child(UIStyle.section("YÖNETİM"))
    infrastructure = _row(details, "Altyapı")
    terrain = _row(details, "Arazi")
    unrest = _row(details, "Huzursuzluk")
    unrest_bar = UIStyle.progress(UIStyle.GOLD_SOFT)
    details.add_child(unrest_bar)
    details.add_child(UIStyle.spacer(2))
    details.add_child(UIStyle.section("SAVUNMA VE YOLLAR"))
    defense = _row(details, "Yerel savunma")
    fort = _row(details, "Kale")
    port = _row(details, "Liman / abluka")
    siege = _row(details, "Kuşatma")
    cities = _row(details, "Yerleşim")
    neighbors = _row(details, "Komşu eyalet")

    frame.add_child(UIStyle.divider())
    invest_button = UIStyle.button("ALTYAPI YATIRIMI", true)
    frame.add_child(invest_button)
    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 7)
    frame.add_child(actions)
    fort_button = UIStyle.button("KALE KUR")
    fort_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    fort_button.add_theme_font_size_override("font_size", 12)
    actions.add_child(fort_button)
    relief_button = UIStyle.button("HALKA YARDIM")
    relief_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    relief_button.add_theme_font_size_override("font_size", 12)
    actions.add_child(relief_button)


func show_source_metadata(world: WorldState, province_id: String) -> void:
    var source_based: bool = int(world.scenario.get("schema_version", 1)) == 2
    source_note.visible = source_based
    if source_based:
        var reference: Dictionary = world.atlas_by_id[province_id]["source"]
        var footprint: bool = world.provinces[province_id]["administrative_status"] == "polity_footprint_not_admin_province"
        if footprint:
            source_note.text = (
                "SİYASİ YAYILIM · %s (%d–%d) / ana ada; county değil"
                % [reference["political_name"], reference["period"][0], reference["period"][1]]
            )
            source_note.tooltip_text = (
                "Cliopatria v0.2.2 dönemsel yaklaşık siyasi yayılımı (CC BY 4.0) ∩ "
                + "Natural Earth 10m bugünkü ana ada kıyısı (public domain). "
                + "1444 tarihli idari eyalet/county değil; kaynakta boş bölgeler atanmadı. "
                + "Sahiplik oyun başladıktan sonra değişebilir. Kaynak: docs/HISTORICAL-CAMPAIGN-PLAN.md."
            )
            production.tooltip_text = "Üretim, arazi sınıfı ve altyapı: temsili oyun dengesi; tarihsel hasılat değildir."
        else:
            source_note.text = (
                "KAYNAK HÜCRESİ · %s (%d–%d) / bugünkü %s"
                % [reference["political_name"], reference["period"][0], reference["period"][1], reference["modern_admin1"]]
            )
            source_note.tooltip_text = (
                "Dönemsel yaklaşık siyasi yayılım + modern Natural Earth ADM1 kesişimi. "
                + "1444 idari sınırı değildir; mevcut oyun sahipliği kaynaktan sonra değişebilir. "
                + "Seshat Cliopatria v0.2.2 (CC BY 4.0)."
            )
        population.tooltip_text = "Temsili oyun nüfusu; tarihsel sayım değildir."


func _metric(parent: HBoxContainer, caption: String) -> Label:
    var card: PanelContainer = UIStyle.panel(UIStyle.PANEL_INSET, 9)
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(card)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 1)
    card.add_child(column)
    column.add_child(UIStyle.label(caption, 10, UIStyle.MUTED))
    var value: Label = UIStyle.label("", 18, UIStyle.TEXT, true)
    column.add_child(value)
    return value


func _row(parent: VBoxContainer, caption: String) -> Label:
    var row := HBoxContainer.new()
    parent.add_child(row)
    var label: Label = UIStyle.label(caption, 13, UIStyle.MUTED)
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(label)
    var value: Label = UIStyle.label("", 14, UIStyle.TEXT)
    value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    row.add_child(value)
    return value


func refresh(world: WorldState, province_id: String) -> void:
    if province_id == "" or not world.provinces.has(province_id):
        return
    var province_data: Dictionary = world.provinces[province_id]
    var country_data: Dictionary = world.countries[province_data["owner"]]
    var capital: String = world.active_capital(str(province_data["owner"]))
    owner_mark.color = Color(str(country_data["color"]))
    title.text = str(province_data["name"])
    owner_label.text = (
        str(country_data["name"])
        + (
            ("  •  BAŞKENT" if str(country_data["capital"]) == capital else "  •  MERKEZ")
            if capital == province_id
            else ""
        )
    )
    show_source_metadata(world, province_id)
    var income_data: Dictionary = world.strategy.province_income_estimate(world, province_id)
    income.text = "+%.1f vergi  ·  +%.1f ticaret / ay" % [income_data["tax"], income_data["trade"]]
    population.text = UIStyle.format_number(int(province_data["population"]))
    production.text = (
        "%.1f" % (float(province_data["production"]) * (1.0 + float(province_data["infrastructure"]) * 0.18))
    )
    infrastructure.text = "%d / 5" % int(province_data["infrastructure"])
    fort.text = "%d / %d" % [int(province_data["fort"]), StrategyDirector.MAX_FORT]
    var port_level: int = int(province_data["port"])
    var blockade: float = world.naval.blockade(world, province_id)
    port.text = (
        ("%d / %d  ·  %%%d abluka" % [port_level, NavalDirector.MAX_PORT, roundi(blockade * 100.0)])
        if port_level > 0
        else "Yok"
    )
    port.tooltip_text = (
        "Yalnızca senaryoda tanımlanan limanlar gemi kurabilir. Denizdeki düşman kadırgaları "
        + "yerel ticareti ve kuşatma hızını etkiler; bu kara geçidi değildir."
    )
    if port_level > 0 and str(world.scenario.get("id", "")) == ScenarioCatalog.BRITAIN_ID:
        for city_id in world.cities.by_province[province_id]:
            var city: Dictionary = world.cities.cities[city_id]
            if city["role"] == "port":
                port.tooltip_text += (
                    " %s: %s · %s · Seviye/filo 1444 kaydı değil, oyun dengesidir."
                    % [city["name"], world.atlas["sources"]["port_evidence"].get(city["name"], ""),
                       world.atlas["sources"]["port_confidence"].get(city["name"], "")]
                )
                break
    if world.sieges.sieges.has(province_id):
        var siege_state: Dictionary = world.sieges.sieges[province_id]
        siege.text = "%%%d  ·  savunma morali %d" % [siege_state["progress"], siege_state["morale"]]
        siege.tooltip_text = (
            "Kuşatan: %s · kuşatıcı erzağı: %d/100 · ekipman: %d/%d"
            % [
                world.countries[siege_state["attacker"]]["name"],
                siege_state["supplies"],
                siege_state["equipment"],
                SiegeDirector.MAX_EQUIPMENT
            ]
        )
    else:
        siege.text = "Yok"
        siege.tooltip_text = "Kale ele geçirildiğinde değil, teslim olduğunda eyalet el değiştirir."
    cities.text = str(world.cities.by_province[province_id].size())
    var neighbors_list: Array[String] = world.neighbors_of(province_id)
    neighbors.text = str(neighbors_list.size())
    var names := PackedStringArray()
    for id in neighbors_list:
        names.append(str(world.provinces[id]["name"]))
    neighbors.tooltip_text = "Bağlantılar: " + ", ".join(names)
    var unrest_value: float = float(province_data["unrest"])
    unrest.text = "%d / 100" % roundi(unrest_value)
    unrest_bar.value = unrest_value
    unrest.tooltip_text = (
        "75 puanda yerel ayaklanma: nüfus, altyapı ve istikrar kaybı. "
        + "Huzursuzluk vergiyi ve nüfus artışını da azaltır."
    )
    var terrain_names: Dictionary = {
        "urban": "Kent",
        "plains": "Ova",
        "hills": "Tepe",
        "mountains": "Dağ",
        "coast": "Kıyı",
        "forest": "Orman",
        "desert": "Çöl"
    }
    terrain.text = str(terrain_names.get(str(province_data["terrain"]), province_data["terrain"]))
    defense.text = (
        "%s  ·  x%.2f"
        % [UIStyle.format_number(world.local_defense(province_id)), world.defense_multiplier(province_id)]
    )
    var cost: int = world.investment_cost(province_id)
    var owned: bool = str(province_data["owner"]) == world.player_country_id
    invest_button.disabled = not owned or cost < 0 or float(world.player_country()["treasury"]) < float(cost)
    invest_button.text = (
        "ALTYAPI AZAMİ"
        if cost < 0
        else "ALTYAPI +%.1f ÜRETİM  ·  %d D" % [float(province_data["production"]) * 0.18, cost]
    )
    if not owned:
        invest_button.tooltip_text = "Yalnızca kendi eyaletlerinize yatırım yapabilirsiniz."
    elif invest_button.disabled and cost >= 0:
        invest_button.tooltip_text = "Bu yatırım için hazineniz yetersiz."
    else:
        invest_button.tooltip_text = "Altyapı, aylık üretimi artırır."
    var fort_cost: int = world.strategy.fort_cost(province_data)
    fort_button.disabled = (
        not owned
        or fort_cost < 0
        or float(world.player_country()["treasury"]) < fort_cost
        or world.sieges.sieges.has(province_id)
    )
    fort_button.text = "KALE AZAMİ" if fort_cost < 0 else "KALE KUR  ·  %d D" % fort_cost
    fort_button.tooltip_text = (
        "Kuşatma sırasında kale yükseltilemez."
        if world.sieges.sieges.has(province_id)
        else "Her seviye +300 yerel savunma, +%22 savunma; aylık 0,5 duka bakım. Yalnız kendi eyaletinde."
    )
    relief_button.disabled = not world.strategy.can_relieve(world, province_id)
    relief_button.text = "YARDIM  ·  %d D" % int(StrategyDirector.RELIEF_COST)
    relief_button.tooltip_text = "15+ huzursuzlukta −32 puan; ayaklanma sonrası beklemeyi bitirir."
