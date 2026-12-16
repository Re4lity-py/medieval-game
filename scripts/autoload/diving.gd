extends Node
## Plongée (V1.6) : sous la surface, le souffle s'épuise (25 s de base, +1,5 s par trouvaille sous-marine, plafond
## +20 s). À sec, il se recharge vite. À bout de souffle, on se noie à petit feu. L'eau teinte l'écran, épaissit le
## brouillard (WeatherManager) et le joueur peut nager vers le haut en maintenant « saut » (voir PlayerController).

const BASE_BREATH := 25.0
const MAX_BONUS := 20.0
const BONUS_PER_FIND := 1.5

var breath := BASE_BREATH
var submerged := false            # la tête est sous l'eau
var in_deep := false              # le buste est sous l'eau : on nage
var _k := 0.0                     # 0..1, immersion lissée (teinte, brouillard)
var _dmg_t := 0.0
var _warned := false
var _tint: ColorRect


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	_tint = ColorRect.new()
	_tint.color = Color(0.04, 0.28, 0.42, 0.0)
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tint.visible = false
	layer.add_child(_tint)


func found_count() -> int:
	return (GameState.flags.get("dive_found", {}) as Dictionary).size()


func max_breath() -> float:
	return BASE_BREATH + minf(MAX_BONUS, float(found_count()) * BONUS_PER_FIND)


func fog_mult() -> float:
	return lerpf(1.0, 7.0, _k)


## Hauteur de l'œil sous la surface ? (testable sans joueur)
static func head_under(feet_y: float) -> bool:
	return feet_y + 1.65 < WorldGen.WATER_LEVEL


static func chest_under(feet_y: float) -> bool:
	return feet_y + 0.95 < WorldGen.WATER_LEVEL


func _process(delta: float) -> void:
	var pl := GameState.player as PlayerController
	if pl == null or not is_instance_valid(pl) or not GameState.in_game:
		submerged = false
		in_deep = false
		_k = move_toward(_k, 0.0, delta * 3.0)
		_tint.visible = false
		return
	var y := pl.global_position.y
	submerged = head_under(y) and pl.mounted_horse == null
	in_deep = chest_under(y) and pl.mounted_horse == null
	_k = move_toward(_k, 1.0 if submerged else 0.0, delta * 3.5)
	_tint.visible = _k > 0.01
	_tint.color.a = 0.38 * _k
	var mx := max_breath()
	if submerged:
		breath = maxf(0.0, breath - delta)
		if breath < 6.0 and not _warned:
			_warned = true
			EventBus.notify.emit("Vous manquez d'air : remontez !", 3.0)
		if breath <= 0.0:
			_dmg_t -= delta
			if _dmg_t <= 0.0:
				_dmg_t = 1.0
				pl.health.take_damage(7.0, null)
	else:
		_dmg_t = 0.0
		breath = minf(mx, breath + 9.0 * delta)
		if breath > mx * 0.6:
			_warned = false
	breath = minf(breath, mx)
