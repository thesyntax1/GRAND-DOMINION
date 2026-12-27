class_name ArmyExpansionPanel
extends VBoxContainer
## Compact combat details and real formation/siege orders inside the existing
## scrollable army drawer. The simulation itself creates no unit/timer nodes.

signal feedback(message: String)

var world: WorldState
var province_id: String = ""
var army_id: String = ""
var formation: Label
var commander: Label
var siege_details: Label
var recruit_buttons: Dictionary = {}
var training_buttons: Dictionary = {}
var supply_button: Button
var equipment_button: Button
var withdraw_button: Button
var _siege_actions: VBoxContainer


func configure(state: WorldState) -> void:
    world = state


func _ready() -> void:
    add_theme_constant_override("separation", 5)
    add_child(UIStyle.divider())
    add_child(UIStyle.section("BİRLİK DÜZENİ  /  KOMUTA"))
    formation = UIStyle.label("", 12, UIStyle.TEXT)
    formation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    add_child(formation)
    commander = UIStyle.label("", 12, UIStyle.MUTED)
    commander.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    add_child(commander)
    var trainings := HBoxContainer.new()
    trainings.add_theme_constant_override("separation", 3)
    add_child(trainings)
    for skill in MilitaryDirector.TRAITS:
        var button: Button = UIStyle.button("")
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.add_theme_font_size_override("font_size", 10)
        button.pressed.connect(_train.bind(skill))
        trainings.add_child(button)
        training_buttons[skill] = button
    add_child(UIStyle.section("ASKER TOPLA  /  EYALET"))
    var recruits := HBoxContainer.new()
    recruits.add_theme_constant_override("separation", 4)
    add_child(recruits)
    for kind in ["cavalry", "artillery"]:
        var button: Button = UIStyle.button("")
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.add_theme_font_size_override("font_size", 11)
        button.pressed.connect(_recruit.bind(kind))
        recruits.add_child(button)
        recruit_buttons[kind] = button

    _siege_actions = VBoxContainer.new()
    _siege_actions.add_theme_constant_override("separation", 5)
    add_child(_siege_actions)
    _siege_actions.add_child(UIStyle.divider())
    _siege_actions.add_child(UIStyle.section("KUŞATMA  /  KALE TESLİMİ"))
    siege_details = UIStyle.label("", 12, UIStyle.TEXT)
    siege_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _siege_actions.add_child(siege_details)
    var logistics := HBoxContainer.new()
    logistics.add_theme_constant_override("separation", 5)
    _siege_actions.add_child(logistics)
    supply_button = UIStyle.button("ERZAK  ·  %d D" % SiegeDirector.SUPPLIES_COST)
    equipment_button = UIStyle.button("EKİPMAN  ·  %d D" % SiegeDirector.EQUIPMENT_COST)
    for button in [supply_button, equipment_button]:
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.add_theme_font_size_override("font_size", 10)
        logistics.add_child(button)
    supply_button.pressed.connect(_supply)
    equipment_button.pressed.connect(_equip)
    withdraw_button = UIStyle.button("KUŞATMADAN ÇEKİL")
    withdraw_button.add_theme_font_size_override("font_size", 11)
    withdraw_button.pressed.connect(_withdraw)
    _siege_actions.add_child(withdraw_button)
    _siege_actions.visible = false


func refresh(province: String, selected_army: String) -> void:
    province_id = province
    army_id = selected_army
    var own_army: bool = world.armies.has(army_id) and world.armies[army_id]["owner"] == world.player_country_id
    for kind in recruit_buttons:
        var batch: Dictionary = MilitaryDirector.RECRUITS[kind]
        var button: Button = recruit_buttons[kind]
        button.text = "%s %d  ·  %d D" % ["SÜVARİ" if kind == "cavalry" else "TOPÇU", batch["soldiers"], batch["cost"]]
        button.disabled = not MilitaryDirector.can_recruit(world, world.player_country_id, province_id, kind)
        button.tooltip_text = (
            ("Topçu için askerî teknoloji 1 gerekli. " if kind == "artillery" else "")
            + "Yalnızca kendi eyaletinde; nüfus, hazine ve konaklayan ordunun kapasitesi denetlenir."
        )
    if own_army:
        var army: Dictionary = world.armies[army_id]
        var troops: Dictionary = army["composition"]
        formation.text = (
            "Piyade %d  ·  Süvari %d  ·  Topçu %d" % [troops["infantry"], troops["cavalry"], troops["artillery"]]
        )
        formation.tooltip_text = "Kayıplar üç birlik türüne orantılı dağılır; arazi ve kalede etkin güçleri farklıdır."
        commander.text = (
            "Moral %d/100  ·  Disiplin x%.2f  ·  İkmal %d%%  ·  Askerî tek. %d"
            % [
                roundi(float(army["morale"])),
                float(army["discipline"]),
                roundi(world.army_supply(army_id) * 100.0),
                world.strategy.tech(world.player_country(), "military")
            ]
        )
        for skill in training_buttons:
            var price: int = MilitaryDirector.training_cost(army, str(skill))
            var button: Button = training_buttons[skill]
            var label: String = {"maneuver": "HAREKET", "shock": "ŞOK", "siege": "KUŞATMA"}[skill]
            button.text = "%s %d  ·  %s" % [label, army["commander"][skill], "%d D" % price if price >= 0 else "AZAMİ"]
            button.disabled = (
                price < 0 or float(world.player_country()["treasury"]) < price or army["embarked_on"] != ""
            )
            button.tooltip_text = {
                "maneuver": "Hareket, yürüyüş süresini azaltır.",
                "shock": "Şok, saldırı tahminini güçlendirir.",
                "siege": "Kuşatma, kale tesliminin ilerlemesini hızlandırır."
            }[skill]
    else:
        formation.text = "Kendi ordunu seç: asker türü, moral ve komutan bilgileri burada görünür."
        commander.text = "Asker toplama seçili eyalette; eğitim yalnız seçili orduya uygulanır."
        for button in training_buttons.values():
            button.text = "KOMUTAN SEÇ"
            button.disabled = true
    var target: String = world.sieges.target_of_army(army_id) if own_army else ""
    _siege_actions.visible = target != ""
    if target != "":
        var siege: Dictionary = world.sieges.sieges[target]
        siege_details.text = (
            "%s  ·  İlerleme %%%d  ·  Erzak %d/100  ·  Kale morali %d/100  ·  Ekipman %d/%d"
            % [
                world.provinces[target]["name"],
                siege["progress"],
                siege["supplies"],
                siege["morale"],
                siege["equipment"],
                SiegeDirector.MAX_EQUIPMENT
            ]
        )
        siege_details.tooltip_text = (
            "Kuşatanın erzağı biterse kuşatma düşer; " + "garnizon morali sıfırlanırsa kale teslim olur."
        )
        supply_button.disabled = not world.sieges.can_supply(world, army_id)
        supply_button.tooltip_text = "Erzak 90'ın altına inince +35; ikmal en az %50 ve hazine yeterli olmalı."
        equipment_button.disabled = not world.sieges.can_equip(world, army_id)
        equipment_button.tooltip_text = "Ekipman her üç günlük kuşatma turunun ilerlemesini artırır."
        withdraw_button.disabled = not world.sieges.can_withdraw(world, army_id)
        withdraw_button.tooltip_text = "Kuşatmayı bitirir; kazanılmış ilerleme silinir, ordu yine kendi eyaletindedir."


func _recruit(kind: String) -> void:
    if world.recruit_type_in_province(province_id, kind):
        feedback.emit(
            (
                "%s: %s birliği eğitildi; nüfus ve hazine kullanıldı."
                % [world.provinces[province_id]["name"], "süvari" if kind == "cavalry" else "topçu"]
            )
        )


func _train(skill: String) -> void:
    if MilitaryDirector.train_commander(world, army_id, skill):
        feedback.emit(
            (
                "Komutan eğitildi: %s %d/%d."
                % [
                    {"maneuver": "hareket", "shock": "şok", "siege": "kuşatma"}[skill],
                    world.armies[army_id]["commander"][skill],
                    MilitaryDirector.MAX_TRAIT
                ]
            )
        )


func _supply() -> void:
    if world.sieges.supply_siege(world, army_id):
        feedback.emit("Kuşatıcı erzağı +35 yenilendi; hazine harcandı.")


func _equip() -> void:
    if world.sieges.equip_siege(world, army_id):
        feedback.emit("Kuşatma ekipmanı alındı; kale baskısı artık daha yüksek.")


func _withdraw() -> void:
    if world.sieges.withdraw(world, army_id):
        feedback.emit("Kuşatmadan çekildin; kale hâlâ savunuluyor.")
