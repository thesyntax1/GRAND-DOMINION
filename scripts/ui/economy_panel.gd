class_name EconomyPanel
extends PanelContainer
## The same monthly_balance() shown in the country ledger, not a second
## simulation. Bars show current revenue shares, not invented historical trends.

signal tax_changed(rate: int)

var world: WorldState
var selected_province_id: String = ""

var _title: Label
var _treasury: Label
var _net: Label
var _tax: Label
var _trade: Label
var _income: Label
var _tribute: Label
var _tribute_expense: Label
var _expenses: Label
var _administration: Label
var _admin_button: Button
var _tax_share: Label
var _trade_share: Label
var _tax_bar: ProgressBar
var _trade_bar: ProgressBar
var _rate: Label
var _slider: HSlider
var _local_title: Label
var _local: Label


func configure(state: WorldState) -> void:
    world = state


func _ready() -> void:
    add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PANEL, UIStyle.BORDER, 7, 16))
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    scroll.follow_focus = true
    add_child(scroll)
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 7)
    scroll.add_child(column)

    column.add_child(UIStyle.section("HAZİNE  /  AYLIK DEFTER"))
    _title = UIStyle.label("", 19, UIStyle.TEXT, true)
    column.add_child(_title)
    column.add_child(UIStyle.label("Mevcut kararlarla gelecek ayın tahmini", 12, UIStyle.MUTED))
    column.add_child(UIStyle.spacer(3))
    var highlights := HBoxContainer.new()
    highlights.add_theme_constant_override("separation", 8)
    column.add_child(highlights)
    _treasury = _metric(highlights, "HAZİNE", UIStyle.GOLD)
    _net = _metric(highlights, "NET / AY", UIStyle.MINT)
    column.add_child(UIStyle.spacer(4))
    column.add_child(UIStyle.section("GELİR KAYNAKLARI"))
    _tax = _row(column, "Eyalet vergileri")
    _tax_share = UIStyle.label("", 11, UIStyle.MUTED)
    column.add_child(_tax_share)
    _tax_bar = UIStyle.progress(UIStyle.GOLD_SOFT)
    column.add_child(_tax_bar)
    _trade = _row(column, "Ticaret ve pazarlar")
    _trade_share = UIStyle.label("", 11, UIStyle.MUTED)
    column.add_child(_trade_share)
    _trade_bar = UIStyle.progress(UIStyle.MINT)
    column.add_child(_trade_bar)
    _tribute = _row(column, "Himaye geliri")
    _income = _row(column, "TOPLAM GELİR", UIStyle.GOLD)
    column.add_child(UIStyle.divider())
    _expenses = _row(column, "Yönetim / ordu / filo", UIStyle.RED)
    _tribute_expense = _row(column, "Bunun içinde haraç")
    _expenses.tooltip_text = "Yönetim, ordu, kale ve filoların aylık bakım giderlerinin toplamı."
    column.add_child(UIStyle.spacer(3))
    column.add_child(UIStyle.section("VERGİ KARARI"))
    _rate = UIStyle.label("", 14, UIStyle.TEXT)
    column.add_child(_rate)
    _slider = HSlider.new()
    _slider.min_value = 10
    _slider.max_value = 45
    _slider.step = 5
    _slider.custom_minimum_size = Vector2(0, 23)
    _slider.value_changed.connect(_on_tax_changed)
    column.add_child(_slider)
    column.add_child(UIStyle.divider())
    column.add_child(UIStyle.section("ÜCRETLİ SİVİL İDARE"))
    _administration = UIStyle.label("", 12, UIStyle.MUTED)
    _administration.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_administration)
    _admin_button = UIStyle.button("İDAREYİ GELİŞTİR", true)
    _admin_button.pressed.connect(_on_administration)
    column.add_child(_admin_button)
    column.add_child(UIStyle.divider())
    _local_title = UIStyle.section("SEÇİLİ EYALET")
    column.add_child(_local_title)
    _local = UIStyle.label("", 12, UIStyle.MUTED)
    _local.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _local.tooltip_text = "Ülke geneli komşuluk ve anlaşma ticareti bu eyalete paylaştırılmaz."
    column.add_child(_local)
    world.values_changed.connect(refresh)
    refresh()


func select_province(id: String) -> void:
    selected_province_id = id
    refresh()


func refresh() -> void:
    if world == null or world.player_country_id == "":
        return
    var country: Dictionary = world.player_country()
    var balance: Dictionary = world.monthly_balance(world.player_country_id)
    _title.text = str(country["short_name"]) + "  ·  EKONOMİ"
    _treasury.text = "%.1f D" % float(country["treasury"])
    _net.text = "%+.1f D" % float(balance["net"])
    _net.add_theme_color_override("font_color", UIStyle.MINT if float(balance["net"]) >= 0.0 else UIStyle.RED)
    _tax.text = "+%.1f D" % float(balance["tax"])
    _trade.text = "+%.1f D" % float(balance["trade"])
    _income.text = "+%.1f D" % float(balance["income"])
    _tribute.text = "+%.1f D" % float(balance["tribute_received"])
    _expenses.text = "−%.1f D" % float(balance["expenses"])
    _tribute_expense.text = "−%.1f D" % float(balance["tribute_paid"])
    var income: float = float(balance["income"])
    var tax_percent: int = roundi(float(balance["tax"]) / income * 100.0) if income > 0.0 else 0
    var trade_percent: int = roundi(float(balance["trade"]) / income * 100.0) if income > 0.0 else 0
    _tax_share.text = "Gelirin %%%d'i" % tax_percent
    _trade_share.text = "Gelirin %%%d'i" % trade_percent
    _tax_bar.value = tax_percent
    _trade_bar.value = trade_percent
    var rate: int = int(country["tax_rate"])
    _slider.set_value_no_signal(rate)
    _rate.text = "%%%d  ·  %s" % [rate, "yüksek vergi, istikrar kaybı" if rate > 30 else "vergi ayarlanabilir"]
    var level: int = int(country["administration"])
    var cost: int = world.strategy.administration_cost(world, world.player_country_id)
    _administration.text = (
        "Seviye %d/%d · %.1f D/ay bakım; isyan baskısı −%d, aylık istikrar +%.2f."
        % [
            level,
            StrategyDirector.MAX_ADMINISTRATION,
            world.strategy.administration_upkeep(world, world.player_country_id),
            level * 4,
            level * 0.1
        ]
    )
    _admin_button.disabled = cost < 0 or float(country["treasury"]) < cost
    _admin_button.text = "İDAREYİ GELİŞTİR · %d D" % cost if cost >= 0 else "İDARE TAMAMLANDI"
    _admin_button.tooltip_text = (
        "Gerçek ücretli memurlar: istikrar, araştırma ve huzursuzluk etkisi; aylık bakım bütçede."
        if cost >= 0
        else "Azami idare kapasitesi."
    )
    if world.provinces.has(selected_province_id):
        var province: Dictionary = world.provinces[selected_province_id]
        var owner: String = str(world.countries[province["owner"]]["short_name"])
        var local: Dictionary = world.strategy.province_income_estimate(world, selected_province_id)
        _local_title.text = "SEÇİLİ EYALET  /  %s" % province["name"]
        _local.text = (
            "%s  ·  +%.1f vergi  /  +%.1f ticaret (aylık yerel tahmin)" % [owner, local["tax"], local["trade"]]
        )
    else:
        _local_title.text = "SEÇİLİ EYALET"
        _local.text = "Bir eyalet seçerek yerel katkıyı gör."


func _metric(parent: HBoxContainer, title: String, tint: Color) -> Label:
    var card: PanelContainer = UIStyle.panel(UIStyle.PANEL_INSET, 10)
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(card)
    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 2)
    card.add_child(content)
    content.add_child(UIStyle.label(title, 10, UIStyle.MUTED))
    var value: Label = UIStyle.label("", 19, tint, true)
    content.add_child(value)
    return value


func _row(parent: VBoxContainer, caption: String, tint: Color = UIStyle.TEXT) -> Label:
    var row := HBoxContainer.new()
    parent.add_child(row)
    var label: Label = UIStyle.label(caption, 13, UIStyle.MUTED)
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(label)
    var value: Label = UIStyle.label("", 14, tint)
    value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    row.add_child(value)
    return value


func _on_tax_changed(value: float) -> void:
    if world.set_tax_rate(world.player_country_id, int(value)):
        tax_changed.emit(int(value))


func _on_administration() -> void:
    world.strategy.build_administration(world, world.player_country_id)
