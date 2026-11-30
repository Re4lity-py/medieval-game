extends Node
## Événements qui font avancer le monde : chaque jour qui passe (et certains moments de la soirée) peut changer
## l'état des lieux « vivants » (voir WorldState). Les effets sont persistants (GameState.flags / stocks).
##   - caravane au Relais du Gué (2 jours sur 6) et foire au Champ de Foire (2 jours sur 8) : annoncées par un crieur
##   - chantier de Saint-Éloi : les ouvriers avancent 2 jours après chaque financement
##   - mine de Hautepierre rouverte : la forge de Gareth reçoit du fer chaque jour
##   - moulin de Perrin réparé : les marchands reçoivent du pain chaque jour
##   - attaque du poste de garde à partir du jour 8 : défendu (kill des 4 bandits) ou perdu

var _poll := 0.0
var _last_day := -1


func _ready() -> void:
	EventBus.day_changed.connect(_on_day_changed)


func reset() -> void:
	_last_day = -1


func _site(poi_id: String) -> Dictionary:
	var wg = GameState.worldgen
	if wg == null:
		return {}
	return wg.site_by_id.get(poi_id, {})


func _news(text: String) -> void:
	EventBus.notify.emit("Nouvelles du royaume : " + text, 7.0)


func _on_day_changed(d: int) -> void:
	if not GameState.in_game or GameState.worldgen == null:
		return
	_last_day = d
	# --- caravane
	var relay := _site("poi_relay_0")
	if not relay.is_empty():
		if WorldState.caravan_present(d) and not WorldState.caravan_present(d - 1):
			_news("une caravane de marchands s'est installée au %s." % relay["name"])
		elif WorldState.caravan_present(d - 1) and not WorldState.caravan_present(d):
			_news("la caravane a repris la route.")
	# --- foire
	var fair := _site("poi_fairground_0")
	if not fair.is_empty():
		if WorldState.fair_present(d) and not WorldState.fair_present(d - 1):
			_news("la foire est ouverte au %s ! Jeux, étals et bouffon pendant deux jours." % fair["name"])
		elif WorldState.fair_present(d - 1) and not WorldState.fair_present(d):
			_news("la foire est terminée.")
	# --- chantier
	var works := _site("poi_buildsite_0")
	if not works.is_empty() and WorldState.works_stage() < WorldState.works_target():
		if d >= int(GameState.flags.get("works_day", d)) + WorldState.WORKS_DAYS:
			var st := WorldState.works_stage() + 1
			GameState.flags["works_stage"] = st
			GameState.flags["works_day"] = d
			match st:
				1: _news("les fondations de la chapelle de Saint-Éloi sont posées.")
				2: _news("les murs de la chapelle de Saint-Éloi sont montés.")
				3:
					GameState.flags["chapel_done"] = true
					_news("la chapelle de Saint-Éloi est achevée ! Les cloches ont sonné.")
	# --- approvisionnements
	if WorldState.flag("mine_reopened"):
		_restock("smith_gareth", "iron_ingot", 1, 8)
		_restock("smith_gareth", "coal", 3, 40)
		_restock("miner_brann", "iron_ore", 2, 30)
	if WorldState.flag("mill_fixed"):
		for m in ["merchant_brenna", "merchant_otto", "merchant_lina", "relay_keeper"]:
			_restock(m, "bread", 3, 25)


func _restock(merchant_id: String, item: String, n: int, cap: int) -> void:
	var stock := ItemDB.get_stock(merchant_id)
	stock[item] = mini(int(stock.get(item, 0)) + n, cap)


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 1.0
	if not GameState.in_game or GameState.worldgen == null:
		return
	_update_raid()


## Attaque du poste de garde : déclenchée le soir du jour 8, résolue par le joueur ou par le temps.
func _update_raid() -> void:
	if _site("poi_outpost_0").is_empty():
		return
	var st := WorldState.raid_state()
	match st:
		"none":
			if WorldClock.day >= WorldState.RAID_DAY and WorldClock.hour >= 18.0:
				GameState.flags["raid_state"] = "active"
				GameState.flags["raid_day"] = WorldClock.day
				_news("des bandits attaquent le %s ! Les gardes tiennent encore." % _site("poi_outpost_0")["name"])
		"active":
			if WorldState.raiders_alive() == 0:
				GameState.flags["raid_state"] = "saved"
				_news("le %s est sauvé : les bandits sont en fuite." % _site("poi_outpost_0")["name"])
			elif WorldClock.day >= int(GameState.flags.get("raid_day", 0)) + 2 and WorldClock.hour >= 6.0:
				GameState.flags["raid_state"] = "lost"
				_news("le %s est tombé aux mains des bandits." % _site("poi_outpost_0")["name"])
		"lost":
			if WorldState.raiders_alive() == 0:
				GameState.flags["raid_state"] = "saved"
				_news("le %s a été repris aux bandits !" % _site("poi_outpost_0")["name"])


## Texte du panneau du champ de foire (appelé dynamiquement par PoiObject).
func fair_board_text() -> String:
	if WorldState.fair_present():
		return "La foire est ouverte ! Jeux, étals et bouffon, jusqu'au jour %d." % (WorldState.fair_next_day() + 1)
	var next := WorldState.fair_next_day()
	return "Prochaine foire : jour %d (dans %d jour%s)." % [next, next - WorldClock.day, "s" if next - WorldClock.day > 1 else ""]
