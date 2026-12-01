extends Node
## Discord Rich Presence (autoload « DiscordPresence ») : affiche « Joue à Open World Médiéval » sur le profil
## Discord du joueur, avec le lieu, le mode (solo / en ligne) et le temps de jeu.
##
## - Utilise l'addon addons/discord_rich_presence (pur GDScript, aucune DLL).
## - Il faut un Application ID Discord (https://discord.com/developers/applications) : mettez-le dans APP_ID
##   ci-dessous, ou dans la variable d'environnement DISCORD_APP_ID. Le nom de l'application créée est celui
##   qu'affiche Discord (« Joue à ... »). Sans ID, ce script ne fait rien.
## - Si Discord n'est pas lancé, rien ne se passe (l'addon réessaie tout seul). Inactif sur Web / mobile / headless.
## - Les images (Rich Presence > Art Assets sur le portail) : clé « logo » pour la grande image, facultatif.

const APP_ID := "1577358071716511764"                  # Application ID Discord (pas un secret)
const LARGE_IMAGE := "logo"         # clé de l'art asset ; ignorée par Discord si elle n'existe pas
const UPDATE_EVERY := 15.0          # Discord limite les mises à jour de présence : pas plus d'une toutes les 15 s
const LOCATION_TTL := 4.0           # secondes sans signal « lieu » avant de repasser en « en pleine nature »

var _presence: DiscordRichPresence
var _enabled := false
var _t := 0.0
var _last_key := ""
var _session_start := 0
var _location := ""
var _location_age := 999.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var id := OS.get_environment("DISCORD_APP_ID")
	if id == "":
		id = APP_ID
	if id == "" or DisplayServer.get_name() == "headless":
		return
	_enabled = true
	_session_start = int(Time.get_unix_time_from_system())
	_presence = DiscordRichPresence.new()
	_presence.app_id = id
	add_child(_presence)
	EventBus.location_entered.connect(_on_location_entered)
	_refresh(true)


func _process(delta: float) -> void:
	if not _enabled:
		return
	_location_age += delta
	_t += delta
	if _t >= UPDATE_EVERY:
		_t = 0.0
		_refresh(false)


func _on_location_entered(site_id: String) -> void:
	var wg: WorldGen = GameState.worldgen
	if wg == null:
		return
	for site in wg.sites:
		if site["id"] == site_id:
			_location = String(site["name"])
			_location_age = 0.0
			return


func _refresh(force: bool) -> void:
	var details := ""
	var state := ""
	if not GameState.in_game:
		details = "Dans le menu principal"
	else:
		if _location != "" and _location_age < LOCATION_TTL:
			details = "À %s" % _location
		else:
			details = "Explore le royaume"
		if NetManager.is_online():
			var n := maxi(1, NetManager.players.size())
			state = "En ligne : %d joueur%s" % [n, "s" if n > 1 else ""]
		else:
			state = "Partie solo"
	var key := details + "|" + state
	if not force and key == _last_key:
		return
	_last_key = key
	var activity := {
		"details": details,
		"timestamps": {"start": _session_start},
		"assets": {"large_image": LARGE_IMAGE, "large_text": "Open World Médiéval"},
	}
	if state != "":
		activity["state"] = state
	_presence.set_activity(activity)
