class_name EventPanel
extends Control
## Blocking, compact choice overlay for explicitly fictional simulation events.

signal option_chosen(option_id: String)

var options: VBoxContainer
var _title: Label
var _description: Label


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_STOP
    var shade := ColorRect.new()
    shade.color = Color(0.02, 0.06, 0.09, 0.74)
    shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(shade)
    var card: PanelContainer = UIStyle.panel(UIStyle.PANEL_RAISED, 24)
    card.anchor_left = 0.5
    card.anchor_right = 0.5
    card.anchor_top = 0.5
    card.anchor_bottom = 0.5
    card.offset_left = -285
    card.offset_right = 285
    card.offset_top = -174
    card.offset_bottom = 174
    add_child(card)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 11)
    card.add_child(column)
    column.add_child(UIStyle.label("ALTERNATİF SİMÜLASYON  /  1444 OLAYI DEĞİLDİR", 11, UIStyle.GOLD))
    _title = UIStyle.label("", 23, UIStyle.TEXT, true)
    _title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_title)
    _description = UIStyle.label("", 13, UIStyle.MUTED)
    _description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _description.size_flags_vertical = Control.SIZE_EXPAND_FILL
    column.add_child(_description)
    column.add_child(UIStyle.divider())
    options = VBoxContainer.new()
    options.add_theme_constant_override("separation", 8)
    column.add_child(options)


func show_event(event: Dictionary) -> void:
    _title.text = str(event["title"])
    _description.text = str(event["description"])
    for child in options.get_children():
        child.queue_free()
    for choice in event["options"]:
        var button: Button = UIStyle.button(str(choice["title"]), choice == event["options"][0])
        button.custom_minimum_size = Vector2(0, 43)
        button.pressed.connect(_emit_choice.bind(str(choice["id"])))
        options.add_child(button)
    visible = true


func _emit_choice(option_id: String) -> void:
    option_chosen.emit(option_id)
