class_name PortBuilder
extends RefCounted
## Décor du village portuaire Port-Sel (V1.7) : deux pontons sur pilotis jusqu'en mer, bateaux amarrés qui tanguent,
## un voilier au large, un phare dont le faisceau tourne la nuit, caisses, tonneaux et filets, deux coins de pêche en mer.
## Les repères sont locaux au site (origine = centre du village) ; le rivage est cherché vers le sud (+Z).

const DECK_ABOVE_WATER := 1.15


## Distance (m, vers +Z depuis le centre) à laquelle le sol passe sous le niveau de l'eau ; -1 si introuvable.
static func shore_dz(wg: WorldGen, center: Vector2, lx: float = 0.0) -> float:
	var dz := 0.0
	while dz < 260.0:
		if wg.height_at(center.x + lx, center.y + dz) < WorldGen.WATER_LEVEL + 0.15:
			return dz
		dz += 1.0
	return -1.0


static func build(site: Dictionary, root: Node3D, rng: RandomNumberGenerator, info: Dictionary, wg: WorldGen) -> void:
	var c: Vector2 = site["pos"]
	var base_y := root.global_position.y
	var shore := shore_dz(wg, c, 0.0)
	if shore < 0.0:
		return
	var deck_y := WorldGen.WATER_LEVEL + DECK_ABOVE_WATER - base_y
	var water_y := WorldGen.WATER_LEVEL - base_y
	var wood := ProcBuildings.mat(Color(0.36, 0.26, 0.16), 0.95)
	var wood_dark := ProcBuildings.mat(Color(0.24, 0.17, 0.11), 0.95)
	var info_piers: Array = []
	info["piers"] = info_piers

	# Deux pontons : un long à l'ouest, un court à l'est
	for def in [{"lx": -16.0, "len": 46.0, "w": 3.2}, {"lx": 17.0, "len": 30.0, "w": 2.8}]:
		var lx: float = def["lx"]
		var sh := shore_dz(wg, c, lx)
		if sh < 0.0:
			continue
		var len: float = def["len"]
		var dz0 := sh - 5.0
		_pier(root, wg, c, base_y, lx, dz0, len, float(def["w"]), deck_y, wood, wood_dark)
		var end_z := dz0 + len
		info_piers.append({"lx": lx, "dz0": dz0, "end": end_z})

	# Bateaux amarrés le long du grand ponton + voilier au large
	var p0: Dictionary = info_piers[0] if not info_piers.is_empty() else {}
	if not p0.is_empty():
		var end_z: float = p0["end"]
		_boat(root, Vector3(-16.0 - 4.2, water_y + 0.1, end_z - 12.0), PI * 0.5, 1.0, rng, "bob", "boat_a")
		_boat(root, Vector3(-16.0 + 4.0, water_y + 0.1, end_z - 22.0), PI * 0.5 + 0.1, 0.8, rng, "bob", "boat_b")
	if info_piers.size() > 1:
		var e1: float = info_piers[1]["end"]
		_boat(root, Vector3(17.0 + 4.0, water_y + 0.1, e1 - 8.0), PI * 0.5 - 0.15, 0.9, rng, "bob", "boat_c")
	var far := _boat(root, Vector3(40.0, water_y + 0.1, shore + 95.0), 0.0, 2.2, rng, "sail", "ship_far")
	if far != null:
		far.set_meta("far_ship", true)

	# Phare sur la plage, à l'est
	_lighthouse(root, wg, c, base_y, 44.0, rng)

	# Caisses, tonneaux, filets sur le quai
	for i in 12:
		var lx2 := rng.randf_range(-26.0, 28.0)
		var dz2 := shore - rng.randf_range(2.0, 14.0)
		var g := Vector3(c.x + lx2, 0.0, c.y + dz2)
		if wg.in_house(g.x, g.z) or wg.is_near_road(g.x, g.z) and rng.randf() < 0.5:
			continue
		var h := wg.height_at(g.x, g.z)
		if h < WorldGen.WATER_LEVEL + 0.5:
			continue
		var pos := Vector3(lx2, h - base_y, dz2)
		if i % 3 == 0:
			var cm := CylinderMesh.new()
			cm.top_radius = 0.4
			cm.bottom_radius = 0.45
			cm.height = 0.9
			ProcBuildings._mesh(root, cm, pos + Vector3(0, 0.45, 0), wood_dark)
		else:
			var s := rng.randf_range(0.7, 1.1)
			ProcBuildings._box(root, Vector3(s, s, s), pos + Vector3(0, s * 0.5, 0), wood, Vector3(0, rng.randf() * TAU, 0))

	# Pêche en mer : un coin à l'extrémité de chaque ponton
	var k := 0
	for p in info_piers:
		var spot := FishingSpot.new()
		var end_z: float = p["end"]
		spot.sea = true
		spot.setup("fish_port_%d" % k, Vector3(c.x + float(p["lx"]), WorldGen.WATER_LEVEL, c.y + end_z + 7.0))
		root.add_child(spot)
		spot.position = Vector3(float(p["lx"]), deck_y + 0.08, end_z - 1.6)
		spot.rotation.y = 0.0                       # regarde vers le large (+Z)
		k += 1


static func _pier(root: Node3D, wg: WorldGen, c: Vector2, base_y: float, lx: float, dz0: float, length: float, width: float,
		deck_y: float, wood: Material, wood_dark: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	root.add_child(body)
	var seg := 6.0
	var n := int(ceil(length / seg))
	for i in n:
		var l := minf(seg, length - float(i) * seg)
		var zc := dz0 + float(i) * seg + l * 0.5
		ProcBuildings._box(root, Vector3(width, 0.22, l + 0.04), Vector3(lx, deck_y - 0.11, zc), wood)
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(width, 0.4, l)
		cs.shape = shape
		cs.position = Vector3(lx, deck_y - 0.2, zc)
		body.add_child(cs)
	# planches transversales (détail) + pilotis + garde-corps
	var z := dz0 + 1.0
	while z < dz0 + length:
		ProcBuildings._box(root, Vector3(width + 0.1, 0.05, 0.12), Vector3(lx, deck_y + 0.01, z), wood_dark)
		z += 1.4
	var side := 0
	for sx: float in [-1.0, 1.0]:
		var pz := dz0 + 0.5
		var idx := 0
		while pz < dz0 + length:
			var gx: float = c.x + lx + sx * (width * 0.5 - 0.15)
			var gz: float = c.y + pz
			var floor_y := wg.height_at(gx, gz) - base_y
			var top := deck_y + 0.95
			var hgt := top - floor_y + 0.3
			if hgt > 0.2:
				ProcBuildings._box(root, Vector3(0.26, hgt, 0.26), Vector3(lx + sx * (width * 0.5 - 0.15), floor_y - 0.3 + hgt * 0.5, pz), wood_dark)
			if idx % 2 == 0 and pz > dz0 + length * 0.4 and sx == 1.0 and side == 0 and int(pz) % 9 == 0:
				var torch := ProcBuildings.make_torch_post(true)
				torch.position = Vector3(lx + sx * (width * 0.5 - 0.15), deck_y, pz)
				root.add_child(torch)
			pz += 4.0
			idx += 1
		ProcBuildings._box(root, Vector3(0.08, 0.08, length), Vector3(lx + sx * (width * 0.5 - 0.15), deck_y + 0.9, dz0 + length * 0.5), wood)
		side += 1


static func _boat(root: Node3D, pos: Vector3, yaw: float, scale_f: float, rng: RandomNumberGenerator, mode: String, nm: String) -> PortProp:
	var prop := PortProp.new()
	prop.name = nm
	prop.setup(mode)
	root.add_child(prop)
	prop.position = pos
	prop.rotation.y = yaw
	var hull := ProcBuildings.mat(Color(0.30, 0.20, 0.12), 0.9)
	var trim := ProcBuildings.mat(Color(0.55, 0.12, 0.10) if rng.randf() < 0.5 else Color(0.12, 0.30, 0.45), 0.8)
	var sail := ProcBuildings.mat(Color(0.88, 0.84, 0.72), 1.0)
	var s := scale_f
	# coque : fond + deux flancs inclinés + proue
	ProcBuildings._box(prop, Vector3(1.3 * s, 0.3 * s, 4.2 * s), Vector3(0, 0.0, 0), hull)
	for sx: float in [-1.0, 1.0]:
		ProcBuildings._box(prop, Vector3(0.14 * s, 0.7 * s, 4.0 * s), Vector3(sx * 0.7 * s, 0.3 * s, 0), hull, Vector3(0, 0, -sx * 0.25))
		ProcBuildings._box(prop, Vector3(0.1 * s, 0.1 * s, 4.1 * s), Vector3(sx * 0.82 * s, 0.66 * s, 0), trim)
	ProcBuildings._box(prop, Vector3(1.2 * s, 0.6 * s, 0.14 * s), Vector3(0, 0.3 * s, 2.0 * s), hull)
	var bow := CylinderMesh.new()
	bow.top_radius = 0.02
	bow.bottom_radius = 0.65 * s
	bow.height = 1.3 * s
	ProcBuildings._mesh(prop, bow, Vector3(0, 0.25 * s, -2.45 * s), hull, Vector3(0, 0, 0))
	# banc, mât, voile
	ProcBuildings._box(prop, Vector3(1.2 * s, 0.08, 0.35 * s), Vector3(0, 0.45 * s, 0.4 * s), trim)
	var mast := CylinderMesh.new()
	mast.top_radius = 0.05 * s
	mast.bottom_radius = 0.07 * s
	mast.height = 3.6 * s
	ProcBuildings._mesh(prop, mast, Vector3(0, 2.1 * s, -0.4 * s), hull)
	ProcBuildings._box(prop, Vector3(0.04, 2.3 * s, 1.7 * s), Vector3(0, 2.3 * s, 0.4 * s), sail)
	return prop


static func _lighthouse(root: Node3D, wg: WorldGen, c: Vector2, base_y: float, lx: float, rng: RandomNumberGenerator) -> void:
	var sh := shore_dz(wg, c, lx)
	if sh < 0.0:
		return
	var dz := sh - 10.0
	var gh := wg.height_at(c.x + lx, c.y + dz) - base_y
	var white := ProcBuildings.mat(Color(0.88, 0.86, 0.8), 0.9)
	var red := ProcBuildings.mat(Color(0.65, 0.14, 0.12), 0.9)
	var stone := ProcBuildings.mat(Color(0.42, 0.42, 0.44), 0.95)
	var tower := Node3D.new()
	tower.name = "Phare"
	root.add_child(tower)
	tower.position = Vector3(lx, gh, dz)
	var heights := [6.0, 6.0, 5.0]
	var y := 0.0
	var radii := [3.2, 2.7, 2.25, 1.95]
	var i := 0
	var base := CylinderMesh.new()
	base.top_radius = 3.5
	base.bottom_radius = 4.0
	base.height = 1.6
	ProcBuildings._mesh(tower, base, Vector3(0, 0.8, 0), stone)
	y = 1.6
	for hgt in heights:
		var cm := CylinderMesh.new()
		cm.bottom_radius = radii[i]
		cm.top_radius = radii[i + 1]
		cm.height = hgt
		ProcBuildings._mesh(tower, cm, Vector3(0, y + hgt * 0.5, 0), white if i % 2 == 0 else red)
		y += hgt
		i += 1
	var gal := CylinderMesh.new()
	gal.top_radius = 2.6
	gal.bottom_radius = 2.6
	gal.height = 0.3
	ProcBuildings._mesh(tower, gal, Vector3(0, y + 0.15, 0), stone)
	var lamp_m := StandardMaterial3D.new()
	lamp_m.albedo_color = Color(1.0, 0.9, 0.55)
	lamp_m.emission_enabled = true
	lamp_m.emission = Color(1.0, 0.85, 0.45)
	lamp_m.emission_energy_multiplier = 1.5
	var lamp := CylinderMesh.new()
	lamp.top_radius = 1.2
	lamp.bottom_radius = 1.2
	lamp.height = 2.2
	ProcBuildings._mesh(tower, lamp, Vector3(0, y + 1.4, 0), lamp_m)
	var roof := CylinderMesh.new()
	roof.top_radius = 0.05
	roof.bottom_radius = 1.8
	roof.height = 1.6
	ProcBuildings._mesh(tower, roof, Vector3(0, y + 3.3, 0), red)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 3.0
	shape.height = y + 1.0
	cs.shape = shape
	cs.position = Vector3(0, (y + 1.0) * 0.5, 0)
	body.add_child(cs)
	tower.add_child(body)
	var beam := PortProp.new()
	beam.name = "PhareFaisceau"
	beam.setup("beam")
	tower.add_child(beam)
	beam.make_beam(Vector3(0, y + 1.4, 0))
	tower.set_meta("lamp_y", y + 1.4)
