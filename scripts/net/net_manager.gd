extends Node
## Multijoueur en ligne (autoload « NetManager ») — transport 100 % Steam (GodotSteam + SteamMultiplayerPeer).
##
## Architecture : partie HÉBERGÉE PAR UN JOUEUR (l'hôte joue ET sert la partie), pair 1 = hôte. Les joueurs se trouvent par la
## liste de lobbys Steam ou par la liste d'amis Steam, et se parlent par le relais Steam (SteamNetworkingSockets) :
## pas d'adresse IP, pas de port UDP à ouvrir, pas d'UPnP, pas de réseau local à scanner, pas de serveur maître.
## Le transport est isolé dans `steam_backend.gd` (le seul fichier qui nomme les add-ons).
##
## Le monde est déterministe : tous génèrent le même monde depuis la graine (WorldGen) ; seuls l'état des joueurs,
## l'heure / la météo, les PNJ hostiles (autorité de l'hôte) et le chat transitent par le réseau.
## Inventaire, quêtes, coffres, portes restent locaux à chaque joueur. Toutes les RPC passent par ce nœud
## (même chemin /root/NetManager chez tout le monde).

const PROTOCOL_VERSION := 2
const GAME_VERSION := "1.1"
const MAX_NAME := 20
const STATE_HZ := 15.0
const NPC_HZ := 10.0
const WORLD_SYNC_EVERY := 2.5
const NPC_VISIBLE_DIST := 220.0
const JOIN_TIMEOUT := 25.0          # le relais Steam peut mettre quelques secondes à s'établir
const CONFIG_PATH := "user://online.cfg"

enum Mode { OFFLINE, HOST, CLIENT }

signal host_result(ok: bool, reason: String)
signal join_result(ok: bool, reason: String, data: Dictionary)
signal lobby_closed(reason: String)
signal players_changed
signal chat_message(sender: String, text: String, system: bool)
signal lobbies_updated(list: Array)
signal invite_received(lobby: Dictionary)

var mode := Mode.OFFLINE
var lobby: Dictionary = {}
var local_name := "Joueur"
var local_kind := "Knight"
var players: Dictionary = {}          # id -> {"name", "kind", "ready", "ping"}
var remote: Dictionary = {}           # id -> RemotePlayer
var joined := false                   # client : bienvenue reçue
var world_ready := false              # le monde local est construit et en jeu
var steam: SteamBackend
var steam_lobbies: Array = []         # dernière liste de lobbys reçue de Steam
var pending_invite: Dictionary = {}   # invitation d'un ami Steam reçue et pas encore traitée par l'interface

var _peer: MultiplayerPeer
var _password := ""
var _name_from_config := false
var _hosting_pending := false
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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	players_changed.connect(_advertise)
	load_config()
	steam = SteamBackend.new()
	steam.name = "SteamBackend"
	add_child(steam)
	steam.lobbies_found.connect(_on_lobbies_found)
	steam.host_ready.connect(_on_steam_host_ready)
	steam.client_ready.connect(_on_steam_client_ready)
	steam.join_failed.connect(_on_steam_failed)
	steam.invite_accepted.connect(_on_invite_accepted)
	if SteamBackend.is_available() and steam.start():
		if not _name_from_config:
			local_name = sanitize_name(steam.persona_name)
		steam.list_lobbies()
		# Jeu lancé par « Rejoindre la partie » chez un ami : Steam passe « +connect_lobby <id> » en ligne de commande
		var args := OS.get_cmdline_args()
		var i := args.find("+connect_lobby")
		if i >= 0 and i + 1 < args.size() and String(args[i + 1]).is_valid_int():
			_on_invite_accepted(String(args[i + 1]).to_int())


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


## Steam est lancé et prêt : le jeu en ligne est utilisable.
func steam_active() -> bool:
	return steam != null and steam.ready_ok


## Pourquoi le jeu en ligne est indisponible (message en clair), "" s'il est disponible.
func unavailable_reason() -> String:
	if steam_active():
		return ""
	return steam.status if steam != null and steam.status != "" else "Steam est indisponible."


func steam_status() -> String:
	return steam.status if steam != null else ""


func load_config() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		return
	if cfg.has_section_key("online", "name"):
		local_name = sanitize_name(String(cfg.get_value("online", "name", local_name)))
		_name_from_config = true
	local_kind = String(cfg.get_value("online", "kind", local_kind))


func save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("online", "name", local_name)
	cfg.set_value("online", "kind", local_kind)
	cfg.save(CONFIG_PATH)
	_name_from_config = true


static func sanitize_name(raw: String) -> String:
	var out := ""
	for ch in raw.strip_edges():
		if ch.unicode_at(0) >= 32 and ch != "[" and ch != "]":
			out += ch
	out = out.substr(0, MAX_NAME).strip_edges()
	return out if out != "" else "Joueur"


# ------------------------------------------------------------------ liste des lobbys Steam

func refresh_lobbies() -> void:
	if steam_active():
		steam.list_lobbies()
	else:
		_on_lobbies_found([])


func _on_lobbies_found(list: Array) -> void:
	steam_lobbies = list
	lobbies_updated.emit(list)


## Un ami a cliqué sur « Rejoindre la partie » (ou une invitation Steam a été acceptée).
func _on_invite_accepted(lobby_id: int) -> void:
	if not steam_active():
		return
	pending_invite = steam.lobby_entry(lobby_id)
	pending_invite["invite"] = true
	invite_received.emit(pending_invite)


# ------------------------------------------------------------------ héberger / rejoindre / fermer

## opts : name, max_players, password, seed, public (bool), host_name, host_kind.
## Le résultat arrive par le signal host_result (Steam crée le lobby de façon asynchrone).
func host_lobby(opts: Dictionary) -> void:
	close()
	if not steam_active():
		host_result.emit.call_deferred(false, unavailable_reason())
		return
	local_name = sanitize_name(String(opts.get("host_name", local_name)))
	local_kind = String(opts.get("host_kind", local_kind))
	_password = String(opts.get("password", ""))
	var max_players := clampi(int(opts.get("max_players", 8)), 2, 16)
	lobby = {
		"name": String(opts.get("name", "Lobby de %s" % local_name)).strip_edges().substr(0, 40),
		"max_players": max_players, "seed": int(opts.get("seed", 20260)),
		"password": _password != "", "public": bool(opts.get("public", true)),
	}
	if String(lobby["name"]) == "":
		lobby["name"] = "Lobby de %s" % local_name
	_hosting_pending = true
	steam.create_lobby(_lobby_info())


func _lobby_info() -> Dictionary:
	return {
		"name": lobby.get("name", ""), "host": local_name, "players": maxi(players.size(), 1),
		"max": int(lobby.get("max_players", 8)), "password": bool(lobby.get("password", false)),
		"public": bool(lobby.get("public", true)), "seed": int(lobby.get("seed", 0)), "version": GAME_VERSION,
	}


func _on_steam_host_ready(peer: MultiplayerPeer) -> void:
	if not _hosting_pending:
		peer.close()
		steam.leave()
		return
	_hosting_pending = false
	_peer = peer
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	players = {1: {"name": local_name, "kind": local_kind, "ready": false, "ping": 0}}
	joined = true
	world_ready = false
	save_config()
	_advertise()
	host_result.emit(true, "")


## Hôte : met à jour la fiche du lobby dans la liste Steam (nombre de joueurs...).
func _advertise() -> void:
	if is_host() and steam != null and steam.lobby_id != 0:
		steam.update_info(_lobby_info())


## Hôte : ouvre l'overlay Steam pour inviter des amis.
func invite_friends() -> void:
	if is_host():
		steam.open_invite_dialog()


## Rejoint un lobby Steam (fiche de la liste ou d'une invitation) ; le résultat arrive par le signal join_result.
func join_lobby(entry: Dictionary, password: String, player_name: String, kind: String) -> void:
	close()
	if not steam_active():
		join_result.emit.call_deferred(false, unavailable_reason(), {})
		return
	mode = Mode.CLIENT
	_password = password
	local_name = sanitize_name(player_name)
	local_kind = kind
	joined = false
	world_ready = false
	_join_timeout = JOIN_TIMEOUT
	players = {}
	pending_invite = {}
	save_config()
	steam.join_lobby(int(entry["id"]))


## Quitte / ferme la partie en ligne (hôte : le lobby disparaît de la liste Steam).
func close() -> void:
	_hosting_pending = false
	if mode == Mode.OFFLINE and _peer == null:
		if steam != null:
			steam.leave()
		return
	if steam != null:
		steam.leave()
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


# ------------------------------------------------------------------ connexion Steam (client)

func _on_steam_client_ready(peer: MultiplayerPeer) -> void:
	if mode != Mode.CLIENT or joined or _peer != null:
		peer.close()
		return
	_peer = peer
	multiplayer.multiplayer_peer = peer


## Steam a refusé / n'a pas pu créer ou rejoindre le lobby.
func _on_steam_failed(reason: String) -> void:
	if _hosting_pending:
		_hosting_pending = false
		host_result.emit(false, reason)
	elif mode == Mode.CLIENT and not joined:
		close()
		join_result.emit(false, reason, {})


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
		join_result.emit(false, "Impossible de joindre l'hôte (relais Steam injoignable).", {})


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
		inv.add_gold(gold)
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
