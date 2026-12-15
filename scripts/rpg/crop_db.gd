class_name CropDB
extends RefCounted
## Cultures (V1.4). Chaque culture : graine, récolte, durée de pousse (jours de jeu « de pleine croissance »),
## saisons où l'on peut semer (plant) et saisons où elle pousse (grow ; facteur par saison).
## Les cultures dorment sous la neige (facteur 0) : elles reprennent au retour de la bonne saison.

const CROPS := {
	"wheat": {"seed": "seed_wheat", "item": "wheat", "name": "Blé", "days": 7.0, "yield": 3,
		"plant": [0, 2], "grow": [1.0, 1.0, 0.8, 0.0]},
	"carrot": {"seed": "seed_carrot", "item": "carrot", "name": "Carottes", "days": 5.0, "yield": 3,
		"plant": [0, 1, 2], "grow": [1.0, 1.0, 0.8, 0.0]},
	"cabbage": {"seed": "seed_cabbage", "item": "cabbage", "name": "Choux", "days": 6.0, "yield": 2,
		"plant": [0, 2, 3], "grow": [1.0, 0.7, 1.0, 0.4]},
	"pumpkin": {"seed": "seed_pumpkin", "item": "pumpkin", "name": "Citrouilles", "days": 8.0, "yield": 2,
		"plant": [0, 1], "grow": [0.5, 1.0, 1.0, 0.0]},
}
const ORDER := ["wheat", "carrot", "cabbage", "pumpkin"]


static func get_crop(id: String) -> Dictionary:
	return CROPS.get(id, {})


static func can_plant(crop_id: String, season: int) -> bool:
	return (CROPS[crop_id]["plant"] as Array).has(season)


## Jour absolu (fractionnaire) : 0 = début du jour 1.
static func abs_day() -> float:
	return float(WorldClock.day - 1) + WorldClock.hour / 24.0


static func season_of(abs_d: float) -> int:
	return int(floor(abs_d / float(SeasonManager.DAYS_PER_SEASON))) % 4


## Progression (en jours de pleine croissance) accumulée entre deux jours absolus.
static func progress(crop_id: String, from_day: float, to_day: float) -> float:
	var grow: Array = CROPS[crop_id]["grow"]
	var total := 0.0
	var d := from_day
	while d < to_day:
		var step := minf(0.25, to_day - d)
		total += step * float(grow[season_of(d)])
		d += step
	return total


## 0..1 (1 = mûre).
static func ripeness(crop_id: String, planted_day: float) -> float:
	return clampf(progress(crop_id, planted_day, abs_day()) / float(CROPS[crop_id]["days"]), 0.0, 1.0)


## Graine à semer : celle dont la saison convient et dont on possède le plus.
static func pick_seed() -> String:
	var best := ""
	var best_n := 0
	for cid in ORDER:
		var seed_id := String(CROPS[cid]["seed"])
		var n := Inventory.count(seed_id)
		if n > best_n and can_plant(cid, SeasonManager.season):
			best = cid
			best_n = n
	return best
