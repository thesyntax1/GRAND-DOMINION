class_name DiplomacyPanel
extends PanelContainer
## The active foreign nation and its actual war/trade previews live in one
## contextual drawer, not in a permanent overlay over the political map.

var world: WorldState
var war_summary: Label
var peace_hint: Label
var trade_hint: Label
var declare_button: Button
var peace_button: Button
var gift_button: Button
var trade_button: Button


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
    column.add_theme_constant_override("separation", 10)
    scroll.add_child(column)
    column.add_child(UIStyle.section("DİPLOMASİ  /  DEVLETLER"))
    war_summary = UIStyle.label("", 19, UIStyle.TEXT, true)
    war_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(war_summary)
    column.add_child(UIStyle.divider())
    column.add_child(UIStyle.section("SAVAŞ VE BARIŞ"))
    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 8)
    column.add_child(actions)
    declare_button = UIStyle.button("SAVAŞ İLAN ET")
    UIStyle.style_danger(declare_button)
    declare_button.add_theme_font_size_override("font_size", 12)
    declare_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    actions.add_child(declare_button)
    peace_button = UIStyle.button("BARIŞ YAP", true)
    peace_button.add_theme_font_size_override("font_size", 11)
    peace_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    actions.add_child(peace_button)
    peace_hint = UIStyle.label("", 12, UIStyle.MUTED)
    peace_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(peace_hint)
    column.add_child(UIStyle.divider())
    column.add_child(UIStyle.section("İLİŞKİ VE TİCARET"))
    var exchanges := HBoxContainer.new()
    exchanges.add_theme_constant_override("separation", 8)
    column.add_child(exchanges)
    gift_button = UIStyle.button("ELÇİ  ·  15 D")
    gift_button.add_theme_font_size_override("font_size", 11)
    gift_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    exchanges.add_child(gift_button)
    trade_button = UIStyle.button("TİCARET  ·  20 D", true)
    trade_button.add_theme_font_size_override("font_size", 11)
    trade_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    exchanges.add_child(trade_button)
    trade_hint = UIStyle.label("", 12, UIStyle.MUTED)
    trade_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    column.add_child(trade_hint)


func refresh(target: String) -> void:
    if target == "" or not world.countries.has(target) or world.active_capital(target) == "":
        war_summary.text = "Yabancı bir eyalet seç."
        war_summary.tooltip_text = war_summary.text
        declare_button.disabled = true
        peace_button.disabled = true
        peace_button.text = "BARIŞ YAP"
        declare_button.tooltip_text = "Savaş için kara sınırı ya da hazır taşıma filosunun erişebileceği liman gerekli."
        peace_button.tooltip_text = "Barış için savaşta olduğun bir devlet seç."
        peace_hint.text = "Savaş olmadan yabancı eyalete saldırı emri verilemez."
        peace_hint.tooltip_text = peace_hint.text
        gift_button.disabled = true
        trade_button.disabled = true
        gift_button.tooltip_text = "Bir yabancı devlet seç."
        trade_button.tooltip_text = "Ticaret için yabancı komşu seç."
        trade_hint.text = "Elçi: ilişki +20  ·  anlaşma: 360 gün gelir."
        trade_hint.tooltip_text = trade_hint.text
        return
    var name: String = str(world.countries[target]["name"])
    var declaration: Dictionary = world.diplomacy.war_preview(world, target)
    var peace: Dictionary = world.diplomacy.peace_preview(world, target)
    declare_button.disabled = not declaration["allowed"]
    declare_button.tooltip_text = (
        str(declaration["reason"])
        if declare_button.disabled
        else (
            "Hazır taşıma filosuyla denizden savaş başlat."
            if declaration.get("route", "") == "sea"
            else "Kara sınırında savaş başlat."
        )
    )
    peace_button.disabled = not peace["allowed"]
    peace_button.text = "BARIŞ YAP"
    peace_button.tooltip_text = str(peace["reason"])
    if world.diplomacy.is_at_war(world.player_country_id, target):
        var war: Dictionary = world.diplomacy.wars[WarDirector.pair_key(world.player_country_id, target)]
        var score: int = world.diplomacy.war_score_for(world.player_country_id, target)
        var days_at_war: int = world.elapsed_days - int(war["start_day"])
        war_summary.text = "SAVAŞ: %s  ·  Puan %s  ·  %d gün" % [name, "%+d" % score, days_at_war]
        if peace["allowed"]:
            peace_hint.text = "Fetihler kalır; %d gün ateşkes." % WarDirector.TRUCE_DAYS
            if score < 0:
                peace_button.text = "TESLİM OL  ·  %.0f DUKA" % peace["tribute"]
                peace_hint.text += " Bedel: %.0f duka, %.0f istikrar." % [peace["tribute"], peace["stability_cost"]]
            else:
                peace_hint.text += " Kazanan taraftan bedel alınmaz."
        else:
            peace_hint.text = (
                "Barış için %d gün bekle; fetihler kalır, %d gün ateşkes olur."
                % [WarDirector.MIN_PEACE_DAYS - days_at_war, WarDirector.TRUCE_DAYS]
            )
    else:
        var truce_days: int = (
            int(world.diplomacy.truces.get(WarDirector.pair_key(world.player_country_id, target), 0))
            - world.elapsed_days
        )
        war_summary.text = ("ATEŞKES: %s  ·  %d gün" % [name, truce_days] if truce_days > 0 else "BARIŞ: %s" % name)
        peace_hint.text = (
            "Ateşkes sürüyor; yeniden savaş ilanı için %d gün bekle." % truce_days
            if truce_days > 0
            else (
                "Denizden erişim: hazır taşıma filosuyla savaş ilan edebilirsin."
                if declaration.get("route", "") == "sea"
                else (
                    "Sınır komşusu: savaş ilan edebilirsin." if declaration["allowed"] else str(declaration["reason"])
                )
            )
        )
    war_summary.tooltip_text = war_summary.text
    peace_hint.tooltip_text = peace_hint.text
    var gift: Dictionary = world.strategy.gift_preview(world, target)
    var trade: Dictionary = world.strategy.trade_preview(world, target)
    gift_button.disabled = not gift["allowed"]
    trade_button.disabled = not trade["allowed"]
    gift_button.tooltip_text = str(gift["reason"])
    trade_button.tooltip_text = str(trade["reason"])
    trade_hint.text = "İlişki %+d  ·  %s" % [world.strategy.relation(world.player_country_id, target), trade["reason"]]
    trade_hint.tooltip_text = trade_hint.text + " Elçi: " + str(gift["reason"])
