class_name Companion
extends Npc
## Compagnon PNJ (V1.6) : au village tant qu'il n'est pas recruté, puis suit le joueur et combat les hostiles
## proches (voir CompanionDB pour le style de chacun, Companions pour l'état). Invulnérable.

const FOLLOW_DIST := 3.6
const TELEPORT_DIST := 48.0
const FOE_RADIUS := 17.0

var comp_id := ""
var _atk_t := 0.0


func setup_comp(id: String, pos: Vector3) -> void:
	comp_id = id
	var d := CompanionDB.def(id)
	setup({"id": Companions.npc_id(id), "name": d["name"], "role": d["role"], "faction": "village"}, d["site"], pos, pos, pos)


func _ready() -> void:
	super._ready()
	health.invulnerable = true


func _look() -> Dictionary:
	var d := CompanionDB.def(comp_id)
	return {"kind": d["kind"], "right": d["right"], "left": d["left"], "head": d["head"], "cape": d["cape"], "height": d["height"]}


func _scheduled_target() -> Vector3:
	if comp_id != "" and Companions.in_party(comp_id) and GameState.player != null and is_instance_valid(GameState.player):
		return GameState.player.global_position
	return home


func get_prompt() -> String:
	return "Parler à %s" % display_name


func _routine_step(dt: float) -> void:
	if comp_id == "" or not Companions.in_party(comp_id):
		super._routine_step(dt)
		return
	if _inside:
		_inside = false
		visible = true
		_shape.disabled = false
	var pl := GameState.player as Node3D
	if pl == null or not is_instance_valid(pl):
		return
	_atk_t = maxf(0.0, _atk_t - dt)
	var d_pl := _flat_dist(pl.global_position)
	if d_pl > TELEPORT_DIST:
		teleport_near(pl)
		return
	var foe := _find_foe(pl)
	if foe != null:
		var def := CompanionDB.def(comp_id)
		var reach: float = float(def["range"])
		var d := _flat_dist(foe.global_position)
		if d > reach:
			_move_toward(foe.global_position, CHASE_SPEED, dt)
			_state = "walk"
		else:
			_state = "idle"
			var to := foe.global_position - global_position
			_yaw = atan2(-to.x, -to.z)
			_visual.rotation.y = _yaw
			if _atk_t <= 0.0:
				_attack(foe, def)
		return
	if d_pl > FOLLOW_DIST:
		_move_toward(pl.global_position, CHASE_SPEED * 0.85 if d_pl > 9.0 else 3.0, dt)
		_state = "walk"
	else:
		_state = "idle"


func teleport_near(pl: Node3D) -> void:
	var a := randf() * TAU
	var p := pl.global_position + Vector3(cos(a), 0.0, sin(a)) * 3.0
	global_position = Vector3(p.x, GameState.height_at(p.x, p.z), p.z)


func _find_foe(pl: Node3D) -> Npc:
	var best: Npc = null
	var bd := 1e9
	for n in get_tree().get_nodes_in_group("hostile_npcs"):
		var h := n as Npc
		if h == null or not is_instance_valid(h) or h.is_dead or h.puppet:
			continue
		var dp := Vector2(h.global_position.x - pl.global_position.x, h.global_position.z - pl.global_position.z).length()
		if dp > FOE_RADIUS:
			continue
		var d := _flat_dist(h.global_position)
		if d < bd:
			bd = d
			best = h
	return best


func _attack(foe: Npc, def: Dictionary) -> void:
	_atk_t = float(def["cooldown"])
	if _char != null:
		CharacterLib.play(_char, "1H_Melee_Attack_Slice_Horizontal", 0.08, 1.7)
		_anim_lock = 0.6
	foe.health.take_damage(float(def["dmg"]) * randf_range(0.85, 1.15), self)
	foe._aggro = true
	AudioManager.play("hit")
	if foe.is_dead:
		Companions.add_trust(comp_id, Companions.TRUST_PER_KILL)
