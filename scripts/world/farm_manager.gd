class_name FarmManager
extends Node
## Place des champs (V1.4) : chaque village / hameau a un champ de 6 parcelles (3 x 2) en bordure du village,
## à un emplacement déterministe sans maison, route, pente ni eau. Les parcelles ne sont instanciées que près du
## joueur (même principe que FishingManager). Aucun site à déclarer.

const SPAWN_DIST := 110.0
const FREE_DIST := 170.0
const SPACING := 3.2
const FIELD_SITES := ["aldermere", "brookham", "stonefield", "ravenhollow"]

var wg: WorldGen
var fields: Dictionary = {}          # site_id -> centre du champ (Vector2)
var _cands: Array[Dictionary] = []   # {id, pos(Vector2)}
var _live: Dictionary = {}
var _poll := 0.0


func _ready() -> void:
	if wg == null:
		wg = GameState.worldgen
	build_candidates()


func build_candidates() -> void:
	_cands.clear()
	fields.clear()
	if wg == null:
		return
	for sid in FIELD_SITES:
		if not wg.site_by_id.has(sid):
			continue
		var c := _find_field(sid)
		if c == Vector2.INF:
			continue
		fields[sid] = c
		var i := 0
		for ix in 3:
			for iz in 2:
				var p := c + Vector2((float(ix) - 1.0) * SPACING, (float(iz) - 0.5) * SPACING)
				_cands.append({"id": "farm_%s_%d" % [sid, i], "pos": p})
				i += 1


func _cell_ok(p: Vector2) -> bool:
	var half := FarmPlot.SIZE * 0.5 + 1.2
	for off in [Vector2.ZERO, Vector2(half, half), Vector2(-half, half), Vector2(half, -half), Vector2(-half, -half)]:
		var q: Vector2 = p + off
		if wg.in_house(q.x, q.y) or wg.is_near_road(q.x, q.y):
			return false
		if wg.height_at(q.x, q.y) < WorldGen.WATER_LEVEL + 1.0 or wg.slope_at(q.x, q.y) > 0.22:
			return false
	return true


func _find_field(sid: String) -> Vector2:
	var centre: Vector2 = wg.site_pos(sid)
	var rad := float(wg.site_by_id[sid]["radius"])
	var start := float(absi(sid.hash()) % 628) / 100.0
	for frac in [0.62, 0.72, 0.5, 0.82]:
		for k in 24:
			var a := start + float(k) * TAU / 24.0
			var c: Vector2 = centre + Vector2(cos(a), sin(a)) * rad * float(frac)
			var ok := true
			for ix in 3:
				for iz in 2:
					var p: Vector2 = c + Vector2((float(ix) - 1.0) * SPACING, (float(iz) - 0.5) * SPACING)
					if not _cell_ok(p):
						ok = false
						break
				if not ok:
					break
			if ok and wg.site_at(c.x, c.y, 1.0) == sid:
				return c
	return Vector2.INF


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
		var d := pp.distance_to(c["pos"])
		if d < SPAWN_DIST and not _live.has(id):
			_spawn(c)
		elif d > FREE_DIST and _live.has(id):
			var f: FarmPlot = _live[id]
			if is_instance_valid(f):
				f.queue_free()
			_live.erase(id)


func _spawn(c: Dictionary) -> void:
	var p: Vector2 = c["pos"]
	var plot := FarmPlot.new()
	plot.setup(String(c["id"]))
	add_child(plot)
	plot.global_position = Vector3(p.x, wg.height_at(p.x, p.y), p.y)
	_live[String(c["id"])] = plot


func plot_count() -> int:
	return _cands.size()
