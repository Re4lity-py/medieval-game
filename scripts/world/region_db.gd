class_name RegionDB
extends RefCounted
## Régions aux environnements distincts (V1.5). Trois zones, en plus du Val d'Aldermere (le monde d'origine), placées
## à des positions fixes loin des villages : marais brumeux, landes arides, vallée gelée. Chaque région change
## l'ambiance (brouillard, climat, teintes du sol / de l'herbe / du feuillage, neige permanente), la végétation
## (VegBuilder) et offre ses propres ressources à cueillir (RegionManager). Fonctions pures : utilisables dans les
## threads de génération de la végétation.

const REGIONS := {
	"marsh": {"name": "Marais de Morne", "pos": Vector2(-250.0, 700.0), "radius": 230.0,
		"desc": "Un marais saturé de brume, d'arbres morts et d'eau stagnante. L'air y est lourd.",
		"temp": 1.0, "fog": 2.4, "tree": 0.55, "grass": 0.9, "rock": 0.6, "snow": 0.0,
		"foliage": Color(0.7, 0.85, 0.6), "grass_tint": Color(0.65, 0.8, 0.55),
		"ground1": Color(0.58, 0.72, 0.5), "ground2": Color(0.68, 0.72, 0.55), "color": Color(0.35, 0.55, 0.35)},
	"landes": {"name": "Hautes Landes", "pos": Vector2(900.0, -700.0), "radius": 260.0,
		"desc": "Des landes rases brûlées par le soleil : bruyère, rochers, quelques arbres secs.",
		"temp": 7.0, "fog": 0.7, "tree": 0.3, "grass": 0.45, "rock": 4.0, "snow": 0.0,
		"foliage": Color(1.3, 1.1, 0.7), "grass_tint": Color(1.35, 1.15, 0.7),
		"ground1": Color(1.25, 1.1, 0.8), "ground2": Color(1.4, 1.2, 0.8), "color": Color(0.85, 0.6, 0.25)},
	"frozen": {"name": "Val Gelé", "pos": Vector2(-780.0, -850.0), "radius": 230.0,
		"desc": "Une vallée figée par un hiver éternel : pins noirs, neige profonde, cristaux de givre.",
		"temp": -14.0, "fog": 1.4, "tree": 0.9, "grass": 0.2, "rock": 1.5, "snow": 1.0,
		"foliage": Color(0.9, 1.0, 1.1), "grass_tint": Color(0.95, 1.0, 1.05),
		"ground1": Color(1.5, 1.6, 1.8), "ground2": Color(1.55, 1.65, 1.85), "color": Color(0.6, 0.8, 1.0)},
}
const IDS := ["marsh", "landes", "frozen"]


## Poids de la région en (x, z) : 1 au cœur, 0 hors région (transition douce sur le tiers extérieur).
static func weight(id: String, x: float, z: float) -> float:
	var r: Dictionary = REGIONS[id]
	var d := Vector2(x, z).distance_to(r["pos"])
	return 1.0 - smoothstep(float(r["radius"]) * 0.62, float(r["radius"]), d)


## Région dominante en (x, z) : {"id": "", "w": 0.0} hors de toute région.
static func dominant(x: float, z: float) -> Dictionary:
	var best := {"id": "", "w": 0.0}
	for id in IDS:
		var w := weight(id, x, z)
		if w > float(best["w"]):
			best = {"id": id, "w": w}
	return best


## Région « tirée au sort » selon son poids, SANS consommer le générateur aléatoire du monde (hachage de x, z) :
## le monde d'origine garde exactement la même végétation.
static func pick(x: float, z: float) -> String:
	var dom := dominant(x, z)
	if float(dom["w"]) <= 0.0:
		return ""
	var roll := fposmod(sin(x * 12.9898 + z * 78.233) * 43758.5453, 1.0)
	return String(dom["id"]) if roll < float(dom["w"]) else ""


static func tree_mult(id: String) -> float:
	return float(REGIONS[id]["tree"]) if id != "" else 1.0


static func grass_mult(id: String) -> float:
	return float(REGIONS[id]["grass"]) if id != "" else 1.0


static func rock_mult(id: String) -> float:
	return float(REGIONS[id]["rock"]) if id != "" else 1.0


# ------------------------------------------------------------------ ressources de région

## id de région -> [{"item", "name", "weight", "color"}]
const RESOURCES := {
	"marsh": [{"item": "swamp_mushroom", "name": "Champignon des marais", "weight": 60, "color": Color(0.55, 0.4, 0.3)},
		{"item": "marsh_herb", "name": "Herbe des marais", "weight": 40, "color": Color(0.35, 0.6, 0.35)}],
	"landes": [{"item": "heath_honey", "name": "Miel de bruyère", "weight": 100, "color": Color(0.95, 0.7, 0.2)}],
	"frozen": [{"item": "frost_crystal", "name": "Cristal de givre", "weight": 35, "color": Color(0.7, 0.9, 1.0)},
		{"item": "winterberry", "name": "Baies d'hiver", "weight": 65, "color": Color(0.75, 0.15, 0.2)}],
}
const SPOTS_PER_REGION := 14
const RESPAWN_DAYS := 3
