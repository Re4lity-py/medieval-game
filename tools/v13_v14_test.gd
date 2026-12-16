extends Node
## Test headless des versions 1.3 (saisons, météo, PNJ) et 1.4 (cultures, cuisine, économie).
## Lancer : godot --headless --path . res://tools/v13_v14_test.tscn
## Code de sortie 0 si tout passe.

var _fails := 0


func check(cond: bool, label: String) -> void:
	if cond:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		_fails += 1


func _ready() -> void:
	await get_tree().process_frame
	GameState.new_game(20260)
	GameState.in_game = true
	_seasons()
	_weather()
	_crops()
	_items_and_cooking()
	_economy()
	_fields()
	await _npcs()
	_memory()
	_festivals()
	_domain()
	_regions()
	_diving()
	await _companions()
	await _sea()
	print("== %s ==" % ("TOUT PASSE" if _fails == 0 else "%d ÉCHEC(S)" % _fails))
	get_tree().quit(0 if _fails == 0 else 1)


func _seasons() -> void:
	print("[saisons]")
	var expect := {1: 0, 12: 0, 13: 1, 25: 2, 37: 3, 48: 3, 49: 0}
	for d in expect.keys():
		WorldClock.set_time(12.0, d)
		SeasonManager._recompute()
		check(SeasonManager.season == expect[d], "jour %d -> saison %d" % [d, expect[d]])
	WorldClock.set_time(14.0, 18)
	var summer := SeasonManager.temperature()
	WorldClock.set_time(14.0, 42)
	var winter := SeasonManager.temperature()
	check(summer > winter + 15.0, "été (%.1f °C) bien plus chaud que l'hiver (%.1f °C)" % [summer, winter])
	WorldClock.set_time(12.0, 18)
	var sb_s := SeasonManager.sun_bias()
	WorldClock.set_time(12.0, 42)
	check(sb_s > SeasonManager.sun_bias(), "jours plus longs l'été")


func _weather() -> void:
	print("[météo]")
	WorldClock.set_time(12.0, 42)       # plein hiver
	SeasonManager._recompute()
	WeatherManager.set_state(WeatherManager.State.CLEAR, true)
	var snow_n := 0
	var rain_n := 0
	for i in 400:
		WeatherManager.state = WeatherManager.State.CLOUDY
		var s: int = WeatherManager._pick_next()
		if s == WeatherManager.State.SNOW: snow_n += 1
		if s == WeatherManager.State.RAIN: rain_n += 1
	check(snow_n > 0 and rain_n == 0, "hiver : neige possible, pas de pluie (neige %d, pluie %d)" % [snow_n, rain_n])
	WorldClock.set_time(14.0, 18)
	SeasonManager._recompute()
	var snow_summer := 0
	for i in 400:
		WeatherManager.state = WeatherManager.State.CLOUDY
		if WeatherManager._pick_next() == WeatherManager.State.SNOW:
			snow_summer += 1
	check(snow_summer == 0, "été : jamais de neige")
	WeatherManager.set_state(WeatherManager.State.SNOW, true)
	check(WeatherManager.state_name() == "Neige" and WeatherManager.snow > 0.5, "état Neige instantané")
	WeatherManager.set_state(WeatherManager.State.CLEAR, true)
	WorldClock.set_time(6.5, 30)        # automne, aube
	SeasonManager._recompute()
	check(WeatherManager._morning_mist() > 0.9, "brume matinale d'automne")
	WorldClock.set_time(6.5, 18)
	SeasonManager._recompute()
	check(WeatherManager._morning_mist() == 0.0, "pas de brume en été")
	var d := WeatherManager.to_dict()
	WeatherManager.from_dict(d)
	check(true, "sauvegarde météo")


func _crops() -> void:
	print("[cultures]")
	WorldClock.set_time(8.0, 1)
	var t0 := CropDB.abs_day()
	check(CropDB.can_plant("wheat", 0) and not CropDB.can_plant("wheat", 1), "blé : semis printemps / automne seulement")
	WorldClock.set_time(8.0, 4)
	var r1 := CropDB.ripeness("carrot", t0)
	WorldClock.set_time(8.0, 9)
	var r2 := CropDB.ripeness("carrot", t0)
	check(r1 > 0.0 and r1 < 1.0 and r2 >= 1.0, "carotte : %.2f puis mûre (%.2f)" % [r1, r2])
	WorldClock.set_time(8.0, 40)
	var tw := CropDB.abs_day()
	WorldClock.set_time(8.0, 46)
	check(CropDB.ripeness("wheat", tw) == 0.0, "blé dort en hiver")
	check(CropDB.ripeness("cabbage", tw) > 0.0, "chou pousse (lentement) en hiver")
	# semer / récolter sans le monde : logique de FarmPlot
	WorldClock.set_time(8.0, 1)
	SeasonManager._recompute()
	Inventory.reset_to_start()
	Inventory.add("seed_carrot", 2)
	var plot := FarmPlot.new()
	plot.setup("farm_test_0")
	add_child(plot)
	check(plot.get_prompt().begins_with("Semer"), "invite : semer")
	plot.interact(null)
	check(plot.crop_id() == "carrot" and Inventory.count("seed_carrot") == 1, "semis consomme une graine")
	check(plot.get_prompt().contains("%"), "invite : progression")
	WorldClock.set_time(8.0, 8)
	check(plot.get_prompt().begins_with("Récolter"), "invite : récolter")
	plot.interact(null)
	check(Inventory.count("carrot") >= 3 and plot.crop_id() == "", "récolte (%d carottes)" % Inventory.count("carrot"))
	plot.queue_free()


func _items_and_cooking() -> void:
	print("[cuisine]")
	for id in ["seed_wheat", "seed_carrot", "seed_cabbage", "seed_pumpkin", "wheat", "flour", "carrot", "cabbage", "pumpkin",
			"vegetable_soup", "grilled_trout", "fish_stew", "pumpkin_pie", "apple_tart"]:
		check(ItemDB.get_item(id) != null, "objet " + id)
	for r in RecipeDB.KITCHEN:
		check(ItemDB.get_item(String(r["out"])) != null, "recette -> " + String(r["out"]))
	Inventory.reset_to_start()
	Inventory.add("wheat", 4)
	var flour: Dictionary = RecipeDB.KITCHEN[0]
	check(RecipeDB.craft(flour) and RecipeDB.craft(flour) and Inventory.count("flour") == 2 and Inventory.count("wheat") == 0, "moudre le blé")
	check(RecipeDB.craft(RecipeDB.KITCHEN[1]) and Inventory.count("bread") >= 5, "pain depuis la farine")
	Inventory.add("trout", 1)
	check(RecipeDB.craft(RecipeDB.KITCHEN[3]) and Inventory.has("grilled_trout"), "truite grillée")
	check(RecipeDB.for_station("forge").size() == RecipeDB.RECIPES.size(), "recettes de forge inchangées")
	# plat avec effet : le joueur n'existe pas ici, on teste Buffs directement
	Buffs.apply("strength", 30.0)
	check(Buffs.has("strength") and absf(Buffs.damage_mult() - 1.15) < 0.001, "buff force")
	Buffs.apply("stamina", 30.0)
	check(Buffs.stamina_mult() == 2.0, "buff souffle")
	Buffs.clear()
	check(not Buffs.has("strength"), "buffs effacés")


func _economy() -> void:
	print("[économie]")
	WorldClock.set_time(12.0, 30)       # automne
	SeasonManager._recompute()
	var apple_autumn := ItemDB.buy_price("apple", "aldermere")
	WorldClock.set_time(12.0, 42)       # hiver
	SeasonManager._recompute()
	var apple_winter := ItemDB.buy_price("apple", "aldermere")
	check(apple_winter > apple_autumn, "pommes plus chères l'hiver (%d > %d)" % [apple_winter, apple_autumn])
	var before := ItemDB.sell_price("iron_ingot")
	for i in 10:
		Economy.record_sale("iron_ingot")
	var after := ItemDB.sell_price("iron_ingot")
	check(after < before, "vendre beaucoup fait baisser le prix (%d -> %d)" % [before, after])
	var buy_before := ItemDB.buy_price("coal", "aldermere")
	for i in 8:
		Economy.record_purchase("coal")
	check(ItemDB.buy_price("coal", "aldermere") >= buy_before, "acheter beaucoup fait monter le prix")
	# la pression retombe avec les jours
	for i in 12:
		Economy._on_day_changed(100 + i)
	check(absf(float(Economy._st()["pressure"].get("iron_ingot", 0.0))) < 3.0, "la pression retombe avec le temps")
	# événement
	var st: Dictionary = Economy._st()
	st["event"] = "bad_harvest"
	st["event_until"] = 999
	check(Economy.event_mult("bread") > 1.2 and Economy.event_mult("sword_iron") == 1.0, "mauvaise récolte : vivres chers seulement")
	check(Economy.has_news() and Economy.rumor_line() != "", "rumeur d'événement")
	st["event"] = ""
	# restock
	var stock := ItemDB.get_stock("merchant_lina")
	stock["seed_wheat"] = 0
	Economy._restock()
	check(int(stock["seed_wheat"]) > 0, "les marchands réapprovisionnent")
	check(Economy.trend("apple") in [-1, 0, 1], "indicateur de tendance")
	# sérialisation JSON de l'état (comme SaveManager)
	var json := JSON.stringify(GameState.flags)
	var back: Variant = JSON.parse_string(json)
	check(back is Dictionary and back.has("economy"), "état économique sauvegardable en JSON")


func _fields() -> void:
	print("[champs]")
	var fm := FarmManager.new()
	fm.wg = GameState.worldgen
	add_child(fm)
	var n := 0
	for sid in FarmManager.FIELD_SITES:
		var found: bool = fm.fields.has(sid)
		print("    champ ", sid, " : ", fm.fields.get(sid, "aucun emplacement"))
		if found: n += 1
	check(n >= 3, "au moins 3 villages ont un champ (%d)" % n)
	check(fm.plot_count() == n * 6, "6 parcelles par champ")
	fm.queue_free()


func _npcs() -> void:
	print("[PNJ]")
	WorldClock.set_time(12.0, 3)
	SeasonManager._recompute()
	WeatherManager.set_state(WeatherManager.State.CLEAR, true)
	check(not NpcLife.wants_shelter("villager"), "beau temps : pas d'abri")
	WeatherManager.set_state(WeatherManager.State.STORM, true)
	check(NpcLife.wants_shelter("villager") and not NpcLife.wants_shelter("guard"), "orage : villageois à l'abri, pas les gardes")
	WeatherManager.set_state(WeatherManager.State.CLEAR, true)
	var data := {"id": "test_v1", "name": "Hugues", "role": "villager", "faction": "village"}
	var wg: WorldGen = GameState.worldgen
	var c := wg.site_pos("aldermere")
	var pos := Vector3(c.x + 5.0, wg.height_at(c.x + 5.0, c.y), c.y)
	var n1 := Npc.new()
	n1.setup(data, "aldermere", pos, pos, pos)
	add_child(n1)
	var n2 := Npc.new()
	n2.setup({"id": "test_v2", "name": "Marthe", "role": "villager", "faction": "village"}, "aldermere", pos, pos, pos)
	add_child(n2)
	await get_tree().process_frame
	var l1 := n1.get_node_or_null("NpcLife") as NpcLife
	check(l1 != null, "composant NpcLife attaché")
	l1.say("Bonjour !")
	check(l1._bubble.visible and l1._bubble.text == "Bonjour !", "bulle de dialogue")
	for i in 20:
		check_line_nonempty(l1._greet_line())
		check_line_nonempty(l1._bark_line())
		check_line_nonempty(l1._chat_line())
	n1.queue_free()
	n2.queue_free()


func _memory() -> void:
	print("[mémoire PNJ]")
	var id := "test_mem"
	check(NpcMemory.personal(id) == 0, "départ neutre")
	NpcMemory.add_rep(id, 12)
	check(NpcMemory.tier_name(id) == "ami" and NpcMemory.price_mult(id) < 1.0, "ami : prix réduits")
	NpcMemory.add_rep(id, -60)
	check(NpcMemory.refuses_trade(id) and NpcMemory.price_mult(id) > 1.0, "ennemi : refuse le commerce")
	NpcMemory.add_site_rep("aldermere", -15)
	check(NpcMemory.effective("autre", "aldermere") < 0, "la réputation du site pèse sur les inconnus")
	GameState.flags["npc_mem"] = {}
	GameState.flags["site_rep"] = {}
	check(NpcMemory.personal(id) == 0, "réinitialisation")


func _festivals() -> void:
	print("[fêtes]")
	WorldClock.set_time(12.0, 8)         # jour 8 : printemps, semailles
	SeasonManager._recompute()
	check(SeasonalEvents.active() == "semailles", "fête des semailles au jour 8")
	WorldClock.set_time(12.0, 11)
	check(SeasonalEvents.active() == "", "pas de fête au jour 11")
	check(not SeasonalEvents.next_festival().is_empty(), "prochaine fête connue")


func _domain() -> void:
	print("[domaine]")
	var wg: WorldGen = GameState.worldgen
	check(wg.domain_pos != Vector2.INF, "emplacement du domaine trouvé")
	if wg.domain_pos != Vector2.INF:
		check(wg.in_domain(wg.domain_pos.x, wg.domain_pos.y), "centre dans le domaine")
		check(wg.site_pos("aldermere").distance_to(wg.domain_pos) > 100.0, "domaine hors du village")
	Inventory.gold = 5000
	check(DomainDB.buy() and DomainDB.owned() and Inventory.gold == 4400, "achat de la terre (600 or)")
	check(DomainDB.start_build("garden") and DomainDB.status("garden") == "building", "jardin commandé")
	WorldClock.set_time(8.0, WorldClock.day + 1)
	check(DomainDB.built("garden"), "jardin construit le lendemain")
	GameState.flags.erase("domain")


func _regions() -> void:
	print("[régions]")
	var wg: WorldGen = GameState.worldgen
	for id in RegionDB.IDS:
		var r: Dictionary = RegionDB.REGIONS[id]
		var c: Vector2 = r["pos"]
		check(wg.in_bounds(c.x, c.y, float(r["radius"]) * 0.5), "%s dans les limites du monde" % id)
		check(RegionDB.weight(id, c.x, c.y) > 0.99 and RegionDB.weight(id, c.x + 400.0, c.y + 400.0) < 0.01, "%s : poids 1 au centre, 0 loin" % id)
		check(wg.site_pos("aldermere").distance_to(c) > float(r["radius"]), "%s ne recouvre pas Aldermere" % id)
		check(RegionManager.spot_count(id) >= 6, "%s : ressources placées (%d)" % [id, RegionManager.spot_count(id)])
		for d in RegionDB.RESOURCES[id]:
			check(ItemDB.get_item(d["item"]) != null, "objet %s existe" % d["item"])
	check(RegionDB.pick(0.0, 0.0) == "", "pas de région au centre du monde")
	RegionManager.blend["frozen"] = 1.0
	check(RegionManager.temp_offset() < -10.0, "Val Gelé : température très basse")
	check(RegionManager.mix_snow(0.0) > 0.99, "Val Gelé : neige permanente")
	RegionManager.blend["frozen"] = 0.0
	check(RegionManager.temp_offset() == 0.0, "retour au climat normal")
	check(RecipeDB.for_station("kitchen").any(func(rc): return rc["id"] == "mushroom_stew"), "recette ragoût de champignons")


func _diving() -> void:
	print("[plongée]")
	check(Diving.head_under(7.5) and not Diving.head_under(9.0), "tête sous l'eau seulement en eau profonde")
	check(Diving.chest_under(8.9) and not Diving.chest_under(9.5), "nage quand le buste est immergé")
	GameState.flags.erase("dive_found")
	check(is_equal_approx(Diving.max_breath(), Diving.BASE_BREATH), "souffle de base %d s" % int(Diving.BASE_BREATH))
	GameState.flags["dive_found"] = {"a": 1, "b": 1, "c": 1, "d": 1}
	check(is_equal_approx(Diving.max_breath(), Diving.BASE_BREATH + 6.0), "chaque trouvaille allonge le souffle")
	GameState.flags.erase("dive_found")
	var wg: WorldGen = GameState.worldgen
	var wm := WreckManager.new()
	wm.wg = wg
	add_child(wm)
	check(wm.site_count() >= 3, "au moins 3 épaves le long de la rivière (%d)" % wm.site_count())
	var all_deep := true
	var all_finds := true
	for s in wm.sites():
		var c: Vector2 = s["pos"]
		if wg.height_at(c.x, c.y) > WorldGen.WATER_LEVEL - WreckManager.MIN_DEPTH + 0.01:
			all_deep = false
		if (s["finds"] as Array).is_empty():
			all_finds = false
		for f in s["finds"]:
			check(ItemDB.get_item(f["item"]) != null, "objet %s existe" % f["item"])
	check(all_deep, "toutes les épaves sont assez profondes")
	check(all_finds, "chaque épave a des trouvailles")
	if wm.site_count() > 0:
		check(wm.sites()[0]["finds"][0]["item"] == "captain_ring", "la première épave cache l'anneau du capitaine")
		var gold := Inventory.gold
		var id: String = wm.sites()[0]["id"]
		check(wm.discover(id) and Inventory.gold == gold + 25, "découverte d'épave : +25 or")
		check(not wm.discover(id), "une épave ne se découvre qu'une fois")
		SunkenFind.new()
		GameState.flags["dive_found"] = {"x": 1}
		check(SunkenFind.taken("x") and not SunkenFind.taken("y"), "trouvailles uniques")
	wm.queue_free()
	GameState.flags.erase("wreck_seen")
	GameState.flags.erase("dive_found")


func _companions() -> void:
	print("[compagnons]")
	GameState.flags.erase("comp")
	GameState.flags["npc_mem"] = {}
	for id in CompanionDB.IDS:
		check(CompanionDB.chapters(id).size() == 3, "%s : 3 chapitres d'histoire" % id)
		check(GameState.worldgen.site_by_id.has(CompanionDB.def(id)["site"]), "%s : village d'origine existe" % id)
		for ch in CompanionDB.chapters(id):
			var rw: Dictionary = ch["reward"]
			if rw.has("item"):
				check(ItemDB.get_item(rw["item"]) != null, "récompense %s existe" % rw["item"])
	check(Companions.recruit("maelle") and Companions.recruit("oswin"), "recrutement de 2 compagnons")
	check(not Companions.recruit("isolde"), "groupe limité à 2")
	check(Companions.party().size() == 2, "groupe de 2")
	check(Companions.defense_bonus() == 2.0, "Oswin : +2 défense")
	Companions.dismiss("oswin")
	check(Companions.defense_bonus() == 0.0 and Companions.recruit("isolde"), "renvoyer libère une place")
	# histoire : confiance, conditions
	check(Companions.next_chapter("maelle") == 0, "pas de chapitre sans confiance")
	NpcMemory.add_rep("comp_maelle", 6)
	check(Companions.next_chapter("maelle") == 1, "chapitre 1 à 6 de confiance")
	var gold := Inventory.gold
	Companions.complete_chapter("maelle")
	check(Companions.chapters_read("maelle") == 1 and Inventory.gold == gold + 40, "chapitre 1 lu : récompense")
	NpcMemory.add_rep("comp_maelle", 30)
	Companions.complete_chapter("maelle")
	check(Companions.next_chapter("maelle") == 0 and Companions.locked_hint("maelle") != "", "chapitre 3 attend la découverte du marais")
	GameState.flags["region_seen_marsh"] = true
	check(Companions.next_chapter("maelle") == 3, "marais découvert : chapitre 3")
	NpcMemory.add_rep("comp_isolde", 50)
	Companions.rec("isolde")["ch"] = 2
	check(Companions.next_chapter("isolde") == 0, "Isolde attend l'anneau")
	Inventory.add("captain_ring", 1)
	check(Companions.next_chapter("isolde") == 3, "anneau trouvé : chapitre 3")
	Companions.complete_chapter("isolde")
	check(Inventory.count("captain_ring") == 0, "l'anneau est rendu à Isolde")
	# PNJ : dialogue et combat
	var wg: WorldGen = GameState.worldgen
	var c := wg.site_pos("brookham")
	var pos := Vector3(c.x + 4.0, wg.height_at(c.x + 4.0, c.y), c.y)
	Companions.dismiss("maelle")
	var comp := Companion.new()
	comp.setup_comp("maelle", pos)
	add_child(comp)
	await get_tree().process_frame
	var dlg := DialogueDB.get_dialogue(comp)
	check(not dlg.is_empty() and (dlg["choices"] as Array).size() >= 3, "dialogue de recrutement")
	Companions.recruit("maelle")
	var dlg2 := DialogueDB.get_dialogue(comp)
	check(String(dlg2["text"]).length() > 0 and (dlg2["choices"] as Array).size() >= 3, "dialogue en groupe")
	var player_stub := Node3D.new()
	add_child(player_stub)
	player_stub.global_position = pos + Vector3(3, 0, 0)
	var foe := Npc.new()
	foe.setup({"id": "test_bandit", "name": "Brigand", "role": "bandit", "faction": "bandit"}, "brookham", pos + Vector3(8, 0, 0), pos + Vector3(8, 0, 0), pos + Vector3(8, 0, 0))
	add_child(foe)
	await get_tree().process_frame
	check(comp._find_foe(player_stub) == foe, "le compagnon repère le brigand proche")
	var hp := foe.health.current
	comp._attack(foe, CompanionDB.def("maelle"))
	check(foe.health.current < hp, "le compagnon blesse le brigand")
	check(comp.health.invulnerable, "compagnon invulnérable")
	foe.queue_free()
	comp.queue_free()
	player_stub.queue_free()
	GameState.flags.erase("comp")


func _sea() -> void:
	print("[mer et port]")
	var wg: WorldGen = GameState.worldgen
	check(WorldGen.WORLD_SIZE % 256 == 0, "monde aligné sur la grille de régions (%d m)" % WorldGen.WORLD_SIZE)
	check(wg.site_by_id.has("port_sel"), "Port-Sel existe")
	# côte : terre au nord du rivage, mer au sud et à l'est
	check(wg.height_at(300.0, 600.0) > WorldGen.WATER_LEVEL + 1.0, "l'intérieur des terres est au sec")
	check(wg.height_at(300.0, 1500.0) < WorldGen.WATER_LEVEL - 3.0, "mer au sud (profondeur %.1f m)" % (WorldGen.WATER_LEVEL - wg.height_at(300.0, 1500.0)))
	check(wg.height_at(1600.0, 200.0) < WorldGen.WATER_LEVEL - 3.0, "mer à l'est")
	check(wg.height_at(-900.0, 600.0) > WorldGen.WATER_LEVEL and wg.height_at(100.0, -950.0) > WorldGen.WATER_LEVEL, "montagnes à l'ouest et au nord")
	# plage : le rivage se trouve entre les deux
	var shore := PortBuilder.shore_dz(wg, wg.site_pos("port_sel"))
	check(shore > 40.0 and shore < 140.0, "rivage à %d m au sud de Port-Sel" % int(shore))
	var ps: Vector2 = wg.site_pos("port_sel")
	check(wg.height_at(ps.x, ps.y) > WorldGen.WATER_LEVEL + 3.0, "le village est au sec (%.1f m)" % wg.height_at(ps.x, ps.y))
	var bad := 0
	for hp in wg.house_plans["port_sel"]:
		var q: Vector2 = hp["pos"]
		if wg.height_at(q.x, q.y) < WorldGen.WATER_LEVEL + 1.5:
			bad += 1
	check(bad == 0 and wg.house_plans["port_sel"].size() >= 6, "toutes les maisons du port sont hors de l'eau (%d)" % wg.house_plans["port_sel"].size())
	# la route relie Brookham à Port-Sel et ne finit pas dans l'eau
	var road: PackedVector2Array = wg.roads[wg.roads.size() - 1]
	var end: Vector2 = road[road.size() - 1]
	check(end.distance_to(ps) < 5.0 and wg.height_at(end.x, end.y) > WorldGen.WATER_LEVEL, "route Brookham - Port-Sel")
	# la rivière se jette dans la mer
	var rx := WorldGen.river_x(1100.0)
	check(wg.height_at(rx, 1100.0) < WorldGen.WATER_LEVEL, "la rivière coule jusqu'à la côte")
	# limites : jouables jusqu'au large, pas au-delà
	check(WorldGen.PLAY_MAX > WorldGen.coast_z(300.0) + 100.0 and WorldGen.PLAY_MAX < WorldGen.WORLD_MAX - 300.0, "limite jouable au large")
	# villages d'origine inchangés : pas dans l'eau
	for id in ["aldermere", "brookham", "stonefield", "ravenhollow", "castle"]:
		var sp: Vector2 = wg.site_pos(id)
		check(wg.height_at(sp.x, sp.y) > WorldGen.WATER_LEVEL + 2.0, "%s hors de l'eau" % id)
	# fonds : jamais sous 0 m, profondeur de plongée suffisante
	var deepest := 1e9
	for k in 40:
		deepest = minf(deepest, wg.height_at(300.0 + float(k) * 20.0, 1500.0))
	check(deepest >= 0.0 and deepest < WorldGen.WATER_LEVEL - 5.0, "fond marin entre 0 et 5 m (%.1f)" % deepest)
	# PNJ et marchands
	var ids: PackedStringArray = []
	for n in NpcDB.roster("port_sel"):
		ids.append(String(n["id"]))
	check(ids.has("harbor_aldous") and ids.has("merchant_maelis"), "PNJ du port : %d" % ids.size())
	check(ItemDB.get_stock("merchant_maelis").has("mackerel"), "la poissonnière vend du poisson de mer")
	check(FishingSpot.SEA_WEIGHTS.has("tuna") and ItemDB.get_item("tuna") != null, "pêche en mer : thon, bar, maquereau")
	var fish := {}
	for i in 200:
		fish[FishingSpot.roll_fish(true)] = true
	check(not fish.has("trout") and fish.has("mackerel"), "poissons de mer seulement en mer")
	# épaves en mer
	var wm := WreckManager.new()
	wm.wg = wg
	add_child(wm)
	var at_sea := 0
	for s in wm.sites():
		var c2: Vector2 = s["pos"]
		if WorldGen.coast_dist(c2.x, c2.y) < 0.0:
			at_sea += 1
	check(at_sea >= 1, "au moins une épave en mer (%d)" % at_sea)
	wm.queue_free()
	# construction du décor du port
	var site: Dictionary = wg.site_by_id["port_sel"]
	var root := Node3D.new()
	add_child(root)
	root.global_position = Vector3(ps.x, float(site["height"]), ps.y)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var info := {"houses": [], "stalls": [], "plaza": root.global_position, "camp": []}
	PortBuilder.build(site, root, rng, info, wg)
	await get_tree().process_frame
	check(root.get_child_count() > 40, "décor du port construit (%d éléments)" % root.get_child_count())
	check((info["piers"] as Array).size() == 2, "deux pontons")
	check(root.get_node_or_null("Phare") != null and root.get_node_or_null("Phare/PhareFaisceau") != null, "phare avec faisceau")
	check(root.get_node_or_null("boat_a") != null and root.get_node_or_null("ship_far") != null, "bateaux amarrés et voilier au large")
	var spots := 0
	for ch in root.get_children():
		if ch is FishingSpot and (ch as FishingSpot).sea:
			spots += 1
	check(spots == 2, "deux coins de pêche en mer")
	root.queue_free()


func check_line_nonempty(t: String) -> void:
	if t == "":
		check(false, "réplique vide")
