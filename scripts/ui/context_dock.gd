class_name ContextDock
extends PanelContainer
## Only one contextual page is shown at a time; the map is never covered by
## permanent diplomacy and army command panels.

const TABS := {"province": "EYALET", "cities": "ŞEHİRLER", "army": "ORDU", "diplomacy": "DİPLOMASİ"}

var pages: Dictionary = {}
var active_tab: String = "province"
var _buttons: Dictionary = {}


func configure(page_nodes: Dictionary) -> void:
    pages = page_nodes


func _ready() -> void:
    add_theme_stylebox_override("panel", UIStyle.box(Color("#101e28"), UIStyle.BORDER, 6, 4))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 3)
    add_child(row)
    for id in TABS:
        var button: Button = UIStyle.button(TABS[id])
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.add_theme_font_size_override("font_size", 10)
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
        UIStyle.style_button(_buttons[id], id == tab)
        _buttons[id].add_theme_font_size_override("font_size", 10)
