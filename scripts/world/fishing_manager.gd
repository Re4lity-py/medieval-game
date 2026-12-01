class_name FishingManager
extends Node
## Place des coins de pêche le long de la rivière (déterministes : même monde = mêmes coins) et ne les
## instancie que près du joueur (streaming simple, toutes les 1,5 s). Aucun site à déclarer.

const SPACING := 85.0            # un candidat tous les 85 m le long de la rivière (en z)
const SPAWN_DIST := 160.0
const FREE_DIST := 230.0

var wg: WorldGen
var _cands: Array[Dictionary] = []
var _live: Dictionary = {}       # id -> FishingSpot
var _poll := 0.0


func _ready() -> void:
	if wg == null:
		wg = GameState.worldgen
	_build_candidates()


func _build_candidates() -> void:
	_cands.clear()
	if wg == null:
		return
	var z := WorldGen.WORLD_MIN + 120.0
	var i := 0
	while z < WorldGen.WORLD_MAX - 120.0:
		var jitter := float((i * 37) % 23) - 11.0
		var zz := z + jitter
		var side := 1.0 if (i % 2 == 0) else -1.0
		var rx := WorldGen.river_x(zz)
		i += 1
		z += SPACING
		if WorldGen.ford_factor(zz) > 0.25:        # pas dans les gués (trop peu profond)
			continue
		# on part du centre de la rivière et on remonte la berge jusqu'au premier point émergé
		var edge_d := -1.0
		var d := 2.0
		while d < 22.0:
			if wg.height_at(rx + side * d, zz) > WorldGen.WATER_LEVEL + 0.45:
				edge_d = d
				break
			d += 0.5
		if edge_d < 0.0:
			continue
		var bank := Vector2(rx + side * (edge_d + 0.6), zz)
		var water := Vector2(rx + side * maxf(1.0, edge_d - 3.0), zz)
		if not wg.in_bounds(bank.x, bank.y, 60.0):
			continue
		if wg.site_at(bank.x, bank.y, 1.3) != "":   # pas dans un village / château
			continue
		if wg.height_at(water.x, water.y) > WorldGen.WATER_LEVEL - 0.2:   # il faut de l'eau devant le ponton
			continue
		_cands.append({"id": "fish_%d" % i, "bank": bank, "water": water, "side": side})


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 1.5
	var pl := GameState.player
	if pl == null or not GameState.in_game or wg == null:
		return
	var pp := Vector2(pl.global_position.x, pl.global_position.z)
	for c in _cands:
		var id: String = c["id"]
		var d := pp.distance_to(c["bank"])
		if d < SPAWN_DIST and not _live.has(id):
			_spawn(c)
		elif d > FREE_DIST and _live.has(id):
			var s: FishingSpot = _live[id]
			if is_instance_valid(s):
				s.queue_free()
			_live.erase(id)


func _spawn(c: Dictionary) -> void:
	var bank: Vector2 = c["bank"]
	var water: Vector2 = c["water"]
	var spot := FishingSpot.new()
	spot.setup(String(c["id"]), Vector3(water.x, WorldGen.WATER_LEVEL, water.y))
	add_child(spot)
	spot.global_position = Vector3(bank.x, wg.height_at(bank.x, bank.y), bank.y)
	# le ponton fait face à l'eau
	var to_water := Vector3(water.x - bank.x, 0.0, water.y - bank.y)
	spot.rotation.y = atan2(to_water.x, to_water.z)
	_live[String(c["id"])] = spot


## Coins de pêche (pour la carte / l'aide) : positions monde.
func spot_positions() -> Array:
	var out: Array = []
	for c in _cands:
		out.append(c["bank"])
	return out
