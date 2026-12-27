class_name NavalPanel
extends PanelContainer
## One scrollable fleet inspector for authored sea zones, ports and transport.
## A small ItemList represents ships: there is no per-ship or per-troop scene.

signal feedback(message: String)
signal port_chosen(province_id: String)

var world: WorldState
var province_id: String = ""
var army_id: String = ""
var selected_fleet_id: String = ""
var _roster_signature: String = ""
var _route_signature: String = ""
var _fleet_list: ItemList
var _port_label: Label
var _fleet_label: Label
var _fleet_status: Label
var _galley_button: Button
var _transport_button: Button
var _port_button: Button
var _patrol_button: Button
var _approach_button: Button
var _embark_button: Button
var _land_button: Button
var _zone_list: VBoxContainer
var _port_list: VBoxContainer
var _zone_buttons: Dictionary = {}
var _port_buttons: Dictionary = {}


func configure(state: WorldState) -> void:
    world = state


func _ready() -> void:
    add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PANEL, UIStyle.BORDER, 7, 15))
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
    scroll.follow_focus = true
    add_child(scroll)
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 7)
    scroll.add_child(column)
    column.add_child(UIStyle.section("DONANMA  /  LİMAN VE DENİZ"))
    _port_label = UIStyle.label("", 13, UIStyle.TEXT)
    _port_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_port_label)
    var shipyard := HBoxContainer.new()
    shipyard.add_theme_constant_override("separation", 4)
    column.add_child(shipyard)
    _galley_button = UIStyle.button("KADIRGA  ·  24 D")
    _transport_button = UIStyle.button("TAŞIMA  ·  18 D")
    for button in [_galley_button, _transport_button]:
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.add_theme_font_size_override("font_size", 11)
        shipyard.add_child(button)
    _galley_button.pressed.connect(_build_ship.bind("galleys"))
    _transport_button.pressed.connect(_build_ship.bind("transports"))
    _port_button = UIStyle.button("LİMANI GELİŞTİR")
    _port_button.add_theme_font_size_override("font_size", 11)
    _port_button.pressed.connect(_build_port)
    column.add_child(_port_button)

    column.add_child(UIStyle.divider())
    column.add_child(UIStyle.section("FİLOLAR  /  BİR FİLO SEÇ"))
    _fleet_list = ItemList.new()
    _fleet_list.custom_minimum_size = Vector2(0, 85)
    _fleet_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _fleet_list.item_selected.connect(_select_fleet)
    column.add_child(_fleet_list)
    _fleet_label = UIStyle.label("", 13, UIStyle.TEXT, true)
    _fleet_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_fleet_label)
    _fleet_status = UIStyle.label("", 12, UIStyle.MUTED)
    _fleet_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(_fleet_status)
    var cargo_actions := HBoxContainer.new()
    cargo_actions.add_theme_constant_override("separation", 4)
    column.add_child(cargo_actions)
    _embark_button = UIStyle.button("ORDUYU YÜKLE")
    _land_button = UIStyle.button("KARAYA ÇIKAR")
    for button in [_embark_button, _land_button]:
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.add_theme_font_size_override("font_size", 11)
        cargo_actions.add_child(button)
    _embark_button.pressed.connect(_embark)
    _land_button.pressed.connect(_land)
    var orders := HBoxContainer.new()
    orders.add_theme_constant_override("separation", 4)
    column.add_child(orders)
    _patrol_button = UIStyle.button("DENİZE AÇIL  ·  2 GÜN")
    _approach_button = UIStyle.button("KIYIYA YANAŞ  ·  2 GÜN")
    for button in [_patrol_button, _approach_button]:
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.add_theme_font_size_override("font_size", 10)
        orders.add_child(button)
    _patrol_button.pressed.connect(_patrol)
    _approach_button.pressed.connect(_approach_selected)

    column.add_child(UIStyle.divider())
    column.add_child(UIStyle.section("AÇIK DENİZ  /  KOMŞU ROTALAR"))
    _zone_list = VBoxContainer.new()
    _zone_list.add_theme_constant_override("separation", 3)
    column.add_child(_zone_list)
    column.add_child(UIStyle.section("BU ZONDAKİ LİMANLAR"))
    _port_list = VBoxContainer.new()
    _port_list.add_theme_constant_override("separation", 3)
    column.add_child(_port_list)
    var scope: Label = UIStyle.label(
        "Sefer ayrı deniz grafında ilerler; geçilemez atlas kenarları kara yolu olmaz.", 11, UIStyle.MUTED
    )
    scope.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(scope)


func select_province(id: String) -> void:
    province_id = id
    if world.naval.ports.has(id):
        var berthed: String = world.naval.fleet_for_port(world, id, world.player_country_id)
        if berthed != "":
            selected_fleet_id = berthed
    refresh()


func select_army(id: String) -> void:
    army_id = id
    refresh()


func refresh() -> void:
    if _fleet_list == null or world == null:
        return
    _refresh_port()
    var own: Array[String] = []
    for id in world.naval.fleets:
        if world.naval.fleets[id]["owner"] == world.player_country_id:
            own.append(str(id))
    own.sort()
    if selected_fleet_id not in own:
        selected_fleet_id = own[0] if not own.is_empty() else ""
    var signature: String = ",".join(own)
    if signature != _roster_signature:
        _roster_signature = signature
        _fleet_list.clear()
        for id in own:
            _fleet_list.add_item("")
    for i in range(own.size()):
        var fleet: Dictionary = world.naval.fleets[own[i]]
        _fleet_list.set_item_metadata(i, own[i])
        _fleet_list.set_item_text(
            i,
            (
                "%s  ·  %d kadırga / %d taşıma  ·  %s"
                % [
                    own[i].to_upper(),
                    fleet["ships"]["galleys"],
                    fleet["ships"]["transports"],
                    world.naval.zones[fleet["zone"]]["name"]
                ]
            )
        )
        if own[i] == selected_fleet_id and _fleet_list.get_selected_items() != PackedInt32Array([i]):
            _fleet_list.select(i)
    if selected_fleet_id == "":
        _fleet_label.text = "Henüz filon yok. Kendi limanında gemi inşa et."
        _fleet_status.text = "Filo seyri 5 gün/deniz bağı; limana yaklaşma 2 gün sürer."
        _set_empty_orders()
        return
    var fleet: Dictionary = world.naval.fleets[selected_fleet_id]
    _fleet_label.text = "%s  ·  %s" % [selected_fleet_id.to_upper(), world.naval.zones[fleet["zone"]]["name"]]
    _fleet_status.text = _status(fleet)
    var loading_army: String = _local_army()
    _embark_button.disabled = not world.naval.can_embark(world, loading_army, selected_fleet_id)
    _embark_button.tooltip_text = (
        "Seçili limanda aynı devlete ait hazır ordu; taşıma gemisi başına en çok %d asker."
        % NavalDirector.TRANSPORT_CAPACITY
    )
    _land_button.disabled = not world.naval.can_disembark(world, selected_fleet_id, province_id)
    _land_button.tooltip_text = (
        "Filo bu limana yanaşmış olmalı. Düşman kalesi, " + "deniz üstünlüğü veya savaş yokluğu çıkarmayı engeller."
    )
    _patrol_button.disabled = not world.naval.can_patrol(world, selected_fleet_id)
    _patrol_button.tooltip_text = (
        "Limanı terk edip bu deniz zonunda devriye yapar; " + "kadırgalar düşman ticaretini abluka eder."
    )
    _approach_button.disabled = not world.naval.can_approach(world, selected_fleet_id, province_id)
    _approach_button.tooltip_text = (
        "Seçili harita limanına yanaş. Düşman kıyısı için " + "savaş gerekli; kale çıkarmayı engeller."
    )
    _refresh_destinations(fleet)


func _refresh_port() -> void:
    var port: bool = world.naval.ports.has(province_id)
    if not port:
        _port_label.text = "Bu eyalette liman yok. Kıyı adı tek başına filo rotası sağlamaz."
        _port_button.text = "LİMAN YOK"
    else:
        var province: Dictionary = world.provinces[province_id]
        var blockade: int = roundi(world.naval.blockade(world, province_id) * 100.0)
        _port_label.text = (
            "%s  ·  Liman %d/%d  ·  Abluka %%%d"
            % [province["name"], province["port"], NavalDirector.MAX_PORT, blockade]
        )
        var cost: int = world.naval.port_cost(world, province_id)
        _port_button.text = "LİMAN AZAMİ" if cost < 0 else "LİMANI GELİŞTİR  ·  %d D" % cost
    _port_label.tooltip_text = (
        "Limanlar bu senaryo için seçilmiş stratejik oyun noktalarıdır; " + "tarihsel envanter değildir."
    )
    _port_button.disabled = not world.naval.can_build_port(world, province_id)
    _port_button.tooltip_text = (
        "Liman seviyesi düşman ablukasına karşı direnci artırır; " + "sadece tanımlı kendi limanında."
    )
    _galley_button.disabled = not world.naval.can_build_ship(world, world.player_country_id, province_id, "galleys")
    _transport_button.disabled = not world.naval.can_build_ship(
        world, world.player_country_id, province_id, "transports"
    )
    _galley_button.tooltip_text = "Kadırga deniz savaşında ve düşman limanının ticaret ablukasında kullanılır."
    _transport_button.tooltip_text = (
        "Taşıma gemisi en çok %d askeri limandan limana götürür." % NavalDirector.TRANSPORT_CAPACITY
    )


func _status(fleet: Dictionary) -> String:
    var location: String = "Açık denizde"
    if fleet["berth"] != "":
        location = "%s kıyısında" % world.provinces[fleet["berth"]]["name"]
    elif fleet["destination_port"] != "":
        location = "%s kıyısına %d gün" % [world.provinces[fleet["destination_port"]]["name"], fleet["days_left"]]
    elif fleet["destination"] != "":
        location = "%s zonuna %d gün" % [world.naval.zones[fleet["destination"]]["name"], fleet["days_left"]]
    var cargo: String = str(fleet["cargo"])
    var loaded: String = (
        " · Yük %d asker" % world.armies[cargo]["soldiers"] if cargo != "" and world.armies.has(cargo) else " · Yük boş"
    )
    return (
        "%s  ·  Moral %d/100  ·  Denizde %d gün%s"
        % [location, roundi(float(fleet["morale"])), fleet["sea_days"], loaded]
    )


func _local_army() -> String:
    if (
        world.armies.has(army_id)
        and world.armies[army_id]["province"] == province_id
        and world.armies[army_id]["embarked_on"] == ""
    ):
        return army_id
    return world.army_at(province_id)


func _refresh_destinations(fleet: Dictionary) -> void:
    var zone_id: String = str(fleet["zone"])
    var signature: String = "%s:%s" % [selected_fleet_id, zone_id]
    if signature != _route_signature:
        _route_signature = signature
        for list in [_zone_list, _port_list]:
            for child in list.get_children():
                child.queue_free()
        _zone_buttons.clear()
        _port_buttons.clear()
        for next_zone in world.naval.links[zone_id]:
            var button: Button = UIStyle.button(
                "→  %s  ·  %d gün" % [world.naval.zones[next_zone]["name"], NavalDirector.VOYAGE_DAYS]
            )
            button.alignment = HORIZONTAL_ALIGNMENT_LEFT
            button.add_theme_font_size_override("font_size", 11)
            button.pressed.connect(_sail.bind(str(next_zone)))
            _zone_list.add_child(button)
            _zone_buttons[next_zone] = button
        for port_id in world.naval.zone_ports[zone_id]:
            var button: Button = UIStyle.button(
                "→  %s  ·  kıyıya %d gün" % [world.provinces[port_id]["name"], NavalDirector.PORT_APPROACH_DAYS]
            )
            button.alignment = HORIZONTAL_ALIGNMENT_LEFT
            button.add_theme_font_size_override("font_size", 11)
            button.pressed.connect(_approach_port.bind(str(port_id)))
            _port_list.add_child(button)
            _port_buttons[port_id] = button
    for next_zone in _zone_buttons:
        var button: Button = _zone_buttons[next_zone]
        button.disabled = not world.naval.can_sail(world, selected_fleet_id, str(next_zone))
        button.tooltip_text = "Yalnızca ayrı deniz grafındaki bitişik zonlar arası sefer emri verilir."
    for port_id in _port_buttons:
        var button: Button = _port_buttons[port_id]
        button.disabled = not world.naval.can_approach(world, selected_fleet_id, str(port_id))
        button.tooltip_text = "Yalnızca kendi limanın veya savaş halindeki yabancı liman için yanaşma emri."


func _set_empty_orders() -> void:
    for button in [_embark_button, _land_button, _patrol_button, _approach_button]:
        button.disabled = true
    for list in [_zone_list, _port_list]:
        for child in list.get_children():
            child.queue_free()
    _zone_buttons.clear()
    _port_buttons.clear()
    _route_signature = ""


func _select_fleet(index: int) -> void:
    selected_fleet_id = str(_fleet_list.get_item_metadata(index))
    refresh()


func _build_ship(kind: String) -> void:
    if world.naval.build_ship(world, world.player_country_id, province_id, kind):
        selected_fleet_id = world.naval.fleet_for_port(world, province_id, world.player_country_id)
        refresh()
        feedback.emit(
            (
                "%s limanında %s yapıldı; hazine ve aylık bakım güncellendi."
                % [world.provinces[province_id]["name"], "kadırga" if kind == "galleys" else "taşıma gemisi"]
            )
        )


func _build_port() -> void:
    if world.naval.build_port(world, province_id):
        feedback.emit("%s limanı yükseltildi; abluka direnci arttı." % world.provinces[province_id]["name"])


func _embark() -> void:
    var embarking: String = _local_army()
    if world.naval.embark(world, embarking, selected_fleet_id):
        feedback.emit(
            "%d asker %s filosuna yüklendi." % [world.armies[embarking]["soldiers"], selected_fleet_id.to_upper()]
        )


func _land() -> void:
    if world.naval.disembark(world, selected_fleet_id, province_id):
        feedback.emit(
            (
                "%s kıyısında karaya çıkış gerçekleşti; ordu ve eyalet durumu güncellendi."
                % world.provinces[province_id]["name"]
            )
        )


func _patrol() -> void:
    if world.naval.order_patrol(world, selected_fleet_id):
        feedback.emit("Filo limandan denize açıldı; %d gün sonra devriyeye başlar." % NavalDirector.PORT_APPROACH_DAYS)


func _approach_selected() -> void:
    _approach_port(province_id)


func _approach_port(target: String) -> void:
    if world.naval.order_approach(world, selected_fleet_id, target):
        port_chosen.emit(target)
        feedback.emit(
            (
                "Filo %s kıyısına yöneldi; %d günlük yaklaşma başladı."
                % [world.provinces[target]["name"], NavalDirector.PORT_APPROACH_DAYS]
            )
        )


func _sail(zone_id: String) -> void:
    if world.naval.order_sail(world, selected_fleet_id, zone_id):
        feedback.emit(
            "Filo %s deniz zonuna seyrediyor; %d gün." % [world.naval.zones[zone_id]["name"], NavalDirector.VOYAGE_DAYS]
        )
