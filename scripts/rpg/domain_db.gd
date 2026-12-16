class_name DomainDB
extends RefCounted
## Domaine du joueur (V1.5) : on achète une terre à l'intendant Edmund (château), puis on la développe en payant
## des bâtiments au registre du domaine. Un bâtiment est prêt le lendemain de sa commande.
## État sauvegardé : GameState.flags["domain"] = {"owned": bool, "bld": {id: jour d'achèvement}, "collect": {id: dernier jour}}.

const PRICE := 600

const BUILDINGS := {
	"house": {"name": "Maison", "desc": "Murs et toit : le lit offre un repos réparateur (régénération au réveil).",
		"gold": 400, "items": {"flour": 4, "iron_ingot": 3}},
	"garden": {"name": "Potager", "desc": "6 parcelles privées : +1 récolte par parcelle.", "gold": 150, "items": {}},
	"henhouse": {"name": "Poulailler", "desc": "2 œufs par jour (jusqu'à 8).", "gold": 200, "items": {"wheat": 4}},
	"orchard": {"name": "Verger", "desc": "Pommes : 2 par jour en été, 5 à l'automne (jusqu'à 12).", "gold": 300, "items": {}},
	"kitchen": {"name": "Cuisine", "desc": "Cuisiner chez soi, sans quitter le domaine.", "gold": 250, "items": {"iron_ingot": 2}},
	"forge": {"name": "Forge", "desc": "Forger chez soi (armes, armures, lingots).", "gold": 500, "items": {"iron_ingot": 6, "coal": 6}},
}
const ORDER := ["house", "garden", "henhouse", "orchard", "kitchen", "forge"]
const APPLE_RATE := [0, 2, 5, 0]       # par saison (printemps, été, automne, hiver)


static func state() -> Dictionary:
	if not GameState.flags.has("domain"):
		GameState.flags["domain"] = {}
	return GameState.flags["domain"]


static func owned() -> bool:
	return bool(state().get("owned", false))


static func buy() -> bool:
	if owned() or GameState.worldgen == null or GameState.worldgen.domain_pos == Vector2.INF:
		return false
	if not Inventory.spend_gold(PRICE):
		return false
	GameState.flags["domain"] = {"owned": true, "bld": {}, "collect": {}}
	return true


## "none", "building" (commandé, prêt demain) ou "built".
static func status(id: String) -> String:
	var bld: Dictionary = state().get("bld", {})
	if not bld.has(id):
		return "none"
	return "built" if WorldClock.day >= int(bld[id]) else "building"


static func built(id: String) -> bool:
	return status(id) == "built"


## "" si on peut commander, sinon la raison.
static func why_not(id: String) -> String:
	if not owned():
		return "Vous n'avez pas de terre."
	if status(id) != "none":
		return "Déjà commandé."
	var b: Dictionary = BUILDINGS[id]
	if Inventory.gold < int(b["gold"]):
		return "Il faut %d or." % int(b["gold"])
	for item in b["items"].keys():
		if not Inventory.has(String(item), int(b["items"][item])):
			return "Il manque %s x%d." % [ItemDB.get_item(String(item)).display_name.to_lower(), int(b["items"][item])]
	return ""


static func start_build(id: String) -> bool:
	if why_not(id) != "":
		return false
	var b: Dictionary = BUILDINGS[id]
	Inventory.spend_gold(int(b["gold"]))
	for item in b["items"].keys():
		Inventory.remove(String(item), int(b["items"][item]))
	var bld: Dictionary = state()["bld"]
	bld[id] = WorldClock.day + 1
	state()["collect"][id] = WorldClock.day + 1
	return true


static func cost_text(id: String) -> String:
	var b: Dictionary = BUILDINGS[id]
	var parts: PackedStringArray = ["%d or" % int(b["gold"])]
	for item in b["items"].keys():
		parts.append("%s x%d" % [ItemDB.get_item(String(item)).display_name.to_lower(), int(b["items"][item])])
	return ", ".join(parts)


# ------------------------------------------------------------------ production

static func pending(id: String) -> int:
	if not built(id):
		return 0
	var days: int = maxi(0, WorldClock.day - int(state()["collect"].get(id, WorldClock.day)))
	match id:
		"henhouse":
			return mini(8, days * 2)
		"orchard":
			return mini(12, days * int(APPLE_RATE[SeasonManager.season]))
	return 0


static func collect(id: String) -> int:
	var n := pending(id)
	if n <= 0:
		return 0
	state()["collect"][id] = WorldClock.day
	Inventory.add("egg" if id == "henhouse" else "apple", n)
	return n
