extends Node
## PNJ avec mémoire : les habitants se souviennent des actions du joueur.
## Par PNJ (GameState.flags["npc_mem"][id]) : réputation, rencontres, cadeaux, coups reçus.
## Par lieu (GameState.flags["site_rep"][site]) : réputation du joueur auprès de tout le village (meurtres, aide).
## Effets : répliques qui changent, prix d'amis (jusqu'à -15 %) ou de méfiants (jusqu'à +25 %),
## refus de commercer en cas de grande défiance, cadeaux pour gagner l'amitié.

const FRIEND := 10
const BEST_FRIEND := 25
const WARY := -10
const HOSTILE := -25
const REFUSE := -40
const MAX_REP := 60
const MIN_REP := -80


func _ready() -> void:
	EventBus.quest_completed.connect(_on_quest_completed)


func _mem() -> Dictionary:
	if not GameState.flags.has("npc_mem"):
		GameState.flags["npc_mem"] = {}
	return GameState.flags["npc_mem"]


func _sites() -> Dictionary:
	if not GameState.flags.has("site_rep"):
		GameState.flags["site_rep"] = {}
	return GameState.flags["site_rep"]


func rec(npc_id: String) -> Dictionary:
	var m := _mem()
	if not m.has(npc_id):
		m[npc_id] = {"rep": 0, "met": 0, "first": 0, "last": 0, "gifts": 0, "gift_day": 0, "hits": 0}
	return m[npc_id]


func personal(npc_id: String) -> int:
	return int(rec(npc_id)["rep"])


## Réputation effective : relation personnelle + moitié de la réputation du lieu.
func effective(npc_id: String, site_id: String = "") -> int:
	return clampi(personal(npc_id) + int(float(_sites().get(site_id, 0)) * 0.5), MIN_REP, MAX_REP)


func effective_npc(npc: Node) -> int:
	return effective(String(npc.npc_id), String(npc.site_id))


func add_rep(npc_id: String, n: int) -> void:
	var r := rec(npc_id)
	r["rep"] = clampi(int(r["rep"]) + n, MIN_REP, MAX_REP)


func add_site_rep(site_id: String, n: int) -> void:
	if site_id == "":
		return
	var s := _sites()
	s[site_id] = clampi(int(s.get(site_id, 0)) + n, MIN_REP, MAX_REP)


# ------------------------------------------------------------------ événements

func on_talk(npc: Node) -> void:
	var r := rec(String(npc.npc_id))
	var today: int = WorldClock.day
	if int(r["first"]) == 0:
		r["first"] = today
	if int(r["last"]) != today:
		add_rep(String(npc.npc_id), 1)        # discuter régulièrement fait des amis
	r["met"] = int(r["met"]) + 1
	r["last"] = today


## Le joueur frappe un habitant : il s'en souvient, les témoins aussi.
func on_hit(npc: Node) -> void:
	var id := String(npc.npc_id)
	var r := rec(id)
	r["hits"] = int(r["hits"]) + 1
	add_rep(id, -6)
	add_site_rep(String(npc.site_id), -1)


## Le joueur tue un habitant : tout le lieu le sait.
func on_killed(npc: Node) -> void:
	add_rep(String(npc.npc_id), -30)
	add_site_rep(String(npc.site_id), -12)
	EventBus.notify.emit("Les habitants de %s ne vous le pardonneront pas." % _site_name(String(npc.site_id)), 5.0)


func _on_quest_completed(quest_id: String) -> void:
	# Le PNJ qui a donné la quête s'en souvient (+8) et son lieu aussi (+3)
	for npc_id in DialogueDB.GIVERS.keys():
		for g in DialogueDB.GIVERS[npc_id]:
			if String(g.get("quest", "")) == quest_id:
				add_rep(String(npc_id), 8)
				for npc in get_tree().get_nodes_in_group("interactable"):
					if npc is Npc and npc.npc_id == npc_id:
						add_site_rep(String(npc.site_id), 3)
				return


func _site_name(site_id: String) -> String:
	var wg = GameState.worldgen
	if wg != null and wg.site_by_id.has(site_id):
		return String(wg.site_by_id[site_id].get("name", site_id))
	return "ce lieu"


# ------------------------------------------------------------------ cadeaux

## Meilleur présent en poche : on offre l'objet le moins cher (hors équipement, quête, outils).
func pick_gift() -> String:
	var best := ""
	var best_v := 1 << 30
	for id in Inventory.items.keys():
		var it := ItemDB.get_item(String(id))
		if it == null or Inventory.equipped.values().has(id):
			continue
		if it.type != ItemData.Type.CONSUMABLE and it.type != ItemData.Type.MISC:
			continue
		if it.value > 0 and it.value < best_v:
			best_v = it.value
			best = String(id)
	return best


func can_gift_today(npc_id: String) -> bool:
	return int(rec(npc_id)["gift_day"]) != WorldClock.day


func give_gift(npc: Node) -> void:
	var id := String(npc.npc_id)
	if not can_gift_today(id):
		EventBus.notify.emit("%s : « Vous m'avez déjà gâté aujourd'hui, merci ! »" % npc.display_name, 3.5)
		return
	var gift := pick_gift()
	if gift == "":
		EventBus.notify.emit("Vous n'avez rien à offrir (un plat, un fruit, un poisson...).", 3.5)
		return
	var it := ItemDB.get_item(gift)
	Inventory.remove(gift, 1)
	var gain := clampi(int(round(float(it.value) / 4.0)) + 2, 2, 12)
	var r := rec(id)
	add_rep(id, gain)
	r["gifts"] = int(r["gifts"]) + 1
	r["gift_day"] = WorldClock.day
	EventBus.notify.emit("%s reçoit : %s. (amitié +%d)" % [npc.display_name, it.display_name, gain], 4.0)
	AudioManager.play("pickup")


# ------------------------------------------------------------------ effets

func price_mult(npc_id: String, site_id: String = "") -> float:
	var e := effective(npc_id, site_id)
	if e >= BEST_FRIEND:
		return 0.85
	if e >= FRIEND:
		return 0.93
	if e <= HOSTILE:
		return 1.25
	if e <= WARY:
		return 1.12
	return 1.0


func refuses_trade(npc_id: String, site_id: String = "") -> bool:
	return effective(npc_id, site_id) <= REFUSE


func tier_name(npc_id: String, site_id: String = "") -> String:
	var e := effective(npc_id, site_id)
	if e >= BEST_FRIEND: return "ami fidèle"
	if e >= FRIEND: return "ami"
	if e <= REFUSE: return "ennemi"
	if e <= HOSTILE: return "hostile"
	if e <= WARY: return "méfiant"
	return "connaissance" if int(rec(npc_id)["met"]) > 0 else "inconnu"


## Phrase d'accroche selon ce que le PNJ se rappelle ("" si rien de particulier).
func memory_line(npc: Node) -> String:
	var id := String(npc.npc_id)
	var r := rec(id)
	var e := effective_npc(npc)
	var away: int = WorldClock.day - int(r["last"])
	if e <= HOSTILE:
		return "Vous... Je n'ai rien à vous dire, après tout ce que vous avez fait."
	if int(r["hits"]) > 0 and e < FRIEND:
		return "Vous m'avez frappé un jour. Je n'ai pas oublié."
	if e <= WARY:
		return "Je me souviens de ce que vous avez fait. Gardez vos distances."
	if e >= BEST_FRIEND and int(r["gifts"]) >= 2:
		return "Mon ami ! Vos cadeaux me touchent toujours autant."
	if e >= BEST_FRIEND:
		return "Mon ami ! Toujours un plaisir de vous voir."
	if int(r["met"]) >= 3 and away >= 8:
		return "Ça fait longtemps ! Je me demandais où vous étiez passé."
	if e >= FRIEND:
		return "Content de vous revoir, voyageur."
	return ""


## Salut spontané (NpcLife) : adapté à la réputation.
func greet_line(npc: Node) -> String:
	var e := effective_npc(npc)
	if e <= HOSTILE:
		return "Restez loin de moi !"
	if e <= WARY:
		return "Hmpf. Vous."
	if e >= BEST_FRIEND:
		return "Mon ami ! Quelle joie !"
	if e >= FRIEND:
		return "Bonjour ! Content de vous voir."
	return ""
