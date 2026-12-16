class_name SunkenFind
extends Node3D
## Trouvaille au fond de la rivière (V1.6) : perle, pièce ancienne, idole, relique... [E] pour la ramasser.
## Unique : l'identifiant est mémorisé dans GameState.flags["dive_found"].

var find_id := ""
var item := ""
var amount := 1
var label := ""
var tint := Color(0.85, 0.9, 1.0)


func setup(id: String, item_id: String, n: int, col: Color) -> void:
	find_id = id
	item = item_id
	amount = n
	tint = col
	var it := ItemDB.get_item(item_id)
	label = it.display_name if it != null else item_id


static func taken(id: String) -> bool:
	return (GameState.flags.get("dive_found", {}) as Dictionary).has(id)


func _ready() -> void:
	if taken(find_id):
		queue_free()
		return
	add_to_group("interactable")
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.emission_enabled = true
	m.emission = tint
	m.emission_energy_multiplier = 0.9
	m.roughness = 0.25
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	ProcBuildings._mesh(self, sm, Vector3(0, 0.2, 0), m)
	var shell := ProcBuildings.mat(Color(0.35, 0.33, 0.3), 0.9)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.12, 0.4)
	ProcBuildings._mesh(self, bm, Vector3(0, 0.05, 0), shell)
	var light := OmniLight3D.new()
	light.light_color = tint
	light.light_energy = 0.7
	light.omni_range = 3.5
	light.position.y = 0.5
	add_child(light)


func can_interact(_p: Node) -> bool:
	return not taken(find_id)


func get_prompt() -> String:
	return "Ramasser : %s" % label


func interact(_player: Node) -> void:
	if taken(find_id):
		return
	if not GameState.flags.has("dive_found"):
		GameState.flags["dive_found"] = {}
	var before := Diving.max_breath()
	GameState.flags["dive_found"][find_id] = WorldClock.day
	Inventory.add(item, amount)
	AudioManager.play("pickup")
	EventBus.notify.emit("Trouvaille : %s%s" % [label, (" x%d" % amount) if amount > 1 else ""], 3.5)
	if Diving.max_breath() > before + 0.01:
		EventBus.notify.emit("Vous retenez votre souffle plus longtemps (%d s)." % int(Diving.max_breath()), 3.5)
	remove_from_group("interactable")
	queue_free()
