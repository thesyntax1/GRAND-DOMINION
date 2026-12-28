class_name TreatyDirector
extends RefCounted
## Dated, enforceable country commitments. The same preview/apply path is used
## by player buttons and AI; only the decision to *ask* is controller-specific.
## Existing commerce lives in StrategyDirector.trade_pacts, not a second ledger.

const ALLIANCE_DAYS := 1825
const NONAGGRESSION_DAYS := 1095
const VASSAL_DAYS := 1825
const COALITION_DAYS := 1095
const RELEASE_AFTER := 360
const PEACEFUL_INDEPENDENCE_AFTER := 1095
const SIGN_COOLDOWN := 360
const INDEPENDENCE_COOLDOWN_DAYS := 1825
const WAR_MEMORY_DAYS := 730
const BETRAYAL_STABILITY := 6.0
const DEFENSE_AID := 20.0
const AID_RESERVE := 60.0

var alliances: Dictionary = {}  # canonical pair -> {since, until}
var nonaggression: Dictionary = {}  # canonical pair -> {since, until}
var vassals: Dictionary = {}  # subject -> {overlord, since, until}
var coalitions: Dictionary = {}  # threatening country -> {member -> {since, until}}
var cooldowns: Dictionary = {}  # pair -> earliest next voluntary bilateral pact
var coalition_cooldowns: Dictionary = {}  # member|target -> earliest next entry
var threat: Dictionary = {}  # recent aggressive declarations/conquests, 0..100
var war_memory: Dictionary = {}  # canonical pair -> last peace day


func clear() -> void:
    alliances.clear()
    nonaggression.clear()
    vassals.clear()
    coalitions.clear()
    cooldowns.clear()
    coalition_cooldowns.clear()
    threat.clear()
    war_memory.clear()


func allied(a: String, b: String) -> bool:
    return a != b and alliances.has(WarDirector.pair_key(a, b))


func protected(a: String, b: String) -> bool:
    if a == b:
        return false
    var key: String = WarDirector.pair_key(a, b)
    return alliances.has(key) or nonaggression.has(key) or overlord_of(a) == b or overlord_of(b) == a


func overlord_of(subject: String) -> String:
    return str(vassals[subject]["overlord"]) if vassals.has(subject) else ""


func subjects_of(overlord: String) -> Array[String]:
    var result: Array[String] = []
    for subject in vassals:
        if overlord_of(str(subject)) == overlord:
            result.append(str(subject))
    result.sort()
    return result


func threatened(world: WorldState, country_id: String) -> String:
    # Only direct real borders count; an unrelated far-away war is not a threat.
    var greatest: String = ""
    var score: float = 0.0
    var own_strength: float = maxf(600.0, WarDirector.field_strength(world, country_id))
    for other in world.country_order:
        if (
            other == country_id
            or not world.strategy.is_neighbor(world, country_id, other)
            or protected(country_id, other)
            or world.strategy.relation(country_id, other) >= 45
        ):
            continue
        var force: float = WarDirector.field_strength(world, other) / own_strength
        var pressure: float = force + float(threat.get(other, 0)) / 40.0
        if pressure > score and force > 1.15:
            greatest = other
            score = pressure
    return greatest


func tribute(world: WorldState, subject: String) -> float:
    if not vassals.has(subject) or world.active_capital(subject) == "":
        return 0.0
    var base: Dictionary = world.monthly_balance(subject, false)
    # Paid only from *positive* recurring surplus. No invented income, no
    # negative-balance forced transfer; the overlord receives exactly this sum.
    return snappedf(minf(float(base["income"]) * 0.12, maxf(0.0, float(base["net"]) * 0.3)), 0.1)


func preview(world: WorldState, kind: String, actor: String, target: String) -> Dictionary:
    var result: Dictionary = {"allowed": false, "reason": "Geçersiz devlet veya diplomatik işlem."}
    if (
        actor == target
        or not world.countries.has(actor)
        or not world.countries.has(target)
        or world.active_capital(actor) == ""
        or world.active_capital(target) == ""
    ):
        return result
    var key: String = WarDirector.pair_key(actor, target)
    var relation: int = world.strategy.relation(actor, target)
    var at_war: bool = world.diplomacy.is_at_war(actor, target)
    var available: bool = world.elapsed_days >= int(cooldowns.get(key, 0))
    var coalition_conflict: bool = coalitions.get(actor, {}).has(target) or coalitions.get(target, {}).has(actor)
    match kind:
        "alliance":
            if coalition_conflict:
                result["reason"] = "Koalisyon hedefiyle bağ kurmadan önce koalisyondan ayrıl."
            elif at_war or protected(actor, target) and not nonaggression.has(key):
                result["reason"] = "Savaş, ittifak veya vasallık varken yeni ittifak kurulamaz."
            elif not available:
                result["reason"] = (
                    "Bozulan anlaşmanın ardından %d gün bekle." % (int(cooldowns[key]) - world.elapsed_days)
                )
            elif overlord_of(actor) != "" or overlord_of(target) != "":
                result["reason"] = "Bağımlı devlet ayrı ittifak kuramaz."
            elif relation < 25:
                result["reason"] = "İttifak için en az +25 karşılıklı ilişki gerekli."
            elif (
                not world.strategy.is_neighbor(world, actor, target)
                and (threatened(world, actor) == "" or threatened(world, actor) != threatened(world, target))
            ):
                result["reason"] = "Komşuluk veya ortak sınır tehdidi gerekli."
            else:
                return {
                    "allowed": true, "reason": "%d gün karşılıklı savunma ve gerçek askerî/malî yardım." % ALLIANCE_DAYS
                }
        "nonaggression":
            if coalition_conflict:
                result["reason"] = "Koalisyon hedefiyle barış akdi için önce koalisyondan ayrıl."
            elif at_war or protected(actor, target):
                result["reason"] = "Savaş veya başka bir koruma anlaşması var."
            elif not available:
                result["reason"] = "Yeniden anlaşma için %d gün bekle." % (int(cooldowns[key]) - world.elapsed_days)
            elif relation < 10 or not world.strategy.is_neighbor(world, actor, target):
                result["reason"] = "En az +10 ilişki ve gerçek sınır komşuluğu gerekli."
            else:
                return {
                    "allowed": true, "reason": "%d gün boyunca iki taraf da savaş ilan edemez." % NONAGGRESSION_DAYS
                }
        "vassalage", "submit":
            var overlord: String = actor if kind == "vassalage" else target
            var subject: String = target if kind == "vassalage" else actor
            if coalition_conflict:
                result["reason"] = "Koalisyon düşmanıyla himaye akdi kurulamaz."
            elif (
                at_war
                or protected(actor, target) and not nonaggression.has(key) and not alliances.has(key)
                or overlord_of(overlord) != ""
                or overlord_of(subject) != ""
            ):
                result["reason"] = "Savaş veya başka bir bağlılık varken himaye kurulamaz."
            elif not subjects_of(subject).is_empty() or not available:
                result["reason"] = "Bağımlı hükümdar ya da yakın zamanda bozulan anlaşma var."
            elif alliances.has(key) and (world.elapsed_days - int(alliances[key]["since"]) < 365 or relation < 55):
                result["reason"] = "İttifakı himayeye çevirmek için 365 gün ve +55 karşılıklı ilişki gerekli."
            elif _has_foreign_commitments(subject, overlord):
                result["reason"] = "Bağımlı devlet önce başka ittifak/koalisyon taahhütlerini bitirmeli."
            elif not world.strategy.is_neighbor(world, overlord, subject) or relation < 35:
                result["reason"] = "Himaye için sınır komşuluğu ve +35 ilişki gerekli."
            elif WarDirector.field_strength(world, overlord) < WarDirector.field_strength(world, subject) * 1.2:
                result["reason"] = "Himaye edenin sahada daha güçlü ordusu olmalı."
            elif relation < 55 and threatened(world, subject) == "":
                result["reason"] = "Zayıf ülkenin korunma ihtiyacı veya +55 ilişkisi olmalı."
            else:
                return {
                    "allowed": true,
                    "reason": "%d gün himaye: fazla gelirden haraç ve karşılıklı savunma." % VASSAL_DAYS
                }
        "coalition":
            if coalitions.get(target, {}).has(actor):
                result["reason"] = "Bu tehdide karşı koalisyona zaten katıldın."
            elif int(threat.get(target, 0)) < 20:
                result["reason"] = "Hedefin kanıtlı saldırganlığı henüz yeterli değil."
            elif not world.strategy.is_neighbor(world, actor, target) or relation > 20:
                result["reason"] = "Tehdit eden devletle sınır ve en çok +20 ilişki gerekli."
            elif at_war or protected(actor, target) or overlord_of(actor) != "":
                result["reason"] = "Savaşta veya aynı devletle bağlıyken koalisyona girilemez."
            elif world.elapsed_days < int(coalition_cooldowns.get(key, 0)):
                result["reason"] = "Koalisyona dönüş için bekleme süresi var."
            else:
                return {
                    "allowed": true,
                    "reason": "%d gün ortak savunma; en az iki üye caydırıcılık sağlar." % COALITION_DAYS
                }
        "break_alliance", "break_nonaggression":
            var pact: Dictionary = alliances if kind == "break_alliance" else nonaggression
            if pact.has(key):
                return {
                    "allowed": true,
                    "reason": "Fesih: −6 istikrar, −30 ilişki ve %d gün yeniden imza yasağı." % SIGN_COOLDOWN
                }
            result["reason"] = "Feshedilecek etkin anlaşma yok."
        "release":
            if overlord_of(target) == actor:
                return {"allowed": true, "reason": "Bağımlı devlet serbest bırakılır; erken fesih itibar kaybettirir."}
            result["reason"] = "Bu devlet himayen altında değil."
        "independence":
            if overlord_of(actor) != target:
                result["reason"] = "Bu devlete bağlı değilsin."
            elif world.elapsed_days - int(vassals[actor]["since"]) < RELEASE_AFTER:
                result["reason"] = "Bağımsızlık için %d günlük asgari bağlılık gerekli." % RELEASE_AFTER
            elif at_war:
                result["reason"] = "Açık savaş varken bağımsızlık işlemi yapılamaz."
            elif _peaceful_release(world, actor, target):
                return {"allowed": true, "peaceful": true, "reason": "Anlaşmalı bağımsızlık; gelir/koruma bağı kalkar."}
            elif not world.strategy.is_neighbor(world, actor, target):
                result["reason"] = "İsyan için gerçek kara sınırı yok; anlaşmalı ayrılığı bekle."
            elif int(world.diplomacy.truces.get(key, 0)) > world.elapsed_days:
                result["reason"] = "Ateşkes sürerken bağımsızlık savaşı başlatılamaz."
            else:
                return {
                    "allowed": true,
                    "peaceful": false,
                    "reason": "Bağımsızlık savaşı: −6 istikrar; gerçek sınır çatışması."
                }
        "leave_coalition":
            if coalitions.get(target, {}).has(actor):
                return {
                    "allowed": true, "reason": "Erken ayrılma: −3 istikrar ve %d gün geri dönme yasağı." % SIGN_COOLDOWN
                }
            result["reason"] = "Bu koalisyonun üyesi değilsin."
    return result


func apply(world: WorldState, kind: String, actor: String, target: String) -> bool:
    var decision: Dictionary = preview(world, kind, actor, target)
    if not decision["allowed"]:
        return false
    var key: String = WarDirector.pair_key(actor, target)
    var now: int = world.elapsed_days
    match kind:
        "alliance":
            if nonaggression.has(key):
                nonaggression.erase(key)
                _emit(world, "nonaggression", "upgraded", actor, target)
            alliances[key] = {"since": now, "until": now + ALLIANCE_DAYS}
        "nonaggression":
            nonaggression[key] = {"since": now, "until": now + NONAGGRESSION_DAYS}
        "vassalage", "submit":
            var overlord: String = actor if kind == "vassalage" else target
            var subject: String = target if kind == "vassalage" else actor
            if nonaggression.has(key):
                nonaggression.erase(key)
                _emit(world, "nonaggression", "upgraded", actor, target)
            if alliances.has(key):
                alliances.erase(key)
                _emit(world, "alliance", "upgraded", actor, target)
            vassals[subject] = {"overlord": overlord, "since": now, "until": now + VASSAL_DAYS}
        "coalition":
            if not coalitions.has(target):
                coalitions[target] = {}
            coalitions[target][actor] = {"since": now, "until": now + COALITION_DAYS}
        "break_alliance", "break_nonaggression":
            var pact: Dictionary = alliances if kind == "break_alliance" else nonaggression
            pact.erase(key)
            cooldowns[key] = now + SIGN_COOLDOWN
            world.countries[actor]["stability"] = snappedf(
                maxf(0.0, float(world.countries[actor]["stability"]) - BETRAYAL_STABILITY), 0.01
            )
            world.strategy.relations[key] = maxi(-100, world.strategy.relation(actor, target) - 30)
            threat[actor] = mini(100, int(threat.get(actor, 0)) + 12)
        "release":
            var early: bool = now - int(vassals[target]["since"]) < PEACEFUL_INDEPENDENCE_AFTER
            vassals.erase(target)
            if early:
                world.countries[actor]["stability"] = snappedf(
                    maxf(0.0, float(world.countries[actor]["stability"]) - 3.0), 0.01
                )
            cooldowns[key] = now + SIGN_COOLDOWN
        "independence":
            vassals.erase(actor)
            # A newly independent government cannot immediately sign away
            # its sovereignty again at the next quarterly planner pass.
            cooldowns[key] = now + INDEPENDENCE_COOLDOWN_DAYS
            if not decision["peaceful"]:
                world.countries[actor]["stability"] = snappedf(
                    maxf(0.0, float(world.countries[actor]["stability"]) - BETRAYAL_STABILITY), 0.01
                )
                world.strategy.relations[key] = maxi(-100, world.strategy.relation(actor, target) - 30)
                # Checked before mutation. A vassal has a direct land frontier
                # and no truce; military access is never invented for rebellion.
                assert(world.diplomacy._declare_for(world, actor, target, "independence"))
        "leave_coalition":
            coalitions[target].erase(actor)
            if coalitions[target].is_empty():
                coalitions.erase(target)
            coalition_cooldowns[key] = now + SIGN_COOLDOWN
            world.countries[actor]["stability"] = snappedf(
                maxf(0.0, float(world.countries[actor]["stability"]) - 3.0), 0.01
            )
    var event_kind: String = "vassalage" if kind == "submit" else kind.trim_prefix("break_")
    var action: String = (
        "broken"
        if kind.begins_with("break_")
        else ("signed" if kind in ["alliance", "nonaggression", "vassalage", "submit", "coalition"] else kind)
    )
    var details: Dictionary = {}
    if kind == "submit":
        details["method"] = "requested_by_subject"
    if kind == "independence":
        details["peaceful"] = decision["peaceful"]
    _emit(world, event_kind, action, actor, target, details)
    world.values_changed.emit()
    return true


func _has_foreign_commitments(subject: String, overlord: String) -> bool:
    for table in [alliances, nonaggression]:
        for key in table:
            var pair: PackedStringArray = str(key).split("|")
            if subject in pair and overlord not in pair:
                return true
    for members in coalitions.values():
        if members.has(subject):
            return true
    return false


func _peaceful_release(world: WorldState, subject: String, overlord: String) -> bool:
    return (
        world.elapsed_days - int(vassals[subject]["since"]) >= PEACEFUL_INDEPENDENCE_AFTER
        and world.strategy.relation(subject, overlord) >= 50
        and WarDirector.field_strength(world, subject) >= WarDirector.field_strength(world, overlord) * 0.55
    )


func on_war_declared(world: WorldState, attacker: String, defender: String, cause: String) -> void:
    if cause == "offensive":
        threat[attacker] = mini(100, int(threat.get(attacker, 0)) + 20)
    # Binding defence is one level only; an ally's defensive entry does not
    # recursively summon its own unrelated allies into unlimited world wars.
    if cause not in ["offensive", "independence"]:
        return
    var supporters: Dictionary = {}
    for ally in world.country_order:
        if ally != attacker and ally != defender and allied(ally, defender) and not allied(ally, attacker):
            supporters[ally] = "alliance_defense"
    if overlord_of(defender) != "" and overlord_of(defender) != attacker:
        supporters[overlord_of(defender)] = "vassal_defense"
    for subject in subjects_of(defender):
        if subject != attacker:
            supporters[subject] = "vassal_defense"
    if coalitions.has(attacker) and coalitions[attacker].has(defender) and coalitions[attacker].size() >= 2:
        for ally in world.country_order:
            if ally != attacker and ally != defender and coalitions[attacker].has(ally):
                supporters[ally] = "coalition_defense"
    # Stable ordering keeps save/reload and different observer simulations exact.
    for supporter in world.country_order:
        if not supporters.has(supporter) or world.active_capital(supporter) == "":
            continue
        if world.diplomacy.is_at_war(supporter, attacker) or world.diplomacy.is_at_war(supporter, defender):
            continue
        if protected(supporter, attacker):
            _emit(world, str(supporters[supporter]), "conflict", supporter, defender)
            continue
        if world.diplomacy._war_preview_for(world, supporter, attacker)["allowed"]:
            world.diplomacy._declare_for(world, supporter, attacker, str(supporters[supporter]))
            _emit(world, str(supporters[supporter]), "joined", supporter, defender)
        else:
            var available: float = float(world.countries[supporter]["treasury"]) - AID_RESERVE
            var amount: float = snappedf(minf(DEFENSE_AID, maxf(0.0, available)), 0.1)
            if amount > 0.0:
                world._set_treasury(
                    supporter, snappedf(float(world.countries[supporter]["treasury"]) - amount, 0.1),
                    "diplomatic_defense_aid_paid"
                )
                world._set_treasury(
                    defender, snappedf(float(world.countries[defender]["treasury"]) + amount, 0.1),
                    "diplomatic_defense_aid_received"
                )
                _emit(world, str(supporters[supporter]), "aid", supporter, defender, {"amount": amount})
            else:
                _emit(world, str(supporters[supporter]), "unfulfilled", supporter, defender)


func conquest(world: WorldState, aggressor: String, victim: String) -> void:
    var war: Dictionary = world.diplomacy.wars.get(WarDirector.pair_key(aggressor, victim), {})
    if not war.is_empty() and str(war["attacker"]) == aggressor:
        threat[aggressor] = mini(100, int(threat.get(aggressor, 0)) + 8)
    expire(world)


func war_finished(world: WorldState, a: String, b: String, outcome: String) -> void:
    if outcome == "peace":
        war_memory[WarDirector.pair_key(a, b)] = world.elapsed_days
    expire(world)


func expire(world: WorldState) -> void:
    # Expiration runs daily, but only iterates active treaties; 23 countries
    # are not rescored daily. The monthly threat decay is independent of FPS.
    for entry in [[alliances, "alliance"], [nonaggression, "nonaggression"]]:
        var table: Dictionary = entry[0]
        for key in table.keys():
            var pair: PackedStringArray = str(key).split("|")
            if int(table[key]["until"]) > world.elapsed_days and _alive(world, pair[0]) and _alive(world, pair[1]):
                continue
            table.erase(key)
            _emit(world, str(entry[1]), "expired", pair[0], pair[1])
    for subject in vassals.keys():
        var contract: Dictionary = vassals[subject]
        if (
            int(contract["until"]) > world.elapsed_days
            and _alive(world, str(subject))
            and _alive(world, str(contract["overlord"]))
        ):
            continue
        vassals.erase(subject)
        _emit(world, "vassalage", "expired", str(contract["overlord"]), str(subject))
    for target in coalitions.keys():
        var members: Dictionary = coalitions[target]
        for member in members.keys():
            if (
                int(members[member]["until"]) > world.elapsed_days
                and _alive(world, str(target))
                and _alive(world, str(member))
            ):
                continue
            members.erase(member)
            _emit(world, "coalition", "expired", str(member), str(target))
        if members.is_empty():
            coalitions.erase(target)
    for key in cooldowns.keys():
        if int(cooldowns[key]) <= world.elapsed_days:
            cooldowns.erase(key)
    for key in coalition_cooldowns.keys():
        if int(coalition_cooldowns[key]) <= world.elapsed_days:
            coalition_cooldowns.erase(key)
    for key in war_memory.keys():
        if int(war_memory[key]) + WAR_MEMORY_DAYS <= world.elapsed_days:
            war_memory.erase(key)
    if world.elapsed_days > 0 and world.elapsed_days % 30 == 0:
        for id in threat.keys():
            threat[id] = maxi(0, int(threat[id]) - 1)
            if int(threat[id]) == 0:
                threat.erase(id)


func _alive(world: WorldState, id: String) -> bool:
    return world.active_capital(id) != ""


func _emit(
    world: WorldState, kind: String, action: String, actor: String, target: String, extra: Dictionary = {}
) -> void:
    var event: Dictionary = {"type": action, "kind": kind, "actor": actor, "target": target, "day": world.elapsed_days}
    event.merge(extra)
    world.treaty_event.emit(event)
    world.values_changed.emit()


func save_data() -> Dictionary:
    return {
        "alliances": alliances.duplicate(true),
        "nonaggression": nonaggression.duplicate(true),
        "vassals": vassals.duplicate(true),
        "coalitions": coalitions.duplicate(true),
        "cooldowns": cooldowns.duplicate(true),
        "coalition_cooldowns": coalition_cooldowns.duplicate(true),
        "threat": threat.duplicate(true),
        "war_memory": war_memory.duplicate(true)
    }


func restore(data: Dictionary) -> void:
    clear()
    for field in ["alliances", "nonaggression", "vassals", "coalitions"]:
        var table: Dictionary = data[field].duplicate(true)
        if field == "coalitions":
            for members in table.values():
                for contract in members.values():
                    contract["since"] = int(contract["since"])
                    contract["until"] = int(contract["until"])
        else:
            for contract in table.values():
                contract["since"] = int(contract["since"])
                contract["until"] = int(contract["until"])
        set(field, table)
    for field in ["cooldowns", "coalition_cooldowns", "threat", "war_memory"]:
        var table: Dictionary = {}
        for key in data[field]:
            table[key] = int(data[field][key])
        set(field, table)


func validate_save(
    world: WorldState, raw: Variant, saved_provinces: Dictionary, wars: Dictionary, elapsed: int
) -> bool:
    if not (raw is Dictionary) or raw.size() != 8:
        return false
    for field in [
        "alliances",
        "nonaggression",
        "vassals",
        "coalitions",
        "cooldowns",
        "coalition_cooldowns",
        "threat",
        "war_memory"
    ]:
        if not (raw.get(field, null) is Dictionary):
            return false
    # Check every cross-ledger invariant before WorldState mutates anything.
    return (
        _valid_saved_bilateral(world, raw, saved_provinces, wars, elapsed)
        and _valid_saved_vassals(world, raw, saved_provinces, wars, elapsed)
        and _valid_saved_coalitions(world, raw, saved_provinces, elapsed)
        and _valid_saved_memory(world, raw, elapsed)
    )


func _valid_saved_bilateral(
    world: WorldState, raw: Dictionary, saved_provinces: Dictionary, wars: Dictionary, elapsed: int
) -> bool:
    for field in ["alliances", "nonaggression"]:
        for key in raw[field]:
            if (
                not StrategyDirector._valid_pair(world, key)
                or wars.has(key)
                or not _valid_contract(
                    raw[field][key], elapsed, ALLIANCE_DAYS if field == "alliances" else NONAGGRESSION_DAYS
                )
                or not WarDirector._has_saved_land(world, saved_provinces, key.split("|")[0])
                or not WarDirector._has_saved_land(world, saved_provinces, key.split("|")[1])
                or (field == "alliances" and raw["nonaggression"].has(key))
            ):
                return false
    return true


func _valid_saved_vassals(
    world: WorldState, raw: Dictionary, saved_provinces: Dictionary, wars: Dictionary, elapsed: int
) -> bool:
    for subject in raw["vassals"]:
        if not (subject is String) or not world.countries.has(subject):
            return false
        var contract: Variant = raw["vassals"][subject]
        if not _valid_contract(contract, elapsed, VASSAL_DAYS, true):
            return false
        var overlord: Variant = contract.get("overlord", null)
        if (
            not (overlord is String)
            or not world.countries.has(overlord)
            or overlord == subject
            or raw["vassals"].has(overlord)
            or wars.has(WarDirector.pair_key(subject, overlord))
            or raw["alliances"].has(WarDirector.pair_key(subject, overlord))
            or raw["nonaggression"].has(WarDirector.pair_key(subject, overlord))
            or not WarDirector._has_saved_land(world, saved_provinces, subject)
            or not WarDirector._has_saved_land(world, saved_provinces, overlord)
        ):
            return false
    for field in ["alliances", "nonaggression"]:
        for key in raw[field]:
            var pair: PackedStringArray = str(key).split("|")
            if raw["vassals"].has(pair[0]) or raw["vassals"].has(pair[1]):
                return false
    return true


func _valid_saved_coalitions(world: WorldState, raw: Dictionary, saved_provinces: Dictionary, elapsed: int) -> bool:
    for target in raw["coalitions"]:
        if (
            not (target is String)
            or not world.countries.has(target)
            or not WarDirector._has_saved_land(world, saved_provinces, target)
        ):
            return false
        var members: Variant = raw["coalitions"][target]
        if not (members is Dictionary) or members.is_empty():
            return false
        for member in members:
            if not (member is String) or not world.countries.has(member) or member == target:
                return false
            var key: String = WarDirector.pair_key(member, target)
            if (
                not _valid_contract(members[member], elapsed, COALITION_DAYS)
                or not WarDirector._has_saved_land(world, saved_provinces, member)
                or raw["alliances"].has(key)
                or raw["nonaggression"].has(key)
                or raw["vassals"].has(member)
                or raw["vassals"].has(target) and raw["vassals"][target].get("overlord", "") == member
            ):
                return false
    return true


func _valid_saved_memory(world: WorldState, raw: Dictionary, elapsed: int) -> bool:
    for field in ["cooldowns", "coalition_cooldowns", "war_memory"]:
        for key in raw[field]:
            if not StrategyDirector._valid_pair(world, key):
                return false
            var limit: int = elapsed + (INDEPENDENCE_COOLDOWN_DAYS if field == "cooldowns" else SIGN_COOLDOWN)
            if field == "war_memory":
                limit = elapsed
            if not WarDirector._int_in_range(raw[field][key], 0, limit):
                return false
    for id in raw["threat"]:
        if (
            not (id is String)
            or not world.countries.has(id)
            or not WarDirector._int_in_range(raw["threat"][id], 1, 100)
        ):
            return false
    return true


static func _valid_contract(raw: Variant, elapsed: int, duration: int, with_overlord: bool = false) -> bool:
    if not (raw is Dictionary) or raw.size() != (3 if with_overlord else 2):
        return false
    if not WarDirector._int_in_range(raw.get("since", null), 0, elapsed):
        return false
    var until: Variant = raw.get("until", null)
    return (
        WarDirector._int_in_range(until, elapsed + 1, elapsed + duration) and int(until) == int(raw["since"]) + duration
    )
