class_name WreckManager
extends Node
## Épaves et secrets de la rivière (V1.6). Des sites déterministes (même monde = mêmes épaves) sont répartis le long
## du lit de la rivière, là où l'eau est assez profonde. Chacun a une épave, un coffre englouti et quelques
## trouvailles ; ils ne sont instanciés qu'à proximité du joueur. Découvrir une épave rapporte de l'or ;
## toutes les découvrir offre un bonus. La première épave cache l'anneau du capitaine (histoire d'Isolde).

const SPACING := 210.0
const SPAWN_DIST := 130.0
const FREE_DIST := 190.0
const DISCOVER_DIST := 11.0
const MIN_DEPTH := 1.7                 # profondeur minimale au centre de l'épave

const NAMES := ["La Dame de Brume", "Le Gros-Sel", "Pont des Soupirs", "Le Veilleur", "L'Hirondelle", "La Charrette Noyée"]
const LORE := {
	"barque": "Une barque de pêche retournée. Des initiales gravées dans le bois : « E. V. ».",
	"marchand": "Un marchand de sel brisé sur un banc de pierre. Sa cargaison n'a jamais refait surface.",
	"pont": "Les piles d'un pont jamais achevé. On dit que des voix s'y mêlent au courant.",
	"statue": "Une statue d'un âge oublié, tournée vers l'amont. Elle veille encore.",
}
const KINDS := ["barque", "marchand", "pont", "statue"]
const FIND_POOL := [
	{"item": "pearl", "n": 1, "color": Color(0.95, 0.95, 1.0)},
	{"item": "old_coin", "n": 3, "color": Color(0.95, 0.8, 0.3)},
	{"item": "pearl", "n": 2, "color": Color(0.9, 0.95, 1.0)},
	{"item": "ancient_idol", "n": 1, "color": Color(0.5, 0.95, 0.85)},
]

var wg: WorldGen
var _sites: Array[Dictionary] = []
var _live: Dictionary = {}              # id -> Node3D
var _poll := 0.0


func _ready() -> void:
	if wg == null:
		wg = GameState.worldgen
	_build_sites()


func site_count() -> int:
	return _sites.size()


func sites() -> Array[Dictionary]:
	return _sites


static func seen() -> Dictionary:
	if not GameState.flags.has("wreck_seen"):
		GameState.flags["wreck_seen"] = {}
	return GameState.flags["wreck_seen"]


func seen_count() -> int:
	return seen().size()


## Point le plus profond autour de (x, z) dans la largeur de la rivière, ou Vector2.INF.
func _deep_spot(x: float, z: float, spread: float, min_depth: float) -> Vector2:
	var best := Vector2.INF
	var best_h := 1e9
	var dx := -spread
	while dx <= spread:
		var h := wg.height_at(x + dx, z)
		if h < best_h:
			best_h = h
			best = Vector2(x + dx, z)
		dx += 1.0
	if best_h > WorldGen.WATER_LEVEL - min_depth:
		return Vector2.INF
	return best


func _build_sites() -> void:
	_sites.clear()
	if wg == null:
		return
	var z := WorldGen.WORLD_MIN + 150.0
	var i := 0
	while z < WorldGen.WORLD_MAX - 150.0:
		var zz := z + float((i * 53) % 41) - 20.0
		z += SPACING
		var idx := i
		i += 1
		if WorldGen.ford_factor(zz) > 0.05:
			continue
		var rx := WorldGen.river_x(zz)
		var c := _deep_spot(rx, zz, 3.0, MIN_DEPTH)
		if c == Vector2.INF or not wg.in_bounds(c.x, c.y, 60.0) or wg.site_at(c.x, c.y, 1.4) != "":
			continue
		# le lit doit rester sous l'eau de part et d'autre (coque entière immergée)
		if wg.height_at(c.x - 4.0, c.y) > WorldGen.WATER_LEVEL - 0.6 or wg.height_at(c.x + 4.0, c.y) > WorldGen.WATER_LEVEL - 0.6:
			continue
		var id := "wreck_%d" % idx
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id) ^ wg.seed_value
		var finds: Array = []
		var fi := 0
		var tries := 0
		while fi < 3 and tries < 60:
			tries += 1
			var p := _deep_spot(c.x + rng.randf_range(-3.0, 3.0), c.y + rng.randf_range(-9.0, 9.0), 2.0, 1.2)
			if p == Vector2.INF or p.distance_to(c) < 2.5:
				continue
			var def: Dictionary = FIND_POOL[rng.randi() % FIND_POOL.size()]
			finds.append({"id": "%s_f%d" % [id, fi], "pos": p, "item": def["item"], "n": def["n"], "color": def["color"]})
			fi += 1
		if _sites.is_empty() and not finds.is_empty():
			var f0: Dictionary = finds[0]            # première épave : l'anneau du capitaine
			f0["item"] = "captain_ring"
			f0["n"] = 1
			f0["color"] = Color(1.0, 0.85, 0.4)
		_sites.append({"id": id, "pos": c, "kind": KINDS[_sites.size() % KINDS.size()], "name": NAMES[_sites.size() % NAMES.size()],
			"finds": finds, "yaw": rng.randf() * TAU})


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 1.0
	var pl := GameState.player
	if pl == null or not GameState.in_game or wg == null:
		return
	var pp := Vector2(pl.global_position.x, pl.global_position.z)
	for s in _sites:
		var id: String = s["id"]
		var d := pp.distance_to(s["pos"])
		if d < SPAWN_DIST and not _live.has(id):
			_spawn(s)
		elif d > FREE_DIST and _live.has(id):
			if is_instance_valid(_live[id]):
				_live[id].queue_free()
			_live.erase(id)
		if d < DISCOVER_DIST and pl.global_position.y < WorldGen.WATER_LEVEL + 0.5:
			discover(id)


## Marque l'épave comme découverte (une seule fois) et verse la récompense.
func discover(id: String) -> bool:
	if seen().has(id):
		return false
	var s := _find(id)
	if s.is_empty():
		return false
	seen()[id] = WorldClock.day
	Inventory.add_gold(25)
	EventBus.notify.emit("Épave découverte : %s (%d/%d). %s (+25 or)" % [s["name"], seen_count(), _sites.size(), LORE[s["kind"]]], 8.0)
	if seen_count() == _sites.size() and not bool(GameState.flags.get("wreck_all", false)):
		GameState.flags["wreck_all"] = true
		Inventory.add("relic_shard", 2)
		Inventory.add_gold(150)
		EventBus.notify.emit("Toutes les épaves de la rivière sont connues : +150 or et 2 éclats de relique.", 7.0)
	return true


func _find(id: String) -> Dictionary:
	for s in _sites:
		if s["id"] == id:
			return s
	return {}


func _at(p: Vector2) -> Vector3:
	return Vector3(p.x, wg.height_at(p.x, p.y), p.y)


func _spawn(s: Dictionary) -> void:
	var root := Node3D.new()
	root.name = String(s["id"])
	add_child(root)
	_live[String(s["id"])] = root
	var c: Vector2 = s["pos"]
	root.global_position = _at(c)
	root.rotation.y = float(s["yaw"])
	_build_wreck(root, String(s["kind"]))
	# coffre englouti, un peu à l'écart de la coque
	var chest := LootChest.new()
	chest.setup("wreck_chest_" + String(s["id"]), 1)
	root.add_child(chest)
	chest.position = Vector3(2.6, 0.0, 1.2)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.4, 0.85, 0.9)
	glow.light_energy = 0.8
	glow.omni_range = 7.0
	glow.position = Vector3(1.5, 1.4, 0.5)
	root.add_child(glow)
	for f in s["finds"]:
		var node := SunkenFind.new()
		node.setup(String(f["id"]), String(f["item"]), int(f["n"]), f["color"])
		root.add_child(node)
		node.global_position = _at(f["pos"])


func _build_wreck(root: Node3D, kind: String) -> void:
	var wood := ProcBuildings.mat(Color(0.26, 0.2, 0.15), 0.95)
	var wood2 := ProcBuildings.mat(Color(0.34, 0.27, 0.2), 0.95)
	var stone := ProcBuildings.mat(Color(0.42, 0.44, 0.45), 0.95)
	var algae := ProcBuildings.mat(Color(0.2, 0.38, 0.22), 1.0)
	match kind:
		"barque":
			_box(root, Vector3(4.2, 0.5, 1.5), Vector3(0, 0.35, 0), wood, Vector3(0, 0, 0.35))
			_box(root, Vector3(3.6, 0.1, 1.2), Vector3(0, 0.65, 0), wood2, Vector3(0, 0, 0.35))
			for k in 4:
				_box(root, Vector3(0.1, 0.8, 1.5), Vector3(-1.4 + k * 0.95, 0.55, 0), wood2, Vector3(0, 0, 0.35))
			_cyl(root, 0.07, 2.6, Vector3(0.6, 0.55, -1.2), wood2, Vector3(1.5, 0.4, 0.0))
		"marchand":
			_box(root, Vector3(7.0, 0.9, 2.4), Vector3(0, 0.45, 0), wood, Vector3(0, 0, -0.12))
			_box(root, Vector3(1.8, 0.9, 2.2), Vector3(-2.6, 1.15, 0), wood2, Vector3(0, 0, -0.12))
			_cyl(root, 0.1, 4.2, Vector3(1.2, 1.6, 0.2), wood2, Vector3(0.0, 0.0, 1.2))
			for k in 3:
				_cyl(root, 0.32, 0.55, Vector3(2.4 + k * 0.1, 0.3, -2.0 + k * 0.7), wood2, Vector3.ZERO)
		"pont":
			for k in 3:
				_box(root, Vector3(0.9, 2.6, 0.9), Vector3(k * 2.6 - 2.6, 1.2, 0), stone, Vector3.ZERO)
			_box(root, Vector3(6.2, 0.4, 1.2), Vector3(0.3, 0.2, 0.9), stone, Vector3(0.0, 0.2, 0.25))
			_box(root, Vector3(2.4, 0.35, 1.2), Vector3(-1.2, 2.0, 0.2), stone, Vector3(0.0, 0.0, 0.6))
		"statue":
			_box(root, Vector3(1.4, 0.7, 1.4), Vector3(0, 0.35, 0), stone, Vector3.ZERO)
			var cm := CapsuleMesh.new()
			cm.radius = 0.35
			cm.height = 1.8
			ProcBuildings._mesh(root, cm, Vector3(0, 1.45, 0), stone, Vector3(0.25, 0, 0.1))
			var hm := SphereMesh.new()
			hm.radius = 0.26
			hm.height = 0.52
			ProcBuildings._mesh(root, hm, Vector3(0.2, 2.5, 0.15), stone)
			var glow := OmniLight3D.new()
			glow.light_color = Color(0.4, 1.0, 0.85)
			glow.light_energy = 1.2
			glow.omni_range = 6.0
			glow.position = Vector3(0, 1.6, 0.6)
			root.add_child(glow)
	for k in 5:                               # algues
		_cyl(root, 0.05, 1.3, Vector3(sin(float(k) * 1.9) * 1.8, 0.65, cos(float(k) * 2.3) * 1.2), algae, Vector3(0.1 * k, 0, 0.12))
	# collision simple : l'épave n'est pas traversable
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.4, 0.9, 1.4)
	cs.shape = shape
	cs.position = Vector3(0, 0.45, 0)
	body.add_child(cs)
	root.add_child(body)


func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot: Vector3) -> void:
	var bm := BoxMesh.new()
	bm.size = size
	ProcBuildings._mesh(parent, bm, pos, m, rot)


func _cyl(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, rot: Vector3) -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	ProcBuildings._mesh(parent, cm, pos, m, rot)
