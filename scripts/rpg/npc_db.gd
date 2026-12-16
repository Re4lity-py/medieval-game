class_name NpcDB
extends RefCounted
## Liste des PNJ par lieu (identité, rôle, faction). Le placement (maison, travail, lieu de
## sociabilité) est calculé par le VillageSpawner à partir de la géométrie du site.

const VILLAGER_NAMES := ["Hugues", "Marthe", "Gilles", "Isabeau", "Perrin", "Aliénor", "Thibault",
	"Colette", "Renaud", "Jeanne", "Baptiste", "Mathilde", "Landry", "Odile", "Evrard", "Sibylle"]
const TRAVELER_NAMES := ["Aubin", "Ysoline", "Gaspard", "Bertrade", "Lothaire"]
const BANDIT_NAMES := ["Crâne", "Vipère", "Borgne", "Rasoir", "Loup", "Cendre", "Fouine", "Taillade"]


static func roster(site_id: String) -> Array:
	var r: Array = []
	match site_id:
		"aldermere":
			r.append(_npc("elder_aldric", "Aldric l'Ancien", "elder", "village"))
			r.append(_npc("merchant_brenna", "Brenna la marchande", "merchant", "village"))
			r.append(_npc("innkeeper_tom", "Tom l'aubergiste", "innkeeper", "village"))
			r.append_array(_group("ald_v", 5, "villager", "village", 0))
			r.append_array(_group("ald_g", 2, "guard", "village", 20))
		"castle":
			r.append(_npc("steward_edmund", "Edmund l'intendant", "steward", "castle"))
			r.append(_npc("smith_gareth", "Gareth le forgeron", "merchant", "castle"))
			r.append(_npc("lord_roderick", "Seigneur Roderick", "noble", "castle"))
			r.append_array(_group("cas_g", 6, "guard", "castle", 24))
			r.append_array(_group("cas_v", 3, "villager", "castle", 4))
		"brookham":
			r.append(_npc("healer_mara", "Mara la guérisseuse", "healer", "village"))
			r.append(_npc("merchant_otto", "Otto le marchand", "merchant", "village"))
			r.append_array(_group("bro_v", 4, "villager", "village", 8))
		"stonefield":
			r.append(_npc("merchant_lina", "Lina la fermière", "merchant", "village"))
			r.append_array(_group("sto_v", 4, "villager", "village", 12))
		"ravenhollow":
			r.append(_npc("hunter_wulf", "Wulf le chasseur", "merchant", "village"))
			r.append_array(_group("rav_v", 2, "villager", "village", 3))
		"port_sel":
			r.append(_npc("harbor_aldous", "Aldous, maître du port", "elder", "village"))
			r.append(_npc("merchant_maelis", "Maëlis la poissonnière", "merchant", "village"))
			r.append_array(_group("port_v", 5, "villager", "village", 16))
			r.append_array(_group("port_g", 2, "guard", "village", 24))
		"ruins_1":
			r.append_array(_group("bandit_a", 4, "bandit", "bandit", 0))
		"ruins_2":
			r.append_array(_group("bandit_b", 2, "bandit", "bandit", 4))
		"ruins_3":
			r.append_array(_group("bandit_c", 2, "bandit", "bandit", 6))
		"poi_mine_0":
			r.append(_npc("miner_brann", "Brann le contremaître", "merchant", "village"))
			r.append_array(_group("mine_w", 2, "villager", "village", 5))
		"poi_buildsite_0":
			r.append(_npc("builder_ulrich", "Maître Ulrich", "elder", "village"))
			r.append_array(_group("works_w", 3, "villager", "village", 9))
		"poi_relay_0":
			r.append(_npc("relay_keeper", "Marguerite la relayeuse", "merchant", "village"))
			r.append(_npc("relay_traveler", "Aubin le voyageur", "villager", "village"))
			if WorldState.caravan_present():
				r.append(_npc("caravan_merchant", "Marchand de la caravane de Veldt", "merchant", "village"))
		"poi_battlefield_0":
			r.append(_npc("veteran_hilaire", "Sergent Hilaire", "elder", "village"))
		"poi_mill_0":
			r.append(_npc("miller_perrin", "Perrin le meunier", "merchant", "village"))
			r.append(_npc("miller_apprentice", "Colin l'apprenti", "villager", "village"))
		"poi_outpost_0":
			var st := WorldState.raid_state()
			if st != "lost":
				r.append(_npc("captain_maude", "Capitaine Maude", "steward", "castle"))
				r.append_array(_group("outpost_g", 3, "guard", "castle", 3))
			if st == "active" or st == "lost":
				for rid in WorldState.raider_ids():
					if not GameState.dead_npcs.has(rid):
						r.append(_npc(String(rid), BANDIT_NAMES[int(String(rid).get_slice("_", 2)) % BANDIT_NAMES.size()], "bandit", "bandit"))
		"poi_fairground_0":
			if WorldState.fair_present():
				r.append(_npc("fair_vendor", "Marchand forain", "merchant", "village"))
				r.append(_npc("fair_jester", "Piquet le bouffon", "villager", "village"))
				r.append_array(_group("fair_v", 3, "villager", "village", 2))
		_:
			# Points d'intérêt : camps de voyageurs (rumeurs) / colporteurs (boutique) et repaires de bandits
			if site_id.begins_with("poi_camp"):
				var n := int(site_id.get_slice("_", 2))
				if n % 2 == 0:
					r.append(_npc("trav_" + site_id, TRAVELER_NAMES[n % TRAVELER_NAMES.size()], "villager", "village"))
				else:
					r.append(_npc("trader_" + site_id, "Colporteur " + TRAVELER_NAMES[(n + 2) % TRAVELER_NAMES.size()], "merchant", "village"))
			elif site_id.begins_with("poi_ancient"):
				var an := int(site_id.get_slice("_", 2))
				r.append_array(_group(site_id + "_b", 2 + an % 2, "bandit", "bandit", 1 + an * 2))
			elif site_id.begins_with("poi_dungeon"):
				var dn := int(site_id.get_slice("_", 2))
				r.append(_npc("boss_" + site_id, ["Morgrave le Cruel", "Cendre le Borgne"][dn % 2], "bandit", "bandit"))
				r.append_array(_group(site_id + "_b", 5, "bandit", "bandit", 3 + dn * 4))
			elif site_id.begins_with("poi_bandits"):
				r.append_array(_group(site_id + "_b", 3, "bandit", "bandit", 2 + int(site_id.get_slice("_", 2)) * 3))
	# --- intrigue principale : frère Anselme (Stonefield) et le chef des Corbeaux
	if site_id == "stonefield":
		r.append(_npc("monk_anselme", "Frère Anselme", "elder", "village"))
	if site_id == QuestDB.chief_camp():
		r.insert(0, _npc("raven_chief", "Aubert, dit le Corbeau", "bandit", "bandit"))
	r.append_array(_ash_roster(site_id))
	return r


## Histoire principale : les Cendrés (faction « ash », hostiles) apparaissent sur les lieux de la quête en cours,
## et disparaissent quand la quête est terminée. WorldState.signature() fait reconstruire les lieux concernés.
static func _ash_roster(site_id: String) -> Array:
	var out: Array = []
	var f := func(name: String) -> bool: return bool(GameState.flags.get(name, false))
	if site_id == QuestDB.ancient_site(2) and f.call("main_1_done") and not f.call("main_2_done"):
		out.append_array(_ash_group("ash_q2", 2, 0))                 # Chapelle des Lames oubliées
	if site_id == QuestDB.ancient_site(1) and f.call("main_2_done") and not f.call("main_3_done"):
		out.append_array(_ash_group("ash_q3", 3, 2))                 # Tour du Veilleur déchue
	if site_id == QuestDB.ancient_site(0) and f.call("main_3_done") and not f.call("main_4_done"):
		out.append(_npc("ash_priest", "Vorgane, Voix des Cendres", "bandit", "ash"))   # Temple d'Ormeval
		out.append_array(_ash_group("ash_q4", 2, 5))
	if site_id == "ruins_1" and f.call("pale_king_risen") and not f.call("main_5_done"):
		out.append(_npc("pale_king", "Aldémar, le Roi Sans Aube", "bandit", "ash"))      # Ruines de Vaelmor
		out.append_array(_ash_group("ash_q5", 3, 1))
	return out


const ASH_NAMES := ["Frère Suie", "Sœur Braise", "Frère Cendre", "Sœur Fumée", "Frère Veuf", "Sœur Orpheline", "Frère Silence", "Sœur Fièvre"]


static func _ash_group(prefix: String, count: int, name_offset: int) -> Array:
	var out: Array = []
	for i in count:
		out.append(_npc("%s_%d" % [prefix, i], "Cendré : " + String(ASH_NAMES[(i + name_offset) % ASH_NAMES.size()]), "bandit", "ash"))
	return out


static var _site_of_cache: Dictionary = {}
static var _site_of_seed := -1


## Id du site où vit le PNJ `npc_id` ("" si inconnu).
static func site_of(npc_id: String) -> String:
	var wg = GameState.worldgen
	if wg == null:
		return ""
	if _site_of_seed != GameState.world_seed or _site_of_cache.is_empty():
		_site_of_cache.clear()
		_site_of_seed = GameState.world_seed
		for site in wg.sites:
			for n in roster(String(site["id"])):
				_site_of_cache[String(n["id"])] = String(site["id"])
	return String(_site_of_cache.get(npc_id, ""))


static func _npc(id: String, display_name: String, role: String, faction: String) -> Dictionary:
	return {"id": id, "name": display_name, "role": role, "faction": faction}


static func _group(prefix: String, count: int, role: String, faction: String, name_offset: int) -> Array:
	var out: Array = []
	for i in count:
		var names: Array = BANDIT_NAMES if role == "bandit" else VILLAGER_NAMES
		var nm: String = names[(i + name_offset) % names.size()]
		if role == "guard":
			nm = "Garde " + nm
		out.append(_npc("%s_%d" % [prefix, i], nm, role, faction))
	return out


## Nom affiché d'un PNJ nommé ("" si inconnu) : scanne les rosters des sites.
static func name_of(npc_id: String) -> String:
	var wg = GameState.worldgen
	if wg == null:
		return ""
	for site in wg.sites:
		for n in roster(String(site["id"])):
			if String(n["id"]) == npc_id:
				return String(n["name"])
	return ""
