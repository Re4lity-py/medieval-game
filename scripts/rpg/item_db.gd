class_name ItemDB
extends RefCounted
## Base de données des objets + économie simple (prix d'achat/vente, stocks des marchands).

static var _items: Dictionary = {}

# Stock initial des marchands : merchant_id -> {item_id: quantité}
const TRADER_STOCK := {"bread": 8, "apple": 10, "cheese": 6, "healing_potion": 5, "arrow": 60, "tunic": 1, "bow_hunter": 1}
const INITIAL_STOCK := {
	"merchant_brenna": {"seed_wheat": 6, "seed_carrot": 6, "flour": 5, "bread": 12, "apple": 12, "cheese": 6, "healing_potion": 4, "arrow": 80,
		"sword_iron": 1, "bow_hunter": 1, "tunic": 2},
	"miner_brann": {"pickaxe": 4, "coal": 25, "iron_ore": 12, "healing_potion": 2},
	"miller_perrin": {"bread": 15, "cheese": 6, "flour": 12, "seed_wheat": 8},
	"relay_keeper": {"bread": 8, "cheese": 8, "healing_potion": 4, "arrow": 40, "tunic": 1},
	"caravan_merchant": {"healing_potion": 8, "bow_long": 1, "mail": 2, "plate": 1, "sword_knight": 1, "arrow": 80, "pickaxe": 2},
	"fair_vendor": {"bread": 12, "cheese": 10, "healing_potion": 5, "tunic": 3},
	"merchant_otto": {"seed_carrot": 6, "seed_cabbage": 6, "bread": 10, "cheese": 8, "healing_potion": 6, "arrow": 50, "tunic": 2, "mail": 1, "pickaxe": 2},
	"merchant_lina": {"apple": 30, "bread": 20, "cheese": 10, "arrow": 40, "fishing_rod": 2,
		"seed_wheat": 12, "seed_carrot": 12, "seed_cabbage": 10, "seed_pumpkin": 8, "flour": 6, "carrot": 6, "cabbage": 4},
	"smith_gareth": {"sword_iron": 3, "sword_knight": 1, "bow_long": 1, "mail": 2, "plate": 1, "arrow": 120, "pickaxe": 6, "coal": 20, "iron_ingot": 2},
	"innkeeper_tom": {"bread": 15, "cheese": 8, "apple": 10, "fishing_rod": 3},
	"merchant_maelis": {"trout": 8, "mackerel": 14, "sea_bass": 8, "smoked_fish": 12, "sea_salt": 25, "fishing_rod": 4, "bread": 10, "healing_potion": 4},
	"hunter_wulf": {"bow_hunter": 2, "bow_long": 1, "arrow": 200, "apple": 8, "fishing_rod": 2},
}

# Modificateur de prix par lieu (économie simple : le château est plus cher, les hameaux moins)
const SITE_PRICE_MOD := {
	"aldermere": 1.0, "brookham": 0.95, "stonefield": 0.9, "ravenhollow": 0.9, "castle": 1.25, "port_sel": 1.05,
}


static func get_item(id: String) -> ItemData:
	if _items.is_empty():
		_build()
	return _items.get(id, null)


static func all_ids() -> Array:
	if _items.is_empty():
		_build()
	return _items.keys()


static func buy_price(id: String, site_id: String = "aldermere") -> int:
	var it := get_item(id)
	if it == null:
		return 0
	var mod: float = SITE_PRICE_MOD.get(site_id, 1.0)
	if site_id == "castle" and bool(GameState.flags.get("gareth_discount", false)):
		mod *= 0.8          # récompense de la quête « Minerai pour la forge »
	mod *= Rpg.price_mult(site_id)
	return maxi(1, int(round(it.value * 1.3 * mod * Economy.price_mult(id))))


static func sell_price(id: String) -> int:
	var it := get_item(id)
	if it == null or it.type == ItemData.Type.QUEST:
		return 0
	return maxi(1, int(round(it.value * 0.5 * Economy.price_mult(id))))


## --- Stocks des marchands (persistés dans GameState.flags["stock"]) ---
static func get_stock(merchant_id: String) -> Dictionary:
	var all_stock: Dictionary = GameState.flags.get("stock", {})
	if not all_stock.has(merchant_id):
		var base: Dictionary = INITIAL_STOCK.get(merchant_id, {})
		if base.is_empty() and merchant_id.begins_with("trader_"):
			base = TRADER_STOCK        # colporteurs des camps : marchandises de voyage
		all_stock[merchant_id] = base.duplicate()
		GameState.flags["stock"] = all_stock
	# Migration : les sauvegardes d'avant la pêche reçoivent leurs cannes une seule fois.
	var rods: int = int(INITIAL_STOCK.get(merchant_id, {}).get("fishing_rod", 0))
	var mig := "stock_rod_" + merchant_id
	if rods > 0 and not bool(GameState.flags.get(mig, false)):
		GameState.flags[mig] = true
		if not all_stock[merchant_id].has("fishing_rod"):
			all_stock[merchant_id]["fishing_rod"] = rods
	return all_stock[merchant_id]


static func _def(id: String, display_name: String, desc: String, type: int, value: int, extra: Dictionary = {}) -> void:
	var it := ItemData.new()
	it.id = id
	it.display_name = display_name
	it.description = desc
	it.type = type
	it.value = value
	it.damage = extra.get("damage", 0.0)
	it.heal = extra.get("heal", 0.0)
	it.defense = extra.get("defense", 0.0)
	it.buff = extra.get("buff", "")
	it.buff_time = extra.get("buff_time", 0.0)
	it.cooldown = extra.get("cooldown", 0.55)
	it.reach = extra.get("reach", 1.5)
	it.knockback = extra.get("knockback", 9.0)
	it.model = extra.get("model", "")
	it.icon_color = extra.get("color", Color(0.7, 0.7, 0.7))
	_items[id] = it


static func _build() -> void:
	var W := ItemData.Type.WEAPON
	var B := ItemData.Type.BOW
	var A := ItemData.Type.ARMOR
	var C := ItemData.Type.CONSUMABLE
	var M := ItemData.Type.AMMO
	var Q := ItemData.Type.QUEST
	var X := ItemData.Type.MISC
	_def("sword_rusty", "Épée rouillée", "Une vieille lame ébréchée. Mieux que rien.", W, 15, {"damage": 12.0, "color": Color(0.55, 0.45, 0.4)})
	_def("sword_iron", "Épée de fer", "Une épée solide forgée par un artisan local.", W, 90, {"damage": 20.0, "color": Color(0.75, 0.78, 0.82)})
	_def("sword_knight", "Épée de chevalier", "Lame équilibrée, digne de la garde du château.", W, 300, {"damage": 30.0, "color": Color(0.9, 0.92, 1.0)})
	_def("bow_hunter", "Arc de chasseur", "Arc court en frêne, léger et précis.", B, 80, {"damage": 25.0, "color": Color(0.5, 0.35, 0.2)})
	_def("bow_long", "Arc long", "Grande portée et grande puissance.", B, 250, {"damage": 38.0, "color": Color(0.6, 0.45, 0.25)})
	_def("arrow", "Flèche", "Munition pour arc.", M, 1, {"color": Color(0.8, 0.7, 0.5)})
	_def("tunic", "Tunique matelassée", "Protection légère contre les coups.", A, 20, {"defense": 2.0, "color": Color(0.5, 0.4, 0.3)})
	_def("mail", "Cotte de mailles", "Anneaux d'acier entrelacés.", A, 220, {"defense": 6.0, "color": Color(0.6, 0.62, 0.68)})
	_def("plate", "Armure de plates", "Armure complète de chevalier.", A, 600, {"defense": 10.0, "color": Color(0.8, 0.82, 0.9)})
	_def("bread", "Pain", "Rend 15 points de vie.", C, 3, {"heal": 15.0, "color": Color(0.8, 0.6, 0.3)})
	_def("apple", "Pomme", "Rend 8 points de vie.", C, 2, {"heal": 8.0, "color": Color(0.8, 0.2, 0.2)})
	_def("cheese", "Fromage", "Rend 20 points de vie.", C, 6, {"heal": 20.0, "color": Color(0.95, 0.85, 0.4)})
	_def("healing_potion", "Potion de soin", "Rend 60 points de vie.", C, 40, {"heal": 60.0, "color": Color(0.9, 0.2, 0.4)})
	_def("herb_bundle", "Botte d'herbes médicinales", "Cueillies pour la guérisseuse.", Q, 0, {"color": Color(0.3, 0.7, 0.3)})
	_def("sealed_letter", "Lettre scellée", "Destinée à l'intendant du château.", Q, 0, {"color": Color(0.9, 0.85, 0.7)})
	_def("bandit_insignia", "Insigne de bandit", "Un trophée sinistre.", X, 5, {"color": Color(0.4, 0.1, 0.1)})
	_def("bandit_ledger", "Registre du Corbeau", "Des colonnes de chiffres, des noms de villages... et une initiale en marge : « R. ».", Q, 0, {"color": Color(0.35, 0.12, 0.12)})
	_def("raven_mask", "Masque du Corbeau", "Un masque d'oiseau noir, taillé dans le cuir. Il sent la fumée et le sang.", Q, 0, {"color": Color(0.1, 0.1, 0.12)})
	_def("parcel", "Colis de Brenna", "Un paquet ficelé, lourd comme des pièces.", Q, 0, {"color": Color(0.7, 0.55, 0.35)})
	_def("ale_barrel", "Tonneau de bière", "La « Réserve » de l'auberge de Tom.", Q, 0, {"color": Color(0.55, 0.35, 0.18)})
	_def("grain_sack", "Sac de grain", "Un sac de blé, encore marqué du sceau de Stonefield.", Q, 0, {"color": Color(0.85, 0.75, 0.5)})
	_def("iron_ore", "Minerai de fer", "Un bloc de roche sombre veinée de rouille. À fondre à la forge.", ItemData.Type.MATERIAL, 12, {"color": Color(0.35, 0.3, 0.3)})
	_def("moonflower", "Fleur de lune", "Une corolle pâle qui luit faiblement dans le noir.", Q, 0, {"color": Color(0.6, 0.85, 1.0)})
	_def("lord_signet", "Chevalière de Roderick", "Frappée aux armes du château : les portes s'ouvrent devant elle.", X, 250, {"color": Color(0.9, 0.75, 0.2)})
	# --- Minage et forge ---
	_def("pickaxe", "Pioche", "Outil de mineur : permet d'extraire le minerai des veines (touche E).", ItemData.Type.TOOL, 45, {"color": Color(0.55, 0.5, 0.45)})
	_def("coal", "Charbon", "Combustible indispensable pour fondre le minerai.", ItemData.Type.MATERIAL, 6, {"color": Color(0.12, 0.12, 0.13)})
	_def("iron_ingot", "Lingot de fer", "Du fer pur, prêt à être forgé.", ItemData.Type.MATERIAL, 35, {"color": Color(0.6, 0.62, 0.66)})
	_def("sword_steel", "Épée d'acier", "Lame trempée par un forgeron qui connaît son métier.", W, 200, {"damage": 26.0, "color": Color(0.82, 0.86, 0.92)})
	_def("sword_gareth", "Lame de Gareth", "Le chef-d'œuvre du forgeron : un acier si pur qu'il chante au vent.", W, 550, {"damage": 36.0, "color": Color(0.95, 0.97, 1.0)})
	# --- V2.1 : armes de l'arbre de technologie ---
	_def("dagger", "Dague de ceinture", "Courte et vive : de petits coups, très rapprochés.", W, 120, {"damage": 17.0, "cooldown": 0.32, "reach": 1.2, "knockback": 5.0, "model": "dagger", "color": Color(0.8, 0.82, 0.86)})
	_def("sabre", "Sabre courbe", "Une lame légère qui coupe en passant.", W, 260, {"damage": 28.0, "cooldown": 0.45, "reach": 1.6, "knockback": 8.0, "model": "sabre", "color": Color(0.85, 0.87, 0.9)})
	_def("sword_bastard", "Épée bâtarde", "Longue lame d'acier plié, entre l'épée et l'espadon.", W, 520, {"damage": 39.0, "cooldown": 0.65, "reach": 1.85, "knockback": 11.0, "model": "bastard", "color": Color(0.88, 0.9, 0.96)})
	_def("sword_damascus", "Lame de Damas", "L'acier ondule comme de l'eau. Rapide, longue, terrible.", W, 1100, {"damage": 50.0, "cooldown": 0.5, "reach": 1.75, "knockback": 10.0, "model": "damascus", "color": Color(0.55, 0.62, 0.72)})
	_def("axe_war", "Hache de guerre", "Un fer en croissant qui fend boucliers et casques.", W, 300, {"damage": 35.0, "cooldown": 0.75, "reach": 1.6, "knockback": 12.0, "model": "axe", "color": Color(0.65, 0.66, 0.7)})
	_def("mace", "Masse d'armes", "Une tête de fer à ailettes. Repousse loin.", W, 280, {"damage": 30.0, "cooldown": 0.7, "reach": 1.5, "knockback": 16.0, "model": "mace", "color": Color(0.5, 0.5, 0.54)})
	_def("warhammer", "Marteau de guerre", "Lent, lourd. Ce qu'il touche s'envole.", W, 650, {"damage": 54.0, "cooldown": 1.05, "reach": 1.75, "knockback": 21.0, "model": "hammer", "color": Color(0.42, 0.43, 0.47)})
	_def("halberd", "Hallebarde", "Hache, pointe et crochet au bout d'une longue hampe : on frappe avant d'être touché.", W, 900, {"damage": 47.0, "cooldown": 0.9, "reach": 2.5, "knockback": 14.0, "model": "halberd", "color": Color(0.7, 0.72, 0.76)})
	_def("bow_composite", "Arc composite", "Bois, corne et ferrures : plus nerveux qu'un arc long.", B, 450, {"damage": 48.0, "color": Color(0.65, 0.5, 0.3)})
	_def("bow_war", "Arc de guerre", "Il faut des épaules pour le bander, et une armure ne l'arrête guère.", B, 950, {"damage": 62.0, "color": Color(0.35, 0.22, 0.12)})
	_def("soldier_badge", "Insigne de soldat", "Un insigne rouillé, retrouvé sur le champ de bataille. Un nom y est gravé.", Q, 0, {"color": Color(0.55, 0.45, 0.2)})
	# --- Reliques (butin des ruines et des donjons ; sert à améliorer le cheval) ---
	_def("relic_shard", "Éclat de relique", "Un fragment de pierre gravé d'un symbole ancien, tiède au toucher. Les palefreniers l'achètent à prix d'or.", X, 40, {"color": Color(0.35, 0.85, 1.0)})
	# --- Histoire principale : le Sceau de l'Aube (voir docs/HISTOIRE.md) ---
	_def("shard_oath", "Éclat du Serment", "Un fragment d'argent pâle gravé de sept lames croisées. Il est tiède, comme une main.", Q, 0, {"color": Color(0.7, 0.9, 1.0)})
	_def("shard_vigil", "Éclat de la Veille", "Un fragment d'argent gravé d'un œil ouvert. Il ne luit que lorsque la nuit est complète.", Q, 0, {"color": Color(0.55, 0.8, 1.0)})
	_def("shard_ormeval", "Éclat de l'Aube", "Un fragment d'argent gravé d'un soleil levant, arraché à la main de Vorgane. Il est brûlant.", Q, 0, {"color": Color(1.0, 0.85, 0.5)})
	_def("dawn_seal", "Sceau de l'Aube", "Le disque d'argent et d'acier des sept Veilleurs, reforgé. Il pèse comme un secret. À presser sur le cœur du Roi Sans Aube.", Q, 0, {"color": Color(1.0, 0.95, 0.75)})
	# --- Pêche ---
	_def("fishing_rod", "Canne à pêche", "Une longue branche de noisetier, du fil et un hameçon. Permet de pêcher aux coins de pêche de la rivière (touche E).", ItemData.Type.TOOL, 30, {"color": Color(0.5, 0.38, 0.2)})
	_def("trout", "Truite", "Fine et argentée. Rend 12 points de vie.", C, 7, {"heal": 12.0, "color": Color(0.65, 0.75, 0.8)})
	_def("carp", "Carpe", "Lourde et paresseuse. Rend 16 points de vie.", C, 9, {"heal": 16.0, "color": Color(0.7, 0.6, 0.3)})
	_def("pike", "Brochet", "Un prédateur de la rivière, aux dents redoutables. Rend 25 points de vie.", C, 16, {"heal": 25.0, "color": Color(0.4, 0.55, 0.35)})
	_def("golden_carp", "Carpe dorée", "Ses écailles brillent comme des pièces. Les conteurs d'Aldermere jurent qu'elle porte chance... et qu'un collectionneur la paierait cher.", X, 150, {"color": Color(1.0, 0.8, 0.2)})
	# --- V1.4 : agriculture et cuisine ---
	_def("seed_wheat", "Graines de blé", "À semer au printemps ou à l'automne sur une parcelle de culture (touche E).", ItemData.Type.MATERIAL, 3, {"color": Color(0.85, 0.75, 0.4)})
	_def("seed_carrot", "Graines de carotte", "À semer du printemps à l'automne. Pousse vite.", ItemData.Type.MATERIAL, 3, {"color": Color(0.9, 0.55, 0.2)})
	_def("seed_cabbage", "Graines de chou", "Le chou résiste au froid : on peut le semer jusqu'en hiver.", ItemData.Type.MATERIAL, 4, {"color": Color(0.5, 0.75, 0.4)})
	_def("seed_pumpkin", "Graines de citrouille", "À semer au printemps ou en été ; mûrit à l'automne.", ItemData.Type.MATERIAL, 5, {"color": Color(0.9, 0.6, 0.15)})
	_def("wheat", "Blé", "Des gerbes dorées. À moudre en farine.", ItemData.Type.MATERIAL, 4, {"color": Color(0.9, 0.78, 0.35)})
	_def("flour", "Farine", "Indispensable pour le pain et les pâtisseries.", ItemData.Type.MATERIAL, 6, {"color": Color(0.95, 0.93, 0.85)})
	_def("carrot", "Carotte", "Croquante. Rend 6 points de vie.", C, 3, {"heal": 6.0, "color": Color(0.95, 0.55, 0.15)})
	_def("cabbage", "Chou", "Rend 8 points de vie.", C, 4, {"heal": 8.0, "color": Color(0.55, 0.75, 0.45)})
	_def("pumpkin", "Citrouille", "Lourde et orange. Rend 10 points de vie.", C, 9, {"heal": 10.0, "color": Color(0.95, 0.55, 0.1)})
	_def("vegetable_soup", "Soupe de légumes", "Chaude et réconfortante. Rend 30 PV et régénère pendant 40 s.", C, 18, {"heal": 30.0, "buff": "regen", "buff_time": 40.0, "color": Color(0.85, 0.55, 0.25)})
	_def("grilled_trout", "Truite grillée", "Rend 28 PV ; l'endurance revient deux fois plus vite pendant 90 s.", C, 22, {"heal": 28.0, "buff": "stamina", "buff_time": 90.0, "color": Color(0.8, 0.6, 0.4)})
	_def("fish_stew", "Ragoût de poisson", "Copieux. Rend 45 PV et donne +15 % de dégâts pendant 120 s.", C, 40, {"heal": 45.0, "buff": "strength", "buff_time": 120.0, "color": Color(0.7, 0.45, 0.3)})
	_def("pumpkin_pie", "Tarte à la citrouille", "Rend 25 PV et régénère pendant 60 s.", C, 30, {"heal": 25.0, "buff": "regen", "buff_time": 60.0, "color": Color(0.9, 0.55, 0.2)})
	_def("apple_tart", "Tarte aux pommes", "Rend 22 PV ; souffle renforcé pendant 60 s.", C, 24, {"heal": 22.0, "buff": "stamina", "buff_time": 60.0, "color": Color(0.85, 0.65, 0.3)})
	# --- V1.5 : marchés de fête ---
	_def("honey_cake", "Gâteau au miel", "Une douceur de fête. Rend 25 PV et donne +15 % de dégâts pendant 60 s.", C, 18, {"heal": 25.0, "buff": "strength", "buff_time": 60.0, "color": Color(0.9, 0.7, 0.3)})
	_def("lemonade", "Limonade", "Fraîche, pour les jours de chaleur. Rend 15 PV ; l'endurance revient plus vite pendant 60 s.", C, 8, {"heal": 15.0, "buff": "stamina", "buff_time": 60.0, "color": Color(0.95, 0.9, 0.4)})
	_def("cider", "Cidre", "Le cidre des moissons. Rend 20 PV et régénère pendant 45 s.", C, 10, {"heal": 20.0, "buff": "regen", "buff_time": 45.0, "color": Color(0.85, 0.6, 0.2)})
	_def("mulled_wine", "Vin chaud", "Épicé et brûlant. Rend 35 PV et régénère pendant 60 s.", C, 14, {"heal": 35.0, "buff": "regen", "buff_time": 60.0, "color": Color(0.6, 0.15, 0.25)})
	_def("garland", "Couronne de fête", "Une couronne de fleurs tressées. Un joli présent à offrir.", X, 25, {"color": Color(0.9, 0.5, 0.65)})
	# --- V1.5 : domaine ---
	_def("egg", "Œuf", "Frais du matin. Rend 8 points de vie.", C, 4, {"heal": 8.0, "color": Color(0.95, 0.92, 0.8)})
	_def("omelette", "Omelette", "Moelleuse et dorée. Rend 30 PV et régénère pendant 40 s.", C, 14, {"heal": 30.0, "buff": "regen", "buff_time": 40.0, "color": Color(0.95, 0.85, 0.4)})
	# --- V1.5 : ressources des régions ---
	_def("swamp_mushroom", "Champignon des marais", "Charnu et sombre. Rend 10 points de vie (meilleur cuisiné).", C, 5, {"heal": 10.0, "color": Color(0.55, 0.4, 0.3)})
	_def("marsh_herb", "Herbe des marais", "Une herbe amère que les guérisseurs apprécient.", X, 14, {"color": Color(0.35, 0.6, 0.35)})
	_def("heath_honey", "Miel de bruyère", "Doré et parfumé. Rend 22 PV et régénère pendant 30 s.", C, 15, {"heal": 22.0, "buff": "regen", "buff_time": 30.0, "color": Color(0.95, 0.7, 0.2)})
	_def("frost_crystal", "Cristal de givre", "Un éclat de glace qui ne fond jamais. Les alchimistes l'achètent cher.", X, 70, {"color": Color(0.7, 0.9, 1.0)})
	_def("winterberry", "Baies d'hiver", "Acides et vives. Rendent 12 points de vie.", C, 6, {"heal": 12.0, "color": Color(0.75, 0.15, 0.2)})
	_def("mushroom_stew", "Ragoût de champignons", "Riche et terreux. Rend 40 PV et donne +15 % de dégâts pendant 90 s.", C, 28, {"heal": 40.0, "buff": "strength", "buff_time": 90.0, "color": Color(0.6, 0.45, 0.3)})
	# --- V1.6 : trouvailles sous-marines ---
	_def("pearl", "Perle de rivière", "Une perle nacrée, nichée dans une moule du fond.", X, 45, {"color": Color(0.95, 0.95, 1.0)})
	_def("old_coin", "Pièce ancienne", "Une pièce d'un royaume que plus personne ne nomme.", X, 25, {"color": Color(0.95, 0.8, 0.3)})
	_def("ancient_idol", "Idole engloutie", "Une figurine de pierre verte, tiède au toucher. Les collectionneurs la paient cher.", X, 140, {"color": Color(0.5, 0.95, 0.85)})
	_def("captain_ring", "Anneau du capitaine", "Une chevalière d'argent usée, gravée « E. V. ». Quelqu'un a pleuré en la cherchant.", X, 5, {"color": Color(1.0, 0.85, 0.4)})
	# --- V1.7 : la mer ---
	_def("mackerel", "Maquereau", "Un poisson de mer vif et luisant. Rend 14 points de vie.", C, 8, {"heal": 14.0, "color": Color(0.35, 0.55, 0.65)})
	_def("sea_bass", "Bar", "Un beau poisson de mer, à la chair fine. Rend 20 points de vie.", C, 14, {"heal": 20.0, "color": Color(0.6, 0.65, 0.7)})
	_def("tuna", "Thon", "Gros comme un chien, fort comme un bœuf. Rend 32 points de vie.", C, 28, {"heal": 32.0, "color": Color(0.3, 0.35, 0.55)})
	_def("smoked_fish", "Poisson fumé", "Salé, fumé, il se garde des semaines. Rend 30 points de vie.", C, 14, {"heal": 30.0, "color": Color(0.7, 0.5, 0.3)})
	_def("sea_salt", "Sel marin", "Récolté dans les marais salants de la côte. Une denrée précieuse.", X, 6, {"color": Color(0.95, 0.95, 0.95)})

