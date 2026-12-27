class_name ProvincePanel
extends PanelContainer
## Readable province inspector with fixed, always reachable action footer.
## The simulation and validation stay in WorldState/StrategyDirector.

var title: Label
var owner_label: Label
var owner_mark: ColorRect
var income: Label
var population: Label
var production: Label
var infrastructure: Label
var terrain: Label
var defense: Label
var unrest: Label
var unrest_bar: ProgressBar
var fort: Label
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
    details.add_theme_constant_override("separation", 7)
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
    var label: Label = UIStyle.label(caption, 12, UIStyle.MUTED)
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(label)
    var value: Label = UIStyle.label("", 13, UIStyle.TEXT)
    value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    row.add_child(value)
    return value
