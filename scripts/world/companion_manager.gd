class_name CompanionManager
extends Node
## Place les compagnons (V1.6) : au village tant qu'ils ne sont pas recrutés (instanciés près du joueur seulement),
## et auprès du joueur une fois recrutés (aussi après un chargement). Hôte / solo uniquement.

const SPAWN_DIST := 160.0
const FREE_DIST := 230.0

var wg: WorldGen
var _live: Dictionary = {}          # id -> Companion
var _poll := 1.0


func _ready() -> void:
	if wg == null:
		wg = GameState.worldgen


func home_pos(id: String) -> Vector3:
	var c: Vector2 = wg.site_pos(String(CompanionDB.def(id)["site"]))
	var p := c + Vector2(4.5, 5.5)
	return Vector3(p.x, wg.height_at(p.x, p.y), p.y)


func get_companion(id: String) -> Companion:
	var c = _live.get(id)
	return c if c != null and is_instance_valid(c) else null


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 1.5
	var pl := GameState.player as Node3D
	if pl == null or not GameState.in_game or wg == null or NetManager.is_client():
		return
	var pp := Vector2(pl.global_position.x, pl.global_position.z)
	for id in CompanionDB.IDS:
		var comp := get_companion(id)
		if comp == null:
			_live.erase(id)
		var party := Companions.in_party(id)
		var hp := home_pos(id)
		var d := pp.distance_to(Vector2(hp.x, hp.z))
		if comp == null:
			if party:
				_spawn(id, pl.global_position + Vector3(2.5, 0.0, 2.5), true)
			elif d < SPAWN_DIST:
				_spawn(id, hp, false)
		elif not party and d > FREE_DIST and pp.distance_to(Vector2(comp.global_position.x, comp.global_position.z)) > FREE_DIST:
			comp.queue_free()
			_live.erase(id)


func _spawn(id: String, pos: Vector3, near_player: bool) -> void:
	var c := Companion.new()
	c.setup_comp(id, home_pos(id))
	add_child(c)
	var p := pos
	c.global_position = Vector3(p.x, wg.height_at(p.x, p.z), p.z)
	_live[id] = c
