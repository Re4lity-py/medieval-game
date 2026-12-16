class_name DomainManager
extends Node
## Construit le domaine du joueur (V1.5) à l'emplacement trouvé par WorldGen (domain_pos) : panneau « à vendre »,
## puis, après l'achat, abri avec lit, registre et les bâtiments commandés (potager de 6 parcelles, poulailler, verger,
## cuisine, forge, maison). Chargé près du joueur ; reconstruit quand l'état du domaine change.

const SPAWN_DIST := 140.0
const FREE_DIST := 200.0

var wg: WorldGen
var _root: Node3D = null
var _key := ""
var _poll := 0.0


func _ready() -> void:
	if wg == null:
		wg = GameState.worldgen


func centre() -> Vector3:
	var c := wg.domain_pos
	return Vector3(c.x, wg.height_at(c.x, c.y), c.y)


func _state_key() -> String:
	var parts: PackedStringArray = [str(DomainDB.owned()), str(SeasonManager.season)]
	for id in DomainDB.ORDER:
		parts.append(DomainDB.status(id))
	return "|".join(parts)


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 1.5
	var pl := GameState.player
	if pl == null or not GameState.in_game or wg == null or wg.domain_pos == Vector2.INF:
		return
	var d := Vector2(pl.global_position.x, pl.global_position.z).distance_to(wg.domain_pos)
	if _root == null and d < SPAWN_DIST:
		_build()
	elif _root != null and d > FREE_DIST:
		_clear()
	elif _root != null and _state_key() != _key:
		_clear()
		_build()


func _clear() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_key = ""


func _at(local: Vector3) -> Vector3:
	var c := wg.domain_pos
	return Vector3(c.x + local.x, wg.height_at(c.x + local.x, c.y + local.z), c.y + local.z)


func _prop(kind: String, local: Vector3, rot_y: float = 0.0) -> DomainProp:
	var p := DomainProp.new()
	p.setup(kind)
	_root.add_child(p)
	p.global_position = _at(local)
	p.rotation.y = rot_y
	return p


func _build() -> void:
	_key = _state_key()
	_root = Node3D.new()
	_root.name = "Domain"
	add_child(_root)
	var wood := ProcBuildings.mat(Color(0.4, 0.27, 0.16), 0.95)
	var plank := ProcBuildings.mat(Color(0.55, 0.4, 0.25), 0.9)
	var stone := ProcBuildings.mat(Color(0.5, 0.5, 0.52), 0.95)
	var roof := ProcBuildings.mat(Color(0.55, 0.22, 0.16), 0.85)
	if not DomainDB.owned():
		var sign_p := _prop("sign", Vector3(0, 0, 0))
		ProcBuildings._cyl(sign_p, 0.07, 0.08, 2.2, Vector3(0, 1.1, 0), wood, 8)
		ProcBuildings._box(sign_p, Vector3(1.4, 0.7, 0.08), Vector3(0, 2.0, 0), plank)
		return
	# --- abri (lit + registre) ---
	var shelter := _prop("bed", Vector3(0, 0, 0))
	ProcBuildings._box(shelter, Vector3(1.0, 0.35, 2.0), Vector3(0, 0.3, 0), plank)
	ProcBuildings._box(shelter, Vector3(0.9, 0.18, 1.3), Vector3(0, 0.55, 0.3), ProcBuildings.mat(Color(0.8, 0.75, 0.6), 0.9))
	for sx in [-2.0, 2.0]:
		for sz in [-2.2, 2.2]:
			ProcBuildings._cyl(shelter, 0.08, 0.09, 3.0, Vector3(sx, 1.5, sz), wood, 8)
	ProcBuildings._box(shelter, Vector3(4.6, 0.15, 5.0), Vector3(0, 3.05, 0), roof, Vector3(0.0, 0.0, 0.0))
	if DomainDB.built("house"):
		ProcBuildings._box(shelter, Vector3(4.2, 2.9, 0.15), Vector3(0, 1.5, -2.3), plank)
		ProcBuildings._box(shelter, Vector3(0.15, 2.9, 4.4), Vector3(-2.0, 1.5, 0), plank)
		ProcBuildings._box(shelter, Vector3(0.15, 2.9, 4.4), Vector3(2.0, 1.5, 0), plank)
		ProcBuildings._box(shelter, Vector3(4.8, 0.3, 5.2), Vector3(0, 3.25, 0), roof)
	var ledger := _prop("ledger", Vector3(4.0, 0, 3.5))
	ProcBuildings._box(ledger, Vector3(0.9, 0.9, 0.6), Vector3(0, 0.45, 0), wood)
	ProcBuildings._box(ledger, Vector3(0.7, 0.06, 0.45), Vector3(0, 0.95, 0), ProcBuildings.mat(Color(0.9, 0.85, 0.7), 0.9), Vector3(-0.3, 0, 0))
	# --- bâtiments ---
	for id in DomainDB.ORDER:
		if id == "house":
			continue
		var pos: Vector3 = _slot(id)
		match DomainDB.status(id):
			"building":
				var site := _prop("site", pos)
				for sx2 in [-1.2, 1.2]:
					ProcBuildings._cyl(site, 0.07, 0.07, 2.2, Vector3(sx2, 1.1, 0), wood, 6)
				ProcBuildings._box(site, Vector3(2.6, 0.08, 0.08), Vector3(0, 2.0, 0), plank)
			"built":
				_build_one(id, pos, wood, plank, stone, roof)


## Emplacement local de chaque bâtiment autour de l'abri.
func _slot(id: String) -> Vector3:
	match id:
		"garden": return Vector3(-12, 0, 4)
		"henhouse": return Vector3(10, 0, -6)
		"orchard": return Vector3(-4, 0, -14)
		"kitchen": return Vector3(8, 0, 6)
		"forge": return Vector3(12, 0, 0)
	return Vector3.ZERO


func _build_one(id: String, pos: Vector3, wood: Material, plank: Material, stone: Material, roof: Material) -> void:
	match id:
		"garden":
			for ix in 3:
				for iz in 2:
					var local := pos + Vector3((float(ix) - 1.0) * 3.2, 0, (float(iz) - 0.5) * 3.2)
					var plot := FarmPlot.new()
					plot.setup("dom_garden_%d" % (ix * 2 + iz))
					_root.add_child(plot)
					plot.global_position = _at(local)
		"henhouse":
			var h := _prop("henhouse", pos)
			ProcBuildings._box(h, Vector3(2.0, 1.2, 1.4), Vector3(0, 0.8, 0), plank)
			ProcBuildings._box(h, Vector3(2.3, 0.12, 1.7), Vector3(0, 1.5, 0), roof, Vector3(0, 0, 0.15))
			ProcBuildings._box(h, Vector3(0.1, 0.1, 1.2), Vector3(1.4, 0.2, 0), wood)
		"orchard":
			_prop("orchard", pos)
			for i in 4:
				var tp := _at(pos + Vector3((float(i % 2) - 0.5) * 4.5, 0, (float(i / 2) - 0.5) * 4.5))
				var tree := Node3D.new()
				_root.add_child(tree)
				tree.global_position = tp
				ProcBuildings._cyl(tree, 0.13, 0.2, 1.8, Vector3(0, 0.9, 0), wood, 8)
				var leaf: Color = [Color(0.45, 0.68, 0.3), Color(0.3, 0.55, 0.2), Color(0.8, 0.45, 0.15), Color(0.85, 0.88, 0.92)][SeasonManager.season]
				var cm := SphereMesh.new()
				cm.radius = 1.3
				cm.height = 2.2
				ProcBuildings._mesh(tree, cm, Vector3(0, 2.4, 0), ProcBuildings.mat(leaf, 0.9))
				if SeasonManager.season == SeasonManager.Season.SUMMER or SeasonManager.season == SeasonManager.Season.AUTUMN:
					var ap := SphereMesh.new()
					ap.radius = 0.1
					ap.height = 0.2
					for j in 4:
						ProcBuildings._mesh(tree, ap, Vector3(cos(float(j) * 1.6) * 1.1, 2.0 + float(j % 2) * 0.5, sin(float(j) * 1.6) * 1.1), ProcBuildings.mat(Color(0.8, 0.15, 0.1), 0.7))
		"kitchen":
			var k := _prop("kitchen", pos)
			ProcBuildings._box(k, Vector3(2.0, 1.0, 1.2), Vector3(0, 0.5, 0), stone)
			ProcBuildings._box(k, Vector3(0.5, 2.2, 0.5), Vector3(0.6, 1.1, -0.3), stone)
			ProcBuildings._box(k, Vector3(2.4, 0.12, 1.6), Vector3(0, 2.4, 0.2), roof)
		"forge":
			var f := _prop("forge", pos)
			ProcBuildings._box(f, Vector3(1.6, 1.1, 1.2), Vector3(0, 0.55, 0), stone)
			ProcBuildings._box(f, Vector3(0.7, 0.5, 0.4), Vector3(1.3, 0.35, 0), ProcBuildings.mat(Color(0.25, 0.25, 0.28), 0.5))
			ProcBuildings._box(f, Vector3(0.5, 2.4, 0.5), Vector3(-0.5, 1.2, -0.3), stone)
