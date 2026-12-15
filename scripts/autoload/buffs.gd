extends Node
## Effets temporaires des plats cuisinés (V1.4). Types :
##   "regen"    : +2 PV par seconde ;
##   "stamina"  : l'endurance revient deux fois plus vite ;
##   "strength" : +15 % de dégâts (mêlée et arc).
## Non sauvegardé (durées courtes) ; remis à zéro à chaque nouvelle partie / chargement.

const NAMES := {"regen": "Régénération", "stamina": "Souffle", "strength": "Force"}
const REGEN_PER_SEC := 2.0

var active: Dictionary = {}     # type -> secondes restantes


func _ready() -> void:
	EventBus.game_loaded.connect(func(_ok): clear())


func clear() -> void:
	active.clear()


func apply(type: String, seconds: float) -> void:
	if type == "" or seconds <= 0.0:
		return
	active[type] = maxf(float(active.get(type, 0.0)), seconds)
	EventBus.notify.emit("%s (%d s)" % [NAMES.get(type, type), int(seconds)], 3.0)


func has(type: String) -> bool:
	return float(active.get(type, 0.0)) > 0.0


func stamina_mult() -> float:
	return 2.0 if has("stamina") else 1.0


func damage_mult() -> float:
	return 1.15 if has("strength") else 1.0


func summary() -> String:
	var parts: PackedStringArray = []
	for k in active.keys():
		parts.append("%s %ds" % [NAMES.get(k, k), int(active[k])])
	return ", ".join(parts)


func _process(delta: float) -> void:
	if active.is_empty():
		return
	if not GameState.in_game:
		active.clear()
		return
	if has("regen"):
		var p: PlayerController = GameState.player as PlayerController
		if p != null and is_instance_valid(p) and not p.health.is_dead:
			p.health.heal(REGEN_PER_SEC * delta)
	for k in active.keys():
		active[k] = float(active[k]) - delta
		if float(active[k]) <= 0.0:
			active.erase(k)
			EventBus.notify.emit("L'effet « %s » se dissipe." % NAMES.get(k, k), 2.5)
