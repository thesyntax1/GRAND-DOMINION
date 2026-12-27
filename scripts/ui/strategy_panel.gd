class_name StrategyPanel
extends PanelContainer
## Compact optional strategy cabinet. All buttons act on WorldState; the panel
## listens to simulation changes and never owns a second copy of campaign data.

signal close_requested

const TRACK_NAMES := {"military": "ASKERÎ", "commerce": "TİCARET", "civic": "İDARE"}
const POLICY_NAMES := {"balanced": "DENGELİ", "mercantile": "TİCARET", "relief": "HALK DESTEĞİ"}
const TRACK_TIPS := {
    "military": "Her seviye: saldırı +%12, savunma +%8, ikmal +%3.",
    "commerce": "Her seviye: aylık ticaret geliri +%12.",
    "civic": "Her seviye: huzursuzluk hedefi −7, nüfus büyümesi +%8."
}
const POLICY_TIPS := {
    "balanced": "Ek gelir veya huzur bonusu yok; ticaret cezası da yok.",
    "mercantile": "Ticaret +%25; her ay 0,12 istikrar kaybı.",
    "relief": "Ticaret −%20; her ay +0,30 istikrar ve −14 huzursuzluk hedefi."
}

var world: WorldState
var _summary: Label
var _research_hint: Label
var _policy_hint: Label
var _research_buttons: Dictionary = {}
var _policy_buttons: Dictionary = {}


func configure(state: WorldState) -> void:
    world = state


func _ready() -> void:
    add_theme_stylebox_override("panel", UIStyle.box(Color(0.06, 0.13, 0.17, 0.98), UIStyle.BORDER, 8, 10))
    if world == null:
        push_error("Strateji divanı bir kampanya gerektirir.")
        return
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 4)
    add_child(column)
    var heading := HBoxContainer.new()
    heading.add_theme_constant_override("separation", 8)
    column.add_child(heading)
    heading.add_child(UIStyle.label("STRATEJİ DİVANI", 12, UIStyle.GOLD))
    _summary = UIStyle.label("", 11, UIStyle.MINT)
    _summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    _summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    heading.add_child(_summary)
    var close: Button = UIStyle.button("×")
    close.custom_minimum_size.x = 36
    close.pressed.connect(func() -> void: close_requested.emit())
    heading.add_child(close)

    _research_hint = UIStyle.label("ARAŞTIRMA  ·  askerî güç / ticaret geliri / iç huzur & nüfus", 11, UIStyle.MUTED)
    _research_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    column.add_child(_research_hint)
    var research_row := HBoxContainer.new()
    research_row.add_theme_constant_override("separation", 5)
    column.add_child(research_row)
    for track in StrategyDirector.TECH_TRACKS:
        var research_button: Button = UIStyle.button("")
        research_button.add_theme_font_size_override("font_size", 12)
        research_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        research_button.pressed.connect(_on_research.bind(track))
        research_row.add_child(research_button)
        _research_buttons[track] = research_button

    _policy_hint = UIStyle.label("", 11, UIStyle.MUTED)
    _policy_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    column.add_child(_policy_hint)
    var policy_row := HBoxContainer.new()
    policy_row.add_theme_constant_override("separation", 5)
    column.add_child(policy_row)
    for policy in StrategyDirector.POLICIES:
        var policy_button: Button = UIStyle.button("")
        policy_button.add_theme_font_size_override("font_size", 12)
        policy_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        policy_button.pressed.connect(_on_policy.bind(policy))
        policy_row.add_child(policy_button)
        _policy_buttons[policy] = policy_button
    world.values_changed.connect(refresh)
    world.day_advanced.connect(_refresh_policy_timer)
    refresh()


func refresh() -> void:
    var country: Dictionary = world.player_country()
    var available: bool = world.active_capital(world.player_country_id) != ""
    _summary.text = (
        "Bilgi %.1f / 100   ·   %d / %d / %d"
        % [
            country["knowledge"],
            world.strategy.tech(country, "military"),
            world.strategy.tech(country, "commerce"),
            world.strategy.tech(country, "civic")
        ]
    )
    _summary.tooltip_text = "Askerî / Ticaret / İdare seviyeleri; bilgi her ay nüfusla artar."
    for track in StrategyDirector.TECH_TRACKS:
        var button: Button = _research_buttons[track]
        var cost: int = world.strategy.research_cost(country, track)
        var level: int = world.strategy.tech(country, track)
        button.text = (
            "%s %d/%d  ·  %d B" % [TRACK_NAMES[track], level, StrategyDirector.MAX_TECH, cost]
            if cost >= 0
            else "%s %d/%d  ·  AZAMİ" % [TRACK_NAMES[track], level, StrategyDirector.MAX_TECH]
        )
        button.disabled = not available or cost < 0 or float(country["knowledge"]) < cost
        button.tooltip_text = (
            str(TRACK_TIPS[track]) + (" %d bilgi gerekir." % cost if cost >= 0 else " En yüksek seviyede.")
        )
    _refresh_policy_timer()


func _refresh_policy_timer() -> void:
    var country: Dictionary = world.player_country()
    var available: bool = world.active_capital(world.player_country_id) != ""
    var cooldown: int = maxi(0, int(country["policy_until"]) - world.elapsed_days)
    _policy_hint.text = (
        "POLİTİKA  ·  %s   ·   değişim %s"
        % [POLICY_NAMES[country["policy"]], "%d gün sonra" % cooldown if cooldown > 0 else "12 duka"]
    )
    _policy_hint.tooltip_text = "Politika değişimi 12 duka; sonraki değişim için 90 gün beklenir."
    for policy in StrategyDirector.POLICIES:
        var button: Button = _policy_buttons[policy]
        button.text = str(POLICY_NAMES[policy]) + ("  ✓" if country["policy"] == policy else "")
        button.disabled = (
            not available
            or country["policy"] == policy
            or cooldown > 0
            or float(country["treasury"]) < StrategyDirector.POLICY_COST
        )
        button.tooltip_text = str(POLICY_TIPS[policy]) + " Politika değişimi: 12 duka, 90 gün bekleme."


static func event_message(state: WorldState, report: Dictionary) -> String:
    match str(report["type"]):
        "research":
            return "%s araştırması seviye %d oldu." % [TRACK_NAMES[report["track"]], report["level"]]
        "policy":
            return "Yeni politika: %s. Sonraki değişim 90 gün sonra." % POLICY_NAMES[report["policy"]]
        "gift":
            return (
                "%s ile ilişki %+d. Elçi 90 gün sonra yeniden yola çıkabilir."
                % [state.countries[report["target"]]["name"], report["relation"]]
            )
        "trade":
            return "%s ile 360 günlük ticaret anlaşması yürürlükte." % state.countries[report["target"]]["name"]
        "trade_expired":
            return (
                "%s ile ticaret anlaşması sona erdi; koşullar uygunsa yenile."
                % [state.countries[report["target"]]["name"]]
            )
        "broken_trade":
            if str(report["attacker"]) == state.player_country_id:
                return "Ticaret anlaşması bozuldu: −5 istikrar, ilişki kaybı."
        "fort":
            return (
                "%s kalesi seviye %d oldu; aylık bakım artacak."
                % [state.provinces[report["province"]]["name"], report["level"]]
            )
        "market":
            return (
                "%s pazarı seviye %d: aylık ticaret geliri yükseldi."
                % [state.cities.cities[report["city"]]["name"], report["level"]]
            )
        "relief":
            return (
                "%s eyaletinde halka yardım edildi; huzursuzluk azaldı." % [state.provinces[report["province"]]["name"]]
            )
        "revolt":
            if str(report["owner"]) == state.player_country_id:
                return (
                    "%s eyaletinde ayaklanma! Nüfus, altyapı ve istikrar azaldı."
                    % [state.provinces[report["province"]]["name"]]
                )
    return ""


func _on_research(track: String) -> void:
    world.strategy.research(world, track)


func _on_policy(policy: String) -> void:
    world.strategy.set_policy(world, policy)
