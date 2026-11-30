class_name WindmillSails
extends Node3D
## Ailes du moulin de Perrin : tournent quand le moulin est réparé (spinning), sinon restent immobiles.

var spinning := true
var speed := 0.55


func _process(delta: float) -> void:
	if spinning:
		rotation.z += delta * speed
