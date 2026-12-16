class_name FarmPlot
extends Node3D
## Parcelle de culture (V1.4) : [E] pour semer (graines en poche, saison adaptée) puis récolter quand c'est mûr.
## L'état est dans GameState.flags["farm"][plot_id] = {"crop": id, "t": jour absolu du semis} (sauvegardé) ;
## la maturité se calcule à la demande avec CropDB.ripeness (le temps passe même si la parcelle est déchargée).
## Les cultures dorment l'hiver (voir CropDB) et la neige les recouvre.

const SIZE := 2.6

var plot_id := ""
var _soil: MeshInstance3D
var _crop_root: Node3D
var _snow: MeshInstance3D
var _shown_key := ""
var _poll := 0.0


func setup(id: String) -> void:
	plot_id = id


func _ready() -> void:
	add_to_group("interactable")
	_soil = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(SIZE, 0.16, SIZE)
	_soil.mesh = bm
	_soil.material_override = ProcBuildings.mat(Color(0.32, 0.21, 0.12), 0.97)
	_soil.position.y = 0.04
	add_child(_soil)
	# rebord en planches
	var wood := ProcBuildings.mat(Color(0.4, 0.28, 0.17), 0.95)
	for i in 4:
		var b := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(SIZE + 0.2, 0.22, 0.1) if i < 2 else Vector3(0.1, 0.22, SIZE + 0.2)
		b.mesh = m
		b.material_override = wood
		b.position = [Vector3(0, 0.1, SIZE * 0.5 + 0.05), Vector3(0, 0.1, -SIZE * 0.5 - 0.05), Vector3(SIZE * 0.5 + 0.05, 0.1, 0), Vector3(-SIZE * 0.5 - 0.05, 0.1, 0)][i]
		add_child(b)
	_crop_root = Node3D.new()
	add_child(_crop_root)
	_snow = MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(SIZE, 0.05, SIZE)
	_snow.mesh = sm
	_snow.material_override = ProcBuildings.mat(Color(0.92, 0.95, 1.0), 0.9)
	_snow.position.y = 0.16
	_snow.visible = false
	add_child(_snow)
	_refresh_visual(true)


# ------------------------------------------------------------------ état

func _farm() -> Dictionary:
	if not GameState.flags.has("farm"):
		GameState.flags["farm"] = {}
	return GameState.flags["farm"]


func crop_id() -> String:
	return String((_farm().get(plot_id, {}) as Dictionary).get("crop", ""))


func ripeness() -> float:
	var d: Dictionary = _farm().get(plot_id, {})
	if d.is_empty():
		return 0.0
	return CropDB.ripeness(String(d["crop"]), float(d["t"]))


# ------------------------------------------------------------------ interaction

func can_interact(_p: Node) -> bool:
	return true


func get_prompt() -> String:
	var cid := crop_id()
	if cid == "":
		var seed_crop := CropDB.pick_seed()
		if seed_crop != "":
			return "Semer : %s" % CropDB.get_crop(seed_crop)["name"]
		return "Parcelle de culture (graines : Lina, Brenna, Otto)" if SeasonManager.season != SeasonManager.Season.WINTER \
			else "Parcelle de culture (rien ne pousse l'hiver, sauf les choux)"
	var r := ripeness()
	if r >= 1.0:
		return "Récolter : %s" % CropDB.get_crop(cid)["name"]
	return "%s : %d %%%s" % [CropDB.get_crop(cid)["name"], int(r * 100.0), " (endormi)" if _dormant(cid) else ""]


func _dormant(cid: String) -> bool:
	return float((CropDB.get_crop(cid)["grow"] as Array)[SeasonManager.season]) <= 0.0


func interact(_player: Node) -> void:
	var cid := crop_id()
	if cid == "":
		_sow()
	elif ripeness() >= 1.0:
		_harvest(cid)
	else:
		var left := (1.0 - ripeness()) * float(CropDB.get_crop(cid)["days"])
		if _dormant(cid):
			EventBus.notify.emit("Les %s dorment sous le froid ; elles reprendront au retour des beaux jours." % String(CropDB.get_crop(cid)["name"]).to_lower(), 3.5)
		else:
			EventBus.notify.emit("Pas encore mûr : encore environ %d jour(s)." % int(ceil(left)), 3.0)


func _sow() -> void:
	var cid := CropDB.pick_seed()
	if cid == "":
		# message précis : soit pas de graines, soit mauvaise saison
		var wrong_season := ""
		for c in CropDB.ORDER:
			if Inventory.has(String(CropDB.CROPS[c]["seed"])):
				wrong_season = String(CropDB.CROPS[c]["name"])
		if wrong_season != "":
			EventBus.notify.emit("Ce n'est pas la saison pour semer %s (%s)." % [wrong_season.to_lower(), SeasonManager.season_name().to_lower()], 4.0)
		else:
			EventBus.notify.emit("Il vous faut des graines (Lina, Brenna et Otto en vendent).", 3.5)
		return
	Inventory.remove(String(CropDB.CROPS[cid]["seed"]), 1)
	_farm()[plot_id] = {"crop": cid, "t": CropDB.abs_day()}
	AudioManager.play("pickup")
	EventBus.notify.emit("Semé : %s." % CropDB.get_crop(cid)["name"], 2.5)
	_refresh_visual(true)


func _harvest(cid: String) -> void:
	var crop := CropDB.get_crop(cid)
	var n: int = int(crop["yield"]) + (1 if randf() < 0.35 else 0) + (1 if plot_id.begins_with("dom_") else 0)   # potager du domaine : +1
	Inventory.add(String(crop["item"]), n)
	var seed_back := randf() < 0.5
	if seed_back:
		Inventory.add(String(crop["seed"]), 1)
	_farm().erase(plot_id)
	GameState.flags["crops_harvested"] = int(GameState.flags.get("crops_harvested", 0)) + n
	AudioManager.play("pickup")
	EventBus.notify.emit("Récolte : %s x%d%s" % [crop["name"], n, " (+1 graine)" if seed_back else ""], 3.5)
	EventBus.crop_harvested.emit(cid, n)
	_refresh_visual(true)


# ------------------------------------------------------------------ apparence

func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 2.0
	_refresh_visual(false)


func _refresh_visual(force: bool) -> void:
	var cid := crop_id()
	var stage := 0
	if cid != "":
		var r := ripeness()
		stage = 3 if r >= 1.0 else (2 if r > 0.55 else (1 if r > 0.15 else 0))
		stage += 1       # 1..4 : semis, pousse, haute, mûre
	var snowy := SeasonManager.snow_cover > 0.35
	var key := "%s_%d_%s" % [cid, stage, snowy]
	if not force and key == _shown_key:
		return
	_shown_key = key
	_snow.visible = snowy and stage <= 2
	for c in _crop_root.get_children():
		c.queue_free()
	if cid == "":
		return
	var rows := 3
	for ix in rows:
		for iz in rows:
			var p := Vector3((float(ix) - 1.0) * 0.8, 0.12, (float(iz) - 1.0) * 0.8)
			_add_plant(cid, stage, p, ix * 3 + iz)


func _add_plant(cid: String, stage: int, pos: Vector3, seed_i: int) -> void:
	var m := MeshInstance3D.new()
	var s := 0.25 + 0.2 * float(stage - 1)      # taille croissante
	var jitter := Vector3(sin(float(seed_i) * 5.1), 0.0, cos(float(seed_i) * 3.7)) * 0.12
	match cid:
		"wheat":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.02
			cm.bottom_radius = 0.03
			cm.height = 0.25 + 0.3 * float(stage)
			m.mesh = cm
			m.material_override = ProcBuildings.mat(Color(0.35, 0.55, 0.2) if stage < 4 else Color(0.85, 0.7, 0.25), 0.9)
			m.position = pos + jitter + Vector3(0, cm.height * 0.5, 0)
			# trois brins par touffe
			for k in 2:
				var m2 := m.duplicate() as MeshInstance3D
				m2.position += Vector3(0.1 * (1 - 2 * k), 0, 0.08 * (k + 1))
				_crop_root.add_child(m2)
		"carrot":
			var cm2 := PrismMesh.new()
			cm2.size = Vector3(0.28, 0.1 + 0.08 * float(stage), 0.06)
			m.mesh = cm2
			m.material_override = ProcBuildings.mat(Color(0.3, 0.6, 0.2) if stage < 4 else Color(0.35, 0.65, 0.22), 0.9)
			m.position = pos + jitter + Vector3(0, 0.1 + 0.05 * float(stage), 0)
			if stage == 4:       # une pointe orange sort de terre
				var t := MeshInstance3D.new()
				var tm := SphereMesh.new()
				tm.radius = 0.07
				tm.height = 0.12
				t.mesh = tm
				t.material_override = ProcBuildings.mat(Color(0.95, 0.5, 0.1), 0.8)
				t.position = pos + jitter + Vector3(0, 0.1, 0)
				_crop_root.add_child(t)
		"cabbage":
			var sm := SphereMesh.new()
			sm.radius = 0.1 * s * 2.2
			sm.height = sm.radius * 1.6
			m.mesh = sm
			m.material_override = ProcBuildings.mat(Color(0.35, 0.6, 0.3) if stage < 4 else Color(0.5, 0.75, 0.4), 0.85)
			m.position = pos + jitter + Vector3(0, sm.height * 0.5, 0)
		"pumpkin":
			var pm := SphereMesh.new()
			pm.radius = 0.08 * s * 3.0 if stage > 2 else 0.06 * s * 2.0
			pm.height = pm.radius * 1.5
			m.mesh = pm
			m.material_override = ProcBuildings.mat(Color(0.3, 0.55, 0.2) if stage < 4 else Color(0.95, 0.5, 0.1), 0.8)
			m.position = pos + jitter * 2.0 + Vector3(0, pm.height * 0.5, 0)
	_crop_root.add_child(m)
