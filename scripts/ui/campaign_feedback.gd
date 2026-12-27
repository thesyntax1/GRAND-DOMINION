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
            return "%s emri durdu: hedefle artık savaş yok." % place
        "captured":
            if str(report["attacker_country"]) != world.player_country_id:
                return "%s kaybedildi! Savunan kaybı: %d asker." % [place, report["defender_losses"]]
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
            return "%s savunuldu! Düşman kaybı: %d asker." % [place, report["attacker_losses"]]
    return ""


static func war(world: WorldState, report: Dictionary) -> String:
    var target: String = str(report["target"])
    match str(report["type"]):
        "declared":
            var message: String = (
                "%s ile savaş başladı. Sınırdaki ordular karşı hamle yapabilir." % world.countries[target]["name"]
            )
            if bool(report.get("broke_pact", false)):
                message += " Ticaret bozuldu: −5 istikrar."
            return message
        "peace":
            return (
                "%s ile barış yapıldı. Fetihler kalır; %d gün ateşkes. Bedel: %.0f duka, %.0f istikrar."
                % [world.countries[target]["name"], WarDirector.TRUCE_DAYS, report["tribute"], report["stability_cost"]]
            )
        "eliminated":
            if target == world.player_country_id:
                return "Devletin topraksız kaldı. Seferi menüden yeniden başlatabilirsin."
            return "%s devleti topraksız kaldı; savaş sona erdi." % world.countries[target]["name"]
    return ""
