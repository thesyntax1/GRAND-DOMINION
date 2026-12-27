class_name UIStyle
extends RefCounted
## Shared visual tokens for the historical 2D campaign. The theme uses only
## bundled OFL fonts and simple StyleBoxFlat fills: no shaders or blur passes.

const BODY_FONT = preload("res://assets/fonts/Manrope.ttf")
const DISPLAY_FONT = preload("res://assets/fonts/Cinzel.ttf")

const INK := Color("#0e1a23")
const PANEL := Color("#15252f")
const PANEL_RAISED := Color("#243a44")
const PANEL_INSET := Color("#1b3039")
const GOLD := Color("#e9c98c")
const GOLD_SOFT := Color("#d7b982")
const TEXT := Color("#f5efe2")
const MUTED := Color("#bac9c6")
const MINT := Color("#a6dfcb")
const RED := Color("#e0a199")
const BORDER := Color("#4c6169")
const DIM := Color("#8ba3a8")


static func box(fill: Color = PANEL, edge: Color = BORDER, radius: int = 7, padding: int = 14) -> StyleBoxFlat:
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


static func panel(fill: Color = PANEL, padding: int = 14) -> PanelContainer:
    var node := PanelContainer.new()
    node.add_theme_stylebox_override("panel", box(fill, BORDER, 7, padding))
    return node


static func label(text: String, font_size: int = 14, color: Color = TEXT, display: bool = false) -> Label:
    var node := Label.new()
    node.text = text
    node.add_theme_font_override("font", DISPLAY_FONT if display else BODY_FONT)
    node.add_theme_font_size_override("font_size", font_size)
    node.add_theme_color_override("font_color", color)
    return node


static func top_metric(row: HBoxContainer, title: String, width: float, tint: Color = TEXT) -> Label:
    var column := VBoxContainer.new()
    column.custom_minimum_size.x = width
    column.alignment = BoxContainer.ALIGNMENT_CENTER
    column.add_theme_constant_override("separation", 2)
    row.add_child(column)
    column.add_child(label(title, 11, UIStyle.MUTED))
    var value: Label = label("—", 16, tint)
    value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    column.add_child(value)
    return value


static func button(text: String, primary: bool = false) -> Button:
    var node := Button.new()
    node.text = text
    style_button(node, primary)
    return node


static func style_button(node: BaseButton, primary: bool = false) -> void:
    var base: Color = Color("#b48951") if primary else PANEL_RAISED
    var edge: Color = GOLD_SOFT if primary else BORDER
    node.add_theme_stylebox_override("normal", box(base, edge, 5, 10))
    node.add_theme_stylebox_override("hover", box(base.lightened(0.14), GOLD, 5, 10))
    node.add_theme_stylebox_override("pressed", box(base.darkened(0.14), GOLD, 5, 10))
    node.add_theme_stylebox_override("disabled", box(Color("#1d2e38"), Color("#3b5059"), 5, 10))
    node.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, GOLD, 5, 0))
    node.add_theme_font_override("font", BODY_FONT)
    node.add_theme_font_size_override("font_size", 14)
    var ink: Color = INK if primary else TEXT
    node.add_theme_color_override("font_color", ink)
    node.add_theme_color_override("font_hover_color", INK if primary else Color.WHITE)
    node.add_theme_color_override("font_pressed_color", ink)
    node.add_theme_color_override("font_disabled_color", DIM)
    node.custom_minimum_size = Vector2(node.custom_minimum_size.x, maxf(node.custom_minimum_size.y, 38))


static func style_tab(node: Button, active: bool) -> void:
    var base: Color = PANEL_INSET if active else Color.TRANSPARENT
    var normal: StyleBoxFlat = box(base, Color.TRANSPARENT, 3, 5)
    if active:
        normal.border_color = GOLD_SOFT
        normal.border_width_bottom = 2
    node.add_theme_stylebox_override("normal", normal)
    node.add_theme_stylebox_override("hover", box(PANEL_RAISED, BORDER, 3, 5))
    node.add_theme_stylebox_override("pressed", box(PANEL_INSET, GOLD_SOFT, 3, 5))
    node.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, GOLD, 3, 0))
    node.add_theme_font_override("font", BODY_FONT)
    node.add_theme_font_size_override("font_size", 12)
    node.add_theme_color_override("font_color", GOLD if active else MUTED)
    node.add_theme_color_override("font_hover_color", TEXT)
    node.custom_minimum_size = Vector2(0, 34)


static func style_danger(node: Button) -> void:
    node.add_theme_stylebox_override("normal", box(Color("#493139"), Color("#976265"), 5, 8))
    node.add_theme_stylebox_override("hover", box(Color("#674047"), RED, 5, 8))
    node.add_theme_stylebox_override("pressed", box(Color("#382930"), RED, 5, 8))
    node.add_theme_color_override("font_color", Color("#ffe5df"))
    node.add_theme_color_override("font_hover_color", Color.WHITE)


static func divider() -> HSeparator:
    var node := HSeparator.new()
    node.add_theme_stylebox_override("separator", box(Color("#354c55"), Color.TRANSPARENT, 0, 0))
    node.custom_minimum_size = Vector2(0, 1)
    return node


static func section(title: String) -> Label:
    var node: Label = label(title, 12, GOLD_SOFT)
    node.add_theme_constant_override("outline_size", 0)
    return node


static func progress(fill: Color = GOLD_SOFT) -> ProgressBar:
    var bar := ProgressBar.new()
    bar.custom_minimum_size = Vector2(0, 5)
    bar.max_value = 100
    bar.show_percentage = false
    bar.add_theme_stylebox_override("background", box(Color("#0c1a23"), Color.TRANSPARENT, 2, 0))
    bar.add_theme_stylebox_override("fill", box(fill, Color.TRANSPARENT, 2, 0))
    return bar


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
