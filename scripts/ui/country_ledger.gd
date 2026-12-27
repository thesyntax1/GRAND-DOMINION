class_name CountryLedger
extends PanelContainer
## Compact optional state ledger; numbers are filled from WorldState by the
## owning game screen so the main map remains the primary view.

var full_name: Label
var government: Label
var capital: Label
var stability: Label
var stability_bar: ProgressBar
var exhaustion: Label
var tax: Label
var trade: Label
var expenses: Label
var net: Label
var tax_slider: HSlider
var tax_value: Label
var tax_hint: Label


func _ready() -> void:
    add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PANEL, UIStyle.BORDER, 7, 16))
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 8)
    add_child(column)
    column.add_child(UIStyle.section("DEVLET  /  HAZİNE DEFTERİ"))
    full_name = UIStyle.label("", 21, UIStyle.TEXT, true)
    full_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(full_name)
    government = UIStyle.label("", 12, UIStyle.GOLD_SOFT)
    column.add_child(government)
    capital = UIStyle.label("", 12, UIStyle.MUTED)
    column.add_child(capital)
    column.add_child(UIStyle.spacer(4))
    stability = UIStyle.label("", 13, UIStyle.TEXT)
    column.add_child(stability)
    stability_bar = UIStyle.progress(UIStyle.GOLD_SOFT)
    column.add_child(stability_bar)
    exhaustion = UIStyle.label("", 12, UIStyle.MUTED)
    column.add_child(exhaustion)
    column.add_child(UIStyle.divider())
    column.add_child(UIStyle.section("AYLIK BİLANÇO"))
    tax = _row(column, "Eyalet vergileri")
    trade = _row(column, "Ticaret / pazar")
    expenses = _row(column, "Yönetim / bakım")
    column.add_child(UIStyle.divider())
    net = _row(column, "NET / AY", UIStyle.MINT)
    column.add_child(UIStyle.spacer(5))
    column.add_child(UIStyle.section("VERGİ ORANI"))
    tax_value = UIStyle.label("", 18, UIStyle.TEXT, true)
    column.add_child(tax_value)
    tax_slider = HSlider.new()
    tax_slider.min_value = 10
    tax_slider.max_value = 45
    tax_slider.step = 5
    tax_slider.custom_minimum_size = Vector2(0, 22)
    column.add_child(tax_slider)
    tax_hint = UIStyle.label("", 12, UIStyle.MUTED)
    tax_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(tax_hint)


func _row(column: VBoxContainer, caption: String, tint: Color = UIStyle.TEXT) -> Label:
    var row := HBoxContainer.new()
    column.add_child(row)
    var label: Label = UIStyle.label(caption, 12, UIStyle.MUTED)
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    row.add_child(label)
    var value: Label = UIStyle.label("", 13, tint)
    value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    row.add_child(value)
    return value
