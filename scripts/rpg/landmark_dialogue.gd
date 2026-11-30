class_name LandmarkDialogue
extends RefCounted
## Dialogues des PNJ des lieux « vivants » (mine, chantier, relais, champ de bataille, moulin, poste de garde, foire).
## Retourne {} pour un PNJ qui n'est pas géré ici (DialogueDB continue alors son aiguillage habituel).

static func dialogue(npc: Node, nm: String) -> Dictionary:
	match String(npc.npc_id):
		"miner_brann":
			return _brann(npc, nm)
		"builder_ulrich":
			return _ulrich(nm)
		"relay_keeper":
			return _keeper(nm)
		"caravan_merchant":
			return _caravan(nm)
		"veteran_hilaire":
			return _hilaire(npc, nm)
		"miller_perrin":
			return _perrin(npc, nm)
		"captain_maude":
			return _maude(nm)
		"fair_jester":
			return _jester(nm)
	return {}


static func _n(speaker: String, text: String, choices: Array) -> Dictionary:
	return DialogueDB._n(speaker, text, choices)


static func _c(text: String, action: String = "", next: Dictionary = {}) -> Dictionary:
	return DialogueDB._c(text, action, next)


static func _shop_extra() -> Array:
	return [DialogueDB._c("Voir les marchandises.", "shop"), DialogueDB._c("Au revoir.")]


# ------------------------------------------------------------------ mine de Hautepierre

static func _brann(npc: Node, nm: String) -> Dictionary:
	var g := "La mine tourne de nouveau, grâce à toi. Gareth reçoit son fer chaque jour, et moi, je dors enfin." if WorldState.flag("mine_reopened") \
		else "Hautepierre est fermée depuis l'éboulement. Je vends ce qui reste de mon stock, en attendant de rouvrir."
	return DialogueDB._quest_dialogue(npc, nm, g, _shop_extra())


# ------------------------------------------------------------------ chantier de Saint-Éloi

static func _ulrich(nm: String) -> Dictionary:
	var stage := WorldState.works_stage()
	var target := WorldState.works_target()
	if stage >= 3:
		return _n(nm, "Voilà, la chapelle de Saint-Éloi est debout ! Entre et prie quand tu veux : elle soigne ceux qui ont un cœur généreux. Sans toi, il n'y aurait que des piquets et de la boue.", [_c("Je prierai volontiers.")])
	if target > stage:
		var left := maxi(1, int(GameState.flags.get("works_day", WorldState.day())) + WorldState.WORKS_DAYS - WorldState.day())
		return _n(nm, "Mes maçons sont à l'ouvrage : encore %d jour%s et cette étape sera achevée. Reviens alors, que je te montre." % [left, "s" if left > 1 else ""], [_c("J'attendrai.")])
	var cost := WorldState.works_next_cost()
	var what: String = ["les fondations de pierre", "les murs", "la charpente et le toit"][target]
	var pitch := "Nous voulons bâtir une chapelle à Saint-Éloi, patron des forgerons et des voyageurs. Il manque l'or pour %s : %d pièces d'or, et les ouvriers s'y mettent pendant deux jours." % [what, cost]
	if target > 0:
		pitch = "Prêt pour la suite ? Il faut maintenant %s : %d pièces d'or, et deux jours de travail." % [what, cost]
	return _n(nm, pitch, [
		_c("Financer les travaux (%d or)." % cost, "works_pay"),
		_c("Pas maintenant."),
	])


# ------------------------------------------------------------------ relais du Gué

static func _keeper(nm: String) -> Dictionary:
	var next := WorldState.caravan_next_day()
	var line := "La caravane de Veldt est installée dans la cour, elle repart dans la nuit du jour %d." % (next + 1) if WorldState.caravan_present() \
		else "Bienvenue au Relais du Gué ! La prochaine caravane de Veldt arrive le jour %d : armes, armures et potions du sud." % next
	return _n(nm, line, _shop_extra())


static func _caravan(nm: String) -> Dictionary:
	var left := WorldState.caravan_next_day() + 2
	return _n(nm, "Des marchandises rares venues du sud, voyageur ! Nous repartons au jour %d, alors ne tardez pas." % left, _shop_extra())


# ------------------------------------------------------------------ champ de la Dernière Lance

static func _hilaire(npc: Node, nm: String) -> Dictionary:
	var g := "Leurs noms reposent enfin avec eux. Quand le vent se lève sur le champ, je crois entendre la compagnie répondre à l'appel." if WorldState.flag("relics_buried") \
		else "Dix ans que je garde ce champ. Les nuits sans lune, on y voit des lueurs : les anciens disent que ce sont les âmes qui cherchent leurs noms."
	var lore := _n(nm, "Nous étions soixante sous la bannière du Val. Nous avons tenu le gué toute une journée, jusqu'à ce que la dernière lance se brise. Je suis le seul à être rentré.", [_c("Merci de me l'avoir dit.")])
	return DialogueDB._quest_dialogue(npc, nm, g, [_c("Parlez-moi de la bataille.", "", lore), _c("Je vous laisse veiller.")])


# ------------------------------------------------------------------ moulin de Perrin

static func _perrin(npc: Node, nm: String) -> Dictionary:
	var g := "Écoute le moulin chanter ! Les boulangers de la vallée ne manquent plus de farine, merci à toi." if WorldState.flag("mill_fixed") \
		else "Regarde mes ailes, immobiles... Sans les engrenages, plus de farine. J'ai quand même un peu de pain d'avance."
	return DialogueDB._quest_dialogue(npc, nm, g, _shop_extra())


# ------------------------------------------------------------------ poste de garde du Val

static func _maude(nm: String) -> Dictionary:
	match WorldState.raid_state():
		"active":
			return _n(nm, "À moi ! Des bandits nous attaquent, ils sont encore %d dans la cour ! Tenez la porte, je vous en prie !" % WorldState.raiders_alive(), [_c("Je m'en occupe.")])
		"saved":
			if not WorldState.flag("raid_rewarded"):
				return _n(nm, "Sans vous, le poste était perdu. Le seigneur Roderick saura ce que nous vous devons. En attendant, prenez ceci : une lame d'acier des forges du château, et ma bourse.", [
					_c("Je suis heureux d'avoir aidé.", "raid_reward"),
				])
			return _n(nm, "Le poste tient bon, et les patrouilles sont redoublées. Chaque garde ici connaît votre visage, voyageur.", [_c("Bonne garde.")])
	return _n(nm, "Le poste du Val surveille la route du château. Tout est calme... trop calme. Si vous voyez des feux au crépuscule, accourez : les bandits rôdent.", [_c("J'y penserai.")])


# ------------------------------------------------------------------ champ de foire

static func _jester(nm: String) -> Dictionary:
	return _n(nm, "Approchez, approchez ! Dix pièces d'or pour tourner la roue de Piquet ! Qui gagne de l'or, une potion, ou le Grand Lot... Qui perd rit avec moi !", [
		_c("Tenter ma chance (10 or).", "gamble"),
		_c("Non merci."),
	])


# ------------------------------------------------------------------ actions

static func run(action: String) -> void:
	match action:
		"works_pay":
			if WorldState.works_pay():
				EventBus.notify.emit("Les ouvriers se mettent au travail. Revenez dans %d jours." % WorldState.WORKS_DAYS, 5.0)
			else:
				EventBus.notify.emit("Il vous faut %d pièces d'or." % WorldState.works_next_cost(), 3.0)
		"gamble":
			if not Inventory.spend_gold(10):
				EventBus.notify.emit("Il vous faut 10 pièces d'or.", 3.0)
				return
			var roll := randf()
			if roll < 0.40:
				EventBus.notify.emit("Perdu ! Le bouffon éclate de rire.", 3.0)
			elif roll < 0.70:
				Inventory.add_gold(20)
				EventBus.notify.emit("Gagné ! +20 or", 3.0)
			elif roll < 0.88:
				Inventory.add_gold(35)
				EventBus.notify.emit("Joli lot ! +35 or", 3.0)
			elif roll < 0.97:
				Inventory.add("healing_potion", 1)
				EventBus.notify.emit("Une potion de soin !", 3.0)
			else:
				Inventory.add_gold(120)
				EventBus.notify.emit("LE GRAND LOT ! +120 or", 5.0)
		"raid_reward":
			if not WorldState.flag("raid_rewarded"):
				GameState.flags["raid_rewarded"] = true
				Inventory.add_gold(220)
				Inventory.add("sword_steel", 1)
				EventBus.notify.emit("Récompense du poste : 220 or et une épée d'acier.", 5.0)
