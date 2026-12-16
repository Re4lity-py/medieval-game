extends Node
## Régions (V1.5) : suit la région du joueur (annonce d'entrée, récompense de découverte), fournit les réglages
## d'ambiance mélangés selon sa position (climat, brouillard, teintes, neige) et place les ressources de région.

const NOTIFY_W := 0.55

var current := ""                      # région dominante du joueur ("" = Val d'Aldermere)
var blend: Dictionary = {}             # id -> poids lissé
var _poll := 0.0
var _spots: Dictionary = {}            # id de région -> Array[{id, pos, def}]
var _spots_seed := -1
var _live: Dictionary = {}
var _spawn_t := 0.0


func _ready() -> void:
	for id in RegionDB.IDS:
		blend[id] = 0.0


func region_name(id: String = "") -> String:
	var rid := current if id == "" else id
	return String(RegionDB.REGIONS[rid]["name"]) if rid != "" else "Val d'Aldermere"


func weight(id: String) -> float:
	return float(blend.get(id, 0.0))


# ------------------------------------------------------------------ réglages d'ambiance (lissés)

func temp_offset() -> float:
	var t := 0.0
	for id in RegionDB.IDS:
		t += weight(id) * float(RegionDB.REGIONS[id]["temp"])
	return t


func fog_mult() -> float:
	var m := 1.0
	for id in RegionDB.IDS:
		m = lerpf(m, float(RegionDB.REGIONS[id]["fog"]), weight(id))
	return m


func _mix(base: Color, key: String) -> Color:
	var c := base
	for id in RegionDB.IDS:
		c = c.lerp(RegionDB.REGIONS[id][key] as Color, weight(id))
	return c


func mix_foliage(base: Color) -> Color:
	return _mix(base, "foliage")


func mix_grass(base: Color) -> Color:
	return _mix(base, "grass_tint")


func mix_ground1(base: Color) -> Color:
	return _mix(base, "ground1")


func mix_ground2(base: Color) -> Color:
	return _mix(base, "ground2")


func mix_snow(base: float) -> float:
	var s := base
	for id in RegionDB.IDS:
		s = lerpf(s, maxf(s, float(RegionDB.REGIONS[id]["snow"])), weight(id))
	return s


## Part de « vallée gelée » : la pluie y tombe en neige.
func frozen_weight() -> float:
	return weight("frozen")


# ------------------------------------------------------------------ suivi du joueur

func _process(delta: float) -> void:
	if not GameState.in_game or GameState.player == null:
		return
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.4
		_update_player_region()
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = 1.5
		_stream_resources()


func _update_player_region() -> void:
	var p: Vector3 = GameState.player.global_position
	for id in RegionDB.IDS:
		var target := RegionDB.weight(id, p.x, p.z)
		blend[id] = lerpf(float(blend[id]), target, 0.35)
	var dom := RegionDB.dominant(p.x, p.z)
	var now := String(dom["id"]) if float(dom["w"]) >= NOTIFY_W else ""
	if now != current:
		current = now
		if now != "":
			_announce(now)
		else:
			EventBus.notify.emit("Vous revenez dans le Val d'Aldermere.", 3.5)


func _announce(id: String) -> void:
	var r: Dictionary = RegionDB.REGIONS[id]
	var flag := "region_seen_" + id
	EventBus.notify.emit("Vous entrez dans : %s. %s" % [r["name"], r["desc"]], 7.0)
	if not bool(GameState.flags.get(flag, false)):
		GameState.flags[flag] = true
		Inventory.add_gold(60)
		EventBus.notify.emit("Nouvelle région découverte : %s (+60 or)" % r["name"], 6.0)


func discovered(id: String) -> bool:
	return bool(GameState.flags.get("region_seen_" + id, false))


# ------------------------------------------------------------------ ressources

func _build_spots() -> void:
	var wg: WorldGen = GameState.worldgen
	_spots.clear()
	if wg == null:
		return
	_spots_seed = wg.seed_value
	for id in RegionDB.IDS:
		var r: Dictionary = RegionDB.REGIONS[id]
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id) ^ wg.seed_value
		var list: Array = []
		var tries := 0
		while list.size() < RegionDB.SPOTS_PER_REGION and tries < 400:
			tries += 1
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * float(r["radius"]) * 0.85
			var pos: Vector2 = (r["pos"] as Vector2) + Vector2(cos(a), sin(a)) * d
			if not wg.in_bounds(pos.x, pos.y, 20.0) or wg.site_at(pos.x, pos.y, 1.2) != "":
				continue
			if wg.height_at(pos.x, pos.y) < WorldGen.WATER_LEVEL + 1.0 or wg.slope_at(pos.x, pos.y) > 0.5:
				continue
			var defs: Array = RegionDB.RESOURCES[id]
			var total := 0
			for df in defs:
				total += int(df["weight"])
			var pick := rng.randi() % total
			var chosen: Dictionary = defs[0]
			for df in defs:
				pick -= int(df["weight"])
				if pick < 0:
					chosen = df
					break
			list.append({"id": "rg_%s_%d" % [id, list.size()], "pos": pos, "def": chosen})
		_spots[id] = list


func spot_count(id: String) -> int:
	if _spots_seed != (GameState.worldgen.seed_value if GameState.worldgen != null else -1):
		_build_spots()
	return (_spots.get(id, []) as Array).size()


func _stream_resources() -> void:
	var wg: WorldGen = GameState.worldgen
	var world := GameState.world
	if wg == null or world == null:
		return
	if _spots_seed != wg.seed_value:
		for n in _live.values():
			if is_instance_valid(n):
				n.queue_free()
		_live.clear()
		_build_spots()
	var pp := Vector2(GameState.player.global_position.x, GameState.player.global_position.z)
	for id in RegionDB.IDS:
		for s in _spots.get(id, []):
			var sid: String = s["id"]
			var d := pp.distance_to(s["pos"])
			if d < 90.0 and not _live.has(sid):
				var node := RegionResource.new()
				node.setup(sid, s["def"])
				world.add_child(node)
				var p: Vector2 = s["pos"]
				node.global_position = Vector3(p.x, wg.height_at(p.x, p.y), p.y)
				_live[sid] = node
			elif d > 140.0 and _live.has(sid):
				if is_instance_valid(_live[sid]):
					_live[sid].queue_free()
				_live.erase(sid)
