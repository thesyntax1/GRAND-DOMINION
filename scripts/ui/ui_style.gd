class_name UIStyle
extends RefCounted
## Small shared theme. All UI uses bundled OFL fonts; no system-font dependency.

const BODY_FONT = preload("res://assets/fonts/Manrope.ttf")
const DISPLAY_FONT = preload("res://assets/fonts/Cinzel.ttf")

const INK := Color("#0b1b27")
const PANEL := Color("#142633")
const PANEL_RAISED := Color("#23404a")
const GOLD := Color("#edcf91")
const GOLD_SOFT := Color("#d0ac69")
const TEXT := Color("#faf4e8")
const MUTED := Color("#bdc9c5")
const MINT := Color("#a9dbc1")
const RED := Color("#e09286")
const BORDER := Color("#536c71")


static func box(fill: Color = PANEL, edge: Color = BORDER, radius: int = 8, padding: int = 16) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = edge
    style.set_border_width_all(1)
    style.set_corner_radius_all(radius)
    style.content_margin_left = padding
    style.content_margin_right = padding
    style.content_margin_top = padding
    style.content_margin_bottom = padding
    return style


static func panel(fill: Color = PANEL, padding: int = 16) -> PanelContainer:
    var node := PanelContainer.new()
    node.add_theme_stylebox_override("panel", box(fill, BORDER, 8, padding))
    return node


static func label(text: String, font_size: int = 14, color: Color = TEXT, display: bool = false) -> Label:
    var node := Label.new()
    node.text = text
    node.add_theme_font_override("font", DISPLAY_FONT if display else BODY_FONT)
    node.add_theme_font_size_override("font_size", font_size)
    node.add_theme_color_override("font_color", color)
    return node


static func button(text: String, primary: bool = false) -> Button:
    var node := Button.new()
    node.text = text
    style_button(node, primary)
    return node


static func style_button(node: BaseButton, primary: bool = false) -> void:
    var base: Color = Color("#a27b46") if primary else PANEL_RAISED
    var edge: Color = GOLD_SOFT if primary else BORDER
    node.add_theme_stylebox_override("normal", box(base, edge, 5, 11))
    node.add_theme_stylebox_override("hover", box(base.lightened(0.14), GOLD, 5, 11))
    node.add_theme_stylebox_override("pressed", box(base.darkened(0.15), GOLD, 5, 11))
    node.add_theme_stylebox_override("disabled", box(Color("#1d3039"), Color("#40575c"), 5, 11))
    node.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, GOLD, 5, 0))
    node.add_theme_font_override("font", BODY_FONT)
    node.add_theme_font_size_override("font_size", 13)
    node.add_theme_color_override("font_color", TEXT)
    node.add_theme_color_override("font_hover_color", Color.WHITE)
    node.add_theme_color_override("font_pressed_color", Color.WHITE)
    node.add_theme_color_override("font_disabled_color", Color("#acb8b5"))
    node.custom_minimum_size = Vector2(node.custom_minimum_size.x, maxf(node.custom_minimum_size.y, 38))


static func divider() -> HSeparator:
    var node := HSeparator.new()
    node.add_theme_stylebox_override("separator", box(Color("#50636a"), Color.TRANSPARENT, 0, 0))
    node.custom_minimum_size = Vector2(0, 1)
    return node


static func spacer(height: float = 12.0) -> Control:
    var node := Control.new()
    node.custom_minimum_size = Vector2(0, height)
    node.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return node


static func format_number(value: int) -> String:
    if abs(value) >= 1000000:
        return "%.2f M" % (float(value) / 1000000.0)
    if abs(value) >= 1000:
        return "%.0f bin" % (float(value) / 1000.0)
    return str(value)
