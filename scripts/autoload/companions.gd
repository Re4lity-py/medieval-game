extends Node
## Compagnons PNJ (V1.6) : état (recrutés, confiance, chapitres de l'histoire), avantages passifs et récompenses.
## État dans GameState.flags["comp"][id] = {"state": "home"|"party", "ch": chapitres lus}. La confiance est la
## réputation personnelle du PNJ « comp_<id> » dans NpcMemory (cadeaux, conversations, voyages et combats la font monter).

const PARTY_MAX := 2
const TRUST_PER_DAY := 2
const TRUST_PER_KILL := 1

var _heal_t := 0.0


func _ready() -> void:
	EventBus.day_changed.connect(_on_day_changed)


func _all() -> Dictionary:
	if not GameState.flags.has("comp"):
		GameState.flags["comp"] = {}
	return GameState.flags["comp"]


func rec(id: String) -> Dictionary:
	var a := _all()
	if not a.has(id):
		a[id] = {"state": "home", "ch": 0}
	return a[id]


func npc_id(id: String) -> String:
	return "comp_" + id


func trust(id: String) -> int:
	return NpcMemory.personal(npc_id(id))


func add_trust(id: String, n: int) -> void:
	NpcMemory.add_rep(npc_id(id), n)


func in_party(id: String) -> bool:
	return _all().has(id) and String(_all()[id].get("state", "home")) == "party"


func party() -> Array[String]:
	var out: Array[String] = []
	for id in CompanionDB.IDS:
		if in_party(id):
			out.append(id)
	return out


func chapters_read(id: String) -> int:
	return int(rec(id).get("ch", 0))


func recruit(id: String) -> bool:
	if in_party(id) or party().size() >= PARTY_MAX:
		return false
	rec(id)["state"] = "party"
	return true


func dismiss(id: String) -> void:
	if _all().has(id):
		rec(id)["state"] = "home"


## Numéro (1..3) du prochain chapitre débloqué, 0 si aucun pour l'instant.
func next_chapter(id: String) -> int:
	var read := chapters_read(id)
	if read >= CompanionDB.chapters(id).size():
		return 0
	if trust(id) < int(CompanionDB.THRESH[read]):
		return 0
	var need := String(CompanionDB.chapters(id)[read].get("need", ""))
	if need != "" and not CompanionDB.need_met(need):
		return 0
	return read + 1


## Pourquoi le prochain chapitre n'est pas encore disponible ("" s'il l'est ou s'il n'en reste plus).
func locked_hint(id: String) -> String:
	var read := chapters_read(id)
	if read >= CompanionDB.chapters(id).size() or next_chapter(id) != 0:
		return ""
	if trust(id) < int(CompanionDB.THRESH[read]):
		return "(Je ne suis pas encore prêt(e) à parler de moi : la confiance viendra avec le temps, les voyages et les petites attentions.)"
	return String(CompanionDB.NEED_HINT.get(String(CompanionDB.chapters(id)[read].get("need", "")), ""))


## Lit le chapitre : récompense, consommation éventuelle de l'anneau. Renvoie la récompense appliquée.
func complete_chapter(id: String) -> Dictionary:
	var n := next_chapter(id)
	if n == 0:
		return {}
	var ch: Dictionary = CompanionDB.chapters(id)[n - 1]
	var rw: Dictionary = ch.get("reward", {})
	if String(ch.get("need", "")) == "ring":
		Inventory.remove("captain_ring", 1)
	if rw.has("gold"):
		Inventory.add_gold(int(rw["gold"]))
	if rw.has("item"):
		Inventory.add(String(rw["item"]), int(rw.get("n", 1)))
	rec(id)["ch"] = n
	add_trust(id, 3)
	EventBus.notify.emit("%s se confie à vous (chapitre %d/3 : %s)." % [CompanionDB.def(id)["name"], n, ch["title"]], 6.0)
	return rw


func defense_bonus() -> float:
	var b := 0.0
	for id in party():
		b += float(CompanionDB.def(id).get("defense", 0.0))
	return b


func _on_day_changed(_d: int) -> void:
	if not GameState.in_game:
		return
	for id in party():
		add_trust(id, TRUST_PER_DAY)
		var d := CompanionDB.def(id)
		if d.has("daily") and randf() < 0.75:
			var items: Array = d["daily"]
			var it: String = items[randi() % items.size()]
			Inventory.add(it, 1)
			var data = ItemDB.get_item(it)
			EventBus.notify.emit("%s vous rapporte : %s." % [d["name"], data.display_name if data != null else it], 3.5)


func _process(delta: float) -> void:
	if not GameState.in_game:
		return
	var pl := GameState.player as PlayerController
	if pl == null or not is_instance_valid(pl) or pl.health.is_dead:
		return
	_heal_t -= delta
	if _heal_t > 0.0:
		return
	_heal_t = 1.0
	for id in party():
		var d := CompanionDB.def(id)
		if not d.has("heal"):
			continue
		var key := "heal_cd_" + id
		var cd: float = float(GameState.flags.get(key, 0.0)) - 1.0
		if cd <= 0.0 and pl.health.fraction() < 0.65:
			pl.health.heal(float(d["heal"]))
			EventBus.notify.emit("%s vous soigne (+%d PV)." % [d["name"], int(d["heal"])], 3.0)
			cd = float(d["heal_every"])
		GameState.flags[key] = maxf(0.0, cd)
