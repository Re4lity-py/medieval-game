extends Node
## Événements saisonniers (V1.5) : une fête par saison à Aldermere, en plus de la foire et de la caravane.
## Pendant la fête : décorations et lanternes, marché spécial (marchand de la fête, produits rares),
## villageois rassemblés sur la place, prix de saison, et un concours (un lot par fête et par année).
## Calendrier : jour de la saison (1..12), voir FESTIVALS. Décor et marchand : FestivalManager.

const SITE := "aldermere"

const FESTIVALS := {
	"semailles": {"season": 0, "start": 7, "end": 8, "name": "Fête des Semailles",
		"desc": "Les villageois bénissent les champs. Guirlandes, gâteaux au miel, graines à prix doux.",
		"contest": "Concours du plus beau légume", "contest_items": ["carrot", "cabbage", "pumpkin"],
		"color": Color(0.95, 0.55, 0.7), "stock": {"honey_cake": 8, "garland": 4, "seed_wheat": 10, "seed_carrot": 10, "seed_cabbage": 8, "seed_pumpkin": 6}},
	"ete": {"season": 1, "start": 4, "end": 5, "name": "Fête de l'Été",
		"desc": "Tournoi, limonade fraîche et banquet en plein air sur la place.",
		"contest": "Concours de pêche", "contest_items": ["trout", "carp", "pike", "golden_carp"],
		"color": Color(0.98, 0.82, 0.25), "stock": {"lemonade": 10, "honey_cake": 6, "arrow": 40, "garland": 3}},
	"moissons": {"season": 2, "start": 9, "end": 10, "name": "Fête des Moissons",
		"desc": "Les récoltes sont rentrées : cidre, citrouilles et danses autour des gerbes.",
		"contest": "Concours de la plus belle citrouille", "contest_items": ["pumpkin"],
		"color": Color(0.95, 0.5, 0.15), "stock": {"cider": 10, "apple": 10, "pumpkin": 6, "flour": 8, "garland": 3}},
	"solstice": {"season": 3, "start": 3, "end": 4, "name": "Veillée du Solstice",
		"desc": "La plus longue nuit : vin chaud, feux et contes. On s'offre des présents.",
		"contest": "Concours de cuisine", "contest_items": ["vegetable_soup", "grilled_trout", "fish_stew", "pumpkin_pie", "apple_tart"],
		"color": Color(0.7, 0.85, 1.0), "stock": {"mulled_wine": 10, "bread": 10, "cheese": 6, "garland": 3}},
}

var _last_active := ""


func _ready() -> void:
	EventBus.day_changed.connect(_on_day_changed)


func year() -> int:
	return (WorldClock.day - 1) / (SeasonManager.DAYS_PER_SEASON * 4)


## Id de la fête en cours ("" sinon).
func active() -> String:
	var dis := (WorldClock.day - 1) % SeasonManager.DAYS_PER_SEASON + 1
	for id in FESTIVALS.keys():
		var f: Dictionary = FESTIVALS[id]
		if int(f["season"]) == SeasonManager.season and dis >= int(f["start"]) and dis <= int(f["end"]):
			return id
	return ""


func info(id: String) -> Dictionary:
	return FESTIVALS.get(id, {})


## Prochaine fête : {"id", "in_days"}.
func next_festival() -> Dictionary:
	var best := {}
	var best_d := 1 << 30
	for id in FESTIVALS.keys():
		var f: Dictionary = FESTIVALS[id]
		for yr in 2:
			var abs_start: int = (year() + yr) * SeasonManager.DAYS_PER_SEASON * 4 + int(f["season"]) * SeasonManager.DAYS_PER_SEASON + int(f["start"])
			var d: int = abs_start - WorldClock.day
			if d >= 0 and d < best_d:
				best_d = d
				best = {"id": id, "in_days": d}
	return best


## Les villageois de ce lieu se rassemblent-ils sur la place ?
func gathers(site_id: String, role: String) -> bool:
	if site_id != SITE or active() == "":
		return false
	if role == "guard" or role == "bandit" or role == "merchant" or role == "innkeeper":
		return false
	return WorldClock.hour >= 10.0 and WorldClock.hour < 22.0


## Multiplicateur de prix de saison (appelé par Economy.world_mult).
func price_mult(item_id: String) -> float:
	match active():
		"semailles":
			if item_id.begins_with("seed_"):
				return 0.8
		"ete":
			if Economy.category(item_id) == "gear":
				return 0.92
		"moissons":
			if Economy.category(item_id) == "food":
				return 0.9
		"solstice":
			if item_id == "mulled_wine" or item_id == "bread":
				return 0.85
	return 1.0


func _on_day_changed(_d: int) -> void:
	if not GameState.in_game:
		return
	var now := active()
	if now == _last_active:
		return
	if _last_active != "" and now == "":
		EventBus.notify.emit("Nouvelles du royaume : %s est terminée." % String(FESTIVALS[_last_active]["name"]), 5.0)
	if now != "":
		var f: Dictionary = FESTIVALS[now]
		EventBus.notify.emit("Nouvelles du royaume : %s à Aldermere ! %s" % [f["name"], f["desc"]], 8.0)
		reset_vendor_stock(now)
	_last_active = now


func sync_after_load() -> void:
	_last_active = active()


func reset_vendor_stock(id: String) -> void:
	var all: Dictionary = GameState.flags.get("stock", {})
	all["festival_vendor"] = (FESTIVALS[id]["stock"] as Dictionary).duplicate()
	GameState.flags["stock"] = all


# ------------------------------------------------------------------ concours

func contest_flag(id: String) -> String:
	return "fest_%s_y%d" % [id, year()]


func contest_done(id: String) -> bool:
	return bool(GameState.flags.get(contest_flag(id), false))


## Meilleur objet de concours en poche, "" sinon.
func best_entry(id: String) -> String:
	var best := ""
	var best_v := -1
	for item in FESTIVALS[id]["contest_items"]:
		if Inventory.has(String(item)):
			var v := ItemDB.get_item(String(item)).value
			if v > best_v:
				best_v = v
				best = String(item)
	return best


## Participation au concours : récompense en or selon la valeur de l'objet, +amitié avec le village.
func run_contest() -> void:
	var id := active()
	if id == "":
		return
	var f: Dictionary = FESTIVALS[id]
	if contest_done(id):
		EventBus.notify.emit("Vous avez déjà concouru cette année : le jury vous applaudit encore.", 4.0)
		return
	var entry := best_entry(id)
	if entry == "":
		var names: PackedStringArray = []
		for item in f["contest_items"]:
			names.append(ItemDB.get_item(String(item)).display_name.to_lower())
		EventBus.notify.emit("%s : apportez %s." % [f["contest"], " ou ".join(names)], 5.0)
		return
	var it := ItemDB.get_item(entry)
	Inventory.remove(entry, 1)
	var prize := it.value * 4 + 40
	Inventory.add_gold(prize)
	GameState.flags[contest_flag(id)] = true
	NpcMemory.add_site_rep(SITE, 6)
	EventBus.notify.emit("%s : %s remporte le jury ! +%d or et l'estime du village." % [f["contest"], it.display_name, prize], 6.0)
	AudioManager.play("pickup")
