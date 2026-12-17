extends Node
## Test headless de la V2.1 (compétences, factions, journal, dialogues conditionnels, arbre de technologie).
## Lancer : godot --headless --path . res://tools/v21_test.tscn   (code de sortie 0 si tout passe)

var _fails := 0


func check(cond: bool, label: String) -> void:
	print("  ok   " if cond else "  FAIL ", label)
	if not cond:
		_fails += 1


func _ready() -> void:
	await get_tree().process_frame
	GameState.new_game(20260)
	GameState.in_game = true
	_skills()
	_factions()
	_dialogues()
	_tech()
	await _player()
	_save()
	await _ui()
	print("== %s ==" % ("TOUT PASSE" if _fails == 0 else "%d ÉCHEC(S)" % _fails))
	get_tree().quit(0 if _fails == 0 else 1)


func _skills() -> void:
	print("[compétences]")
	check(Rpg.level() == 1 and Rpg.points() == 0, "départ : niveau 1, aucun point")
	check(not Rpg.learn("strong_arm"), "pas d'achat sans point")
	Rpg.add_xp(99)
	check(Rpg.level() == 1, "99 XP : niveau 1")
	Rpg.add_xp(1)
	check(Rpg.level() == 2 and Rpg.points() == 1, "100 XP : niveau 2, 1 point")
	check(not Rpg.can_learn("iron_skin"), "prérequis respecté")
	var melee := Inventory.melee_damage()
	check(Rpg.learn("strong_arm"), "Bras solide appris")
	check(is_equal_approx(Inventory.melee_damage(), melee * 1.1), "+10 % en mêlée")
	Rpg.add_xp(5000)
	var def := Inventory.defense()
	check(Rpg.learn("iron_skin") and is_equal_approx(Inventory.defense(), def + 2.0), "Peau de fer : +2 défense")
	var bow := Inventory.ranged_damage()
	check(Rpg.learn("hawk_eye") and is_equal_approx(Inventory.ranged_damage(), bow * 1.1), "Œil de faucon : +10 % arc")
	var p := ItemDB.buy_price("plate")
	check(Rpg.learn("haggle") and ItemDB.buy_price("plate") < p, "Marchandage baisse les prix")
	var h := HealthComponent.new()
	h.current = 20.0
	check(Rpg.learn("vigor") and Rpg.learn("execution") and Rpg.execution_mult(h) > 1.2, "Coup de grâce sous 35 %")
	h.current = 90.0
	check(Rpg.execution_mult(h) == 1.0, "pas de coup de grâce à 90 %")
	h.free()


func _factions() -> void:
	print("[factions]")
	Rpg.data()["rep"].clear()
	var base := ItemDB.buy_price("plate", "port_sel")
	Rpg.add_rep("port", 100)
	check(ItemDB.buy_price("plate", "port_sel") < base, "réputation haute : moins cher")
	Rpg.add_rep("port", -200)
	check(Rpg.rep("port") == -100 and ItemDB.buy_price("plate", "port_sel") > base, "réputation basse : plus cher, bornée")
	Rpg.data()["rep"].clear()
	EventBus.npc_killed.emit("ald_v_0", "village")
	check(Rpg.rep("villages") == -25, "tuer un villageois : -25")
	EventBus.npc_killed.emit("cas_g_0", "castle")
	check(Rpg.rep("crown") == -25, "tuer un garde du château : -25 Couronne")
	var xp := Rpg.xp()
	EventBus.npc_killed.emit("bandit_a_0", "bandit")
	check(Rpg.xp() == xp + 25 and Rpg.rep("villages") == -24, "bandit : +25 XP, +1 villages")
	EventBus.quest_completed.emit("iron_ore")
	check(Rpg.rep("smiths") == 10, "quête de Gareth : +10 Guilde")
	EventBus.item_crafted.emit("sword_iron", 1)
	check(Rpg.rep("smiths") == 13, "forger une arme : +3 Guilde")
	EventBus.item_crafted.emit("arrow", 20)
	check(Rpg.rep("smiths") == 13, "les flèches ne donnent pas de réputation")


func _dialogues() -> void:
	print("[dialogues + journal]")
	Rpg.data()["rep"].clear()
	Inventory.gold = 40
	Inventory.items.erase("bread")
	for npc_id in ChoiceDB.AFFAIRS.keys():
		var e := ChoiceDB.entry_for(npc_id, "x")
		check(not e.is_empty() and e["next"]["choices"].size() >= 4, "affaire disponible : %s" % npc_id)
	var e2 := ChoiceDB.entry_for("elder_aldric", "Aldric")
	check(e2["next"]["choices"][0].has("locked"), "choix verrouillé sans pains")
	check(e2["next"]["choices"][2].has("locked"), "choix verrouillé sans réputation")
	check(not ChoiceDB.resolve("elder_aldric", 0) and not Rpg.decided("winter_stores"), "un choix verrouillé ne s'applique pas")
	Inventory.add("bread", 6)
	check(not ChoiceDB.entry_for("elder_aldric", "Aldric")["next"]["choices"][0].has("locked"), "déverrouillé avec 6 pains")
	DialogueDB.run_action("decide:elder_aldric:0", null)
	check(Inventory.count("bread") == 1 and Rpg.rep("villages") == 25, "effets appliqués : -5 pains, +25 villages")
	check(Rpg.journal().size() >= 1 and Rpg.journal().back()["title"] == "Les réserves d'hiver", "inscrit au journal")
	check(ChoiceDB.entry_for("elder_aldric", "Aldric").is_empty(), "décision unique")
	check(not ChoiceDB.resolve("elder_aldric", 3) and Rpg.rep("villages") == 25, "pas de seconde réponse")
	var tax := ChoiceDB.entry_for("steward_edmund", "Edmund")
	check(not tax["next"]["choices"][1].has("locked"), "la réputation gagnée ouvre un choix ailleurs")
	check(tax["next"]["choices"][2].has("locked"), "Langue d'or requise")
	GameState.flags["raven_truth"] = true
	EventBus.quest_completed.emit("raven_confront")
	check(Rpg.decided("raven"), "le choix de Roderick entre au journal")


func _tech() -> void:
	print("[arbre de technologie]")
	var sabre: Dictionary = {}
	for r in RecipeDB.RECIPES:
		if r.has("tech"):
			check(ItemDB.get_item(r["out"]) != null and TechDB.TECHS.has(r["tech"]) and r["out"] in TechDB.TECHS[r["tech"]]["unlocks"], "recette cohérente : %s" % r["out"])
			if r["id"] == "sabre":
				sabre = r
	Inventory.gold = 10000
	Inventory.add("iron_ingot", 200)
	Inventory.add("coal", 200)
	Inventory.add("relic_shard", 20)
	Rpg.data()["rep"]["smiths"] = 0
	check(not RecipeDB.is_unlocked(sabre), "sabre verrouillé au départ")
	check(not TechDB.research("folded_steel"), "pas de palier 2 sans palier 1")
	check(TechDB.research("tempering"), "Trempe fine étudiée")
	check(RecipeDB.craft(sabre) and Inventory.has("sabre"), "sabre forgé")
	Rpg.data()["rep"]["smiths"] = 0
	check(not TechDB.research("folded_steel"), "palier 2 bloqué sans réputation de Guilde")
	Rpg.data()["rep"]["smiths"] = 100
	for id in TechDB.TECHS.keys():
		if not TechDB.owned(id):
			check(TechDB.research(id), "étude : %s" % id)
	for r in RecipeDB.RECIPES:
		if r.has("tech"):
			check(RecipeDB.craft(r), "forge : %s" % r["out"])


func _player() -> void:
	print("[joueur]")
	var p := PlayerController.new()
	add_child(p)
	p.set_physics_process(false)
	for id in ["dagger", "sabre", "sword_bastard", "sword_damascus", "axe_war", "mace", "warhammer", "halberd"]:
		Inventory.use(id)
		check(p._weapon_model != null and p._weapon_model.visible and p._weapon_model_id == ItemDB.get_item(id).model, "modèle en main : %s" % id)
	Inventory.use("sword_rusty")
	check(p._weapon_model == null, "retour à l'épée d'origine")
	Inventory.use("warhammer")
	p._melee_attack()
	check(is_equal_approx(p._melee_timer, 1.05), "cadence du marteau : 1,05 s")
	p.weapon = 2
	p._update_weapon_visuals()
	check(not p._weapon_model.visible, "arme cachée avec l'arc")
	p.apply_hp_bonus(true)
	check(p.health.max_health == 120.0, "Vigueur : 120 PV max")
	Rpg.data()["skills"]["endurance"] = 2
	p.apply_hp_bonus(false)
	check(p.max_stamina == 140.0, "Coureur des bois : 140 d'endurance")
	await get_tree().create_timer(0.6).timeout
	p.queue_free()
	GameState.player = null


func _save() -> void:
	print("[sauvegarde]")
	var json: Variant = JSON.parse_string(JSON.stringify(GameState.flags))
	var xp := Rpg.xp()
	var n := Rpg.journal().size()
	GameState.flags = json
	check(Rpg.xp() == xp and Rpg.rank("strong_arm") == 1, "XP et compétences conservées")
	check(Rpg.journal().size() == n and Rpg.decided("winter_stores"), "journal conservé")
	check(TechDB.owned("war_bows"), "technologies conservées")
	GameState.flags = {}
	QuestManager.completed = ["main_1", "bandits"]
	Rpg._on_loaded()
	check(Rpg.xp() == 350, "ancienne sauvegarde : XP des quêtes créditée")
	Rpg._on_loaded()
	check(Rpg.xp() == 350, "... une seule fois")


func _ui() -> void:
	print("[interface]")
	var ui := UIRoot.new()
	add_child(ui)
	await get_tree().process_frame
	ui.forge.open()
	ui.forge.tech_requested.emit()
	check(ui.tech.is_open and not ui.forge.is_open, "forge -> arbre de technologie")
	ui.tech.back_requested.emit()
	check(ui.forge.is_open and not ui.tech.is_open, "arbre -> retour à la forge")
	ui.forge.close()
	ui.menu.toggle_tab(GameMenu.Tab.SKILLS)
	check(ui.menu.is_open and ui.menu.current == GameMenu.Tab.SKILLS, "onglet Compétences")
	ui.menu.close()
	check(not GameState.is_ui_open(), "aucun blocage d'entrées après fermeture")
	ui.queue_free()
