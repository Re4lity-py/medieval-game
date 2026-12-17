extends Node
## V2.1 « Profondeur RPG » : expérience + arbre de compétences, réputation par faction, journal des décisions.
## Tout l'état vit dans GameState.flags["rpg"] : il est donc sauvegardé et rechargé avec la partie, sans code en plus.

signal changed

const BRANCHES := ["Guerrier", "Chasseur", "Meneur"]
## Compétences : branche, rangs max, prérequis (au moins 1 rang dans cette compétence), description par rang.
const SKILLS := {
	"strong_arm": {"name": "Bras solide", "branch": 0, "max": 3, "req": "", "desc": "+10 % de dégâts en mêlée par rang."},
	"iron_skin": {"name": "Peau de fer", "branch": 0, "max": 3, "req": "strong_arm", "desc": "+2 de défense par rang."},
	"vigor": {"name": "Vigueur", "branch": 0, "max": 3, "req": "iron_skin", "desc": "+20 points de vie maximum par rang."},
	"execution": {"name": "Coup de grâce", "branch": 0, "max": 2, "req": "vigor", "desc": "+25 % de dégâts en mêlée par rang contre un ennemi sous 35 % de vie."},
	"hawk_eye": {"name": "Œil de faucon", "branch": 1, "max": 3, "req": "", "desc": "+10 % de dégâts à l'arc par rang."},
	"quick_draw": {"name": "Tension rapide", "branch": 1, "max": 2, "req": "hawk_eye", "desc": "L'arc se bande 20 % plus vite par rang."},
	"endurance": {"name": "Coureur des bois", "branch": 1, "max": 3, "req": "quick_draw", "desc": "+20 d'endurance maximum par rang."},
	"thrifty": {"name": "Carquois sans fond", "branch": 1, "max": 2, "req": "endurance", "desc": "20 % de chances par rang de ne pas consommer la flèche tirée."},
	"haggle": {"name": "Marchandage", "branch": 2, "max": 3, "req": "", "desc": "-5 % sur les prix d'achat par rang."},
	"silver_tongue": {"name": "Langue d'or", "branch": 2, "max": 2, "req": "haggle", "desc": "+25 % de réputation gagnée par rang. Ouvre des choix de dialogue."},
	"looter": {"name": "Pillard", "branch": 2, "max": 3, "req": "silver_tongue", "desc": "+25 % d'or sur les ennemis vaincus par rang."},
	"master_smith": {"name": "Ami de la forge", "branch": 2, "max": 2, "req": "looter", "desc": "-20 % sur le prix en or de l'arbre de technologie par rang."},
}

const FACTIONS := {
	"villages": "Villages du val",
	"crown": "La Couronne",
	"port": "Gens de Port-Sel",
	"smiths": "Guilde des forgerons",
}
const QUEST_FACTION := {
	"elder_aldric": "villages", "healer_mara": "villages", "innkeeper_tom": "villages", "merchant_brenna": "villages",
	"merchant_lina": "villages", "hunter_wulf": "villages", "miller_perrin": "villages", "monk_anselme": "villages",
	"veteran_hilaire": "crown", "steward_edmund": "crown", "smith_gareth": "smiths", "miner_brann": "smiths",
}


func _ready() -> void:
	EventBus.npc_killed.connect(_on_npc_killed)
	EventBus.quest_completed.connect(_on_quest_completed)
	EventBus.item_crafted.connect(_on_item_crafted)
	EventBus.game_loaded.connect(func(_ok): _on_loaded())


func data() -> Dictionary:
	if not (GameState.flags.get("rpg") is Dictionary):
		GameState.flags["rpg"] = {"xp": 0, "skills": {}, "rep": {}, "journal": [], "decided": {}, "tech": {}}
	return GameState.flags["rpg"]


# ------------------------------------------------------------------ expérience

## XP totale nécessaire pour atteindre le niveau `lvl` (niveau 1 = 0, puis 100, 300, 600, 1000...).
func xp_for_level(lvl: int) -> int:
	return 50 * (lvl - 1) * lvl


func xp() -> int:
	return int(data()["xp"])


func level() -> int:
	var l := 1
	while xp() >= xp_for_level(l + 1):
		l += 1
	return l


func add_xp(amount: int) -> void:
	var before := level()
	data()["xp"] = xp() + amount
	if level() > before:
		EventBus.notify.emit("Niveau %d ! Un point de compétence à dépenser [C]." % level(), 5.0)
	changed.emit()


# ------------------------------------------------------------------ compétences

func rank(id: String) -> int:
	return int(data()["skills"].get(id, 0))


func points() -> int:
	var spent := 0
	for v in data()["skills"].values():
		spent += int(v)
	return level() - 1 - spent


func can_learn(id: String) -> bool:
	var s: Dictionary = SKILLS[id]
	if points() <= 0 or rank(id) >= int(s["max"]):
		return false
	return String(s["req"]) == "" or rank(String(s["req"])) > 0


func learn(id: String) -> bool:
	if not can_learn(id):
		return false
	data()["skills"][id] = rank(id) + 1
	_apply_to_player(true)
	changed.emit()
	EventBus.inventory_changed.emit()
	return true


func melee_mult() -> float:
	return 1.0 + 0.10 * rank("strong_arm")


func ranged_mult() -> float:
	return 1.0 + 0.10 * rank("hawk_eye")


func defense_bonus() -> float:
	return 2.0 * rank("iron_skin")


func execution_mult(health: HealthComponent) -> float:
	return 1.0 + 0.25 * rank("execution") if health.fraction() < 0.35 else 1.0


func draw_time_mult() -> float:
	return 1.0 - 0.2 * rank("quick_draw")


func arrow_saved() -> bool:
	return randf() < 0.2 * rank("thrifty")


func loot_gold(base: int) -> int:
	return int(round(base * (1.0 + 0.25 * rank("looter"))))


func tech_gold_mult() -> float:
	return 1.0 - 0.2 * rank("master_smith")


func _apply_to_player(heal_bonus: bool) -> void:
	var p := GameState.player as PlayerController
	if p != null and is_instance_valid(p):
		p.apply_hp_bonus(heal_bonus)


# ------------------------------------------------------------------ réputation

func rep(faction: String) -> int:
	return int(data()["rep"].get(faction, 0))


func add_rep(faction: String, amount: int) -> void:
	if not FACTIONS.has(faction) or amount == 0:
		return
	if amount > 0:
		amount = int(round(amount * (1.0 + 0.25 * rank("silver_tongue"))))
	var before := rep(faction)
	var after := clampi(before + amount, -100, 100)
	data()["rep"][faction] = after
	if after != before:
		EventBus.notify.emit("%s : réputation %+d (%s)" % [FACTIONS[faction], after - before, rank_name(after)], 3.0)
	changed.emit()


func rank_name(value: int) -> String:
	if value <= -50: return "Ennemi"
	if value <= -15: return "Méfiant"
	if value < 15: return "Neutre"
	if value < 40: return "Apprécié"
	if value < 70: return "Respecté"
	return "Héros"


func faction_of_site(site_id: String) -> String:
	match site_id:
		"castle": return "crown"
		"port_sel": return "port"
	return "villages"


## Multiplicateur des prix d'achat : -15 % à réputation +100, +20 % à -100, plus Marchandage.
func price_mult(site_id: String) -> float:
	var r := float(rep(faction_of_site(site_id)))
	var m := 1.0 - 0.15 * r / 100.0 if r >= 0.0 else 1.0 - 0.20 * r / 100.0
	return m * (1.0 - 0.05 * rank("haggle"))


# ------------------------------------------------------------------ journal des décisions

func journal() -> Array:
	return data()["journal"]


func log_decision(id: String, title: String, detail: String) -> void:
	if data()["decided"].has(id):
		return
	data()["decided"][id] = true
	journal().append({"day": WorldClock.day, "title": title, "detail": detail})
	EventBus.notify.emit("Décision notée dans votre journal.", 3.0)
	changed.emit()


func decided(id: String) -> bool:
	return data()["decided"].has(id)


# ------------------------------------------------------------------ événements du jeu

func _on_npc_killed(npc_id: String, faction: String) -> void:
	match faction:
		"bandit":
			var boss := npc_id == "raven_chief" or npc_id.begins_with("boss_")
			add_xp(150 if boss else 25)
			add_rep("villages", 10 if boss else 1)
		"ash":
			var big := npc_id == "ash_priest" or npc_id == "pale_king"
			add_xp(250 if big else 35)
			add_rep("villages", 10 if big else 1)
			add_rep("crown", 10 if big else 1)
		"castle":
			add_rep("crown", -25)
		"village":
			add_rep("port" if npc_id.begins_with("port_") or npc_id in ["harbor_aldous", "merchant_maelis"] else "villages", -25)


func _on_quest_completed(id: String) -> void:
	var main := QuestDB.is_main(id)
	add_xp(250 if main else 100)
	var faction := ""
	for npc_id in DialogueDB.GIVERS.keys():
		for g in DialogueDB.GIVERS[npc_id]:
			if faction == "" and g["quest"] == id and g.has("offer"):
				faction = String(QUEST_FACTION.get(npc_id, "villages"))
	add_rep(faction if faction != "" else "villages", 15 if main else 10)
	_sync_story_choices(true)


func _on_item_crafted(item_id: String, _count: int) -> void:
	var it := ItemDB.get_item(item_id)
	if it != null and it.type in [ItemData.Type.WEAPON, ItemData.Type.BOW, ItemData.Type.ARMOR]:
		add_xp(30)
		add_rep("smiths", 3)


## Le choix face à Roderick existait avant la V2.1 : on l'inscrit au journal (et on applique ses effets en direct).
func _sync_story_choices(with_effects: bool) -> void:
	if decided("raven"):
		return
	if bool(GameState.flags.get("raven_truth", false)):
		log_decision("raven", "Le secret de Roderick", "Vous avez choisi de dire la vérité aux villageois.")
		if with_effects:
			add_rep("villages", 20)
			add_rep("crown", -20)
	elif bool(GameState.flags.get("raven_secret", false)):
		log_decision("raven", "Le secret de Roderick", "Vous avez choisi de couvrir le seigneur Roderick.")
		if with_effects:
			add_rep("crown", 20)
			add_rep("villages", -10)


func _on_loaded() -> void:
	# Sauvegardes d'avant la V2.1 : l'expérience des quêtes déjà terminées est créditée une fois.
	if not data().has("migrated"):
		data()["migrated"] = true
		if xp() == 0 and journal().is_empty():
			for id in QuestManager.completed:
				data()["xp"] = xp() + (250 if QuestDB.is_main(String(id)) else 100)
			_sync_story_choices(true)
	_apply_to_player(false)
	changed.emit()
