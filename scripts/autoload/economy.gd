extends Node
## Économie dynamique (V1.4). Le prix d'un objet = valeur de base x multiplicateur du marché :
##   saisonnier (récoltes d'automne bon marché, hiver cher) x événement en cours (bonne / mauvaise récolte,
##   routes peu sûres...) x monde (caravane, foire, poste de garde perdu) x pression du joueur
##   (vendre beaucoup d'un objet le fait baisser, en acheter beaucoup le fait monter ; retour à la normale en
##   quelques jours) x petite fluctuation quotidienne déterministe.
## Les stocks des marchands se reconstituent chaque jour. Tout l'état est dans GameState.flags["economy"].

const SEASONAL := {
	"wheat": [1.1, 1.0, 0.8, 1.25], "flour": [1.05, 1.0, 0.85, 1.2], "bread": [1.05, 1.0, 0.9, 1.2],
	"apple": [1.1, 0.95, 0.7, 1.3], "carrot": [1.0, 0.9, 0.8, 1.2], "cabbage": [1.0, 1.0, 0.8, 1.1],
	"pumpkin": [1.2, 1.0, 0.7, 1.15], "cheese": [1.0, 1.0, 0.95, 1.1],
	"trout": [1.0, 0.85, 1.0, 1.3], "carp": [1.0, 0.85, 1.0, 1.3], "pike": [1.0, 0.9, 1.0, 1.25],
	"coal": [1.0, 0.9, 1.0, 1.3], "healing_potion": [1.0, 0.95, 1.0, 1.1],
}

# Événements aléatoires : id -> {nom, durée (jours), catégories touchées -> multiplicateur, annonce}
const EVENTS := {
	"good_harvest": {"days": 5, "mult": {"food": 0.8}, "news": "la récolte est excellente, vivres et grains se vendent moins cher.",
		"rumor": "On dit que la récolte est excellente, les vivres ne coûtent presque rien."},
	"bad_harvest": {"days": 5, "mult": {"food": 1.35}, "news": "mauvaise récolte : les vivres sont chers.",
		"rumor": "Mauvaise récolte cette année, tout le monde se serre la ceinture."},
	"bandit_roads": {"days": 4, "mult": {"metal": 1.25, "gear": 1.15}, "news": "des bandits harcèlent les convois, le fer et les armes se font rares.",
		"rumor": "Les convois ne passent plus, les forgerons manquent de fer."},
	"mine_boom": {"days": 4, "mult": {"metal": 0.8}, "news": "les mines débordent de minerai : le fer est bon marché.",
		"rumor": "Les mineurs ont trouvé une belle veine, le fer ne vaut plus rien."},
	"royal_levy": {"days": 4, "mult": {"gear": 1.2}, "news": "le seigneur lève une taxe : armes et armures flambent.",
		"rumor": "Le seigneur réquisitionne des armes, les prix s'envolent."},
	"plague_cattle": {"days": 4, "mult": {"medicine": 1.3, "food": 1.1}, "news": "une fièvre court les villages : les remèdes sont chers.",
		"rumor": "Une fièvre court, les potions de Mara ne désemplissent pas."},
}

const EVENT_CHANCE := 0.22
const MIN_MULT := 0.5
const MAX_MULT := 2.2


func _ready() -> void:
	EventBus.day_changed.connect(_on_day_changed)


func _st() -> Dictionary:
	if not GameState.flags.has("economy"):
		GameState.flags["economy"] = {"pressure": {}, "event": "", "event_until": 0}
	return GameState.flags["economy"]


# ------------------------------------------------------------------ catégories

static func category(id: String) -> String:
	var it := ItemDB.get_item(id)
	if it == null:
		return ""
	if id == "healing_potion":
		return "medicine"
	if id == "wheat" or id == "flour" or id.begins_with("seed_"):
		return "food"
	match it.type:
		ItemData.Type.CONSUMABLE:
			return "food"
		ItemData.Type.WEAPON, ItemData.Type.BOW, ItemData.Type.ARMOR, ItemData.Type.AMMO:
			return "gear"
		ItemData.Type.MATERIAL:
			return "metal"
	return ""


# ------------------------------------------------------------------ prix

func seasonal_mult(id: String) -> float:
	var arr: Array = SEASONAL.get(id, [])
	return float(arr[SeasonManager.season]) if arr.size() == 4 else 1.0


func event_mult(id: String) -> float:
	var ev := String(_st().get("event", ""))
	if ev == "" or not EVENTS.has(ev):
		return 1.0
	return float((EVENTS[ev]["mult"] as Dictionary).get(category(id), 1.0))


func world_mult(id: String) -> float:
	var m := 1.0
	var cat := category(id)
	if WorldState.caravan_present():
		if cat == "gear" or cat == "medicine":
			m *= 0.93
	if WorldState.fair_present() and cat == "food":
		m *= 1.08
	if WorldState.raid_state() == "lost" and (cat == "gear" or cat == "metal"):
		m *= 1.12
	m *= SeasonalEvents.price_mult(id)       # fêtes de saison (V1.5)
	return m


func pressure_mult(id: String) -> float:
	var p := float((_st()["pressure"] as Dictionary).get(id, 0.0))
	return clampf(1.0 - 0.025 * p, 0.7, 1.35)


func jitter(id: String) -> float:
	return 1.0 + 0.04 * sin(float(WorldClock.day) * 0.9 + float(absi(id.hash()) % 628) / 100.0)


func price_mult(id: String) -> float:
	var m := seasonal_mult(id) * event_mult(id) * world_mult(id) * pressure_mult(id) * jitter(id)
	return clampf(m, MIN_MULT, MAX_MULT)


## -1 : moins cher que d'habitude, 0 : normal, +1 : plus cher.
func trend(id: String) -> int:
	var m := price_mult(id)
	if m > 1.07:
		return 1
	if m < 0.93:
		return -1
	return 0


func trend_arrow(id: String) -> String:
	match trend(id):
		1: return " ▲"
		-1: return " ▼"
	return ""


# ------------------------------------------------------------------ pression du joueur

func record_sale(id: String) -> void:
	var pr: Dictionary = _st()["pressure"]
	pr[id] = minf(float(pr.get(id, 0.0)) + 1.0, 14.0)


func record_purchase(id: String) -> void:
	var pr: Dictionary = _st()["pressure"]
	pr[id] = maxf(float(pr.get(id, 0.0)) - 1.0, -10.0)


# ------------------------------------------------------------------ nouvelles

func current_event() -> String:
	return String(_st().get("event", ""))


func has_news() -> bool:
	return current_event() != "" and EVENTS.has(current_event())


func rumor_line() -> String:
	return String(EVENTS[current_event()]["rumor"]) if has_news() else ""


func _on_day_changed(d: int) -> void:
	if not GameState.in_game:
		return
	var st := _st()
	# la pression du joueur retombe (15 % par jour)
	var pr: Dictionary = st["pressure"]
	for k in pr.keys():
		pr[k] = float(pr[k]) * 0.85
		if absf(float(pr[k])) < 0.2:
			pr.erase(k)
	# fin / début d'événement
	var ev := String(st.get("event", ""))
	if ev != "" and d >= int(st.get("event_until", 0)):
		st["event"] = ""
		EventBus.notify.emit("Nouvelles du royaume : les prix reviennent à la normale.", 5.0)
		ev = ""
	if ev == "" and randf() < EVENT_CHANCE:
		var ids := EVENTS.keys()
		var pick: String = ids[randi() % ids.size()]
		st["event"] = pick
		st["event_until"] = d + int(EVENTS[pick]["days"])
		EventBus.notify.emit("Nouvelles du royaume : " + String(EVENTS[pick]["news"]), 7.0)
	_restock()


## Les marchands rachètent / produisent : chaque jour, tout stock sous son niveau de base remonte d'un quart.
func _restock() -> void:
	var all_stock: Dictionary = GameState.flags.get("stock", {})
	for mid in all_stock.keys():
		var base: Dictionary = ItemDB.INITIAL_STOCK.get(String(mid), {})
		if base.is_empty() and String(mid).begins_with("trader_"):
			base = ItemDB.TRADER_STOCK
		var cur: Dictionary = all_stock[mid]
		for id in base.keys():
			var target := int(base[id])
			if (id == "apple" or id == "carrot" or id == "cabbage" or id == "pumpkin") and SeasonManager.season == SeasonManager.Season.WINTER:
				target = maxi(1, target / 2)       # rien ne pousse l'hiver
			var have := int(cur.get(id, 0))
			if have < target:
				cur[id] = mini(target, have + maxi(1, int(ceil(float(target) * 0.25))))
