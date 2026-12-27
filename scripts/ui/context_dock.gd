class_name ContextDock
extends PanelContainer
## Only one contextual page is shown at a time; the map is never covered by
## permanent diplomacy and army command panels.

const TABS := {
    "province": "EYALET", "cities": "ŞEHİR", "army": "ORDU", "naval": "FİLO", "diplomacy": "DİPLO", "economy": "BÜTÇE"
}
const DESCRIPTIONS := {
    "province": "Eyalet, liman ve kuşatma ayrıntıları",
    "cities": "Yerleşimler ve pazarlar",
    "army": "Ordu, komutan ve kuşatma emirleri",
    "naval": "Filo, deniz rotası ve taşıma emirleri",
    "diplomacy": "Savaş ve ilişki kararları",
    "economy": "Devlet ve eyalet bütçesi"
}

var pages: Dictionary = {}
var active_tab: String = "province"
var _buttons: Dictionary = {}


func configure(page_nodes: Dictionary) -> void:
    pages = page_nodes


func _ready() -> void:
    add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PANEL, UIStyle.BORDER, 6, 4))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 2)
    add_child(row)
    for id in TABS:
        var button := Button.new()
        button.text = TABS[id]
        button.tooltip_text = str(DESCRIPTIONS[id])
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.pressed.connect(select.bind(id))
        row.add_child(button)
        _buttons[id] = button
    select(active_tab)


func select(tab: String) -> void:
    if not pages.has(tab):
        return
    active_tab = tab
    for id in pages:
        pages[id].visible = id == tab
        UIStyle.style_tab(_buttons[id], id == tab)
