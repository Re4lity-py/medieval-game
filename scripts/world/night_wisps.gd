class_name NightWisps
extends Node3D
## Feux follets du champ de bataille : n'apparaissent que la nuit et flottent doucement.

var _t := 0.0


func _process(delta: float) -> void:
	var night: bool = WorldClock.is_night()
	if visible != night:
		visible = night
	if not night:
		return
	_t += delta
	var i := 0
	for c in get_children():
		if c is Node3D:
			c.position.y = float(c.get_meta("base_y", 1.0)) + sin(_t * 0.8 + float(i) * 1.7) * 0.35
			i += 1
