class_name SteamBackend
extends Node
## Transport Steam (GodotSteam) : liste des lobbys, rejoindre par la liste ou par un ami, réseau en relais Steam
## (SteamNetworkingSockets) : aucun port à ouvrir, aucune adresse IP, pas de serveur maître, pas d'UDP à rediriger.
##
## Il faut deux add-ons gratuits dans `addons/` (voir docs/STEAM.md) :
##   * GodotSteam (GDExtension)        -> singleton `Steam`
##   * GodotSteam MultiplayerPeer      -> classe `SteamMultiplayerPeer`
## Rien ici ne les nomme à la compilation : le projet s'ouvre et se lance même sans eux
## (`is_available()` est alors faux et le jeu en ligne est simplement désactivé).
##
## TOUS les appels vers les add-ons sont dans CE fichier (noms écrits en chaînes) : si l'API d'un add-on change,
## il n'y a qu'un fichier à corriger. `api` et `peer_factory` peuvent être remplacés par des faux (tools/net_test.gd).
##
## Hôte   : create_lobby(info)  -> lobby Steam (données : game, ver, name, host, pwd, players, max, seed, public, open)
##                              -> signal `host_ready(peer)` : le peer est à donner à `multiplayer.multiplayer_peer`
## Client : list_lobbies() -> `lobbies_found(list)` ; join_lobby(id) -> `client_ready(peer)` (peer déjà en connexion à l'hôte)

signal lobbies_found(list: Array)        ## tableau de dictionnaires (voir lobby_entry)
signal host_ready(peer: MultiplayerPeer)
signal client_ready(peer: MultiplayerPeer)
signal join_failed(reason: String)
signal invite_accepted(lobby_id: int)    ## le joueur a cliqué sur « Rejoindre la partie » chez un ami Steam

const GAME_KEY := "open_world_medieval"
## App ID Steam. 480 = « Spacewar », l'application de test de Valve (suffit pour développer et tester à deux comptes).
## Remplacez-le par votre propre App ID une fois l'application créée dans Steamworks.
const APP_ID := 480
const LOBBY_FRIENDS_ONLY := 1             # types de lobby Steam : 0 privé, 1 amis seulement, 2 public, 3 invisible
const LOBBY_PUBLIC := 2

var api: Object = null                    ## le singleton Steam (ou un faux)
var peer_factory: Callable = Callable()   ## () -> objet MultiplayerPeer avec create_host / create_client
var ready_ok := false                     ## Steam tourne et est initialisé
var status := ""                          ## état en clair pour l'interface
var lobby_id := 0                         ## le lobby que l'on héberge / où l'on est (0 = aucun)
var persona_name := ""
var _lobby_info: Dictionary = {}
var _hosting := false
var _joining := 0


## Vrai quand les deux add-ons sont installés (pas forcément que Steam tourne).
static func is_available() -> bool:
	return Engine.has_singleton("Steam") and ClassDB.class_exists("SteamMultiplayerPeer")


## Démarre Steam. Vrai si Steam tourne (joueur connecté). Sans danger si les add-ons manquent.
func start(fake_api: Object = null) -> bool:
	api = fake_api if fake_api != null else (Engine.get_singleton("Steam") if Engine.has_singleton("Steam") else null)
	if api == null:
		status = "Add-ons GodotSteam non installés (voir docs/STEAM.md)."
		return false
	if not peer_factory.is_valid():
		peer_factory = func() -> Object: return ClassDB.instantiate("SteamMultiplayerPeer")
	var res: Variant = api.call("steamInitEx", APP_ID) if api.has_method("steamInitEx") else api.call("steamInit", APP_ID)
	if res is Dictionary and int(res.get("status", 1)) != 0:
		status = "Steam n'a pas démarré : %s" % str(res.get("verbal", "le client Steam est-il lancé ?"))
		return false
	persona_name = str(api.call("getPersonaName"))
	_connect_signal("lobby_created", _on_lobby_created)
	_connect_signal("lobby_match_list", _on_match_list)
	_connect_signal("lobby_joined", _on_lobby_joined)
	_connect_signal("join_requested", _on_join_requested)          # nom GodotSteam 4.x
	_connect_signal("lobby_join_requested", _on_join_requested)    # ancien nom
	ready_ok = true
	status = "Steam : %s" % persona_name
	return true


func _connect_signal(sig: String, cb: Callable) -> void:
	if api.has_signal(sig):
		api.connect(sig, cb)


func _process(_dt: float) -> void:
	if ready_ok and api.has_method("run_callbacks"):
		api.call("run_callbacks")


# ---------------------------------------------------------------- héberger

## `info` : {name, public, host, players, max, password, seed, version}. Le peer est créé quand Steam a créé le lobby.
func create_lobby(info: Dictionary) -> void:
	if not ready_ok:
		join_failed.emit(status)
		return
	_lobby_info = info
	_hosting = true
	# public = listé pour tous les joueurs ; sinon « amis seulement » : on ne le rejoint que par la liste d'amis Steam / une invitation
	api.call("createLobby", LOBBY_PUBLIC if bool(info.get("public", true)) else LOBBY_FRIENDS_ONLY, int(info.get("max", 8)))


func _on_lobby_created(result: int, id: int) -> void:
	if not _hosting:
		return
	if result != 1:                                           # k_EResultOK
		_hosting = false
		join_failed.emit("Steam n'a pas pu créer le lobby (code %d)." % result)
		return
	lobby_id = id
	_set_data("game", GAME_KEY)
	update_info(_lobby_info)
	_set_data("open", "1")
	var peer: Object = peer_factory.call()
	var err: int = int(peer.call("create_host", 0))
	if err != OK:
		_hosting = false
		join_failed.emit("Impossible de démarrer l'hôte Steam (erreur %d)." % err)
		return
	_hosting = false
	api.call("setRichPresence", "connect", str(id))           # « Rejoindre la partie » dans la liste d'amis
	host_ready.emit(peer)


## Met à jour ce que la liste affiche (nombre de joueurs, nom...). À appeler quand cela change.
func update_info(info: Dictionary) -> void:
	_lobby_info = info
	if lobby_id == 0:
		return
	_set_data("ver", str(info.get("version", "")))
	_set_data("name", str(info.get("name", "")))
	_set_data("host", str(info.get("host", persona_name)))
	_set_data("pwd", "1" if info.get("password", false) else "0")
	_set_data("public", "1" if info.get("public", true) else "0")
	_set_data("seed", str(int(info.get("seed", 0))))
	_set_data("players", str(int(info.get("players", 1))))
	_set_data("max", str(int(info.get("max", 8))))


## Le lobby n'est plus listé / plus joignable (fermeture).
func set_open(open: bool) -> void:
	if lobby_id != 0:
		_set_data("open", "1" if open else "0")
		if api.has_method("setLobbyJoinable"):
			api.call("setLobbyJoinable", lobby_id, open)


func _set_data(key: String, value: String) -> void:
	api.call("setLobbyData", lobby_id, key, value)


## Ouvre l'overlay Steam pour inviter des amis dans le lobby hébergé.
func open_invite_dialog() -> void:
	if ready_ok and lobby_id != 0 and api.has_method("activateGameOverlayInviteDialog"):
		api.call("activateGameOverlayInviteDialog", lobby_id)


func leave() -> void:
	if ready_ok and lobby_id != 0:
		api.call("leaveLobby", lobby_id)
		api.call("setRichPresence", "connect", "")
	lobby_id = 0
	_hosting = false
	_joining = 0


# ---------------------------------------------------------------- parcourir

func list_lobbies() -> void:
	if not ready_ok:
		lobbies_found.emit([])
		return
	api.call("addRequestLobbyListStringFilter", "game", GAME_KEY, 0)     # 0 = égal
	api.call("addRequestLobbyListStringFilter", "open", "1", 0)
	api.call("addRequestLobbyListDistanceFilter", 3)                      # 3 = monde entier
	if api.has_method("addRequestLobbyListResultCountFilter"):
		api.call("addRequestLobbyListResultCountFilter", 50)
	api.call("requestLobbyList")


func _on_match_list(ids: Array) -> void:
	var out: Array = []
	for id in ids:
		out.append(lobby_entry(int(id)))
	lobbies_found.emit(out)


# ---------------------------------------------------------------- rejoindre

func join_lobby(id: int) -> void:
	if not ready_ok:
		join_failed.emit(status)
		return
	_joining = id
	api.call("joinLobby", id)


func _on_lobby_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if id != _joining:
		return
	_joining = 0
	if response != 1:                                         # 1 = succès
		join_failed.emit(_join_error(response))
		return
	lobby_id = id
	var owner_id: int = int(api.call("getLobbyOwner", id))
	var peer: Object = peer_factory.call()
	var err: int = int(peer.call("create_client", owner_id, 0))
	if err != OK:
		join_failed.emit("Impossible de se connecter à l'hôte Steam (erreur %d)." % err)
		return
	client_ready.emit(peer)


static func _join_error(response: int) -> String:
	match response:
		2: return "Ce lobby n'existe plus."
		3: return "Steam a refusé l'accès à ce lobby."
		4: return "Ce lobby est plein."
		6, 9: return "Vous êtes banni de ce lobby."
		10: return "L'hôte vous a bloqué."
	return "Steam a refusé la connexion (code %d)." % response


func _on_join_requested(id: int, _friend: int = 0) -> void:
	invite_accepted.emit(id)


## La fiche d'un lobby (utilisée aussi pour les invitations, où l'on ne connaît que l'identifiant).
func lobby_entry(id: int) -> Dictionary:
	var nm := str(api.call("getLobbyData", id, "name"))
	var host := str(api.call("getLobbyData", id, "host"))
	return {
		"id": id,
		"name": nm if nm != "" else ("Lobby de %s" % host if host != "" else "Lobby Steam"),
		"host": host,
		"password": str(api.call("getLobbyData", id, "pwd")) == "1",
		"public": str(api.call("getLobbyData", id, "public")) != "0",
		"version": str(api.call("getLobbyData", id, "ver")),
		"seed": int(str(api.call("getLobbyData", id, "seed"))),
		"players": int(api.call("getNumLobbyMembers", id)),
		"max": int(api.call("getLobbyMemberLimit", id)),
	}
