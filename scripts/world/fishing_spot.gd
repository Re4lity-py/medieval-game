class_name FishingSpot
extends Node3D
## Coin de pêche sur la berge : [E] lancer la ligne (une canne est nécessaire), attendre la touche,
## puis [E] au bon moment (« Ça mord ! ») pour ferrer. Trop tôt ou trop tard : le poisson s'échappe.
##
## - Les prises dépendent de l'heure (l'aube et le crépuscule sont les meilleurs moments), de la météo
##   (la pluie fait mordre plus vite) et de la chance (carpe dorée très rare, surtout à la tombée de la nuit).
## - Compteur de prises : GameState.flags["fish_caught"] (sauvegardé) ; paliers de récompense dans MILESTONES.
## - Placement : FishingManager (spots déterministes le long de la rivière). Local à chaque joueur.

enum Phase { IDLE, WAITING, BITE }

const MAX_DISTANCE := 7.0            # au-delà, la ligne est ramenée automatiquement
const BITE_WINDOW := 1.25            # secondes pour ferrer
const MILESTONES := {10: 60, 25: 150, 50: 400}    # nb de prises -> or

# poisson -> poids de base
const SEA_WEIGHTS := {"mackerel": 50.0, "sea_bass": 32.0, "tuna": 8.0}
const FISH_WEIGHTS := {"trout": 45.0, "carp": 30.0, "pike": 18.0, "golden_carp": 1.5}

var spot_id := ""
var sea := false                      # coin de pêche en mer (port) : autres poissons
var cast_target := Vector3.ZERO      # point sur l'eau (monde)
var phase: int = Phase.IDLE
var _timer := 0.0
var _bobber: MeshInstance3D
var _line: MeshInstance3D
var _t := 0.0
var _player: Node3D = null


func setup(id: String, water_point: Vector3) -> void:
	spot_id = id
	cast_target = water_point


func _ready() -> void:
	add_to_group("interactable")
	_build_visuals()


# ------------------------------------------------------------------ interaction

func can_interact(_p: Node) -> bool:
	return true


func get_prompt() -> String:
	match phase:
		Phase.WAITING:
			return "Attendre... (ramener la ligne)"
		Phase.BITE:
			return "FERRER !"
	if not Inventory.has("fishing_rod"):
		return "Coin de pêche (il faut une canne à pêche)"
	return "Pêcher (%d prise%s)" % [caught(), "s" if caught() > 1 else ""]


func interact(player: Node) -> void:
	_player = player as Node3D
	match phase:
		Phase.IDLE:
			_cast()
		Phase.WAITING:
			_reel_in("Vous ramenez la ligne : rien n'a mordu.")
		Phase.BITE:
			_catch()


func caught() -> int:
	return int(GameState.flags.get("fish_caught", 0))


func _cast() -> void:
	if not Inventory.has("fishing_rod"):
		EventBus.notify.emit("Il vous faut une canne à pêche (Tom, Wulf et Lina en vendent).", 3.5)
		return
	phase = Phase.WAITING
	_timer = _wait_time()
	AudioManager.play("ui_click")
	EventBus.notify.emit("Vous lancez la ligne...", 1.8)
	_show_line(true)


## Délai avant la touche : plus court à l'aube / au crépuscule et sous la pluie.
func _wait_time() -> float:
	var t := randf_range(4.0, 9.0)
	var h := WorldClock.hour
	if (h >= 5.0 and h <= 8.0) or (h >= 17.0 and h <= 21.0):
		t *= 0.6
	if WeatherManager.state == WeatherManager.State.RAIN or WeatherManager.state == WeatherManager.State.STORM:
		t *= 0.75
	return t


func _process(delta: float) -> void:
	_t += delta
	if _bobber != null and _bobber.visible:
		var bob := sin(_t * 3.0) * 0.015
		if phase == Phase.BITE:
			bob = sin(_t * 28.0) * 0.07 - 0.05      # le flotteur s'enfonce et tremble
		_bobber.global_position.y = WorldGen.WATER_LEVEL + 0.04 + bob
	if phase == Phase.IDLE:
		return
	# trop loin : la ligne est ramenée
	if _player != null and is_instance_valid(_player) and _player.global_position.distance_to(global_position) > MAX_DISTANCE:
		_reel_in("")
		return
	_timer -= delta
	if _timer > 0.0:
		return
	if phase == Phase.WAITING:
		phase = Phase.BITE
		_timer = BITE_WINDOW
		AudioManager.play("hit", -8.0)
		EventBus.notify.emit("Ça mord ! Ferrez maintenant [E] !", 1.4)
	elif phase == Phase.BITE:
		_reel_in("Le poisson s'est échappé...")


func _reel_in(msg: String) -> void:
	phase = Phase.IDLE
	_show_line(false)
	if msg != "":
		EventBus.notify.emit(msg, 2.2)


func _catch() -> void:
	var fish := roll_fish(sea)
	phase = Phase.IDLE
	_show_line(false)
	Inventory.add(fish, 1)
	var it := ItemDB.get_item(fish)
	AudioManager.play("hit")
	var n := caught() + 1
	GameState.flags["fish_caught"] = n
	var best: Dictionary = GameState.flags.get("fish_record", {})
	best[fish] = int(best.get(fish, 0)) + 1
	GameState.flags["fish_record"] = best
	if fish == "golden_carp":
		EventBus.notify.emit("Une CARPE DORÉE ! Les anciens disaient que ça n'existait pas...", 5.0)
	else:
		EventBus.notify.emit("Prise : %s" % it.display_name, 2.4)
	if MILESTONES.has(n):
		var gold: int = MILESTONES[n]
		Inventory.add_gold(gold)
		EventBus.notify.emit("%d poissons pêchés ! Un marchand vous rachète vos exploits : +%d or." % [n, gold], 5.0)


## Tirage du poisson selon l'heure et la météo.
static func roll_fish(at_sea: bool = false) -> String:
	var w: Dictionary = (SEA_WEIGHTS if at_sea else FISH_WEIGHTS).duplicate()
	var h := WorldClock.hour
	if h >= 19.0 or h <= 5.0:
		if at_sea:
			w["tuna"] *= 2.0             # le thon remonte la nuit
		else:
			w["pike"] *= 1.8             # le brochet chasse à la tombée de la nuit
			w["golden_carp"] *= 3.0
	elif h >= 5.0 and h <= 8.0 and not at_sea:
		w["trout"] *= 1.5                # truites à l'aube
	if WeatherManager.state == WeatherManager.State.RAIN or WeatherManager.state == WeatherManager.State.STORM:
		if not at_sea:
			w["carp"] *= 1.4
	var total := 0.0
	for k in w.keys():
		total += float(w[k])
	var r := randf() * total
	for k in w.keys():
		r -= float(w[k])
		if r <= 0.0:
			return String(k)
	return "trout"


# ------------------------------------------------------------------ apparence

func _show_line(on: bool) -> void:
	if _bobber != null:
		_bobber.visible = on
	if _line != null:
		_line.visible = on


func _build_visuals() -> void:
	var wood := ProcBuildings.mat(Color(0.36, 0.25, 0.15), 0.95)
	var rope := ProcBuildings.mat(Color(0.7, 0.62, 0.45), 0.9)
	# ponton minimal : deux piquets, une planche, un seau
	ProcBuildings._box(self, Vector3(0.12, 0.9, 0.12), Vector3(-0.5, 0.45, 0.0), wood)
	ProcBuildings._box(self, Vector3(0.12, 0.9, 0.12), Vector3(0.5, 0.45, 0.0), wood)
	ProcBuildings._box(self, Vector3(1.4, 0.08, 0.5), Vector3(0.0, 0.35, 0.15), wood, Vector3(0.0, 0.05, 0.0))
	ProcBuildings._box(self, Vector3(0.28, 0.26, 0.28), Vector3(0.9, 0.13, 0.5), wood)
	# canne plantée dans le sol
	var rod := ProcBuildings._box(self, Vector3(0.04, 1.6, 0.04), Vector3(-0.8, 0.8, 0.4), rope, Vector3(0.0, 0.0, 0.35))
	rod.name = "Rod"
	# flotteur (dans le monde, sur l'eau) + fil (visibles seulement pendant la pêche)
	_bobber = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	_bobber.mesh = sm
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.9, 0.15, 0.1)
	_bobber.material_override = red
	_bobber.top_level = true
	_bobber.visible = false
	add_child(_bobber)
	_bobber.global_position = cast_target
	_line = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.008
	cm.bottom_radius = 0.008
	var from := global_position + Vector3(-0.35, 1.4, 0.4)
	var to := cast_target
	cm.height = maxf(0.1, from.distance_to(to))
	_line.mesh = cm
	var lm := StandardMaterial3D.new()
	lm.albedo_color = Color(0.9, 0.9, 0.85)
	_line.material_override = lm
	_line.top_level = true
	_line.visible = false
	add_child(_line)
	_line.global_position = (from + to) * 0.5
	_line.look_at(to, Vector3.UP)
	_line.rotate_object_local(Vector3.RIGHT, PI * 0.5)
