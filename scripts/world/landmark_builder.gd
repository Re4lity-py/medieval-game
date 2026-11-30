class_name LandmarkBuilder
extends RefCounted
## Construit les lieux « vivants » (voir WorldGen.POI_TYPES et WorldState) : mine de Hautepierre, chantier de
## Saint-Éloi, relais du Gué, champ de la Dernière Lance, moulin de Perrin, poste de garde du Val, champ de foire.
## L'apparence dépend de l'état du monde (WorldState) ; SiteManager reconstruit le lieu quand sa signature change.
## Origine = centre du site, +Z = devant (porte / entrée). info["stalls"] / info["camp"] : positions mondiales
## utilisées par SiteManager pour placer les PNJ.

static func build(site: Dictionary, root: Node3D, rng: RandomNumberGenerator, info: Dictionary, wg: WorldGen) -> void:
	match String(site["type"]):
		"mine": _mine(site, root, rng, info, wg)
		"buildsite": _buildsite(site, root, rng, info, wg)
		"relay": _relay(site, root, rng, info, wg)
		"battlefield": _battlefield(site, root, rng, info, wg)
		"mill": _mill(site, root, rng, info, wg)
		"outpost": _outpost(site, root, rng, info, wg)
		"fairground": _fairground(site, root, rng, info, wg)


# ------------------------------------------------------------------ aides

static func _rock() -> Material:
	return ProcBuildings.mat(Color(0.36, 0.34, 0.33), 0.97)


static func _dark() -> Material:
	return ProcBuildings.mat(Color(0.05, 0.05, 0.06), 1.0)


static func _stall_pos(root: Node3D, local: Vector3) -> Vector3:
	return root.to_global(local)


## Table de marchand avec auvent : le marchand se tient devant.
static func _vendor_table(root: Node3D, body: StaticBody3D, pos: Vector3, yaw: float, cloth: Color) -> void:
	var wd := PoiBuilder._wood()
	var basis := Basis(Vector3.UP, yaw)
	ProcBuildings._box(root, Vector3(2.2, 0.9, 0.9), pos + basis * Vector3(0, 0.45, 0), wd, Vector3(0, yaw, 0))
	ProcBuildings._col_box(body, Vector3(2.2, 0.9, 0.9), pos + basis * Vector3(0, 0.45, 0), yaw)
	for sx in [-1.0, 1.0]:
		ProcBuildings._cyl(root, 0.05, 0.05, 2.4, pos + basis * Vector3(sx * 1.05, 1.2, -0.35), wd, 6)
	ProcBuildings._box(root, Vector3(2.5, 0.06, 1.5), pos + basis * Vector3(0, 2.4, 0.0), PoiBuilder._cloth(cloth), Vector3(0.12, yaw, 0))


static func _post_line(root: Node3D, a: Vector3, b: Vector3, n: int, wg: WorldGen) -> void:
	var wd := PoiBuilder._wood(Color(0.5, 0.36, 0.24))
	for i in n:
		var t := float(i) / float(maxi(1, n - 1))
		var p := a.lerp(b, t)
		p.y = PoiBuilder._ground_y(wg, root, p)
		ProcBuildings._cyl(root, 0.08, 0.1, 1.2, p + Vector3(0, 0.6, 0), wd, 6)


# ------------------------------------------------------------------ mine de Hautepierre

static func _mine(site: Dictionary, root: Node3D, rng: RandomNumberGenerator, info: Dictionary, wg: WorldGen) -> void:
	var body := ProcBuildings._body(root)
	var open := WorldState.flag("mine_reopened")
	var rock := _rock()
	var wd := PoiBuilder._wood(Color(0.45, 0.32, 0.2))
	# colline rocheuse : blocs empilés derrière l'entrée
	for i in 9:
		var ax := -9.0 + float(i) * 2.2
		var h := rng.randf_range(4.5, 8.0)
		ProcBuildings._box(root, Vector3(rng.randf_range(3.0, 4.6), h, rng.randf_range(3.5, 5.0)), Vector3(ax, h * 0.5, -9.5 + rng.randf_range(-1.0, 1.0)), rock, Vector3(0, rng.randf() * 0.5, 0))
		ProcBuildings._col_box(body, Vector3(3.6, h, 4.0), Vector3(ax, h * 0.5, -9.5))
	# portail de bois (2 poteaux + linteau) devant l'ouverture sombre
	for sx in [-1.0, 1.0]:
		ProcBuildings._box(root, Vector3(0.5, 3.4, 0.5), Vector3(sx * 1.8, 1.7, -6.6), wd)
	ProcBuildings._box(root, Vector3(4.4, 0.5, 0.6), Vector3(0, 3.55, -6.6), wd)
	ProcBuildings._box(root, Vector3(3.2, 3.2, 0.3), Vector3(0, 1.6, -7.2), _dark())
	if open:
		# rails + wagonnet + lanterne : la mine fonctionne
		for sx in [-0.5, 0.5]:
			ProcBuildings._box(root, Vector3(0.1, 0.1, 8.0), Vector3(sx, 0.08, -2.6), ProcBuildings.mat(Color(0.3, 0.3, 0.32), 0.5))
		for i in 8:
			ProcBuildings._box(root, Vector3(1.5, 0.08, 0.2), Vector3(0, 0.04, -6.4 + float(i) * 1.1), wd)
		var cart := Node3D.new()
		cart.position = Vector3(0, 0, -3.6)
		root.add_child(cart)
		ProcBuildings._box(cart, Vector3(1.3, 0.7, 1.7), Vector3(0, 0.65, 0), PoiBuilder._wood(Color(0.4, 0.28, 0.18)))
		ProcBuildings._box(cart, Vector3(1.1, 0.3, 1.5), Vector3(0, 1.05, 0), ProcBuildings.mat(Color(0.22, 0.2, 0.2)))
		for wx in [-0.55, 0.55]:
			for wz in [-0.6, 0.6]:
				ProcBuildings._cyl(cart, 0.22, 0.22, 0.1, Vector3(wx, 0.25, wz), ProcBuildings.mat(Color(0.2, 0.2, 0.22)), 10, Vector3(0, 0, PI / 2.0))
		ProcBuildings._col_box(body, Vector3(1.3, 1.2, 1.7), Vector3(0, 0.6, -3.6))
		var torch := ProcBuildings.make_torch_post(true)
		torch.position = Vector3(-2.6, 0, -5.2)
		root.add_child(torch)
	else:
		# éboulement : blocs qui barrent l'entrée, étais brisés
		for i in 11:
			var a := rng.randf() * TAU
			var rr := rng.randf_range(0.2, 2.0)
			var sz := rng.randf_range(0.6, 1.6)
			ProcBuildings._box(root, Vector3(sz, sz * 0.8, sz), Vector3(cos(a) * rr, sz * 0.35, -5.6 + sin(a) * 1.2), rock, Vector3(rng.randf(), rng.randf() * 3.0, rng.randf()))
		ProcBuildings._col_box(body, Vector3(4.0, 2.2, 2.4), Vector3(0, 1.1, -5.4))
		ProcBuildings._box(root, Vector3(0.3, 2.4, 0.3), Vector3(-1.2, 1.0, -4.2), wd, Vector3(0.0, 0.0, 0.7))
		ProcBuildings._box(root, Vector3(0.3, 2.0, 0.3), Vector3(1.0, 0.8, -4.0), wd, Vector3(0.3, 0.0, -0.9))
	# poste du contremaître : table, tonneaux, caisses, tas de minerai
	_vendor_table(root, body, Vector3(5.5, 0, 1.5), -0.4, Color(0.45, 0.2, 0.15))
	info["stalls"] = [_stall_pos(root, Vector3(5.2, 0, 2.7))]
	PoiBuilder._barrel(root, body, Vector3(8.0, 0, 0.2))
	PoiBuilder._barrel(root, body, Vector3(8.8, 0, 1.0))
	PoiBuilder._crate(root, body, Vector3(-5.0, 0, 1.5), 0.3)
	PoiBuilder._crate(root, body, Vector3(-5.8, 0, 0.6), 1.0, 0.65)
	var ore := ProcBuildings.mat(Color(0.36, 0.3, 0.3), 0.9)
	for i in 6:
		ProcBuildings._box(root, Vector3.ONE * rng.randf_range(0.4, 0.8), Vector3(-7.0 + rng.randf_range(-1.0, 1.0), 0.25, 3.5 + rng.randf_range(-1.0, 1.0)), ore, Vector3(rng.randf(), rng.randf(), 0))
	PoiBuilder._banner(root, Vector3(3.2, 0, 4.8), Color(0.55, 0.35, 0.12), 3.4)
	PoiBuilder._decor(root, rng, wg, 12.0, 20.0, 2, 0, 7)


# ------------------------------------------------------------------ chantier de Saint-Éloi

static func _buildsite(site: Dictionary, root: Node3D, rng: RandomNumberGenerator, info: Dictionary, wg: WorldGen) -> void:
	var body := ProcBuildings._body(root)
	var stage := WorldState.works_stage()
	var stone := PoiBuilder._stone()
	var wd := PoiBuilder._wood()
	var hw := 3.6       # demi-largeur de la chapelle (x)
	var hd := 5.0       # demi-profondeur (z) : porte côté +z
	var wall_t := 0.5
	if stage == 0:
		# piquets et cordeaux : l'emplacement est tracé
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				ProcBuildings._cyl(root, 0.07, 0.09, 1.6, Vector3(sx * hw, 0.8, sz * hd), wd, 6)
		for sz in [-1.0, 1.0]:
			ProcBuildings._box(root, Vector3(hw * 2.0, 0.03, 0.03), Vector3(0, 1.2, sz * hd), ProcBuildings.mat(Color(0.8, 0.75, 0.6)))
		for sx in [-1.0, 1.0]:
			ProcBuildings._box(root, Vector3(0.03, 0.03, hd * 2.0), Vector3(sx * hw, 1.2, 0), ProcBuildings.mat(Color(0.8, 0.75, 0.6)))
	else:
		# fondations en pierre (étape 1), murs (étape 2), toit et clocher (étape 3)
		var wall_h := 0.9 if stage == 1 else 3.4
		var side_z := hd
		ProcBuildings._box(root, Vector3(hw * 2.0 + 1.0, 0.35, hd * 2.0 + 1.0), Vector3(0, 0.17, 0), stone)
		ProcBuildings._col_box(body, Vector3(hw * 2.0 + 1.0, 0.35, hd * 2.0 + 1.0), Vector3(0, 0.17, 0))
		var y := 0.35 + wall_h * 0.5
		ProcBuildings._box(root, Vector3(hw * 2.0, wall_h, wall_t), Vector3(0, y, -side_z), stone)
		ProcBuildings._col_box(body, Vector3(hw * 2.0, wall_h, wall_t), Vector3(0, y, -side_z))
		for sx in [-1.0, 1.0]:
			ProcBuildings._box(root, Vector3(wall_t, wall_h, hd * 2.0), Vector3(sx * hw, y, 0), stone)
			ProcBuildings._col_box(body, Vector3(wall_t, wall_h, hd * 2.0), Vector3(sx * hw, y, 0))
		# façade avant : deux pans de mur autour de la porte (2,2 m)
		for sx in [-1.0, 1.0]:
			var seg := hw - 1.1
			ProcBuildings._box(root, Vector3(seg, wall_h, wall_t), Vector3(sx * (1.1 + seg * 0.5), y, side_z), stone)
			ProcBuildings._col_box(body, Vector3(seg, wall_h, wall_t), Vector3(sx * (1.1 + seg * 0.5), y, side_z))
		if stage == 2:
			# échafaudage et charpente en cours de pose
			for sx in [-1.0, 1.0]:
				for i in 3:
					ProcBuildings._cyl(root, 0.07, 0.07, 4.6, Vector3(sx * (hw + 0.9), 2.3, -3.0 + float(i) * 3.0), wd, 6)
				ProcBuildings._box(root, Vector3(0.12, 0.1, hd * 2.0), Vector3(sx * (hw + 0.9), 2.6, 0), wd)
				ProcBuildings._box(root, Vector3(1.0, 0.08, hd * 1.8), Vector3(sx * (hw + 0.4), 2.7, 0), wd)
			for i in 4:
				ProcBuildings._box(root, Vector3(hw * 2.0, 0.14, 0.14), Vector3(0, 3.9 + float(i) * 0.0, -3.2 + float(i) * 2.1), wd)
		if stage >= 3:
			# toit de tuiles, clocher, croix, autel et bougies
			ProcBuildings._mesh(root, _prism(Vector3(hw * 2.0 + 1.4, 2.6, hd * 2.0 + 1.2)), Vector3(0, 0.35 + wall_h + 1.3, 0), PoiBuilder._tiles(Color(0.85, 0.7, 0.6)))
			ProcBuildings._box(root, Vector3(1.6, 3.2, 1.6), Vector3(0, 0.35 + wall_h + 3.6, -hd + 1.4), stone)
			ProcBuildings._mesh(root, _prism(Vector3(2.0, 1.4, 2.0)), Vector3(0, 0.35 + wall_h + 5.9, -hd + 1.4), PoiBuilder._tiles(Color(0.85, 0.7, 0.6)))
			ProcBuildings._box(root, Vector3(0.12, 0.9, 0.12), Vector3(0, 0.35 + wall_h + 7.0, -hd + 1.4), PoiBuilder._wood(Color(0.3, 0.22, 0.15)))
			ProcBuildings._box(root, Vector3(0.6, 0.12, 0.12), Vector3(0, 0.35 + wall_h + 7.2, -hd + 1.4), PoiBuilder._wood(Color(0.3, 0.22, 0.15)))
			ProcBuildings._box(root, Vector3(1.8, 0.95, 0.8), Vector3(0, 0.8, -hd + 1.0), PoiBuilder._stone(Color(0.7, 0.68, 0.66)))
			ProcBuildings._col_box(body, Vector3(1.8, 0.95, 0.8), Vector3(0, 0.8, -hd + 1.0))
			for cx in [-0.6, 0.6]:
				ProcBuildings._cyl(root, 0.05, 0.05, 0.3, Vector3(cx, 1.4, -hd + 1.0), ProcBuildings.mat(Color(0.9, 0.88, 0.8)), 6)
				var flame := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.06
				sm.height = 0.14
				flame.mesh = sm
				flame.material_override = PoiBuilder._glow(Color(1.0, 0.75, 0.3))
				flame.position = Vector3(cx, 1.62, -hd + 1.0)
				root.add_child(flame)
			PoiBuilder._interact(root, "chapel", String(site["id"]), Vector3(0, 0.7, -hd + 2.0), "Prier à la chapelle de Saint-Éloi")
	# matériaux de chantier : pierres taillées, planches, charrette, tente du maître d'œuvre
	var cut := PoiBuilder._stone(Color(0.8, 0.78, 0.75))
	if stage < 3:
		for i in 7:
			ProcBuildings._box(root, Vector3(0.9, 0.5, 0.6), Vector3(-8.5 + float(i % 3) * 1.0, 0.25 + float(i / 3) * 0.5, 4.0 + float(i % 2)), cut, Vector3(0, rng.randf() * 0.3, 0))
		for i in 4:
			ProcBuildings._box(root, Vector3(3.0, 0.1, 0.3), Vector3(8.5, 0.1 + float(i) * 0.12, 3.0), wd, Vector3(0, 0.2, 0))
	var tent := ProcBuildings.make_tent(rng)
	tent.position = Vector3(-9.5, 0, -3.5)
	tent.rotation.y = 0.7
	root.add_child(tent)
	var cart := VillageKit.make_prop("Prop_Wagon", true) if VillageKit.available() else null
	if cart != null:
		cart.position = Vector3(9.0, 0, -4.0)
		cart.rotation.y = -0.4
		root.add_child(cart)
	PoiBuilder._barrel(root, body, Vector3(-7.0, 0, 6.5))
	PoiBuilder._crate(root, body, Vector3(-6.2, 0, 7.0), 0.5)
	root.add_child(_campfire_at(Vector3(-6.0, 0, 3.0)))
	PoiBuilder._decor(root, rng, wg, 9.0, 16.0, 3, 5, 3)


static func _prism(size: Vector3) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = size
	return m


static func _campfire_at(pos: Vector3) -> Node3D:
	var f := ProcBuildings.make_campfire()
	f.position = pos
	return f


# ------------------------------------------------------------------ relais du Gué

static func _relay(site: Dictionary, root: Node3D, rng: RandomNumberGenerator, info: Dictionary, wg: WorldGen) -> void:
	var body := ProcBuildings._body(root)
	var wd := PoiBuilder._wood(Color(0.5, 0.36, 0.24))
	# l'auberge-relais : une grande maison au fond, porte vers la cour (+Z)
	var inn := ProcBuildings.make_house(rng, String(site["id"]) + "_inn", -1, 1)
	inn.position = Vector3(0, 0, -6.0)
	root.add_child(inn)
	# écurie ouverte : 4 poteaux, toit de tuiles, auge, foin
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			ProcBuildings._cyl(root, 0.12, 0.14, 2.6, Vector3(10.0 + sx * 2.2, 1.3, -2.0 + sz * 2.0), wd, 6)
	ProcBuildings._mesh(root, _prism(Vector3(5.4, 1.3, 4.8)), Vector3(10.0, 3.2, -2.0), PoiBuilder._tiles(Color(0.85, 0.7, 0.6)))
	ProcBuildings._box(root, Vector3(2.8, 0.5, 0.6), Vector3(10.0, 0.45, -3.4), wd)
	ProcBuildings._col_box(body, Vector3(2.8, 0.5, 0.6), Vector3(10.0, 0.45, -3.4))
	var hay := ProcBuildings.make_haystack()
	hay.position = Vector3(12.5, 0, -4.5)
	root.add_child(hay)
	# barre d'attache et lanternes à l'entrée
	for sx in [-1.0, 1.0]:
		ProcBuildings._cyl(root, 0.08, 0.1, 1.3, Vector3(-7.0 + sx * 1.4, 0.65, 5.5), wd, 6)
	ProcBuildings._box(root, Vector3(3.0, 0.1, 0.1), Vector3(-7.0, 1.2, 5.5), wd)
	for tp in [Vector3(-2.2, 0, 6.5), Vector3(2.2, 0, 6.5)]:
		var t := ProcBuildings.make_torch_post(true)
		t.position = tp
		root.add_child(t)
	PoiBuilder._barrel(root, body, Vector3(-5.5, 0, -2.0))
	PoiBuilder._crate(root, body, Vector3(-6.4, 0, -2.8), 0.6)
	PoiBuilder._interact(root, "signpost", String(site["id"]), Vector3(4.0, 0.3, 6.0), "Lire le panneau du relais")
	var stalls: Array = [_stall_pos(root, Vector3(0, 0, 4.2))]
	if WorldState.caravan_present():
		# la caravane de Veldt : deux chariots, tentes, feu, étal du marchand, bannière
		if VillageKit.available():
			for k in 2:
				var w := VillageKit.make_prop("Prop_Wagon", true)
				if w != null:
					w.position = Vector3(-10.0 + float(k) * 4.5, 0, 9.0 + float(k))
					w.rotation.y = 0.3 - float(k) * 0.6
					root.add_child(w)
		for k in 2:
			var tent := ProcBuildings.make_tent(rng)
			tent.position = Vector3(-12.0 + float(k) * 3.8, 0, 3.0 - float(k) * 1.5)
			tent.rotation.y = 0.4 + float(k)
			tent.scale = Vector3.ONE * 0.9
			root.add_child(tent)
		root.add_child(_campfire_at(Vector3(-7.0, 0, 6.5)))
		_vendor_table(root, body, Vector3(-3.0, 0, 11.0), PI, Color(0.2, 0.35, 0.55))
		PoiBuilder._banner(root, Vector3(-1.0, 0, 11.5), Color(0.2, 0.35, 0.55), 3.6)
		for i in 4:
			PoiBuilder._crate(root, body, Vector3(-5.0 + float(i) * 0.9, 0, 12.2), float(i) * 0.4, 0.7)
		stalls.append(_stall_pos(root, Vector3(-3.0, 0, 9.8)))
	info["stalls"] = stalls
	PoiBuilder._decor(root, rng, wg, 15.0, 24.0, 4, 6, 3)


# ------------------------------------------------------------------ champ de la Dernière Lance

static func _battlefield(site: Dictionary, root: Node3D, rng: RandomNumberGenerator, info: Dictionary, wg: WorldGen) -> void:
	var body := ProcBuildings._body(root)
	var wd := PoiBuilder._wood(Color(0.35, 0.26, 0.18))
	var iron := ProcBuildings.mat(Color(0.35, 0.3, 0.28), 0.6)
	var mound := ProcBuildings.mat(Color(0.2, 0.17, 0.13), 1.0)
	var sid := String(site["id"])
	# stèle commémorative au centre, sur un socle
	var stone := PoiBuilder._stone(Color(0.7, 0.68, 0.66))
	ProcBuildings._box(root, Vector3(2.4, 0.4, 2.4), Vector3(0, 0.2, 0), stone)
	ProcBuildings._box(root, Vector3(0.9, 3.4, 0.5), Vector3(0, 2.1, 0), stone)
	ProcBuildings._col_box(body, Vector3(2.4, 0.4, 2.4), Vector3(0, 0.2, 0))
	ProcBuildings._col_box(body, Vector3(0.9, 3.4, 0.5), Vector3(0, 2.1, 0))
	PoiBuilder._banner(root, Vector3(1.8, 0, 0.6), Color(0.3, 0.2, 0.15), 3.4)
	# tertres funéraires avec croix de bois
	for i in 7:
		var a := float(i) / 7.0 * TAU + 0.4
		var rr := rng.randf_range(8.0, 15.0)
		var p := Vector3(cos(a) * rr, 0, sin(a) * rr)
		p.y = PoiBuilder._ground_y(wg, root, p)
		ProcBuildings._box(root, Vector3(1.8, 0.35, 3.0), p + Vector3(0, 0.15, 0), mound, Vector3(0, a, 0))
		ProcBuildings._box(root, Vector3(0.08, 1.0, 0.08), p + Vector3(0, 0.8, -1.2), wd, Vector3(0, a, 0.1))
		ProcBuildings._box(root, Vector3(0.5, 0.08, 0.08), p + Vector3(0, 1.05, -1.2), wd, Vector3(0, a, 0.1))
	# lances brisées, boucliers à terre, chariot renversé
	for i in 16:
		var a2 := rng.randf() * TAU
		var r2 := rng.randf_range(4.0, 20.0)
		var q := Vector3(cos(a2) * r2, 0, sin(a2) * r2)
		q.y = PoiBuilder._ground_y(wg, root, q)
		if i % 3 == 0:
			ProcBuildings._cyl(root, 0.35, 0.35, 0.06, q + Vector3(0, 0.05, 0), iron, 10, Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)))
		else:
			ProcBuildings._cyl(root, 0.03, 0.05, rng.randf_range(1.6, 3.2), q + Vector3(0, 0.7, 0), wd, 5, Vector3(rng.randf_range(-0.9, 0.9), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)))
	if VillageKit.available():
		var wagon := VillageKit.make_prop("Prop_Wagon", true)
		if wagon != null:
			wagon.position = Vector3(-13.0, 0.2, 6.0)
			wagon.rotation = Vector3(0.0, 0.9, 0.5)
			root.add_child(wagon)
	# feux follets : seulement la nuit
	var wisps := NightWisps.new()
	wisps.name = "Wisps"
	for i in 6:
		var a3 := rng.randf() * TAU
		var r3 := rng.randf_range(5.0, 17.0)
		var w := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.18
		sm.height = 0.36
		w.mesh = sm
		w.material_override = PoiBuilder._glow(Color(0.55, 0.9, 1.0))
		w.position = Vector3(cos(a3) * r3, 1.0, sin(a3) * r3)
		w.set_meta("base_y", rng.randf_range(0.8, 1.8))
		wisps.add_child(w)
	wisps.visible = false
	root.add_child(wisps)
	# insignes de soldats à ramasser (disparaissent une fois ramassés)
	for i in 5:
		var rid := "%s_r%d" % [sid, i]
		if bool(GameState.flags.get("picked_" + rid, false)):
			continue
		var a4 := float(i) / 5.0 * TAU + 0.9
		var r4 := rng.randf_range(7.0, 16.0)
		var rp := Vector3(cos(a4) * r4, 0, sin(a4) * r4)
		rp.y = PoiBuilder._ground_y(wg, root, rp) + 0.12
		ProcBuildings._box(root, Vector3(0.18, 0.04, 0.26), rp, PoiBuilder._glow(Color(0.8, 0.65, 0.25)), Vector3(0, rng.randf() * TAU, 0))
		PoiBuilder._interact(root, "relic", rid, rp, "Ramasser un insigne de soldat")
	info["camp"] = [root.global_position]
	PoiBuilder._decor(root, rng, wg, 12.0, 24.0, 3, 6, 5)


# ------------------------------------------------------------------ moulin de Perrin

static func _mill(site: Dictionary, root: Node3D, rng: RandomNumberGenerator, info: Dictionary, wg: WorldGen) -> void:
	var body := ProcBuildings._body(root)
	var fixed := WorldState.flag("mill_fixed")
	var stone := PoiBuilder._stone(Color(0.9, 0.86, 0.78))
	var wd := PoiBuilder._wood(Color(0.45, 0.32, 0.2))
	# tour tronconique, toit conique, porte
	ProcBuildings._cyl(root, 1.7, 2.7, 7.0, Vector3(0, 3.5, -3.0), stone, 14)
	ProcBuildings._col_cyl(body, 2.6, 7.0, Vector3(0, 3.5, -3.0))
	ProcBuildings._cyl(root, 0.05, 2.5, 2.4, Vector3(0, 8.2, -3.0), PoiBuilder._tiles(Color(0.8, 0.55, 0.45)), 14)
	ProcBuildings._box(root, Vector3(1.1, 2.0, 0.2), Vector3(0, 1.0, -0.4), wd)
	# ailes : un moyeu + deux poutres croisées + toiles ; cassées si le moulin n'est pas réparé
	var sails := WindmillSails.new()
	sails.name = "Sails"
	sails.position = Vector3(0, 6.2, -0.15)
	sails.spinning = fixed
	root.add_child(sails)
	ProcBuildings._cyl(sails, 0.28, 0.28, 0.6, Vector3.ZERO, wd, 8, Vector3(PI / 2.0, 0, 0))
	var cloth := PoiBuilder._cloth(Color(0.85, 0.8, 0.7))
	for k in 2:
		var rotz := float(k) * PI / 2.0
		var length := 8.4
		var beam := ProcBuildings._box(sails, Vector3(0.22, length, 0.14), Vector3.ZERO, wd)
		beam.rotation.z = rotz
		for sgn in [-1.0, 1.0]:
			if not fixed and k == 1 and sgn > 0.0:
				continue          # une aile arrachée
			var cl := ProcBuildings._box(sails, Vector3(0.9, length * 0.4, 0.05), Vector3.ZERO, cloth)
			cl.position = Vector3(0.55 * (1.0 if k == 0 else 0.0), 0.0, 0.1)
			cl.position = Basis(Vector3(0, 0, 1), rotz) * Vector3(0.55, sgn * length * 0.28, 0.1)
			cl.rotation.z = rotz
	if not fixed:
		# engrenages brisés et planches au sol
		for i in 6:
			ProcBuildings._cyl(root, 0.4, 0.4, 0.12, Vector3(3.5 + rng.randf_range(-1.0, 1.0), 0.07, 1.5 + rng.randf_range(-1.0, 1.5)), ProcBuildings.mat(Color(0.3, 0.26, 0.22)), 8, Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)))
		ProcBuildings._box(root, Vector3(2.2, 0.1, 0.3), Vector3(5.0, 0.1, 2.5), wd, Vector3(0, 0.6, 0))
	# chaumière du meunier, meule, sacs, charrette, étal
	var cottage := ProcBuildings.make_house(rng, String(site["id"]) + "_h", -1, 1)
	cottage.position = Vector3(-11.0, 0, 3.0)
	cottage.rotation.y = 0.5
	root.add_child(cottage)
	ProcBuildings._cyl(root, 1.0, 1.0, 0.3, Vector3(5.5, 0.15, -1.5), PoiBuilder._stone(Color(0.6, 0.58, 0.56)), 14)
	var sack := PoiBuilder._cloth(Color(0.8, 0.72, 0.55))
	for i in 5:
		ProcBuildings._box(root, Vector3(0.6, 0.8, 0.5), Vector3(-3.2 + float(i % 3) * 0.7, 0.4 + float(i / 3) * 0.8, 3.6), sack)
	ProcBuildings._col_box(body, Vector3(2.2, 1.6, 0.8), Vector3(-2.5, 0.8, 3.6))
	_vendor_table(root, body, Vector3(3.0, 0, 5.5), 0.2, Color(0.8, 0.65, 0.25))
	info["stalls"] = [_stall_pos(root, Vector3(3.0, 0, 6.6))]
	var cart := VillageKit.make_prop("Prop_Wagon", true) if VillageKit.available() else null
	if cart != null:
		cart.position = Vector3(9.0, 0, 4.5)
		cart.rotation.y = 1.0
		root.add_child(cart)
	PoiBuilder._decor(root, rng, wg, 10.0, 18.0, 3, 8, 2)


# ------------------------------------------------------------------ poste de garde du Val

static func _outpost(site: Dictionary, root: Node3D, rng: RandomNumberGenerator, info: Dictionary, wg: WorldGen) -> void:
	var body := ProcBuildings._body(root)
	var st := WorldState.raid_state()
	var lost := st == "lost"
	var wd := PoiBuilder._wood(Color(0.42, 0.3, 0.2))
	var burnt := ProcBuildings.mat(Color(0.1, 0.08, 0.07), 1.0)
	var rad := 13.0
	# palissade : poteaux en cercle, porte ouverte côté +Z ; en ruine si le poste est perdu
	for i in 36:
		var a := float(i) / 36.0 * TAU
		var p := Vector3(cos(a) * rad, 0, sin(a) * rad)
		if sin(a) > 0.9 and absf(cos(a)) < 0.25:
			continue                       # la porte
		if lost and rng.randf() < 0.4:
			continue
		p.y = PoiBuilder._ground_y(wg, root, p)
		var h := 3.2 if not lost else rng.randf_range(1.0, 3.0)
		ProcBuildings._cyl(root, 0.22, 0.28, h, p + Vector3(0, h * 0.5, 0), wd if not lost else burnt, 6)
		ProcBuildings._col_cyl(body, 0.3, h, p + Vector3(0, h * 0.5, 0))
	# tour de guet
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			ProcBuildings._cyl(root, 0.18, 0.22, 6.0, Vector3(-7.0 + sx * 1.4, 3.0, -6.0 + sz * 1.4), wd, 6)
	ProcBuildings._box(root, Vector3(3.6, 0.2, 3.6), Vector3(-7.0, 6.0, -6.0), wd)
	ProcBuildings._mesh(root, _prism(Vector3(4.2, 1.5, 4.2)), Vector3(-7.0, 7.0, -6.0), PoiBuilder._tiles(Color(0.55, 0.4, 0.35)))
	ProcBuildings._col_box(body, Vector3(3.2, 6.0, 3.2), Vector3(-7.0, 3.0, -6.0))
	# tentes, feu, râtelier d'armes, caisses
	for k in 2:
		var tent := ProcBuildings.make_tent(rng)
		tent.position = Vector3(5.5 + float(k) * 3.8, 0, -6.0 + float(k) * 2.0)
		tent.rotation.y = -0.6 + float(k) * 0.4
		root.add_child(tent)
	root.add_child(_campfire_at(Vector3(1.5, 0, -1.0)))
	for i in 3:
		ProcBuildings._cyl(root, 0.03, 0.04, 2.2, Vector3(-3.0 + float(i) * 0.5, 1.1, 3.5), wd, 5, Vector3(0.0, 0.0, 0.15))
	ProcBuildings._box(root, Vector3(2.0, 0.08, 0.3), Vector3(-2.5, 0.9, 3.5), wd)
	PoiBuilder._crate(root, body, Vector3(7.0, 0, 3.0), 0.4)
	PoiBuilder._barrel(root, body, Vector3(7.8, 0, 3.8))
	# bannière : bleue (garde royale) ; rouge sombre si le poste est tombé
	PoiBuilder._banner(root, Vector3(0, 0, rad - 2.0), Color(0.5, 0.05, 0.05) if lost else Color(0.15, 0.25, 0.55), 5.0)
	if st == "saved":
		PoiBuilder._banner(root, Vector3(-3.0, 0, rad - 2.0), Color(0.85, 0.7, 0.2), 4.0)
	if lost:
		for i in 6:
			var a2 := rng.randf() * TAU
			ProcBuildings._box(root, Vector3(0.8, 0.5, 0.8), Vector3(cos(a2) * 4.0, 0.25, sin(a2) * 4.0), burnt, Vector3(0, a2, 0))
	info["camp"] = [root.global_position]
	PoiBuilder._decor(root, rng, wg, 16.0, 24.0, 3, 3, 3)


# ------------------------------------------------------------------ champ de foire

static func _fairground(site: Dictionary, root: Node3D, rng: RandomNumberGenerator, info: Dictionary, wg: WorldGen) -> void:
	var body := ProcBuildings._body(root)
	var wd := PoiBuilder._wood(Color(0.5, 0.36, 0.24))
	var fair := WorldState.fair_present()
	var colors := [Color(0.75, 0.2, 0.18), Color(0.2, 0.4, 0.7), Color(0.85, 0.7, 0.2), Color(0.25, 0.6, 0.3), Color(0.6, 0.3, 0.6)]
	# mât de cocagne au centre
	ProcBuildings._cyl(root, 0.14, 0.2, 7.0, Vector3(0, 3.5, 0), wd, 8)
	ProcBuildings._col_cyl(body, 0.25, 7.0, Vector3(0, 3.5, 0))
	if fair:
		for i in 8:
			var a := float(i) / 8.0 * TAU
			var ribbon := ProcBuildings._box(root, Vector3(0.06, 4.8, 0.06), Vector3(cos(a) * 1.6, 4.6, sin(a) * 1.6), PoiBuilder._cloth(colors[i % colors.size()]))
			ribbon.rotation = Vector3(sin(a) * 0.3, 0.0, -cos(a) * 0.3)
		# étals colorés en couronne, guirlandes de fanions, scène du bouffon, bottes de foin, jeux
		var stalls: Array = []
		for i in 6:
			var a2 := float(i) / 6.0 * TAU + 0.3
			var p := Vector3(cos(a2) * 13.0, 0, sin(a2) * 13.0)
			var stall := ProcBuildings.make_stall(rng)
			stall.position = p
			stall.rotation.y = -a2 - PI / 2.0
			root.add_child(stall)
			if i == 0:
				stalls.append(_stall_pos(root, Vector3(cos(a2) * 11.2, 0, sin(a2) * 11.2)))
		info["stalls"] = stalls
		for i in 10:
			var a3 := float(i) / 10.0 * TAU
			ProcBuildings._cyl(root, 0.06, 0.06, 3.2, Vector3(cos(a3) * 17.0, 1.6, sin(a3) * 17.0), wd, 5)
			ProcBuildings._box(root, Vector3(0.5, 0.5, 0.04), Vector3(cos(a3 + 0.15) * 17.0, 3.0, sin(a3 + 0.15) * 17.0), PoiBuilder._cloth(colors[i % colors.size()]), Vector3(0, -a3, 0))
		ProcBuildings._box(root, Vector3(5.0, 0.6, 3.5), Vector3(-6.0, 0.3, 6.5), wd)
		ProcBuildings._col_box(body, Vector3(5.0, 0.6, 3.5), Vector3(-6.0, 0.3, 6.5))
		for i in 4:
			var hay := ProcBuildings.make_haystack()
			hay.position = Vector3(5.0 + float(i) * 2.4, 0, 8.5 + float(i % 2))
			root.add_child(hay)
		root.add_child(_campfire_at(Vector3(7.0, 0, -6.0)))
	PoiBuilder._interact(root, "fair_board", String(site["id"]), Vector3(4.0, 0.3, 4.0), "Lire le panneau de la foire")
	ProcBuildings._box(root, Vector3(1.2, 0.9, 0.1), Vector3(4.0, 1.5, 4.0), PoiBuilder._cloth(Color(0.55, 0.4, 0.25)))
	ProcBuildings._cyl(root, 0.06, 0.06, 1.6, Vector3(4.0, 0.8, 4.05), wd, 5)
	PoiBuilder._decor(root, rng, wg, 20.0, 28.0, 2, 8, 1)
