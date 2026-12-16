class_name RegionResource
extends Node3D
## Ressource à cueillir dans une région (V1.5) : [E] pour la prendre ; elle repousse 3 jours plus tard.
## État : GameState.flags["rg_taken"][spot_id] = jour de cueillette.

var spot_id := ""
var item := ""
var res_name := ""
var color := Color.WHITE
var _mesh_root: Node3D


func setup(id: String, def: Dictionary) -> void:
	spot_id = id
	item = String(def["item"])
	res_name = String(def["name"])
	color = def["color"]


func _ready() -> void:
	add_to_group("interactable")
	_mesh_root = Node3D.new()
	add_child(_mesh_root)
	var m := ProcBuildings.mat(color, 0.7)
	var leaf := ProcBuildings.mat(Color(0.25, 0.45, 0.22), 0.9)
	for i in 4:
		var a := float(i) / 4.0 * TAU
		var sm := SphereMesh.new()
		sm.radius = 0.1
		sm.height = 0.2
		ProcBuildings._mesh(_mesh_root, sm, Vector3(cos(a) * 0.2, 0.12, sin(a) * 0.2), m)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 0.2
	cm.height = 0.3
	ProcBuildings._mesh(_mesh_root, cm, Vector3(0, 0.12, 0), leaf)
	var light := OmniLight3D.new()
	light.omni_range = 3.0
	light.light_energy = 0.5 if item == "frost_crystal" else 0.0
	light.light_color = Color(0.6, 0.85, 1.0)
	light.position.y = 0.4
	add_child(light)
	_refresh()


func _taken() -> bool:
	var t: Dictionary = GameState.flags.get("rg_taken", {})
	return t.has(spot_id) and WorldClock.day < int(t[spot_id]) + RegionDB.RESPAWN_DAYS


func _refresh() -> void:
	_mesh_root.visible = not _taken()


func _process(_delta: float) -> void:
	if Engine.get_process_frames() % 60 == 0:
		_refresh()


func can_interact(_p: Node) -> bool:
	return not _taken()


func get_prompt() -> String:
	return "Cueillir : %s" % res_name


func interact(_player: Node) -> void:
	if _taken():
		return
	if not GameState.flags.has("rg_taken"):
		GameState.flags["rg_taken"] = {}
	GameState.flags["rg_taken"][spot_id] = WorldClock.day
	var n := 1 + (1 if randf() < 0.3 else 0)
	Inventory.add(item, n)
	AudioManager.play("pickup")
	EventBus.notify.emit("%s x%d" % [res_name, n], 2.5)
	_refresh()
