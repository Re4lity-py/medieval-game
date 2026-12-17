class_name RecipeDB
extends RefCounted
## Recettes de la forge de Gareth. Chaque recette :
##   out / out_count : objet produit ; inputs : {objet: quantité} consommés ;
##   needs_flag (facultatif) : drapeau de GameState.flags à posséder pour débloquer la recette ;
##   locked_hint : texte affiché tant que la recette est verrouillée.

const RECIPES := [
	{"id": "iron_ingot", "out": "iron_ingot", "out_count": 1, "inputs": {"iron_ore": 2, "coal": 1}},
	{"id": "arrow_bundle", "out": "arrow", "out_count": 20, "inputs": {"iron_ingot": 1}},
	{"id": "sword_iron", "out": "sword_iron", "out_count": 1, "inputs": {"iron_ingot": 3}},
	{"id": "mail", "out": "mail", "out_count": 1, "inputs": {"iron_ingot": 6}},
	{"id": "sword_steel", "out": "sword_steel", "out_count": 1, "inputs": {"iron_ingot": 4, "coal": 3},
		"needs_flag": "forge_apprentice", "locked_hint": "Gareth t'apprendra à tremper l'acier (quête « Les premiers lingots »)."},
	{"id": "plate", "out": "plate", "out_count": 1, "inputs": {"iron_ingot": 10, "coal": 6},
		"needs_flag": "gareth_master", "locked_hint": "Gareth ne forge ceci que pour son meilleur client (quête « Le chef-d'œuvre de Gareth »)."},
	# --- V2.1 : armes débloquées par l'arbre de technologie (TechDB)
	{"id": "dagger", "out": "dagger", "out_count": 1, "inputs": {"iron_ingot": 2}, "tech": "tempering"},
	{"id": "sabre", "out": "sabre", "out_count": 1, "inputs": {"iron_ingot": 4, "coal": 2}, "tech": "tempering"},
	{"id": "sword_bastard", "out": "sword_bastard", "out_count": 1, "inputs": {"iron_ingot": 7, "coal": 5}, "tech": "folded_steel"},
	{"id": "sword_damascus", "out": "sword_damascus", "out_count": 1, "inputs": {"iron_ingot": 12, "coal": 10, "relic_shard": 2}, "tech": "damascus"},
	{"id": "axe_war", "out": "axe_war", "out_count": 1, "inputs": {"iron_ingot": 5, "coal": 3}, "tech": "heavy_forge"},
	{"id": "mace", "out": "mace", "out_count": 1, "inputs": {"iron_ingot": 5, "coal": 2}, "tech": "heavy_forge"},
	{"id": "warhammer", "out": "warhammer", "out_count": 1, "inputs": {"iron_ingot": 9, "coal": 7}, "tech": "great_hammer"},
	{"id": "halberd", "out": "halberd", "out_count": 1, "inputs": {"iron_ingot": 11, "coal": 9, "relic_shard": 1}, "tech": "polearms"},
	{"id": "bow_composite", "out": "bow_composite", "out_count": 1, "inputs": {"iron_ingot": 4, "coal": 4}, "tech": "bowyer"},
	{"id": "bow_war", "out": "bow_war", "out_count": 1, "inputs": {"iron_ingot": 8, "coal": 7, "relic_shard": 1}, "tech": "war_bows"},
	{"id": "dawn_seal", "out": "dawn_seal", "out_count": 1,
		"inputs": {"shard_oath": 1, "shard_vigil": 1, "shard_ormeval": 1, "iron_ingot": 2, "coal": 2},
		"needs_flag": "seal_lore", "locked_hint": "Réunis les trois éclats du Sceau (histoire principale : « Le Sceau de l'Aube »)."},
]


## Recettes de cuisine (V1.4) : cuisiner à l'âtre de l'auberge de Tom, chez Lina, etc. (action de dialogue « cook »).
const KITCHEN := [
	{"id": "flour", "station": "kitchen", "out": "flour", "out_count": 1, "inputs": {"wheat": 2}},
	{"id": "bread", "station": "kitchen", "out": "bread", "out_count": 2, "inputs": {"flour": 1}},
	{"id": "vegetable_soup", "station": "kitchen", "out": "vegetable_soup", "out_count": 1, "inputs": {"carrot": 2, "cabbage": 1}},
	{"id": "grilled_trout", "station": "kitchen", "out": "grilled_trout", "out_count": 1, "inputs": {"trout": 1}},
	{"id": "fish_stew", "station": "kitchen", "out": "fish_stew", "out_count": 1, "inputs": {"pike": 1, "carrot": 1}},
	{"id": "omelette", "station": "kitchen", "out": "omelette", "out_count": 1, "inputs": {"egg": 3}},
	{"id": "mushroom_stew", "station": "kitchen", "out": "mushroom_stew", "out_count": 1, "inputs": {"swamp_mushroom": 2, "cabbage": 1}},
	{"id": "apple_tart", "station": "kitchen", "out": "apple_tart", "out_count": 1, "inputs": {"apple": 2, "flour": 1}},
	{"id": "pumpkin_pie", "station": "kitchen", "out": "pumpkin_pie", "out_count": 1, "inputs": {"pumpkin": 1, "flour": 1, "apple": 1}},
]


## Recettes de la forge (compatibilité : sans argument).
static func all() -> Array:
	return RECIPES


static func for_station(station: String) -> Array:
	return KITCHEN if station == "kitchen" else RECIPES


static func is_unlocked(r: Dictionary) -> bool:
	var tech := String(r.get("tech", ""))
	if tech != "" and not TechDB.owned(tech):
		return false
	var f := String(r.get("needs_flag", ""))
	return f == "" or bool(GameState.flags.get(f, false))


static func can_craft(r: Dictionary) -> bool:
	if not is_unlocked(r):
		return false
	for id in r["inputs"].keys():
		if not Inventory.has(String(id), int(r["inputs"][id])):
			return false
	return true


## Consomme les ingrédients et donne le résultat. Retourne faux si impossible.
static func craft(r: Dictionary) -> bool:
	if not can_craft(r):
		return false
	for id in r["inputs"].keys():
		Inventory.remove(String(id), int(r["inputs"][id]))
	var out := String(r["out"])
	var n := int(r["out_count"])
	Inventory.add(out, n)
	EventBus.item_crafted.emit(out, n)
	return true
