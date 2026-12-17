extends Node
## Multijoueur en ligne (autoload « NetManager ») — connexion DIRECTE au PC de celui qui crée la partie.
##
## Architecture : partie HÉBERGÉE PAR UN JOUEUR (l'hôte joue ET sert la partie), pair 1 = hôte. L'hôte écoute en TCP
## (WebSocketMultiplayerPeer) sur son PC ; les autres s'y connectent avec « adresse:port ». Pas de Steam, pas d'annuaire,
## pas de découverte LAN, pas d'UDP.
## Pour être joignable depuis Internet, deux façons : (1) l'hôte redirige le port TCP sur sa box (ou VPN / IPv6), ou
## (2) MODE RELAIS : tout le monde se connecte EN SORTIE à un petit relais Node.js (server/relay.js) et rien n'est à
## rediriger ; l'hôte garde son PC comme serveur (le serveur local n'écoute alors que sur 127.0.0.1). Voir docs/ONLINE.md.
##
## Le monde est déterministe : tous génèrent le même monde depuis la graine (WorldGen) ; seuls l'état des joueurs,
## l'heure / la météo, les PNJ hostiles (autorité de l'hôte) et le chat transitent par le réseau.
## Inventaire, quêtes, coffres, portes restent locaux à chaque joueur. Toutes les RPC passent par ce nœud
## (même chemin /root/NetManager chez tout le monde).

const PROTOCOL_VERSION := 3
const GAME_VERSION := "1.7"
const DEFAULT_PORT := 24565         # port TCP
const MAX_NAME := 20
const STATE_HZ := 15.0
const NPC_HZ := 10.0
const WORLD_SYNC_EVERY := 2.5
const NPC_VISIBLE_DIST := 220.0
const JOIN_TIMEOUT := 15.0
const CONFIG_PATH := "user://online.cfg"
const IP_LOOKUP_URL := "https://api.ipify.org"   # facultatif : seulement pour AFFICHER votre IP publique à l'hôte

enum Mode { OFFLINE, HOST, CLIENT }

signal join_result(ok: bool, reason: String, data: Dictionary)
signal lobby_closed(reason: String)
signal players_changed
signal chat_message(sender: String, text: String, system: bool)
signal public_ip_found(ip: String)
signal relay_ready(link: String)          ## mode relais : le lien à donner aux joueurs est prêt
signal relay_failed(reason: String)

var mode := Mode.OFFLINE
var lobby: Dictionary = {}
var local_name := "Joueur"
var local_kind := "Knight"
var players: Dictionary = {}          # id -> {"name", "kind", "ready", "ping"}
var remote: Dictionary = {}           # id -> RemotePlayer
var joined := false                   # client : bienvenue reçue
var world_ready := false              # le monde local est construit et en jeu
var public_ip := ""                   # IP publique de l'hôte (si la recherche a réussi)
var recent_servers: Array = []        # derniers « adresse:port » ou liens relais rejoints (persistés)
var relay_url := ""                   # dernier relais utilisé pour héberger (persisté), ex. wss://relais.exemple.org
var relay_link := ""                  # hôte en mode relais : lien à donner (relay_url/CODE), "" tant que le relais n'a pas répondu

var _peer: WebSocketMultiplayerPeer
var _password := ""
var _join_timeout := 0.0
var _pending_hello: Dictionary = {}   # hôte : id -> secondes restantes pour envoyer le hello
var _states: Dictionary = {}          # hôte : id -> dernier état reçu
var _chat_last: Dictionary = {}       # hôte : id -> horodatage du dernier message (anti-spam)
var _dmg_last: Dictionary = {}        # hôte : id -> horodatage du dernier coup rapporté
var _state_t := 0.0
var _npc_t := 0.0
var _world_t := 0.0
var _ping_t := 0.0
var _npcs: Dictionary = {}            # hash(npc_id) -> Npc hostile
var _ip_http: HTTPRequest
var _bridge: RelayBridge


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	load_config()


# ------------------------------------------------------------------ état

func is_online() -> bool:
	return mode != Mode.OFFLINE


func is_host() -> bool:
	return mode == Mode.HOST


func is_client() -> bool:
	return mode == Mode.CLIENT


func my_id() -> int:
	return multiplayer.get_unique_id() if is_online() else 1


func player_count() -> int:
	return players.size()


func load_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	local_name = sanitize_name(String(cfg.get_value("online", "name", local_name)))
	local_kind = String(cfg.get_value("online", "kind", local_kind))
	recent_servers = Array(cfg.get_value("online", "recent", []))
	relay_url = String(cfg.get_value("online", "relay", relay_url))


func save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("online", "name", local_name)
	cfg.set_value("online", "kind", local_kind)
	cfg.set_value("online", "recent", recent_servers)
	cfg.set_value("online", "relay", relay_url)
	cfg.save(CONFIG_PATH)


static func sanitize_name(raw: String) -> String:
	var out := ""
	for ch in raw.strip_edges():
		if ch.unicode_at(0) >= 32 and ch != "[" and ch != "]":
			out += ch
	out = out.substr(0, MAX_NAME).strip_edges()
	return out if out != "" else "Joueur"


# ------------------------------------------------------------------ adresses

## « 1.2.3.4:24565 », « jeu.exemple.org », « [::1]:24565 » -> {"address", "port"} (port par défaut si absent), {} si invalide.
static func parse_address(text: String) -> Dictionary:
	var t := text.strip_edges()
	for prefix in ["ws://", "wss://", "tcp://"]:
		if t.begins_with(prefix):
			t = t.substr(prefix.length())
	t = t.rstrip("/")
	var addr := t
	var port := DEFAULT_PORT
	if t.begins_with("["):                                    # IPv6 : [::1]:24565
		var close_i := t.find("]")
		if close_i < 0:
			return {}
		addr = t.substr(1, close_i - 1)
		var rest := t.substr(close_i + 1)
		if rest.begins_with(":"):
			if not rest.substr(1).is_valid_int():
				return {}
			port = rest.substr(1).to_int()
		elif rest != "":
			return {}
	elif t.count(":") == 1:                                   # hôte:port
		var parts := t.split(":")
		addr = parts[0]
		if not parts[1].is_valid_int():
			return {}
		port = parts[1].to_int()
	if addr == "" or port < 1 or port > 65535 or addr.contains(" ") or addr.contains("/"):
		return {}
	return {"address": addr, "port": port}


## Lien de relais « wss://relais.exemple.org/ABC123 » (ws:// ou wss://, un code de 4 à 12 caractères) -> lien normalisé, "" sinon.
static func parse_relay_link(text: String) -> String:
	var t := text.strip_edges().rstrip("/")
	var rx := RegEx.new()
	rx.compile("^wss?://[^/\\s]+/[A-Za-z0-9]{4,12}$")
	return t if rx.search(t) != null else ""


## « wss://relais.exemple.org » (sans chemin) -> normalisé, "" si invalide.
static func parse_relay_base(text: String) -> String:
	var t := text.strip_edges().rstrip("/")
	var rx := RegEx.new()
	rx.compile("^wss?://[^/\\s]+$")
	return t if rx.search(t) != null else ""


## Texte d'erreur affichable pour un échec de host_lobby().
static func host_error_text(err: int, port: int) -> String:
	if err == ERR_INVALID_PARAMETER:
		return "Adresse du relais invalide : utilisez ws://hôte:port ou wss://hôte (sans code)."
	return "Impossible d'ouvrir le port TCP %d (déjà utilisé ?)." % port


static func format_address(address: String, port: int) -> String:
	if port == 0:                      # lien de relais : l'adresse est déjà complète
		return address
	var a := "[%s]" % address if address.contains(":") else address
	return "%s:%d" % [a, port]


## Adresses privées de ce PC (pour jouer sur le même réseau / un VPN) : simple affichage, rien n'est « découvert ».
static func local_addresses() -> Array:
	var out: Array = []
	for ip in IP.get_local_addresses():
		var s := String(ip)
		if s.begins_with("127.") or s.begins_with("169.254.") or s == "::1" or s.begins_with("fe80") or s.contains(":"):
			continue
		out.append(s)
	return out


## L'adresse à donner aux autres (IP publique si connue, sinon la première adresse privée) ; "" si inconnue.
func share_address() -> String:
	if not is_host():
		return ""
	if bool(lobby.get("relay", false)):
		return relay_link
	var port := int(lobby.get("port", DEFAULT_PORT))
	if public_ip != "":
		return format_address(public_ip, port)
	var locals := local_addresses()
	return format_address(String(locals[0]), port) if not locals.is_empty() else ""


## Cherche l'IP publique de l'hôte (un simple GET HTTPS ; facultatif, le résultat ne sert qu'à l'afficher).
func lookup_public_ip() -> void:
	if _ip_http != null:
		return
	_ip_http = HTTPRequest.new()
	_ip_http.timeout = 6.0
	add_child(_ip_http)
	_ip_http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		var ip := body.get_string_from_utf8().strip_edges()
		if result == HTTPRequest.RESULT_SUCCESS and code == 200 and (ip.is_valid_ip_address()):
			public_ip = ip
			public_ip_found.emit(ip)
		_ip_http.queue_free()
		_ip_http = null)
	if _ip_http.request(IP_LOOKUP_URL) != OK:
		_ip_http.queue_free()
		_ip_http = null


# ------------------------------------------------------------------ héberger / rejoindre / fermer

## opts : name, port, max_players, password, seed, host_name, host_kind, relay_url (facultatif : mode relais, rien à rediriger).
## OK si le port TCP local est ouvert ; en mode relais le lien à donner arrive plus tard par le signal relay_ready.
## ERR_INVALID_PARAMETER : adresse de relais invalide.
func host_lobby(opts: Dictionary) -> Error:
	close()
	local_name = sanitize_name(String(opts.get("host_name", local_name)))
	local_kind = String(opts.get("host_kind", local_kind))
	_password = String(opts.get("password", ""))
	var port := clampi(int(opts.get("port", DEFAULT_PORT)), 1024, 65535)
	var max_players := clampi(int(opts.get("max_players", 8)), 2, 16)
	var relay := String(opts.get("relay_url", "")).strip_edges()
	if relay != "":
		relay = parse_relay_base(relay)
		if relay == "":
			return ERR_INVALID_PARAMETER
	_peer = WebSocketMultiplayerPeer.new()
	var err := _peer.create_server(port, "127.0.0.1" if relay != "" else "*")   # relais : jamais exposé sur le réseau
	if err != OK:
		_peer = null
		return err
	multiplayer.multiplayer_peer = _peer
	mode = Mode.HOST
	lobby = {
		"name": String(opts.get("name", "Partie de %s" % local_name)).strip_edges().substr(0, 40),
		"port": port, "max_players": max_players, "seed": int(opts.get("seed", 20260)),
		"password": _password != "",
	}
	if String(lobby["name"]) == "":
		lobby["name"] = "Partie de %s" % local_name
	players = {1: {"name": local_name, "kind": local_kind, "ready": false, "ping": 0}}
	joined = true
	world_ready = false
	relay_link = ""
	if relay != "":
		relay_url = relay
		lobby["relay"] = true
		_bridge = RelayBridge.new()
		add_child(_bridge)
		_bridge.hosted.connect(_on_relay_hosted)
		_bridge.failed.connect(_on_relay_failed)
		var berr := _bridge.start(relay, port)
		if berr != OK:
			close()
			return berr
	else:
		lookup_public_ip()
	save_config()
	players_changed.emit()
	return OK


func _on_relay_hosted(code: String) -> void:
	if not is_host():
		return
	relay_link = "%s/%s" % [relay_url.rstrip("/"), code]
	relay_ready.emit(relay_link)
	players_changed.emit()


func _on_relay_failed(reason: String) -> void:
	if not is_host():
		return
	close()
	relay_failed.emit(reason)
	EventBus.notify.emit("Relais : %s Session fermée, la partie continue en solo." % reason, 8.0)


## Rejoint un hôte par « adresse » + port TCP ; le résultat arrive par le signal join_result.
func join(address: String, port: int, password: String, player_name: String, kind: String) -> Error:
	close()
	_peer = WebSocketMultiplayerPeer.new()
	# port 0 = lien de relais complet (wss://relais/CODE) ; sinon connexion directe en ws://adresse:port
	var url := address if port == 0 else "ws://%s" % format_address(address, port)
	var err := _peer.create_client(url)
	if err != OK:
		_peer = null
		return err
	multiplayer.multiplayer_peer = _peer
	mode = Mode.CLIENT
	_password = password
	local_name = sanitize_name(player_name)
	local_kind = kind
	joined = false
	world_ready = false
	_join_timeout = JOIN_TIMEOUT
	players = {}
	var entry := format_address(address, port)
	recent_servers.erase(entry)
	recent_servers.push_front(entry)
	recent_servers = recent_servers.slice(0, 8)
	save_config()
	return OK


## Quitte / ferme la partie en ligne (hôte : le port est refermé, les clients sont déconnectés).
func close() -> void:
	if mode == Mode.OFFLINE and _peer == null:
		return
	if _bridge != null:
		_bridge.stop()
		_bridge.queue_free()
		_bridge = null
	relay_link = ""
	for id in remote.keys():
		_remove_avatar(id)
	remote.clear()
	if _peer != null:
		_peer.close()
	multiplayer.multiplayer_peer = null
	_peer = null
	mode = Mode.OFFLINE
	players = {}
	lobby = {}
	joined = false
	world_ready = false
	_states.clear()
	# _npcs n'est PAS vidé : on peut fermer une session en restant dans le monde, les bandits
	# restent enregistrés pour une éventuelle réouverture (Npc._exit_tree les retire à la sortie).
	_pending_hello.clear()
	players_changed.emit()


## Le monde local est construit : on peut afficher les autres joueurs et recevoir les PNJ.
func notify_world_ready() -> void:
	world_ready = true
	if is_host():
		players[1]["ready"] = true
		players_changed.emit()
		rpc("_rpc_player_ready", 1)
	elif is_client():
		rpc_id(1, "_rpc_ready")


# ------------------------------------------------------------------ signaux de connexion

func _on_peer_connected(id: int) -> void:
	if is_host():
		_pending_hello[id] = 6.0      # doit se présenter (hello) sous 6 s, sinon éjecté


func _on_peer_disconnected(id: int) -> void:
	if not is_host():
		return
	_pending_hello.erase(id)
	_chat_last.erase(id)
	_dmg_last.erase(id)
	if players.has(id):
		var nm: String = players[id]["name"]
		players.erase(id)
		_states.erase(id)
		_remove_avatar(id)
		rpc("_rpc_player_removed", id)
		_broadcast_chat("", "%s a quitté la partie." % nm, true)
		players_changed.emit()


func _on_connected_to_server() -> void:
	rpc_id(1, "_rpc_hello", local_name, local_kind, GAME_VERSION, PROTOCOL_VERSION, _password)


func _on_connection_failed() -> void:
	var cb := mode == Mode.CLIENT
	close()
	if cb:
		join_result.emit(false, "Impossible de joindre l'hôte : adresse ou code incorrect, hôte éteint, ou port TCP non redirigé (hors relais).", {})


func _on_server_disconnected() -> void:
	close()
	lobby_closed.emit("L'hôte a fermé la partie.")


func _disconnect_peer(id: int) -> void:
	if _peer != null and id in multiplayer.get_peers():
		_peer.disconnect_peer(id)


func _kick(id: int, reason: String) -> void:
	rpc_id(id, "_rpc_rejected", reason)
	get_tree().create_timer(0.4).timeout.connect(func() -> void: _disconnect_peer(id))


# ------------------------------------------------------------------ RPC : connexion

@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(player_name: String, kind: String, version: String, protocol: int, password: String) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	_pending_hello.erase(id)
	if protocol != PROTOCOL_VERSION or version != GAME_VERSION:
		_kick(id, "Version incompatible (hôte %s, vous %s)." % [GAME_VERSION, version])
		return
	if bool(lobby.get("password", false)) and password != _password:
		_kick(id, "Ce lobby est protégé : mot de passe requis." if password == "" else "Mot de passe incorrect.")
		return
	if players.size() >= int(lobby["max_players"]):
		_kick(id, "Le lobby est plein.")
		return
	var nm := sanitize_name(player_name)
	var base := nm
	var n := 2
	while _name_taken(nm):
		nm = "%s (%d)" % [base, n]
		n += 1
	var k := kind if CharacterLib.PLAYER_KINDS.has(kind) else "Knight"
	players[id] = {"name": nm, "kind": k, "ready": false, "ping": 0}
	var hour := 9.0
	var day := 1
	var weather := 0
	var clock := get_node_or_null("/root/WorldClock")
	if clock != null:
		hour = clock.hour
		day = clock.day
	var wm := get_node_or_null("/root/WeatherManager")
	if wm != null:
		weather = wm.state
	rpc_id(id, "_rpc_welcome", {
		"lobby": lobby, "players": players, "your_name": nm, "hour": hour, "day": day, "weather": weather,
		"dead_npcs": GameState.dead_npcs.keys(),     # bandits déjà tués par l'hôte (partie commencée en solo)
	})
	rpc("_rpc_player_added", id, players[id])
	_broadcast_chat("", "%s a rejoint la partie." % nm, true)
	players_changed.emit()


func _name_taken(nm: String) -> bool:
	for id in players:
		if String(players[id]["name"]).to_lower() == nm.to_lower():
			return true
	return false


@rpc("authority", "call_remote", "reliable")
func _rpc_welcome(data: Dictionary) -> void:
	lobby = data["lobby"]
	players = data["players"]
	local_name = String(data.get("your_name", local_name))
	joined = true
	_join_timeout = 0.0
	join_result.emit(true, "", data)
	players_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_rejected(reason: String) -> void:
	var was := mode == Mode.CLIENT
	close()
	if was:
		join_result.emit(false, reason, {})


@rpc("authority", "call_remote", "reliable")
func _rpc_player_added(id: int, info: Dictionary) -> void:
	if id == my_id():
		return
	players[id] = info
	players_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_player_removed(id: int) -> void:
	players.erase(id)
	_remove_avatar(id)
	players_changed.emit()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_ready() -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		return
	players[id]["ready"] = true
	# le nouvel arrivant découvre ceux déjà prêts ; tout le monde découvre le nouvel arrivant
	for pid in players:
		if pid != id and bool(players[pid]["ready"]):
			rpc_id(id, "_rpc_player_ready", pid)
	rpc("_rpc_player_ready", id)
	players_changed.emit()


@rpc("authority", "call_local", "reliable")
func _rpc_player_ready(id: int) -> void:
	if players.has(id):
		players[id]["ready"] = true
	players_changed.emit()


# ------------------------------------------------------------------ avatars

func _ensure_avatars() -> void:
	var world: Node = GameState.world if GameState.get("world") != null else null
	if world == null or not GameState.in_game or not world_ready:
		return
	for id in players:
		if id == my_id() or not bool(players[id].get("ready", false)):
			continue
		if remote.has(id) and is_instance_valid(remote[id]):
			continue
		var rp := RemotePlayer.new()
		rp.setup(id, String(players[id]["name"]), String(players[id]["kind"]))
		world.add_child(rp)
		remote[id] = rp
		if _states.has(id):
			rp.apply_state(_states[id])
	for id in remote.keys():
		if not players.has(id) or not is_instance_valid(remote[id]):
			_remove_avatar(id)


func _remove_avatar(id: int) -> void:
	if remote.has(id):
		if is_instance_valid(remote[id]):
			remote[id].queue_free()
		remote.erase(id)


## Hôte : positions (x, z) des autres joueurs, pour charger villages / PNJ autour d'eux.
func anchor_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if is_host():
		for id in remote:
			if is_instance_valid(remote[id]):
				var p: Vector3 = remote[id].global_position
				out.append(Vector2(p.x, p.z))
	return out


## Hôte : avatars des autres joueurs (cibles possibles des PNJ hostiles).
func remote_targets() -> Array:
	var out: Array = []
	if is_host():
		for id in remote:
			if is_instance_valid(remote[id]):
				out.append(remote[id])
	return out


# ------------------------------------------------------------------ boucle

func _process(delta: float) -> void:
	if not is_online():
		return
	if is_client() and not joined:
		_join_timeout -= delta
		if _join_timeout <= 0.0:
			close()
			join_result.emit(false, "Délai dépassé : l'hôte ne répond pas.", {})
			return
	if is_host():
		for id in _pending_hello.keys():
			_pending_hello[id] -= delta
			if _pending_hello[id] <= 0.0:
				_pending_hello.erase(id)
				_disconnect_peer(id)
	if joined:
		_ensure_avatars()


func _physics_process(delta: float) -> void:
	if not is_online() or not joined or not world_ready or not GameState.in_game:
		return
	_state_t += delta
	if _state_t >= 1.0 / STATE_HZ:
		_state_t = 0.0
		_send_local_state()
		if is_host():
			_broadcast_snapshots()
	if is_host():
		_npc_t += delta
		if _npc_t >= 1.0 / NPC_HZ:
			_npc_t = 0.0
			_send_npc_snapshots()
		_world_t += delta
		if _world_t >= WORLD_SYNC_EVERY:
			_world_t = 0.0
			_send_world()
		_ping_t += delta
		if _ping_t >= 3.0:
			_ping_t = 0.0
			rpc("_rpc_pings", _ping_table())
			players_changed.emit()
	elif is_client():
		_ping_t += delta
		if _ping_t >= 2.0:
			_ping_t = 0.0
			rpc_id(1, "_rpc_ping", Time.get_ticks_msec())


# --- ping : mesuré par le client (aller-retour avec l'hôte), rapporté à l'hôte, qui diffuse la table à tous

@rpc("any_peer", "call_remote", "unreliable")
func _rpc_ping(sent_msec: int) -> void:
	if is_host():
		rpc_id(multiplayer.get_remote_sender_id(), "_rpc_pong", sent_msec)


@rpc("authority", "call_remote", "unreliable")
func _rpc_pong(sent_msec: int) -> void:
	var rtt := clampi(Time.get_ticks_msec() - sent_msec, 0, 9999)
	if players.has(my_id()):
		players[my_id()]["ping"] = rtt
	rpc_id(1, "_rpc_ping_report", rtt)


@rpc("any_peer", "call_remote", "unreliable")
func _rpc_ping_report(rtt: int) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		players[id]["ping"] = clampi(rtt, 0, 9999)


func _ping_table() -> Dictionary:
	var t := {}
	for id in players:
		t[id] = int(players[id].get("ping", 0))
	return t


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_pings(table: Dictionary) -> void:
	for id in table:
		if players.has(id) and id != my_id():
			players[id]["ping"] = int(table[id])
	players_changed.emit()


# ------------------------------------------------------------------ état des joueurs

func _send_local_state() -> void:
	var p = GameState.player
	if p == null or not p.has_method("get_net_state"):
		return
	var s: Array = p.get_net_state()
	if is_host():
		_states[1] = s
	else:
		rpc_id(1, "_rpc_state", s)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_state(s: Array) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id) or s.size() != 8:
		return
	var pos: Variant = s[0]
	if typeof(pos) != TYPE_VECTOR3 or not Vector3(pos).is_finite():
		return
	if typeof(s[1]) != TYPE_FLOAT or typeof(s[3]) != TYPE_FLOAT or typeof(s[6]) != TYPE_FLOAT or typeof(s[7]) != TYPE_FLOAT:
		return
	if typeof(s[2]) != TYPE_STRING:
		return
	s[2] = String(s[2]).substr(0, 48)
	_states[id] = s
	if remote.has(id) and is_instance_valid(remote[id]):
		remote[id].apply_state(s)


func _broadcast_snapshots() -> void:
	for id in players:
		if id == 1 or not bool(players[id].get("ready", false)):
			continue
		var snap := {}
		for other in _states:
			if other != id and players.has(other) and bool(players[other].get("ready", false)):
				snap[other] = _states[other]
		if not snap.is_empty():
			rpc_id(id, "_rpc_snapshot", snap)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_snapshot(snap: Dictionary) -> void:
	for id in snap:
		_states[id] = snap[id]
		if id != my_id() and remote.has(id) and is_instance_valid(remote[id]):
			remote[id].apply_state(snap[id])


# ------------------------------------------------------------------ heure et météo (autorité : hôte)

func _send_world() -> void:
	var clock := get_node_or_null("/root/WorldClock")
	var wm := get_node_or_null("/root/WeatherManager")
	if clock == null or wm == null:
		return
	rpc("_rpc_world", clock.hour, clock.day, wm.state)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_world(hour: float, day: int, weather: int) -> void:
	apply_world(hour, day, weather)


func apply_world(hour: float, day: int, weather: int) -> void:
	var clock := get_node_or_null("/root/WorldClock")
	if clock != null:
		var diff := absf(fposmod(clock.hour - hour + 12.0, 24.0) - 12.0)
		if diff > 0.04 or clock.day != day:
			clock.set_time(hour, day)
	var wm := get_node_or_null("/root/WeatherManager")
	if wm != null and wm.state != weather:
		wm.set_state(weather, false)


# ------------------------------------------------------------------ PNJ hostiles (autorité : hôte)

func register_npc(npc: Node) -> void:
	_npcs[String(npc.npc_id).hash()] = npc


func unregister_npc(npc: Node) -> void:
	var h := String(npc.npc_id).hash()
	if _npcs.get(h) == npc:
		_npcs.erase(h)


func _send_npc_snapshots() -> void:
	for id in players:
		if id == 1 or not bool(players[id].get("ready", false)):
			continue
		var rp: Node3D = remote.get(id)
		if rp == null or not is_instance_valid(rp):
			continue
		var ids := PackedInt64Array()
		var data := PackedFloat32Array()
		for h in _npcs:
			var n: Node3D = _npcs[h]
			if not is_instance_valid(n) or n.global_position.distance_to(rp.global_position) > NPC_VISIBLE_DIST:
				continue
			ids.append(h)
			data.append_array(n.net_snapshot())
		if not ids.is_empty():
			rpc_id(id, "_rpc_npcs", ids, data)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_npcs(ids: PackedInt64Array, data: PackedFloat32Array) -> void:
	for i in ids.size():
		var n = _npcs.get(ids[i])
		if n != null and is_instance_valid(n) and data.size() >= (i + 1) * 6:
			n.net_apply(Vector3(data[i * 6], data[i * 6 + 1], data[i * 6 + 2]), data[i * 6 + 3], data[i * 6 + 4], int(data[i * 6 + 5]))


## Client -> hôte : un coup porté à un PNJ hostile (le PNJ « marionnette » ne perd pas de vie localement).
func request_npc_damage(npc: Node, amount: float) -> void:
	if is_client() and joined:
		rpc_id(1, "_rpc_npc_damage", String(npc.npc_id).hash(), amount)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_npc_damage(npc_hash: int, amount: float) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	var rp: Node3D = remote.get(id)
	var n = _npcs.get(npc_hash)
	if rp == null or n == null or not is_instance_valid(n) or not is_instance_valid(rp):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_dmg_last.get(id, 0.0)) < 0.08:     # anti-rafale
		return
	_dmg_last[id] = now
	if n.global_position.distance_to(rp.global_position) > 14.0:     # trop loin pour un coup valide
		return
	amount = clampf(amount, 0.0, 60.0)
	n.health.take_damage(amount, rp)
	var away: Vector3 = n.global_position - rp.global_position
	away.y = 0.0
	if away.length() > 0.01 and n.has_method("apply_knockback"):
		n.apply_knockback(away.normalized(), 6.0)


## Hôte -> propriétaire : un PNJ lui inflige des dégâts.
func send_damage_to(peer: int, amount: float, source_name: String) -> void:
	if is_host() and peer != 1:
		rpc_id(peer, "_rpc_take_damage", amount, source_name)


@rpc("authority", "call_remote", "reliable")
func _rpc_take_damage(amount: float, _source_name: String) -> void:
	var p = GameState.player
	if p != null and not p.health.is_dead:
		p.health.take_damage(amount, null)


## Hôte -> tueur : récompenses d'un PNJ hostile tué (or, insigne) et progression de quêtes.
func credit_kill(peer: int, npc_id: String, faction: String, gold: int, insignia: bool, extra_item: String = "") -> void:
	if is_host() and peer != 1:
		rpc_id(peer, "_rpc_kill_credit", npc_id, faction, gold, insignia, extra_item)


@rpc("authority", "call_remote", "reliable")
func _rpc_kill_credit(npc_id: String, faction: String, gold: int, insignia: bool, extra_item: String) -> void:
	var inv := get_node_or_null("/root/Inventory")
	var bus := get_node_or_null("/root/EventBus")
	if inv != null and gold > 0:
		inv.add_gold(get_node("/root/Rpg").loot_gold(gold))
	if inv != null and insignia:
		inv.add("bandit_insignia", 1)
	if inv != null and extra_item != "":
		inv.add(extra_item, 1)
	if bus != null:
		bus.npc_killed.emit(npc_id, faction)


## Mort d'un PNJ non hostile (local à qui l'a tué) : on prévient les autres pour qu'ils voient le corps.
func report_npc_death(npc_id: String) -> void:
	if is_host():
		rpc("_rpc_npc_dead", String(npc_id).hash())
	elif is_client() and joined:
		rpc_id(1, "_rpc_npc_dead_report", String(npc_id).hash())


@rpc("any_peer", "call_remote", "reliable")
func _rpc_npc_dead_report(npc_hash: int) -> void:
	if is_host():
		rpc("_rpc_npc_dead", npc_hash)
		_net_kill_local(npc_hash)


@rpc("authority", "call_remote", "reliable")
func _rpc_npc_dead(npc_hash: int) -> void:
	_net_kill_local(npc_hash)


func _net_kill_local(npc_hash: int) -> void:
	for n in get_tree().root.find_children("*", "Npc", true, false):
		if String(n.npc_id).hash() == npc_hash and not n.is_dead:
			n.net_kill()


# ------------------------------------------------------------------ chat

func send_chat(text: String) -> void:
	var t := text.strip_edges().substr(0, 200)
	if t == "" or not is_online():
		return
	if is_host():
		_broadcast_chat(local_name, t, false)
	else:
		rpc_id(1, "_rpc_chat", t)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_chat(text: String) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_chat_last.get(id, 0.0)) < 0.5:
		return
	_chat_last[id] = now
	_broadcast_chat(String(players[id]["name"]), text.strip_edges().substr(0, 200), false)


func _broadcast_chat(sender: String, text: String, system: bool) -> void:
	chat_message.emit(sender, text, system)
	rpc("_rpc_chat_msg", sender, text, system)


@rpc("authority", "call_remote", "reliable")
func _rpc_chat_msg(sender: String, text: String, system: bool) -> void:
	chat_message.emit(sender, text, system)
