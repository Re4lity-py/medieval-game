class_name HorseUpgrades
extends RefCounted
## Améliorations du cheval : niveaux sauvegardés dans GameState.flags["horse_up"] ({id: niveau}).
## Chaque niveau coûte de l'or ET des objets (lingots de fer, pommes, éclats de relique des ruines / donjons).
## Les effets sont lus par Horse (vitesse, endurance, saut) ; l'interface est HorsePanel (touche K).

const DEFS := {
	"speed": {
		"name": "Fers renforcés", "desc": "+6 % de vitesse par niveau",
		"max": 5, "gold": 100, "item": "iron_ingot", "item_per_level": 1,
	},
	"stamina": {
		"name": "Ration de l'écuyer", "desc": "Galop plus long : endurance qui s'use 12 % moins vite et revient plus vite",
		"max": 5, "gold": 70, "item": "apple", "item_per_level": 4,
	},
	"jump": {
		"name": "Sabots dressés", "desc": "+8 % de hauteur de saut par niveau",
		"max": 3, "gold": 150, "item": "relic_shard", "item_per_level": 1,
	},
}
const ORDER := ["speed", "stamina", "jump"]


static func _levels() -> Dictionary:
	var d: Variant = GameState.flags.get("horse_up", null)
	if d is Dictionary:
		return d
	var fresh := {}
	GameState.flags["horse_up"] = fresh
	return fresh


static func level(id: String) -> int:
	return clampi(int(_levels().get(id, 0)), 0, int(DEFS[id]["max"]))


static func max_level(id: String) -> int:
	return int(DEFS[id]["max"])


static func is_maxed(id: String) -> bool:
	return level(id) >= max_level(id)


## Coût du PROCHAIN niveau : {"gold": int, "item": String, "count": int}.
static func cost(id: String) -> Dictionary:
	var def: Dictionary = DEFS[id]
	var next := level(id) + 1
	return {
		"gold": int(def["gold"]) * next,
		"item": String(def["item"]),
		"count": int(def["item_per_level"]) * next,
	}


## "" si l'achat est possible, sinon la raison.
static func why_not(id: String) -> String:
	if is_maxed(id):
		return "Niveau maximum."
	var c := cost(id)
	if Inventory.gold < int(c["gold"]):
		return "Pas assez d'or."
	if Inventory.count(String(c["item"])) < int(c["count"]):
		return "Il manque des %s." % ItemDB.get_item(String(c["item"])).display_name.to_lower()
	return ""


## Achète le prochain niveau. Retourne "" en cas de succès, sinon le message d'erreur.
static func buy(id: String) -> String:
	var err := why_not(id)
	if err != "":
		return err
	var c := cost(id)
	if not Inventory.spend_gold(int(c["gold"])):
		return "Pas assez d'or."
	Inventory.remove(String(c["item"]), int(c["count"]))
	_levels()[id] = level(id) + 1
	return ""


# ------------------------------------------------------------------ effets

static func speed_mult() -> float:
	return 1.0 + 0.06 * float(level("speed"))


## Multiplicateur de la consommation d'endurance au galop (< 1 = s'use moins vite).
static func drain_mult() -> float:
	return 1.0 / (1.0 + 0.12 * float(level("stamina")))


static func regen_mult() -> float:
	return 1.0 + 0.1 * float(level("stamina"))


static func jump_mult() -> float:
	return 1.0 + 0.08 * float(level("jump"))
