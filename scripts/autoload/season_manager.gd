extends Node
## Saisons (V1.3). L'année dure 4 x DAYS_PER_SEASON jours de jeu ; le jour 1 est le premier jour du printemps.
## Tout est dérivé de WorldClock (jour + heure) : rien à sauvegarder, sauf la couverture de neige.
##
## Fournit : saison courante, température, décalage du soleil (jours longs l'été, courts l'hiver),
## teintes du feuillage / de l'herbe / du sol (variables globales de shader), couverture de neige.
## Variables globales de shader (project.godot) : season_foliage, season_grass (couleurs), season_snow,
## season_leafdrop (chute des feuilles des arbres à feuilles caduques).

enum Season { SPRING, SUMMER, AUTUMN, WINTER }

const DAYS_PER_SEASON := 12
const NAMES := {Season.SPRING: "Printemps", Season.SUMMER: "Été", Season.AUTUMN: "Automne", Season.WINTER: "Hiver"}
# Valeurs « au cœur » de chaque saison (printemps, été, automne, hiver), mélangées en fin de saison.
const BASE_TEMP := [12.0, 24.0, 11.0, -3.0]
const SUN_BIAS := [0.0, 0.10, -0.01, -0.11]
const FOLIAGE := [Color(1.08, 1.12, 0.92), Color(1.0, 1.0, 1.0), Color(1.55, 0.95, 0.45), Color(0.95, 1.0, 1.05)]
const GRASS := [Color(1.05, 1.1, 0.95), Color(1.05, 1.0, 0.85), Color(1.35, 1.0, 0.6), Color(1.0, 1.0, 1.05)]
const LEAF_DROP := [0.0, 0.0, 0.35, 0.92]
# Ajustement du sol Terrain3D (macro_variation1 / 2) : plus clair et froid l'hiver.
const GROUND1 := [Color(0.82, 0.95, 0.72), Color(0.9, 0.95, 0.65), Color(1.0, 0.85, 0.6), Color(1.45, 1.55, 1.7)]
const GROUND2 := [Color(1.12, 1.05, 0.86), Color(1.2, 1.1, 0.8), Color(1.2, 0.95, 0.7), Color(1.6, 1.65, 1.75)]

var season: int = Season.SPRING
var day_in_season := 1
var snow_cover := 0.0          # 0..1
var _poll := 0.0
var _last_ground := -1.0


func _ready() -> void:
	EventBus.day_changed.connect(_on_day_changed)
	EventBus.game_loaded.connect(func(_ok): refresh_after_load())
	_recompute()


## Position dans l'année, 0..4 (0 = début du printemps).
func season_pos() -> float:
	var d := float(WorldClock.day - 1) + WorldClock.hour / 24.0
	return fposmod(d / float(DAYS_PER_SEASON), 4.0)


func season_name() -> String:
	return NAMES[season]


## Mélange les valeurs de deux saisons voisines sur le dernier tiers de la saison.
func _blend_f(arr: Array) -> float:
	var s := season_pos()
	var i := int(floor(s))
	var k := smoothstep(0.66, 1.0, s - float(i))
	return lerpf(float(arr[i % 4]), float(arr[(i + 1) % 4]), k)


func _blend_c(arr: Array) -> Color:
	var s := season_pos()
	var i := int(floor(s))
	var k := smoothstep(0.66, 1.0, s - float(i))
	return (arr[i % 4] as Color).lerp(arr[(i + 1) % 4] as Color, k)


## Décalage vertical du soleil : > 0 allonge les jours (été), < 0 les raccourcit (hiver).
func sun_bias() -> float:
	return _blend_f(SUN_BIAS)


## Température en °C : saison + cycle jour/nuit + météo.
func temperature() -> float:
	var t := _blend_f(BASE_TEMP)
	t += 4.5 * WorldClock.sun_elevation()
	match WeatherManager.state:
		WeatherManager.State.RAIN: t -= 3.0
		WeatherManager.State.STORM: t -= 4.0
		WeatherManager.State.FOG: t -= 1.5
		WeatherManager.State.SNOW: t = minf(t - 2.0, -0.5)
		WeatherManager.State.CLEAR: t += 1.5
	return t + RegionManager.temp_offset()     # V1.5 : marais tiède, landes chaudes, vallée gelée


func is_cold() -> bool:
	return temperature() < 1.0


## Facteur de croissance des cultures d'une saison donnée (voir CropDB).
func growth_season_ok(seasons: Array) -> bool:
	return seasons.has(season)


func _on_day_changed(_d: int) -> void:
	var old := season
	_recompute()
	if season != old and GameState.in_game:
		EventBus.season_changed.emit(season_name())
		var msg := {
			Season.SPRING: "le printemps revient : on sème, les prés reverdissent.",
			Season.SUMMER: "l'été s'installe : les jours sont longs, les orages guettent.",
			Season.AUTUMN: "l'automne arrive : les feuilles rougissent, c'est le temps des récoltes.",
			Season.WINTER: "l'hiver est là : le froid mord, les champs dorment.",
		}
		EventBus.notify.emit("Nouvelles du royaume : " + String(msg[season]), 7.0)


func _recompute() -> void:
	season = int(floor(season_pos())) % 4
	day_in_season = (WorldClock.day - 1) % DAYS_PER_SEASON + 1


func refresh_after_load() -> void:
	_recompute()
	snow_cover = float(GameState.flags.get("snow_cover", 0.0))
	_last_ground = -1.0
	_apply_globals(true)


func _process(delta: float) -> void:
	if not GameState.in_game:
		return
	_poll -= delta
	if _poll > 0.0:
		return
	var dt := 0.5 + maxf(0.0, -_poll)
	_poll = 0.5
	_recompute()
	# Neige : s'accumule tant qu'il neige (ou qu'il gèle l'hiver), fond quand il fait doux.
	var snowing := WeatherManager.state == WeatherManager.State.SNOW
	var temp := temperature()
	if snowing:
		snow_cover = minf(1.0, snow_cover + 0.006 * dt)
	elif temp > 1.5:
		snow_cover = maxf(0.0, snow_cover - (0.004 + 0.002 * clampf(temp / 10.0, 0.0, 2.0)) * dt)
	elif season == Season.WINTER and temp < -1.0:
		snow_cover = minf(1.0, snow_cover + 0.0006 * dt)
	GameState.flags["snow_cover"] = snow_cover
	_apply_globals(false)


func _apply_globals(force: bool) -> void:
	var snow_vis := RegionManager.mix_snow(snow_cover)
	RenderingServer.global_shader_parameter_set("season_foliage", RegionManager.mix_foliage(_blend_c(FOLIAGE)))
	RenderingServer.global_shader_parameter_set("season_grass", RegionManager.mix_grass(_blend_c(GRASS)))
	RenderingServer.global_shader_parameter_set("season_snow", snow_vis)
	RenderingServer.global_shader_parameter_set("season_leafdrop", _blend_f(LEAF_DROP))
	# Sol (Terrain3D) : on ne le met à jour que s'il a sensiblement changé.
	var key := season_pos() * 10.0 + snow_vis * 7.0 + RegionManager.weight("marsh") * 3.0 + RegionManager.weight("landes") * 5.0 + RegionManager.weight("frozen") * 9.0
	if not force and absf(key - _last_ground) < 0.4:
		return
	_last_ground = key
	var t = GameState.terrain
	if t == null or t.get("material") == null:
		return
	var m = t.material
	if not m.has_method("set_shader_param"):
		return
	var white := Color(1.5, 1.6, 1.75)
	m.set_shader_param("macro_variation1", RegionManager.mix_ground1(_blend_c(GROUND1)).lerp(white, snow_vis * 0.8))
	m.set_shader_param("macro_variation2", RegionManager.mix_ground2(_blend_c(GROUND2)).lerp(white, snow_vis * 0.8))
