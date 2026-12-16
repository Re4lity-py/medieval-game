class_name FestivalManager
extends Node
## Décor et marché des fêtes de saison (V1.5) : quand une fête est en cours (SeasonalEvents) et que le joueur est
## près d'Aldermere, on dresse des mâts à bannières et lanternes autour de la place, deux étals et le marchand de la
## fête (PNJ « festival_vendor », boutique spéciale + concours). Tout disparaît à la fin de la fête.

const SPAWN_DIST := 170.0
const FREE_DIST := 230.0

var wg: WorldGen
var _decor: Node3D = null
var _vendor: Npc = null
var _lights: Array[OmniLight3D] = []
var _shown := ""
var _poll := 0.0
var _light_t := 0.0


func _ready() -> void:
	if wg == null:
		wg = GameState.worldgen


func plaza() -> Vector3:
	var c: Vector2 = wg.site_pos(SeasonalEvents.SITE)
	return Vector3(c.x, wg.height_at(c.x, c.y + 8.0), c.y + 8.0)


func _process(delta: float) -> void:
	_light_t -= delta
	if _light_t <= 0.0 and not _lights.is_empty():
		_light_t = 2.0
		var e := clampf(0.55 - WorldClock.sun_elevation(), 0.0, 1.0) * 2.2
		for l in _lights:
			if is_instance_valid(l):
				l.light_energy = e
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 2.0
	var pl := GameState.player
	if pl == null or not GameState.in_game or wg == null:
		return
	var fest := SeasonalEvents.active()
	var d := Vector2(pl.global_position.x, pl.global_position.z).distance_to(Vector2(plaza().x, plaza().z))
	var want := fest != "" and d < (FREE_DIST if _shown != "" else SPAWN_DIST)
	if want and _shown != fest:
		_clear()
		_build(fest)
	elif not want and _shown != "":
		_clear()


func _clear() -> void:
	if _decor != null and is_instance_valid(_decor):
		_decor.queue_free()
	if _vendor != null and is_instance_valid(_vendor):
		_vendor.queue_free()
	_decor = null
	_vendor = null
	_lights.clear()
	_shown = ""


func _at(p: Vector3) -> Vector3:
	return Vector3(p.x, wg.height_at(p.x, p.z), p.z)


func _build(fest: String) -> void:
	_shown = fest
	var f := SeasonalEvents.info(fest)
	var col: Color = f["color"]
	var c := plaza()
	_decor = Node3D.new()
	_decor.name = "FestivalDecor"
	add_child(_decor)
	var wood := ProcBuildings.mat(Color(0.38, 0.26, 0.15), 0.95)
	var cloth := ProcBuildings.mat(col, 0.85)
	var cloth2 := ProcBuildings.mat(col.lerp(Color.WHITE, 0.55), 0.85)
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color(1.0, 0.85, 0.5)
	lamp.emission_enabled = true
	lamp.emission = Color(1.0, 0.75, 0.35)
	lamp.emission_energy_multiplier = 1.6
	# mâts à bannières et lanternes en cercle
	var n := 10
	for i in n:
		var a := float(i) / float(n) * TAU
		var p := _at(c + Vector3(cos(a), 0.0, sin(a)) * 12.0)
		var pole := Node3D.new()
		_decor.add_child(pole)
		pole.global_position = p
		ProcBuildings._cyl(pole, 0.07, 0.09, 4.2, Vector3(0, 2.1, 0), wood, 8)
		ProcBuildings._box(pole, Vector3(0.05, 1.3, 0.8), Vector3(0.0, 3.2, 0.45), cloth if i % 2 == 0 else cloth2)
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		bulb.mesh = sm
		bulb.material_override = lamp
		bulb.position = Vector3(0, 4.3, 0)
		pole.add_child(bulb)
		if i % 2 == 0:
			var light := OmniLight3D.new()
			light.position = Vector3(0, 4.2, 0)
			light.omni_range = 11.0
			light.light_color = Color(1.0, 0.8, 0.5)
			light.light_energy = 0.0
			light.shadow_enabled = false
			pole.add_child(light)
			_lights.append(light)
	# deux étals
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var s := Node3D.new()
		_decor.add_child(s)
		s.global_position = _at(c + Vector3(side * 6.0, 0.0, 5.0))
		s.rotation.y = PI
		ProcBuildings._box(s, Vector3(2.8, 1.0, 1.1), Vector3(0, 0.5, 0), wood)
		for sx in [-1.3, 1.3]:
			ProcBuildings._cyl(s, 0.05, 0.05, 2.4, Vector3(sx, 1.2, -0.5), wood, 6)
			ProcBuildings._cyl(s, 0.05, 0.05, 2.4, Vector3(sx, 1.2, 0.5), wood, 6)
		ProcBuildings._box(s, Vector3(3.1, 0.1, 1.5), Vector3(0, 2.45, 0), cloth, Vector3(0.12, 0, 0))
		ProcBuildings._box(s, Vector3(2.4, 0.06, 0.5), Vector3(0, 1.02, 0.0), cloth2)
	# marchand de la fête derrière l'étal de droite
	var vpos := _at(c + Vector3(6.0, 0.0, 6.4))
	_vendor = Npc.new()
	_vendor.setup({"id": "festival_vendor", "name": "Marchand de la fête", "role": "merchant", "faction": "village"},
		SeasonalEvents.SITE, vpos, vpos, vpos)
	add_child(_vendor)
	if not GameState.flags.get("stock", {}).has("festival_vendor"):
		SeasonalEvents.reset_vendor_stock(fest)
