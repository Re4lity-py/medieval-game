class_name QuestDB
extends RefCounted
## Définition des quêtes. Chaque quête = objectifs séquentiels.
## Types d'objectifs :
##   kill    : tuer `count` ennemis dont la faction ou l'id == target
##   collect : posséder `count` exemplaires de l'objet `target`
##   talk    : parler à un PNJ (choix de dialogue "turn_in")
##   goto    : entrer dans le périmètre du lieu `target` (id de site)
##   craft   : forger `count` exemplaires de l'objet `target` à la forge de Gareth (RecipeDB)
## Champs facultatifs d'une quête :
##   requires : quêtes à avoir terminées avant de pouvoir la prendre
##   chapter  : intitulé de chapitre affiché au démarrage (intrigue principale)
##   main     : vrai pour l'HISTOIRE PRINCIPALE « Les Veilleurs de l'Aube » (affichée en premier partout) ;
##              toutes les autres quêtes (dont l'arc du Corbeau) sont des quêtes SECONDAIRES
##   cinematic_start / cinematic_end : id d'une cinématique (CinematicDB) jouée au début / à la fin de la quête
##   Un objectif peut aussi avoir "cinematic" (jouée quand il est validé) et "site" (lieu marqué sur la carte)
##   start_items / rewards{gold, items, take_items, flag, max_hp} / rewards_by_flag{flag: {gold, items}}
## Un objectif peut avoir "take_items" (retirés à la validation de l'étape).
##
## HISTOIRE PRINCIPALE « Les Veilleurs de l'Aube » (voir docs/HISTOIRE.md) :
##   main_1 -> main_2 -> main_3 -> main_4 -> main_5
##
## QUÊTES SECONDAIRES, dont l'arc « Le Corbeau d'Aldermere » :
##   bandits -> letter -> raven_insignias -> raven_whispers -> raven_ledger -> raven_confront -> raven_end

static var _quests: Dictionary = {}

## Objets de quête à ramasser dans le monde (voir QuestPickup). "sites" : ids de sites ou jetons
## ("@stones" = cercles de pierres, "@bandit_camps" = repaires de bandits, "@ledger" = camp du registre).
const PICKUP_DEFS := [
	{"id": "ale", "item": "ale_barrel", "name": "Tonneau de bière", "quest": "ale_barrel", "sites": ["ruins_2"], "model": "barrel"},
	{"id": "grain", "item": "grain_sack", "name": "Sac de grain", "quest": "grain", "sites": ["ruins_3", "@bandit_camps", "@bandit_camps"], "model": "sack"},
	{"id": "ore", "item": "iron_ore", "name": "Minerai de fer", "quest": "iron_ore", "sites": ["ruins_1", "ruins_1", "ruins_2", "ruins_3"], "model": "ore"},
	{"id": "moon", "item": "moonflower", "name": "Fleur de lune", "quest": "moonflower", "sites": ["@stones", "@stones"], "model": "flower", "night": true},
	{"id": "ledger", "item": "bandit_ledger", "name": "Registre du Corbeau", "quest": "raven_ledger", "sites": ["@ledger"], "model": "book"},
	# Éclats du Sceau de l'Aube (histoire principale). "at" : position locale (x, z) dans les ruines antiques.
	{"id": "shard1", "item": "shard_oath", "name": "Éclat du Serment", "quest": "main_2", "sites": ["@ancient2"], "model": "shard", "at": Vector2(0.0, -3.0)},
	{"id": "shard2", "item": "shard_vigil", "name": "Éclat de la Veille", "quest": "main_3", "sites": ["@ancient1"], "model": "shard", "night": true, "at": Vector2(2.4, -1.8)},
]


static func reset() -> void:
	_quests.clear()


static func get_quest(id: String) -> Dictionary:
	if _quests.is_empty():
		_build()
	return _quests.get(id, {})


static func all_ids() -> Array:
	if _quests.is_empty():
		_build()
	return _quests.keys()


# ------------------------------------------------------------------ lieux de l'intrigue (selon le monde généré)

static func site_exists(id: String) -> bool:
	return _site_exists(id)


static func _site_exists(id: String) -> bool:
	var wg = GameState.worldgen
	return wg != null and wg.site_by_id.has(id)


static func site_name(id: String) -> String:
	var wg = GameState.worldgen
	if wg != null and wg.site_by_id.has(id):
		return String(wg.site_by_id[id]["name"])
	return id


## Ids de points d'intérêt commençant par `prefix` (ex. "poi_stones_").
static func pois_of(prefix: String) -> Array:
	var out: Array = []
	var wg = GameState.worldgen
	if wg != null:
		for id in wg.poi_ids:
			if String(id).begins_with(prefix):
				out.append(String(id))
	return out


## Repaire où se cache le registre du Corbeau.
static func ledger_camp() -> String:
	return "poi_bandits_0" if _site_exists("poi_bandits_0") else "ruins_2"


## Repaire du chef des Corbeaux (Aubert, « le Corbeau »).
static func chief_camp() -> String:
	return "poi_bandits_1" if _site_exists("poi_bandits_1") else "ruins_3"


## Lieux de l'histoire principale (idx 0 = Temple d'Ormeval, 1 = Tour du Veilleur, 2 = Chapelle des Lames).
## Repli sur des ruines si la graine du monde n'a pas pu placer le lieu.
static func ancient_site(idx: int) -> String:
	var id := "poi_ancient_%d" % idx
	if _site_exists(id):
		return id
	return ["ruins_3", "ruins_2", "ruins_3"][clampi(idx, 0, 2)]


## Cercle de pierres où commence l'histoire principale.
static func main_stones() -> String:
	if _site_exists("poi_stones_0"):
		return "poi_stones_0"
	var l := pois_of("poi_stones_")
	return String(l[0]) if not l.is_empty() else "ravenhollow"


## Ids des quêtes principales, dans l'ordre de l'histoire.
static func main_ids() -> Array:
	return ["main_1", "main_2", "main_3", "main_4", "main_5"]


static func is_main(id: String) -> bool:
	return bool(get_quest(id).get("main", false))


static func _resolve_sites(tokens: Array) -> Array:
	var out: Array = []
	for t in tokens:
		var s := String(t)
		match s:
			"@stones": out.append_array(pois_of("poi_stones_"))
			"@bandit_camps": out.append_array(pois_of("poi_bandits_"))
			"@ledger": out.append(ledger_camp())
			_: out.append(s)
	return out


## Objets à ramasser présents sur un site : [{pid, item, name, quest, model, night}, ...] (ids stables).
static func pickups_for_site(site_id: String) -> Array:
	var out: Array = []
	for def in PICKUP_DEFS:
		var n := 0
		for sid in _resolve_sites(def["sites"]):
			if sid == site_id:
				out.append({"pid": "%s_%s_%d" % [def["id"], site_id, n], "item": def["item"], "name": def["name"],
					"quest": def["quest"], "model": def["model"], "night": bool(def.get("night", false))})
				n += 1
	return out


## Sites où l'on peut trouver l'objet `item` (marqueurs de carte).
static func pickup_sites(item: String) -> Array:
	for def in PICKUP_DEFS:
		if def["item"] == item:
			return _resolve_sites(def["sites"])
	return []


# ------------------------------------------------------------------ définitions

static func _build() -> void:
	var camp_l := ledger_camp()
	var camp_c := chief_camp()

	# ============================== HISTOIRE PRINCIPALE : LES VEILLEURS DE L'AUBE ==============================
	var stones := main_stones()
	var chapel := ancient_site(2)
	var tower := ancient_site(1)
	var temple := ancient_site(0)
	_quests["main_1"] = {
		"title": "Le matin sans oiseaux", "main": true, "chapter": "Acte I — Le matin sans oiseaux",
		"summary": "Depuis trois nuits, les pierres dressées chantent plus fort que de coutume, et ce matin les oiseaux se sont tus. Aldric, l'ancien d'Aldermere, te demande d'aller écouter ce que disent les pierres.",
		"objectives": [
			{"type": "goto", "target": stones, "text": "Se rendre au cercle de pierres : %s" % site_name(stones), "cinematic": "stones_vision"},
			{"type": "talk", "target": "monk_anselme", "text": "Retrouver frère Anselme, à Stonefield"},
		],
		"turn_in_text": "Les pierres m'ont parlé. Elles m'ont envoyé vers vous.",
		"rewards": {"gold": 100, "items": {"healing_potion": 2}, "max_hp": 10, "flag": "main_1_done"},
		"cinematic_end": "chronique_vaelmor",
	}
	_quests["main_2"] = {
		"title": "L'Éclat du Serment", "main": true, "chapter": "Acte II — Ce que la pierre n'oublie",
		"requires": ["main_1"],
		"summary": "Le Sceau de l'Aube, qui retient le Roi Sans Aube sous Vaelmor, est brisé en trois éclats. Les Cendrés, une secte née du deuil, ont déjà atteint le premier : la Chapelle des Lames oubliées.",
		"objectives": [
			{"type": "goto", "target": chapel, "text": "Gagner la chapelle : %s" % site_name(chapel), "cinematic": "chapelle_cendres"},
			{"type": "kill", "target": "ash", "count": 2, "text": "Abattre les Cendrés qui profanent la chapelle", "site": chapel},
			{"type": "collect", "target": "shard_oath", "count": 1, "text": "Prendre l'Éclat du Serment dans la nef", "site": chapel},
			{"type": "talk", "target": "monk_anselme", "text": "Montrer l'éclat à frère Anselme, à Stonefield"},
		],
		"turn_in_text": "Voici l'Éclat du Serment.",
		"rewards": {"gold": 150, "items": {"healing_potion": 2, "arrow": 20}, "flag": "main_2_done"},
	}
	_quests["main_3"] = {
		"title": "L'Éclat de la Veille", "main": true, "chapter": "Acte III — La veille de la tour",
		"requires": ["main_2"],
		"summary": "La Chronique de Vaelmor, gardée au château par l'intendant Edmund, situe le deuxième éclat dans la Tour du Veilleur. Il ne se montre que dans le noir, « quand la veille est seule ».",
		"objectives": [
			{"type": "goto", "target": tower, "text": "Gagner la tour : %s" % site_name(tower), "cinematic": "tour_veille"},
			{"type": "kill", "target": "ash", "count": 3, "text": "Chasser les Cendrés de la tour", "site": tower},
			{"type": "collect", "target": "shard_vigil", "count": 1, "text": "Au cœur de la tour : l'Éclat de la Veille (visible la nuit seulement)", "site": tower},
			{"type": "talk", "target": "steward_edmund", "text": "Apporter l'éclat à Edmund, au château"},
		],
		"turn_in_text": "J'ai l'Éclat de la Veille.",
		"rewards": {"gold": 200, "items": {"mail": 1, "healing_potion": 2}, "flag": "main_3_done"},
	}
	_quests["main_4"] = {
		"title": "Le Sceau de l'Aube", "main": true, "chapter": "Acte IV — Cendres et fer",
		"requires": ["main_3"],
		"summary": "Le dernier éclat est entre les mains de Vorgane, la Voix des Cendres, dans le temple où le roi a signé son pacte. Une fois les trois éclats réunis, la forge de Gareth pourra reforger le Sceau.",
		"objectives": [
			{"type": "goto", "target": temple, "text": "Gagner le temple : %s" % site_name(temple), "cinematic": "temple_vorgane"},
			{"type": "kill", "target": "ash_priest", "count": 1, "text": "Vaincre Vorgane, la Voix des Cendres", "site": temple},
			{"type": "collect", "target": "shard_ormeval", "count": 1, "text": "Ramasser l'Éclat de l'Aube", "site": temple},
			{"type": "craft", "target": "dawn_seal", "count": 1, "text": "Reforger le Sceau à la forge de Gareth (2 lingots de fer, 2 charbons)", "cinematic": "sceau_forge", "site": "castle"},
			{"type": "talk", "target": "monk_anselme", "text": "Porter le Sceau à frère Anselme, à Stonefield"},
		],
		"turn_in_text": "Le Sceau de l'Aube est reforgé.",
		"rewards": {"gold": 250, "items": {"healing_potion": 3, "sword_knight": 1}, "flag": "pale_king_risen"},
		"cinematic_end": "roi_eveil",
	}
	_quests["main_5"] = {
		"title": "L'Aube sur Vaelmor", "main": true, "chapter": "Acte V — Le Roi Sans Aube",
		"requires": ["main_4"],
		"summary": "Le Roi Sans Aube s'est éveillé. Pour le sceller de nouveau, il faut le vaincre dans sa capitale en ruine, puis presser le Sceau sur sa poitrine. Les Veilleurs ne savaient rien faire d'autre.",
		"objectives": [
			{"type": "goto", "target": "ruins_1", "text": "Gagner les ruines de Vaelmor, à l'ouest", "cinematic": "vaelmor_arrivee"},
			{"type": "kill", "target": "pale_king", "count": 1, "text": "Affronter Aldémar, le Roi Sans Aube", "site": "ruins_1", "cinematic": "roi_chute"},
			{"type": "talk", "target": "elder_aldric", "text": "Retourner à Aldermere, auprès d'Aldric"},
		],
		"turn_in_text": "Le Roi Sans Aube est scellé. L'aube est revenue.",
		"rewards": {"gold": 600, "items": {"plate": 1, "healing_potion": 5}, "take_items": {"dawn_seal": 1}, "max_hp": 30, "flag": "main_5_done"},
		"cinematic_end": "epilogue",
	}

	# ============================== QUÊTES SECONDAIRES : LE CORBEAU D'ALDERMERE ==============================
	_quests["bandits"] = {
		"title": "Les bandits des ruines", "chapter": "Le Corbeau d'Aldermere — Prologue",
		"summary": "Aldric, l'ancien d'Aldermere, veut que les routes soient sûres. Des bandits se cachent dans les ruines à l'ouest.",
		"objectives": [
			{"type": "kill", "target": "bandit", "count": 4, "text": "Éliminer les bandits des ruines"},
			{"type": "talk", "target": "elder_aldric", "text": "Retourner voir Aldric à Aldermere"},
		],
		"turn_in_text": "Les bandits ne menaceront plus personne.",
		"rewards": {"gold": 120, "items": {"healing_potion": 2}, "flag": "bandits_done"},
	}
	_quests["letter"] = {
		"title": "Une lettre pour le château", "requires": ["bandits"],
		"summary": "Aldric te confie une lettre scellée pour l'intendant du château, à l'est de la rivière.",
		"start_items": {"sealed_letter": 1},
		"objectives": [
			{"type": "talk", "target": "steward_edmund", "text": "Remettre la lettre à l'intendant Edmund"},
		],
		"turn_in_text": "J'ai une lettre d'Aldric pour vous.",
		"rewards": {"gold": 80, "items": {"sword_iron": 1}, "take_items": {"sealed_letter": 1}},
	}
	_quests["raven_insignias"] = {
		"title": "Les insignes du Corbeau", "chapter": "Le Corbeau d'Aldermere — I — Un oiseau noir",
		"requires": ["letter"],
		"summary": "La lettre d'Aldric parlait de brigands marqués d'un corbeau noir. L'intendant Edmund veut des preuves : trois insignes pris sur des bandits.",
		"objectives": [
			{"type": "collect", "target": "bandit_insignia", "count": 3, "text": "Rapporter trois insignes de bandits"},
			{"type": "talk", "target": "steward_edmund", "text": "Remettre les insignes à Edmund, au château"},
		],
		"rewards": {"gold": 100, "items": {"healing_potion": 2}, "take_items": {"bandit_insignia": 3}, "flag": "raven_known"},
	}
	_quests["raven_whispers"] = {
		"title": "Murmures à Ravenhollow", "chapter": "Le Corbeau d'Aldermere — II — Ce que disent les bois",
		"requires": ["raven_insignias"],
		"summary": "Edmund soupçonne que les Corbeaux ont des complices. Wulf, le chasseur de Ravenhollow, surveille les bois du nord-ouest.",
		"objectives": [
			{"type": "goto", "target": "ravenhollow", "text": "Se rendre à Ravenhollow, au nord-ouest"},
			{"type": "talk", "target": "hunter_wulf", "text": "Interroger Wulf le chasseur"},
		],
		"rewards": {"gold": 60},
	}
	_quests["raven_ledger"] = {
		"title": "Le registre du Corbeau", "chapter": "Le Corbeau d'Aldermere — III — Les comptes du Corbeau",
		"requires": ["raven_whispers"],
		"summary": "Wulf a vu des cavaliers aux couleurs du château rencontrer les Corbeaux. Leurs comptes sont gardés dans un repaire des bois.",
		"objectives": [
			{"type": "goto", "target": camp_l, "text": "Repérer le repaire : %s" % site_name(camp_l)},
			{"type": "kill", "target": "bandit", "count": 3, "text": "Éliminer les gardes du repaire"},
			{"type": "collect", "target": "bandit_ledger", "count": 1, "text": "Fouiller le repaire : trouver le registre"},
			{"type": "talk", "target": "steward_edmund", "text": "Apporter le registre à Edmund, au château"},
		],
		"rewards": {"gold": 150, "items": {"bow_hunter": 1, "arrow": 30}, "flag": "raven_ledger_found"},
	}
	_quests["raven_confront"] = {
		"title": "Trahison au château", "chapter": "Le Corbeau d'Aldermere — IV — Le sceau du seigneur",
		"requires": ["raven_ledger"],
		"summary": "Le registre porte une initiale, « R. », et l'empreinte d'un sceau que seul le château utilise. Edmund n'ose pas accuser son seigneur : à toi de lui parler.",
		"objectives": [
			{"type": "talk", "target": "lord_roderick", "text": "Montrer le registre au seigneur Roderick"},
		],
		"rewards": {"gold": 80},
	}
	_quests["raven_end"] = {
		"title": "La chute du Corbeau", "chapter": "Le Corbeau d'Aldermere — V — Le dernier vol",
		"requires": ["raven_confront"],
		"summary": "Le Corbeau est Aubert, le frère cadet de Roderick. Il se terre dans son repaire, entouré de ses hommes.",
		"objectives": [
			{"type": "goto", "target": camp_c, "text": "Gagner le repaire d'Aubert : %s" % site_name(camp_c)},
			{"type": "kill", "target": "raven_chief", "count": 1, "text": "Abattre Aubert, dit le Corbeau"},
			{"type": "collect", "target": "raven_mask", "count": 1, "text": "Prendre le masque du Corbeau"},
			{"type": "talk", "target": "lord_roderick", "text": "Rapporter le masque à Roderick"},
		],
		"rewards": {"flag": "raven_done", "take_items": {"raven_mask": 1}},
		"rewards_by_flag": {
			"raven_secret": {"gold": 300, "items": {"lord_signet": 1}},
			"raven_truth": {"gold": 180, "items": {"sword_knight": 1}},
		},
	}

	# ============================== QUÊTES ANNEXES ==============================
	_quests["herbs"] = {
		"title": "Herbes pour la guérisseuse",
		"summary": "Mara, la guérisseuse de Brookham, manque d'herbes médicinales. Elles poussent près du village.",
		"objectives": [
			{"type": "collect", "target": "herb_bundle", "count": 3, "text": "Cueillir des herbes médicinales autour de Brookham"},
			{"type": "talk", "target": "healer_mara", "text": "Rapporter les herbes à Mara"},
		],
		"turn_in_text": "J'ai les herbes que vous cherchiez.",
		"rewards": {"gold": 60, "items": {"mail": 1}, "take_items": {"herb_bundle": 3}},
	}
	_quests["ale_barrel"] = {
		"title": "Le tonneau de Tom",
		"summary": "Des brigands ont pillé un chariot de la brasserie de Tom, l'aubergiste d'Aldermere. Son meilleur tonneau a fini dans les ruines de l'est.",
		"objectives": [
			{"type": "collect", "target": "ale_barrel", "count": 1, "text": "Retrouver le tonneau dans les ruines de l'est"},
			{"type": "talk", "target": "innkeeper_tom", "text": "Rapporter le tonneau à Tom"},
		],
		"rewards": {"gold": 60, "items": {"cheese": 3}, "take_items": {"ale_barrel": 1}, "flag": "tom_friend"},
	}
	_quests["trout_feast"] = {
		"title": "La truite du banquet",
		"summary": "Tom prépare un banquet pour la foire et il lui manque du poisson frais. Les truites mordent surtout à l'aube, près des coins de pêche le long de la rivière. (Une canne s'achète chez Tom.)",
		"objectives": [
			{"type": "collect", "target": "trout", "count": 3, "text": "Pêcher trois truites dans la rivière"},
			{"type": "talk", "target": "innkeeper_tom", "text": "Rapporter les truites à Tom"},
		],
		"rewards": {"gold": 70, "items": {"cheese": 2, "healing_potion": 1}, "take_items": {"trout": 3}},
	}
	_quests["parcel"] = {
		"title": "Un colis pour Lina",
		"summary": "Brenna, la marchande d'Aldermere, doit faire parvenir un colis à Lina, la fermière de Stonefield, au sud-ouest.",
		"start_items": {"parcel": 1},
		"objectives": [
			{"type": "talk", "target": "merchant_lina", "text": "Livrer le colis à Lina, à Stonefield", "take_items": {"parcel": 1}},
			{"type": "talk", "target": "merchant_brenna", "text": "Dire à Brenna que le colis est livré"},
		],
		"rewards": {"gold": 70, "items": {"arrow": 20}},
	}
	_quests["grain"] = {
		"title": "Le pain de l'hiver",
		"summary": "Lina, de Stonefield, s'est fait voler trois sacs de blé par des bandits. Ils les cachent dans leurs repaires et leurs ruines.",
		"objectives": [
			{"type": "collect", "target": "grain_sack", "count": 3, "text": "Récupérer les sacs de grain volés (repaires de bandits)"},
			{"type": "talk", "target": "merchant_lina", "text": "Rapporter le grain à Lina"},
		],
		"rewards": {"gold": 90, "items": {"healing_potion": 2}, "take_items": {"grain_sack": 3}, "flag": "lina_friend"},
	}
	_quests["iron_ore"] = {
		"title": "Minerai pour la forge",
		"summary": "Gareth, le forgeron du château, n'a plus de fer. Les murs des vieilles ruines en sont pleins, mais les bandits y rôdent. (Les ruines et les repaires cachent aussi des veines à piocher.)",
		"objectives": [
			{"type": "collect", "target": "iron_ore", "count": 4, "text": "Ramasser du minerai de fer dans les ruines"},
			{"type": "talk", "target": "smith_gareth", "text": "Apporter le minerai à Gareth"},
		],
		"rewards": {"gold": 200, "items": {"pickaxe": 1}, "take_items": {"iron_ore": 4}, "flag": "gareth_discount"},
	}
	_quests["moonflower"] = {
		"title": "Fleurs de lune",
		"requires": ["herbs"],
		"summary": "La petite Isabeau, de Brookham, a une fièvre étrange. Seule la fleur de lune, qui ne s'ouvre qu'à la nuit près des cercles de pierres, peut l'apaiser.",
		"objectives": [
			{"type": "collect", "target": "moonflower", "count": 2, "text": "Cueillir deux fleurs de lune la nuit, près des cercles de pierres"},
			{"type": "talk", "target": "healer_mara", "text": "Rapporter les fleurs à Mara, à Brookham"},
		],
		"rewards": {"gold": 100, "items": {"healing_potion": 4}, "take_items": {"moonflower": 2}, "max_hp": 10, "flag": "isabeau_saved"},
	}
	_quests["forge_basics"] = {
		"title": "Les premiers lingots",
		"requires": ["iron_ore"],
		"summary": "Gareth veut t'apprendre le métier : extraire du minerai avec ta pioche (veines dans les ruines, les repaires et les lieux isolés), récolter du charbon, puis fondre des lingots à sa forge.",
		"objectives": [
			{"type": "collect", "target": "iron_ore", "count": 4, "text": "Piocher 4 minerais de fer dans les veines"},
			{"type": "collect", "target": "coal", "count": 2, "text": "Récolter 2 charbons (veines noires, ou chez Gareth)"},
			{"type": "craft", "target": "iron_ingot", "count": 2, "text": "Fondre 2 lingots de fer à la forge de Gareth"},
			{"type": "talk", "target": "smith_gareth", "text": "Montrer tes lingots à Gareth"},
		],
		"rewards": {"gold": 120, "items": {"sword_iron": 1}, "flag": "forge_apprentice"},
	}
	_quests["forge_masterwork"] = {
		"title": "Le chef-d'œuvre de Gareth",
		"requires": ["forge_basics"],
		"summary": "Gareth rêve de forger une dernière lame digne des chevaliers. Il lui faut cinq lingots de fer, que tu fondras toi-même.",
		"objectives": [
			{"type": "collect", "target": "iron_ingot", "count": 5, "text": "Rapporter 5 lingots de fer (à fondre à la forge)"},
			{"type": "talk", "target": "smith_gareth", "text": "Remettre les lingots à Gareth"},
		],
		"rewards": {"gold": 250, "items": {"sword_gareth": 1}, "take_items": {"iron_ingot": 5}, "flag": "gareth_master"},
	}
	_quests["mine_reopen"] = {
		"title": "Rouvrir la mine de Hautepierre",
		"needs_site": "poi_mine_0",
		"summary": "Un éboulement a fermé la galerie principale de la mine de Hautepierre. Brann, le contremaître, a besoin de minerai pour payer les étais et rouvrir. En échange : du fer pour la forge du royaume.",
		"objectives": [
			{"type": "collect", "target": "iron_ore", "count": 6, "text": "Piocher 6 minerais de fer (veines à l'entrée de la mine)"},
			{"type": "talk", "target": "miner_brann", "text": "Remettre le minerai à Brann"},
		],
		"rewards": {"gold": 150, "take_items": {"iron_ore": 6}, "flag": "mine_reopened"},
	}
	_quests["mill_repair"] = {
		"title": "Les ailes du moulin",
		"needs_site": "poi_mill_0",
		"requires": ["iron_ore"],
		"summary": "Les engrenages du moulin de Perrin sont brisés : plus de farine, donc plus de pain. Il faut trois lingots de fer pour les refaire. La forge de Gareth sait en fondre.",
		"objectives": [
			{"type": "collect", "target": "iron_ingot", "count": 3, "text": "Rapporter 3 lingots de fer (forge de Gareth)"},
			{"type": "talk", "target": "miller_perrin", "text": "Remettre les lingots à Perrin"},
		],
		"rewards": {"gold": 120, "take_items": {"iron_ingot": 3}, "flag": "mill_fixed"},
	}
	_quests["relics"] = {
		"title": "La mémoire des tombés",
		"needs_site": "poi_battlefield_0",
		"summary": "Le sergent Hilaire veille seul sur le champ où sa compagnie est tombée. Il voudrait donner une sépulture aux insignes des soldats, restés dans l'herbe depuis la bataille.",
		"objectives": [
			{"type": "collect", "target": "soldier_badge", "count": 5, "text": "Retrouver 5 insignes de soldats sur le champ de bataille"},
			{"type": "talk", "target": "veteran_hilaire", "text": "Rapporter les insignes au sergent Hilaire"},
		],
		"rewards": {"gold": 160, "max_hp": 10, "take_items": {"soldier_badge": 5}, "flag": "relics_buried"},
	}
	var treasure_objs: Array = []
	for tid in pois_of("poi_treasure_"):
		treasure_objs.append({"type": "goto", "target": tid, "text": "Trouver la cachette : %s" % site_name(tid)})
	if treasure_objs.is_empty():
		treasure_objs.append({"type": "goto", "target": "ruins_1", "text": "Fouiller les ruines de l'ouest"})
	treasure_objs.append({"type": "talk", "target": "hunter_wulf", "text": "Raconter à Wulf ce que tu as trouvé"})
	_quests["treasure_map"] = {
		"title": "Les cachettes du contrebandier",
		"summary": "Wulf a noté sur ses cartes les cachettes d'un vieux contrebandier. Il est trop vieux pour les visiter : il t'en laisse la primeur.",
		"objectives": treasure_objs,
		"rewards": {"gold": 200, "flag": "treasure_hunter"},
	}
	var shrine_objs: Array = []
	for sid in pois_of("poi_shrine_"):
		shrine_objs.append({"type": "goto", "target": sid, "text": "Se recueillir au sanctuaire : %s" % site_name(sid)})
	if shrine_objs.is_empty():
		shrine_objs.append({"type": "goto", "target": "stonefield", "text": "Marcher jusqu'à Stonefield"})
	shrine_objs.append({"type": "talk", "target": "monk_anselme", "text": "Retourner voir frère Anselme, à Stonefield"})
	_quests["pilgrimage"] = {
		"title": "Le pèlerinage",
		"summary": "Frère Anselme, de Stonefield, veut que les sanctuaires oubliés du pays reçoivent à nouveau la visite d'un pèlerin.",
		"objectives": shrine_objs,
		"rewards": {"gold": 120, "max_hp": 20, "flag": "pilgrim"},
	}
