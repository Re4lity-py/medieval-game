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
	{"id": "dawn_seal", "out": "dawn_seal", "out_count": 1,
		"inputs": {"shard_oath": 1, "shard_vigil": 1, "shard_ormeval": 1, "iron_ingot": 2, "coal": 2},
		"needs_flag": "seal_lore", "locked_hint": "Réunis les trois éclats du Sceau (histoire principale : « Le Sceau de l'Aube »)."},
]


static func all() -> Array:
	return RECIPES


static func is_unlocked(r: Dictionary) -> bool:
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
