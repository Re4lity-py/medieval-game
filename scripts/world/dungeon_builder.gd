class_name DungeonBuilder
extends RefCounted
## Construit les ruines antiques (type "ancient", 3 variantes : temple, tour, chapelle) et les donjons
## (type "dungeon" : enceinte à porte au sud, quatre tours, donjon central avec butin) du monde.
## Placement : WorldGen.POI_TYPES. Gardiens : NpcDB.roster. Butin : LootChest (tier 1 ruines, tier 2 donjon).
## Origine = centre du site, au niveau du sol aplani ; la porte / l'entrée est au sud (+Z).
## Réutilise les aides de PoiBuilder (matériaux, décor, caisses, bannières).

static func build(site: Dictionary, root: Node3D, rng: RandomNumberGenerator, info: Dictionary, wg: WorldGen) -> void:
	match String(site["type"]):
		"ancient": _ancient(site, root, rng, info, wg)
		"dungeon": _dungeon(site, root, rng, info, wg)


# ------------------------------------------------------------------ aides

static func _light(root: Node3D, pos: Vector3, color: Color, energy: float, rng_range: float, night_only: bool) -> void:
	var l := FlickerLight.new()
	l.position = pos
	l.only_at_night = night_only
	l.base_energy = energy
	root.add_child(l)
	l.omni_range = rng_range
	l.light_color = color


static func _chest(root: Node3D, id: String, tier: int, pos: Vector3, yaw: float) -> void:
	var chest := LootChest.new()
	chest.name = "Chest_" + id.get_slice("_", id.get_slice_count("_") - 1)
	chest.position = pos
	chest.rotation.y = yaw
	chest.setup(id, tier)
	root.add_child(chest)


## Colonne (cassée si h est petit) : fût + chapiteau si entière.
static func _column(root: Node3D, body: StaticBody3D, pos: Vector3, h: float, stone: Material) -> void:
	ProcBuildings._cyl(root, 0.42, 0.5, h, pos + Vector3(0, h * 0.5, 0), stone, 10)
	ProcBuildings._col_cyl(body, 0.5, h, pos + Vector3(0, h * 0.5, 0))
	if h > 3.8:
		ProcBuildings._box(root, Vector3(1.1, 0.25, 1.1), pos + Vector3(0, h + 0.12, 0), stone)


## Pan de mur (avec collision) ; yaw en radians.
static func _wall(root: Node3D, body: StaticBody3D, size: Vector3, pos: Vector3, yaw: float, stone: Material) -> void:
	var p := pos + Vector3(0, size.y * 0.5, 0)
	ProcBuildings._box(root, size, p, stone, Vector3(0, yaw, 0))
	ProcBuildings._col_box(body, size, p, yaw)


static func _rubble(root: Node3D, rng: RandomNumberGenerator, wg: WorldGen, center: Vector3, spread: float, count: int, stone: Material) -> void:
	for i in count:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, spread)
		var s := rng.randf_range(0.3, 1.0)
		var lp := Vector3(center.x + cos(a) * r, 0.0, center.z + sin(a) * r)
		lp.y = PoiBuilder._ground_y(wg, root, lp) + s * 0.25
		ProcBuildings._box(root, Vector3(s, s * 0.6, s * rng.randf_range(0.7, 1.3)), lp, stone, Vector3(rng.randf() * 0.4, rng.randf() * TAU, rng.randf() * 0.4))


# ------------------------------------------------------------------ ruines antiques

static func _ancient(site: Dictionary, root: Node3D, rng: RandomNumberGenerator, info: Dictionary, wg: WorldGen) -> void:
	var sid := String(site["id"])
	var idx := int(sid.get_slice("_", 2))
	var body := ProcBuildings._body(root)
	var stone := PoiBuilder._stone(Color(0.8, 0.78, 0.74))
	var moss := PoiBuilder._stone(Color(0.62, 0.74, 0.54))
	var glow_col := Color(0.35, 0.85, 1.0)
	match idx % 3:
		0:
			# Temple effondré : estrade, deux rangées de colonnes (certaines brisées), autel et coffre
			ProcBuildings._box(root, Vector3(15.0, 0.5, 11.0), Vector3(0, 0.25, 0), stone)
			ProcBuildings._col_box(body, Vector3(15.0, 0.5, 11.0), Vector3(0, 0.25, 0))
			for row in [-1.0, 1.0]:
				for k in 4:
					var h := 5.2 if (k + int(row) + idx) % 3 != 0 else rng.randf_range(1.2, 2.8)
					_column(root, body, Vector3(-5.2 + float(k) * 3.46, 0.5, row * 4.0), h, stone if k % 2 == 0 else moss)
			ProcBuildings._box(root, Vector3(2.0, 1.0, 1.0), Vector3(0, 1.0, -3.6), moss)
			ProcBuildings._col_box(body, Vector3(2.0, 1.0, 1.0), Vector3(0, 1.0, -3.6))
			ProcBuildings._cyl(root, 0.9, 0.9, 0.03, Vector3(0, 0.52, -1.2), PoiBuilder._glow(glow_col), 16).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_light(root, Vector3(0, 1.6, -1.2), glow_col, 0.9, 12.0, true)
			_chest(root, sid + "_c0", 1, Vector3(0, 0.5, -5.8), 0.0)
		1:
			# Tour déchue : anneau de murs de hauteurs variées, brèche au sud, coffre au centre
			var segs := 8
			for i in segs:
				var a := float(i) / segs * TAU
				if absf(angle_difference(a, PI * 0.5)) < 0.45:
					continue          # brèche côté sud
				var h := rng.randf_range(2.0, 7.0)
				var p := Vector3(cos(a) * 7.0, 0.0, sin(a) * 7.0)
				_wall(root, body, Vector3(5.6, h, 1.0), p, -a + PI * 0.5, stone if i % 3 != 0 else moss)
			_rubble(root, rng, wg, Vector3(0, 0, 10.0), 5.0, 8, stone)
			ProcBuildings._cyl(root, 1.4, 1.4, 0.5, Vector3(0, 0.25, 0), moss, 12)
			ProcBuildings._col_cyl(body, 1.4, 0.5, Vector3(0, 0.25, 0))
			_chest(root, sid + "_c0", 1, Vector3(0, 0.5, 0), rng.randf_range(-0.5, 0.5))
			_light(root, Vector3(0, 2.0, 0), glow_col, 0.8, 11.0, true)
		_:
			# Chapelle des Lames oubliées : nef sans toit, arche à l'entrée, autel, tombes
			for sx in [-4.0, 4.0]:
				_wall(root, body, Vector3(0.9, rng.randf_range(2.5, 5.0), 7.0), Vector3(sx, 0, -3.0), 0.0, stone)
				_wall(root, body, Vector3(0.9, rng.randf_range(1.2, 3.0), 6.0), Vector3(sx, 0, 4.5), 0.0, moss)
			_wall(root, body, Vector3(8.9, 5.5, 0.9), Vector3(0, 0, -6.6), 0.0, stone)
			_column(root, body, Vector3(-2.2, 0, 8.4), 5.0, stone)
			_column(root, body, Vector3(2.2, 0, 8.4), 5.0, stone)
			ProcBuildings._box(root, Vector3(5.6, 0.5, 1.0), Vector3(0, 5.25, 8.4), moss)
			ProcBuildings._box(root, Vector3(1.8, 0.9, 0.9), Vector3(0, 0.45, -5.4), moss)
			ProcBuildings._col_box(body, Vector3(1.8, 0.9, 0.9), Vector3(0, 0.45, -5.4))
			for t in 3:
				var tp := Vector3(rng.randf_range(-2.5, 2.5), 0.0, 0.5 + float(t) * 2.6)
				ProcBuildings._box(root, Vector3(0.8, 0.3, 1.8), tp + Vector3(0, 0.15, 0), stone, Vector3(0, rng.randf_range(-0.2, 0.2), 0))
			_chest(root, sid + "_c0", 1, Vector3(0, 0.9, -5.4), 0.0)
			_light(root, Vector3(0, 1.8, -4.8), Color(1.0, 0.82, 0.5), 0.9, 9.0, true)
	_rubble(root, rng, wg, Vector3.ZERO, float(site["radius"]) * 0.9, 12, stone)
	PoiBuilder._decor(root, rng, wg, 9.0, float(site["radius"]) + 4.0, 5, 6, 3)
	# campement des pillards au sud (les gardiens se tiennent autour du point `camp`)
	var fire := ProcBuildings.make_campfire()
	fire.position = Vector3(0, 0, 13.0)
	root.add_child(fire)
	info["camp"] = [root.to_global(Vector3(0, 0, 13.0))]


# ------------------------------------------------------------------ donjon

static func _dungeon(site: Dictionary, root: Node3D, rng: RandomNumberGenerator, info: Dictionary, wg: WorldGen) -> void:
	var sid := String(site["id"])
	var body := ProcBuildings._body(root)
	var stone := PoiBuilder._stone(Color(0.7, 0.68, 0.66))
	var dark := PoiBuilder._stone(Color(0.5, 0.49, 0.5))
	var roof := PoiBuilder._tiles(Color(0.55, 0.5, 0.5))
	var S := 21.0            # demi-côté de l'enceinte
	var WH := 6.5            # hauteur des courtines
	var T := 1.6             # épaisseur
	# Enceinte : nord, est, ouest pleins ; sud ouvert sur 6 m (la porte)
	_wall(root, body, Vector3(2.0 * S + T, WH, T), Vector3(0, 0, -S), 0.0, stone)
	_wall(root, body, Vector3(T, WH, 2.0 * S), Vector3(S, 0, 0), 0.0, stone)
	_wall(root, body, Vector3(T, WH, 2.0 * S), Vector3(-S, 0, 0), 0.0, stone)
	var seg := S - 3.0
	_wall(root, body, Vector3(seg, WH, T), Vector3(-(S + 3.0) * 0.5, 0, S), 0.0, stone)
	_wall(root, body, Vector3(seg, WH, T), Vector3((S + 3.0) * 0.5, 0, S), 0.0, stone)
	# Tours d'angle et piliers de la porte
	for cx in [-S, S]:
		for cz in [-S, S]:
			ProcBuildings._cyl(root, 3.6, 3.8, 11.0, Vector3(cx, 5.5, cz), dark, 14)
			ProcBuildings._col_cyl(body, 3.8, 11.0, Vector3(cx, 5.5, cz))
			ProcBuildings._cyl(root, 0.1, 4.4, 3.6, Vector3(cx, 12.8, cz), roof, 14)
	for gx in [-3.4, 3.4]:
		ProcBuildings._box(root, Vector3(1.4, 8.0, 1.8), Vector3(gx, 4.0, S), dark)
		ProcBuildings._col_box(body, Vector3(1.4, 8.0, 1.8), Vector3(gx, 4.0, S))
		var torch := ProcBuildings.make_torch_post(true)
		torch.position = Vector3(gx * 1.45, 0, S + 2.4)
		root.add_child(torch)
	ProcBuildings._box(root, Vector3(8.2, 1.2, 1.8), Vector3(0, 8.0, S), dark)         # linteau
	PoiBuilder._banner(root, Vector3(-5.2, 0, S + 1.6), Color(0.3, 0.04, 0.04), 4.6)
	PoiBuilder._banner(root, Vector3(5.2, 0, S + 1.6), Color(0.3, 0.04, 0.04), 4.6)

	# Donjon central, au fond de la cour : 16 x 12, hauteur 11, entrée au sud (porte de 3 m)
	var kz := -12.5
	var KH := 11.0
	var kt := 1.0
	_wall(root, body, Vector3(16.0, KH, kt), Vector3(0, 0, kz - 6.0), 0.0, dark)               # fond
	_wall(root, body, Vector3(kt, KH, 12.0), Vector3(-8.0, 0, kz), 0.0, dark)
	_wall(root, body, Vector3(kt, KH, 12.0), Vector3(8.0, 0, kz), 0.0, dark)
	_wall(root, body, Vector3(6.5, KH, kt), Vector3(-4.75, 0, kz + 6.0), 0.0, dark)          # façade gauche
	_wall(root, body, Vector3(6.5, KH, kt), Vector3(4.75, 0, kz + 6.0), 0.0, dark)           # façade droite
	ProcBuildings._box(root, Vector3(3.2, KH - 4.0, kt), Vector3(0, 4.0 + (KH - 4.0) * 0.5, kz + 6.0), dark)   # au-dessus de la porte
	ProcBuildings._box(root, Vector3(17.0, 0.8, 13.0), Vector3(0, KH + 0.4, kz), dark)      # toit plat
	ProcBuildings._cyl(root, 0.1, 9.5, 4.5, Vector3(0, KH + 3.0, kz), roof, 4, Vector3(0, PI / 4.0, 0))
	ProcBuildings._box(root, Vector3(15.0, 0.1, 11.0), Vector3(0, 0.05, kz), stone)           # dalle intérieure
	# Intérieur : butin du chef, brasiers, bannières
	_chest(root, sid + "_c0", 2, Vector3(-4.8, 0.1, kz - 4.6), 0.15)
	_chest(root, sid + "_c1", 2, Vector3(4.8, 0.1, kz - 4.6), -0.15)
	_light(root, Vector3(-5.5, 3.0, kz), Color(1.0, 0.65, 0.3), 1.6, 12.0, false)
	_light(root, Vector3(5.5, 3.0, kz), Color(1.0, 0.65, 0.3), 1.6, 12.0, false)
	for bx in [-6.2, 6.2]:
		PoiBuilder._banner(root, Vector3(bx, 0.1, kz - 5.2), Color(0.35, 0.05, 0.05), 5.0)
	var inner := ProcBuildings._body(root)
	PoiBuilder._barrel(root, inner, Vector3(-6.4, 0.1, kz + 3.8))
	PoiBuilder._crate(root, inner, Vector3(6.2, 0.1, kz + 4.2), 0.5)

	# Cour : brasier central (point de ralliement des gardiens), caisses, tonneaux, râteliers de fortune
	var fire := ProcBuildings.make_campfire()
	fire.position = Vector3(0, 0, 5.0)
	root.add_child(fire)
	for i in 3:
		var a := float(i) / 3.0 * TAU + 0.5
		PoiBuilder._sit_log(root, body, Vector3(cos(a) * 2.6, 0, 5.0 + sin(a) * 2.6), -a + PI / 2.0)
	PoiBuilder._crate(root, body, Vector3(-14.0, 0, 12.0), 0.3)
	PoiBuilder._crate(root, body, Vector3(-14.8, 0, 10.8), 1.1, 0.65)
	PoiBuilder._barrel(root, body, Vector3(15.0, 0, 11.0))
	PoiBuilder._barrel(root, body, Vector3(15.8, 0, 12.0))
	_chest(root, sid + "_c2", 1, Vector3(16.0, 0, -2.0), -PI * 0.5)
	# colonnes brisées dans la cour
	for i in 3:
		var cp := Vector3(rng.randf_range(-16.0, 16.0), 0.0, rng.randf_range(0.0, 14.0))
		if absf(cp.x) < 5.0:
			cp.x += 8.0
		_column(root, body, cp, rng.randf_range(1.5, 3.2), stone)
	PoiBuilder._decor(root, rng, wg, S + 7.0, float(site["radius"]) + 8.0, 6, 3, 6)
	info["camp"] = [root.to_global(Vector3(0, 0, 5.0))]
