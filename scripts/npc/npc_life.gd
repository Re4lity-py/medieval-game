class_name NpcLife
extends Node
## PNJ plus vivants (V1.3). Composant attaché à chaque PNJ non hostile :
##  - s'abrite quand il pleut / neige / gronde l'orage (va vers sa maison) ;
##  - salue le joueur qui passe à proximité (bulle de texte, se tourne vers lui) ;
##  - bavarde avec un voisin pendant les heures de sociabilité (bulles alternées) ;
##  - commente la météo, la saison et l'heure (remarques spontanées, rares).
## Local à chaque joueur (aucune synchronisation réseau).

const GREET_RANGE := 7.0
const CHAT_RANGE := 4.5
const BUBBLE_TIME := 4.0

var npc: Npc
var _bubble: Label3D
var _bubble_t := 0.0
var _greet_cd := 0.0
var _bark_cd := 0.0
var _chat_partner: Npc = null
var _chat_t := 0.0
var _chat_turn := false
var _scan_t := 0.0
var _greeted: Dictionary = {}     # jour -> vrai : un salut par jour de jeu


func setup(n: Npc) -> void:
	npc = n


func _ready() -> void:
	name = "NpcLife"
	add_to_group("npc_life")
	_bubble = Label3D.new()
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.pixel_size = 0.0055
	_bubble.font_size = 34
	_bubble.outline_size = 10
	_bubble.modulate = Color(1.0, 0.97, 0.85)
	_bubble.position = Vector3(0, 2.55, 0)
	_bubble.visible = false
	_bubble.no_depth_test = false
	npc.add_child(_bubble)
	_greet_cd = randf_range(2.0, 8.0)
	_bark_cd = randf_range(40.0, 160.0)


# ------------------------------------------------------------------ abri

## Vrai quand le mauvais temps pousse le PNJ à rentrer (jamais pour les gardes / marchands à leur poste).
static func wants_shelter(role: String) -> bool:
	if role == "guard" or role == "merchant" or role == "innkeeper" or role == "bandit":
		return false
	match WeatherManager.state:
		WeatherManager.State.STORM, WeatherManager.State.RAIN:
			return WeatherManager.rain > 0.35
		WeatherManager.State.SNOW:
			return WeatherManager.snow > 0.5 and SeasonManager.temperature() < -3.0
	return false


# ------------------------------------------------------------------ boucle

func _process(delta: float) -> void:
	if npc == null or npc.is_dead or npc.hostile:
		return
	if _bubble_t > 0.0:
		_bubble_t -= delta
		if _bubble_t <= 0.0:
			_bubble.visible = false
	if not npc.visible or npc._inside or npc._dist_pl > 40.0:
		return
	_greet_cd = maxf(0.0, _greet_cd - delta)
	_bark_cd -= delta
	_scan_t -= delta
	if _chat_partner != null:
		_run_chat(delta)
		return
	_greet_player()
	if _scan_t <= 0.0:
		_scan_t = randf_range(2.0, 4.0)
		_try_start_chat()
	if _bark_cd <= 0.0:
		_bark_cd = randf_range(90.0, 220.0)
		if npc._dist_pl < 22.0 and _bubble_t <= 0.0:
			say(_bark_line())


func say(text: String, seconds: float = BUBBLE_TIME) -> void:
	_bubble.text = text
	_bubble.visible = true
	_bubble_t = seconds


func _face(target: Vector3) -> void:
	var to := target - npc.global_position
	npc._yaw = atan2(-to.x, -to.z)
	npc._visual.rotation.y = npc._yaw


func _greet_player() -> void:
	var pl: Node3D = GameState.player
	if pl == null or not is_instance_valid(pl) or _greet_cd > 0.0 or _bubble_t > 0.0:
		return
	if npc._state == "walk" and npc._dist_pl > 3.0:
		return
	if npc._dist_pl > GREET_RANGE or GameState.is_ui_open():
		return
	_greet_cd = 25.0
	if _greeted.has(WorldClock.day) and randf() < 0.7:
		return
	_greeted[WorldClock.day] = true
	_face(pl.global_position)
	if npc._char != null:
		if CharacterLib.play(npc._char, "Cheer", 0.2, 1.0):
			npc._anim_lock = 1.2
	say(_greet_line())


# ------------------------------------------------------------------ bavardage

func _try_start_chat() -> void:
	if npc._state != "idle" or _bubble_t > 0.0:
		return
	var h := WorldClock.hour
	if h < 12.0 or h >= 21.0:      # pause de midi et soirée
		if not (h >= 12.0 and h < 14.0):
			return
	for other in get_tree().get_nodes_in_group("npc_life"):
		var o := other as NpcLife
		if o == null or o == self or o.npc == null or o._chat_partner != null:
			continue
		if o.npc._state != "idle" or o.npc._inside or o.npc.site_id != npc.site_id:
			continue
		if o.npc.global_position.distance_to(npc.global_position) <= CHAT_RANGE and randf() < 0.5:
			_chat_partner = o.npc
			o._chat_partner = npc
			_chat_t = randf_range(10.0, 22.0)
			o._chat_t = _chat_t
			_chat_turn = true
			o._chat_turn = false
			_face(o.npc.global_position)
			o._face(npc.global_position)
			say(_chat_line(), 3.5)
			return


func _run_chat(delta: float) -> void:
	_chat_t -= delta
	var p := _chat_partner
	if p == null or not is_instance_valid(p) or p.is_dead or p._inside or npc._state != "idle" or _chat_t <= 0.0:
		_end_chat()
		return
	# les deux interlocuteurs parlent à tour de rôle
	var other := p.get_node_or_null("NpcLife") as NpcLife
	if other != null and _chat_turn and _bubble_t <= 0.0 and other._bubble_t <= 0.0:
		say(_chat_line(), 3.5)
		_chat_turn = false
		other._chat_turn = true


func _end_chat() -> void:
	var p := _chat_partner
	_chat_partner = null
	if p != null and is_instance_valid(p):
		var other := p.get_node_or_null("NpcLife") as NpcLife
		if other != null:
			other._chat_partner = null


# ------------------------------------------------------------------ répliques

func _pick(lines: Array) -> String:
	return String(lines[(absi(npc.npc_id.hash()) + WorldClock.day * 7 + int(WorldClock.hour * 3.0) + randi()) % lines.size()])


func _greet_line() -> String:
	var mem := NpcMemory.greet_line(npc)
	if mem != "" and randf() < 0.7:
		return mem
	var lines: Array = []
	if WorldClock.is_night():
		lines = ["Bonne nuit, voyageur.", "Quelle heure pour se promener...", "Prenez garde dans le noir."]
	elif WeatherManager.state == WeatherManager.State.RAIN or WeatherManager.state == WeatherManager.State.STORM:
		lines = ["Quel temps de chien !", "Sous la pluie ? Courage.", "Vous allez attraper froid."]
	elif WeatherManager.state == WeatherManager.State.SNOW:
		lines = ["Il neige ! Couvrez-vous.", "Un temps à rester près du feu.", "La neige tient bien, cette année."]
	elif WorldClock.hour < 10.0:
		lines = ["Bien le bonjour !", "Déjà debout ? Bonne journée.", "Le matin sent bon, non ?"]
	else:
		lines = ["Bonjour, voyageur !", "Salutations !", "Belle journée, n'est-ce pas ?"]
	return _pick(lines)


func _bark_line() -> String:
	var lines: Array = []
	match SeasonManager.season:
		SeasonManager.Season.SPRING:
			lines = ["Les semis n'attendent pas...", "Ça sent le printemps !", "Les hirondelles sont revenues."]
		SeasonManager.Season.SUMMER:
			lines = ["Quelle chaleur aujourd'hui.", "Les blés dorent bien.", "Il fait bon vivre l'été."]
		SeasonManager.Season.AUTUMN:
			lines = ["Les récoltes, vite avant les pluies !", "Les feuilles tombent déjà.", "Cette brume du matin..."]
		SeasonManager.Season.WINTER:
			lines = ["Brr, ce froid...", "Il faut rentrer du bois.", "L'hiver sera long."]
	if WeatherManager.state == WeatherManager.State.FOG:
		lines.append("On n'y voit pas à dix pas.")
	if WeatherManager.state == WeatherManager.State.STORM:
		lines.append("Le tonnerre... rentrons !")
	if Economy.has_news():
		lines.append(Economy.rumor_line())
	return _pick(lines)


func _chat_line() -> String:
	var lines: Array = ["As-tu vu les gardes, hier soir ?", "Le marché était bien garni.", "Ma femme dit que ça va changer, le temps.",
		"On parle de bandits sur la route.", "Tu viens à la foire ?", "J'ai mal au dos, c'est la saison."]
	match WeatherManager.state:
		WeatherManager.State.RAIN: lines.append("Cette pluie ne s'arrêtera donc jamais ?")
		WeatherManager.State.SNOW: lines.append("La neige fera du bien aux champs.")
		WeatherManager.State.CLEAR: lines.append("Quel beau temps pour travailler.")
	if Economy.has_news():
		lines.append(Economy.rumor_line())
	return _pick(lines)
