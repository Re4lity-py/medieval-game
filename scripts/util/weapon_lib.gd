class_name WeaponLib
extends RefCounted
## V2.1 : modèles procéduraux des armes de forge, tenus dans la main droite (axe +Y = vers le bout de l'arme).

const STEEL := Color(0.78, 0.8, 0.85)
const DARK := Color(0.38, 0.39, 0.43)
const WOOD := Color(0.4, 0.25, 0.12)
const BRASS := Color(0.75, 0.6, 0.25)


static func _box(root: Node3D, size: Vector3, pos: Vector3, col: Color, metal: float = 0.7, rot_z: float = 0.0) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = metal
	mat.roughness = 0.4 if metal > 0.0 else 0.85
	m.material_override = mat
	m.position = pos
	m.rotation.z = rot_z
	root.add_child(m)


static func _sword(root: Node3D, length: float, width: float, blade: Color, guard: Color) -> void:
	_box(root, Vector3(0.035, 0.2, 0.035), Vector3(0, 0.0, 0), WOOD, 0.0)
	_box(root, Vector3(width * 3.2, 0.04, 0.05), Vector3(0, 0.12, 0), guard)
	_box(root, Vector3(width, length, 0.022), Vector3(0, 0.14 + length * 0.5, 0), blade)
	_box(root, Vector3(width * 0.71, width * 0.71, 0.021), Vector3(0, 0.14 + length, 0), blade, 0.7, PI * 0.25)


static func make(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "ForgedWeapon"
	match id:
		"dagger":
			_sword(root, 0.38, 0.06, STEEL, DARK)
		"sabre":
			_box(root, Vector3(0.035, 0.2, 0.035), Vector3.ZERO, WOOD, 0.0)
			_box(root, Vector3(0.2, 0.04, 0.05), Vector3(0, 0.12, 0), BRASS)
			for i in 6:
				var t := float(i) / 5.0
				_box(root, Vector3(0.065, 0.19, 0.022), Vector3(0.17 * t * t, 0.22 + 0.16 * i, 0), STEEL, 0.7, -0.38 * t)
		"bastard":
			_sword(root, 1.12, 0.085, STEEL, DARK)
		"damascus":
			_sword(root, 1.0, 0.08, Color(0.5, 0.58, 0.7), BRASS)
		"axe":
			_box(root, Vector3(0.04, 0.95, 0.04), Vector3(0, 0.34, 0), WOOD, 0.0)
			_box(root, Vector3(0.24, 0.2, 0.03), Vector3(0.13, 0.7, 0), STEEL)
			_box(root, Vector3(0.07, 0.36, 0.028), Vector3(0.27, 0.7, 0), STEEL)
		"mace":
			_box(root, Vector3(0.04, 0.75, 0.04), Vector3(0, 0.25, 0), WOOD, 0.0)
			_box(root, Vector3(0.13, 0.19, 0.13), Vector3(0, 0.7, 0), DARK)
			_box(root, Vector3(0.27, 0.13, 0.035), Vector3(0, 0.7, 0), STEEL)
			var fin := Node3D.new()
			fin.rotation.y = PI * 0.5
			root.add_child(fin)
			_box(fin, Vector3(0.27, 0.13, 0.035), Vector3(0, 0.7, 0), STEEL)
		"hammer":
			_box(root, Vector3(0.05, 1.2, 0.05), Vector3(0, 0.44, 0), WOOD, 0.0)
			_box(root, Vector3(0.46, 0.2, 0.17), Vector3(0, 1.05, 0), DARK)
		"halberd":
			_box(root, Vector3(0.045, 2.0, 0.045), Vector3(0, 0.55, 0), WOOD, 0.0)
			_box(root, Vector3(0.28, 0.34, 0.03), Vector3(0.16, 1.38, 0), STEEL)
			_box(root, Vector3(0.18, 0.06, 0.03), Vector3(-0.11, 1.43, 0), STEEL)
			_box(root, Vector3(0.06, 0.4, 0.03), Vector3(0, 1.73, 0), STEEL)
	return root
