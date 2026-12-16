class_name PortProp
extends Node3D
## Éléments animés du port (V1.7) : bateaux qui tanguent (mode "bob"), faisceau du phare qui tourne la nuit
## (mode "beam"), voilier qui croise au large (mode "sail").

var mode := "bob"
var _t := 0.0
var _phase := 0.0
var _base := Vector3.ZERO
var _light: SpotLight3D
var _omni: OmniLight3D
var _center := Vector3.ZERO
var _radius := 0.0
var _speed := 0.0
var _poll := 0.0


func setup(new_mode: String) -> void:
	mode = new_mode


func _ready() -> void:
	_phase = float(absi(name.hash()) % 628) / 100.0
	_base = position
	if mode == "sail":
		_center = position
		_radius = 60.0 + float(absi(name.hash()) % 30)
		_speed = 0.035


## Le phare : projecteur tournant + halo (à appeler une fois le nœud dans l'arbre).
func make_beam(lamp_pos: Vector3) -> void:
	_light = SpotLight3D.new()
	_light.position = lamp_pos
	_light.spot_range = 150.0
	_light.spot_angle = 12.0
	_light.light_color = Color(1.0, 0.92, 0.7)
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	add_child(_light)
	_omni = OmniLight3D.new()
	_omni.position = lamp_pos
	_omni.omni_range = 14.0
	_omni.light_color = Color(1.0, 0.85, 0.55)
	_omni.light_energy = 0.0
	add_child(_omni)


func _process(delta: float) -> void:
	_t += delta
	match mode:
		"bob":
			position.y = _base.y + sin(_t * 1.2 + _phase) * 0.12
			rotation.z = sin(_t * 0.9 + _phase) * 0.035
			rotation.x = sin(_t * 0.7 + _phase * 1.3) * 0.02
		"sail":
			var a := _t * _speed + _phase
			position = _center + Vector3(cos(a) * _radius, sin(_t * 1.1 + _phase) * 0.1, sin(a) * _radius * 0.6)
			rotation.y = -a + PI * 0.5 + 0.3
			rotation.z = sin(_t * 0.8 + _phase) * 0.05
		"beam":
			if _light != null:
				_light.rotation.y += delta * 0.9
				_poll -= delta
				if _poll <= 0.0:
					_poll = 1.0
					var night := clampf(0.2 - WorldClock.sun_elevation(), 0.0, 0.4) / 0.4
					_light.light_energy = 14.0 * night
					_omni.light_energy = 2.5 * night
