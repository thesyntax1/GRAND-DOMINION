class_name CampaignFeedback
extends RefCounted
## Short event text shown in the map footer; no simulated feature is described
## here unless the core state has already applied it.


static func monthly(report: Dictionary) -> String:
    if report.is_empty():
        return ""
    var message: String = "Aylık bilanço: %+.1f duka  ·  İstikrar: %+.2f" % [report["net"], report["stability_delta"]]
    if int(report.get("attrition", 0)) > 0:
        message += "  ·  İkmal kaybı: %d" % report["attrition"]
    if report.get("revolts", []).size() > 0:
        message += "  ·  Ayaklanma: %d eyalet" % report["revolts"].size()
    message += "  ·  Ticaret: +%.1f  ·  Yorgunluk: %.0f" % [report["trade"], report["exhaustion"]]
    return message


static func military(world: WorldState, report: Dictionary, selected_army_id: String) -> String:
    var place: String = str(world.provinces[report["target"]]["name"])
    match str(report["outcome"]):
        "move":
            if selected_army_id == str(report["result_army_id"]):
                return "Ordu %s eyaletine ulaştı." % place
        "halted":
            if report.get("reason", "peace") == "siege":
                return "%s emri durdu: hedefte başka bir kuşatma sürüyor." % place
            return "%s emri durdu: hedefle artık savaş yok." % place
        "siege_started":
            return "%s kalesi kuşatılıyor; surlar teslim olana kadar eyalet el değiştirmez." % place
        "captured":
            if str(report["attacker_country"]) != world.player_country_id:
                if str(report["former_owner"]) != world.player_country_id:
                    return ""  # A third-party conquest is not a loss of the player's province.
                return "%s kaybedildi! Savunan kaybı: %d asker." % [place, report["defender_losses"]]
            if report.get("siege", false):
                return "%s kalesi teslim oldu; eyalet ele geçirildi." % place
            var message: String = (
                "%s ele geçirildi! Kayıp: %d asker · Savunan ordu: %d"
                % [place, report["attacker_losses"], report["defender_losses"]]
            )
            if str(report["defender_retreat"]) != "":
                message += " · Çekildi: %s" % world.provinces[report["defender_retreat"]]["name"]
            return message
        "repelled":
            if str(report["attacker_country"]) == world.player_country_id:
                return "%s saldırısı püskürtüldü. Kayıp: %d asker." % [place, report["attacker_losses"]]
            if str(report["former_owner"]) == world.player_country_id:
                return "%s savunuldu! Düşman kaybı: %d asker." % [place, report["attacker_losses"]]
            return ""
    return ""


static func naval(world: WorldState, report: Dictionary) -> String:
    var kind: String = str(report["type"])
    if kind == "battle":
        if str(report["winner"]) == world.player_country_id:
            return (
                "%s: filon deniz muharebesini kazandı; gemi ve yük durumunu denetle."
                % world.naval.zones[report["zone"]]["name"]
            )
        if str(report["loser"]) == world.player_country_id:
            return (
                "%s: filon deniz muharebesini kaybetti; yük ve gemi kaybını denetle."
                % world.naval.zones[report["zone"]]["name"]
            )
        return ""
    var id: String = str(report.get("fleet", ""))
    if not world.naval.fleets.has(id) or world.naval.fleets[id]["owner"] != world.player_country_id:
        return ""
    match kind:
        "arrived":
            return "%s filosu %s deniz zonuna ulaştı." % [id.to_upper(), world.naval.zones[report["zone"]]["name"]]
        "berthed":
            return "%s filosu %s kıyısına yanaştı." % [id.to_upper(), world.provinces[report["port"]]["name"]]
    return ""


static func siege(world: WorldState, report: Dictionary) -> String:
    var kind: String = str(report["type"])
    if kind in ["progress", "surrender"]:
        return ""  # Progress is in the inspector; capture has its own military report.
    var target: String = str(report["target"])
    var army_id: String = str(report["army"])
    var player_sieging: bool = world.armies.has(army_id) and world.armies[army_id]["owner"] == world.player_country_id
    if kind == "started":
        if player_sieging:
            return (
                "%s kalesi çevrildi; kuşatma erzağı ve garnizon morali ordu panelinde."
                % world.provinces[target]["name"]
            )
        if world.provinces[target]["owner"] == world.player_country_id:
            return "%s kalesi kuşatıldı; eyalet hâlâ sende." % world.provinces[target]["name"]
    if player_sieging and kind in ["starved", "interrupted", "relieved", "peace"]:
        return "%s kuşatması bitti; kale teslim olmadı." % world.provinces[target]["name"]
    return ""


static func treaty(world: WorldState, report: Dictionary) -> String:
    # Internal event keys remain stable in saves/audits; only the player's
    # visible journal is localized. Third-party trades do not flood the footer.
    var kind: String = str(report["kind"])
    var actor: String = str(report["actor"])
    var target: String = str(report["target"])
    if kind == "trade" or world.player_country_id not in [actor, target]:
        return ""
    var other: String = target if actor == world.player_country_id else actor
    var kind_label: String = str(
        (
            {
                "alliance": "İttifak",
                "nonaggression": "Saldırmazlık",
                "vassalage": "Himaye",
                "independence": "Bağımsızlık",
                "coalition": "Koalisyon",
                "alliance_defense": "İttifak savunması",
                "vassal_defense": "Himaye savunması",
                "coalition_defense": "Koalisyon savunması"
            }
            . get(kind, kind)
        )
    )
    var action: String = str(report["type"])
    var action_label: String = str(
        (
            {
                "signed": "imzalandı",
                "upgraded": "daha güçlü bir bağa dönüştü",
                "expired": "süresi doldu",
                "broken": "feshedildi",
                "release": "serbest bırakıldı",
                "independence": "ayrılık gerçekleşti",
                "leave_coalition": "koalisyondan ayrıldı",
                "joined": "savunma savaşına katıldı",
                "aid": "ücretli savunma yardımı",
                "unfulfilled": "yardım karşılanamadı",
                "conflict": "çelişen taahhüt"
            }
            . get(action, action)
        )
    )
    var text: String = "%s · %s: %s" % [world.countries[other]["short_name"], kind_label, action_label]
    if action == "aid":
        text += " · %.1f D aktarıldı" % float(report["amount"])
    return text


static func war(world: WorldState, report: Dictionary) -> String:
    var target: String = str(report["target"])
    match str(report["type"]):
        "declared":
            var attacker: String = str(report["attacker"])
            var defender: String = str(report["defender"])
            if attacker != world.player_country_id:
                if defender == world.player_country_id:
                    return "%s savaş ilan etti; sınırı ve limanları savun!" % world.countries[attacker]["name"]
                return (
                    "%s ile %s savaşa girdi." % [world.countries[attacker]["name"], world.countries[defender]["name"]]
                )
            var message: String = (
                "%s ile savaş başladı. Cephe ve deniz birlikleri karşı hamle yapabilir."
                % world.countries[target]["name"]
            )
            if bool(report.get("broke_pact", false)):
                message += " Ticaret bozuldu: −5 istikrar."
            return message
        "peace":
            if world.player_country_id not in [str(report["attacker"]), str(report["defender"])]:
                return (
                    "%s ile %s barış yaptı; %d gün ateşkes."
                    % [
                        world.countries[report["attacker"]]["name"],
                        world.countries[report["defender"]]["name"],
                        WarDirector.TRUCE_DAYS
                    ]
                )
            return (
                "%s ile barış yapıldı. Fetihler kalır; %d gün ateşkes. Bedel: %.0f duka, %.0f istikrar."
                % [world.countries[target]["name"], WarDirector.TRUCE_DAYS, report["tribute"], report["stability_cost"]]
            )
        "eliminated":
            if target == world.player_country_id:
                return "Devletin topraksız kaldı. Seferi menüden yeniden başlatabilirsin."
            return "%s devleti topraksız kaldı; savaş sona erdi." % world.countries[target]["name"]
    return ""
