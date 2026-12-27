class_name CityPanel
extends PanelContainer
## Contextual settlement detail: inhabitants are part of the province total;
## the market action changes the same trade calculation used by the budget.

signal city_chosen(city_id: String)

var world: WorldState
var selected_province_id: String = ""
var selected_city_id: String = ""

var _heading: Label
var _share: Label
var _city_buttons: Dictionary = {}
var _city_title: Label
var _role: Label
var _population: Label
var _province_total: Label
var _market_level: Label
var _income: Label
var _market_button: Button


func configure(state: WorldState) -> void:
    world = state


func _ready() -> void:
    add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PANEL, UIStyle.BORDER, 7, 15))
    var frame := VBoxContainer.new()
    frame.add_theme_constant_override("separation", 7)
    add_child(frame)
    frame.add_child(UIStyle.section("ŞEHİRLER  /  EYALET İÇİ"))
    _heading = UIStyle.label("", 23, UIStyle.TEXT, true)
    frame.add_child(_heading)
    _share = UIStyle.label("", 13, UIStyle.MUTED)
    _share.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    frame.add_child(_share)
    frame.add_child(UIStyle.spacer(2))

    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    scroll.follow_focus = true
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    frame.add_child(scroll)
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 8)
    scroll.add_child(column)
    column.add_child(UIStyle.section("YERLEŞİM SEÇ"))
    for index in range(2):
        var button: Button = UIStyle.button("")
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        button.add_theme_font_size_override("font_size", 13)
        button.pressed.connect(_choose_from_list.bind(index))
        column.add_child(button)
        _city_buttons[index] = button

    var detail: PanelContainer = UIStyle.panel(UIStyle.PANEL_INSET, 14)
    column.add_child(detail)
    var info := VBoxContainer.new()
    info.add_theme_constant_override("separation", 9)
    detail.add_child(info)
    _city_title = UIStyle.label("", 21, UIStyle.TEXT, true)
    info.add_child(_city_title)
    _role = UIStyle.label("", 11, UIStyle.GOLD)
    info.add_child(_role)
    info.add_child(UIStyle.divider())
    _population = _row(info, "Kent nüfusu")
    _province_total = _row(info, "Eyalet toplamı")
    _market_level = _row(info, "Pazar düzeyi")
    _income = _row(info, "Ticarete katkı")
    _income.add_theme_color_override("font_color", UIStyle.MINT)
    var note: Label = UIStyle.label(
        "Pazar geliri huzur, kent nüfusu ve araştırmaya bağlıdır. Kent nüfusu eyalet toplamının içindedir.",
        11,
        UIStyle.MUTED
    )
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(note)
    frame.add_child(UIStyle.divider())
    _market_button = UIStyle.button("PAZAR KUR", true)
    _market_button.pressed.connect(_build_market)
    frame.add_child(_market_button)
    world.values_changed.connect(refresh)


func select_province(province_id: String) -> void:
    if not world.cities.by_province.has(province_id):
        return
    selected_province_id = province_id
    if selected_city_id not in world.cities.by_province[province_id]:
        selected_city_id = str(world.cities.by_province[province_id][0])
    refresh()


func select_city(city_id: String) -> void:
    if not world.cities.cities.has(city_id):
        return
    selected_province_id = str(world.cities.cities[city_id]["province"])
    selected_city_id = city_id
    refresh()


func refresh() -> void:
    if not world.cities.by_province.has(selected_province_id):
        return
    var province: Dictionary = world.provinces[selected_province_id]
    var ids: Array = world.cities.by_province[selected_province_id]
    _heading.text = str(province["name"])
    var city_total: int = 0
    for id in ids:
        city_total += int(world.cities.cities[id]["population"])
    var province_total: int = int(province["population"])
    var share: int = roundi(float(city_total) / float(province_total) * 100.0) if province_total > 0 else 0
    _share.text = "%d yerleşim  ·  %s kentli (eyaletin %%%d'ü)" % [ids.size(), UIStyle.format_number(city_total), share]
    if str(world.scenario.get("id", "")) == ScenarioCatalog.BRITAIN_ID:
        _share.tooltip_text = (
            "Kent adları kaynaklıdır; haritadaki noktalar Natural Earth 10m bugünkü konumlarıdır, "
            + "1444 kent sınırları değildir. Kent nüfusu ve pazar düzeyi yalnız oyun dengesidir."
        )
    elif int(world.scenario.get("schema_version", 1)) == 2:
        _share.tooltip_text = "İki temsili oyun yerleşimi; konum/ad ve nüfus tarihsel kent kaydı değildir."
    for index in range(ids.size()):
        var city: Dictionary = world.cities.cities[ids[index]]
        var button: Button = _city_buttons[index]
        button.text = "%s    ·    %s" % [city["name"], UIStyle.format_number(int(city["population"]))]
        button.tooltip_text = (
            "Eyalet merkezi  ·  " + CityDirector.ROLE_NAMES[city["role"]]
            if index == 0
            else str(CityDirector.ROLE_NAMES[city["role"]])
        )
        if str(world.scenario.get("id", "")) == ScenarioCatalog.BRITAIN_ID:
            var evidence: String = str(world.atlas["sources"]["city_evidence"].get(city["name"], ""))
            var confidence: String = str(world.atlas["sources"]["city_confidence"].get(city["name"], ""))
            button.tooltip_text += " · Modern NE kent noktası; tarihsel rol: " + evidence + " · " + confidence
        UIStyle.style_button(button, ids[index] == selected_city_id)
        button.alignment = HORIZONTAL_ALIGNMENT_LEFT
        button.add_theme_font_size_override("font_size", 12)
    var selected: Dictionary = world.cities.cities[selected_city_id]
    _city_title.text = str(selected["name"])
    _role.text = (
        ("EYALET MERKEZİ  ·  " if selected["center"] else "YERLEŞİM  ·  ")
        + str(CityDirector.ROLE_NAMES[selected["role"]])
    )
    _population.text = UIStyle.format_number(int(selected["population"]))
    _province_total.text = UIStyle.format_number(province_total)
    _market_level.text = "%d / %d" % [selected["market"], CityDirector.MAX_MARKET]
    var owner: Dictionary = world.countries[province["owner"]]
    var factor: float = world.strategy.trade_modifier(owner)
    var income: float = world.cities.trade_base(selected_city_id, province) * factor
    _income.text = "+%.1f duka/ay" % income
    _income.tooltip_text = "Aylık bütçedeki ticaret gelirinin bu kentten gelen yaklaşık payı (toplam 0,1'e yuvarlanır)."
    var cost: int = world.cities.market_cost(selected_city_id)
    var owned: bool = str(province["owner"]) == world.player_country_id
    _market_button.disabled = not owned or cost < 0 or float(world.player_country()["treasury"]) < cost
    var gain: float = world.cities.market_gain_base(selected_city_id, province) * factor
    _market_button.text = "PAZAR AZAMİ" if cost < 0 else "PAZAR +%.1f/AY  ·  %d DUKA" % [gain, cost]
    _market_button.tooltip_text = (
        "Bu kent yabancı bir devlete ait."
        if not owned
        else (
            "Pazar en yüksek düzeyde."
            if cost < 0
            else (
                "Yeterli dukan yok."
                if _market_button.disabled
                else "Tahmini aylık ticaret artışı; bütçe 0,1'e yuvarlanır."
            )
        )
    )


func _row(parent: VBoxContainer, caption: String) -> Label:
    var row := HBoxContainer.new()
    parent.add_child(row)
    row.add_child(UIStyle.label(caption, 14, UIStyle.MUTED))
    var value: Label = UIStyle.label("—", 14, UIStyle.TEXT)
    value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    row.add_child(value)
    return value


func _choose_from_list(index: int) -> void:
    var id: String = str(world.cities.by_province[selected_province_id][index])
    select_city(id)
    city_chosen.emit(id)


func _build_market() -> void:
    world.cities.build_market(world, selected_city_id)
