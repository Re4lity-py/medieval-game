class_name TechDB
extends RefCounted
## V2.1 : arbre de technologie du forgeron. Chaque technologie coûte de l'or et des matériaux, peut exiger une
## technologie précédente et une réputation auprès de la Guilde, et débloque des recettes d'armes (RecipeDB, clé « tech »).

const BRANCHES := ["Lames", "Armes lourdes", "Arcs"]
const TECHS := {
	"tempering": {"name": "Trempe fine", "branch": 0, "req": "", "gold": 80, "inputs": {"iron_ingot": 2}, "guild": 0, "unlocks": ["dagger", "sabre"]},
	"folded_steel": {"name": "Acier plié", "branch": 0, "req": "tempering", "gold": 250, "inputs": {"iron_ingot": 5, "coal": 4}, "guild": 10, "unlocks": ["sword_bastard"]},
	"damascus": {"name": "Acier de Damas", "branch": 0, "req": "folded_steel", "gold": 600, "inputs": {"iron_ingot": 10, "coal": 8, "relic_shard": 1}, "guild": 30, "unlocks": ["sword_damascus"]},
	"heavy_forge": {"name": "Forge lourde", "branch": 1, "req": "", "gold": 120, "inputs": {"iron_ingot": 3, "coal": 2}, "guild": 0, "unlocks": ["axe_war", "mace"]},
	"great_hammer": {"name": "Grand martelage", "branch": 1, "req": "heavy_forge", "gold": 320, "inputs": {"iron_ingot": 6, "coal": 5}, "guild": 15, "unlocks": ["warhammer"]},
	"polearms": {"name": "Armes d'hast", "branch": 1, "req": "great_hammer", "gold": 550, "inputs": {"iron_ingot": 9, "coal": 7, "relic_shard": 1}, "guild": 30, "unlocks": ["halberd"]},
	"bowyer": {"name": "Cintrage à chaud", "branch": 2, "req": "", "gold": 150, "inputs": {"iron_ingot": 2, "coal": 3}, "guild": 0, "unlocks": ["bow_composite"]},
	"war_bows": {"name": "Arcs de guerre", "branch": 2, "req": "bowyer", "gold": 450, "inputs": {"iron_ingot": 6, "coal": 6, "relic_shard": 1}, "guild": 20, "unlocks": ["bow_war"]},
}


static func owned(id: String) -> bool:
	return bool(Rpg.data()["tech"].get(id, false))


static func gold_cost(id: String) -> int:
	return int(round(int(TECHS[id]["gold"]) * Rpg.tech_gold_mult()))


## "" si la technologie peut être étudiée maintenant, sinon la première raison qui bloque.
static func why_not(id: String) -> String:
	var t: Dictionary = TECHS[id]
	if owned(id):
		return "Déjà maîtrisée."
	var req := String(t["req"])
	if req != "" and not owned(req):
		return "Il faut d'abord maîtriser « %s »." % TECHS[req]["name"]
	if Rpg.rep("smiths") < int(t["guild"]):
		return "Réputation auprès de la Guilde : %d / %d (forge des armes et armures pour la gagner)." % [Rpg.rep("smiths"), int(t["guild"])]
	if Inventory.gold < gold_cost(id):
		return "Il manque de l'or."
	for item in t["inputs"].keys():
		if not Inventory.has(String(item), int(t["inputs"][item])):
			return "Il manque des matériaux."
	return ""


static func research(id: String) -> bool:
	if why_not(id) != "":
		return false
	var t: Dictionary = TECHS[id]
	Inventory.spend_gold(gold_cost(id))
	for item in t["inputs"].keys():
		Inventory.remove(String(item), int(t["inputs"][item]))
	Rpg.data()["tech"][id] = true
	Rpg.add_xp(60)
	Rpg.add_rep("smiths", 8)
	Rpg.log_decision("tech_" + id, "Technologie : " + String(t["name"]), "Vous avez maîtrisé « %s » à la forge de Gareth." % t["name"])
	EventBus.inventory_changed.emit()
	return true
