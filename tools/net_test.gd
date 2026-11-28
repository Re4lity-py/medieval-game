extends Node
## Teste le transport Steam contre un FAUX Steam (les vrais add-ons GodotSteam et un vrai client Steam ne sont pas nécessaires) :
## ordre des appels, données du lobby, parsing de la liste, flux hôte / client, invitations, erreurs et délai.
## Lancer : godot --headless --path . res://tools/net_test.tscn
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


## Remplaçant du singleton `Steam` : enregistre les appels et répond comme Steam.
class FakeSteam extends Node:
	signal lobby_created(result: int, lobby_id: int)
	signal lobby_match_list(lobbies: Array)
	signal lobby_joined(lobby: int, permissions: int, locked: bool, response: int)
	signal join_requested(lobby_id: int, steam_id: int)
	var calls: Array = []
	var data: Dictionary = {}        # lobby_id -> {clé: valeur}
	var join_response := 1
	var create_result := 1
	func steamInitEx(app_id: int = 0) -> Dictionary:
		calls.append("steamInitEx %d" % app_id)
		return {"status": 0, "verbal": "ok"}
	func getPersonaName() -> String:
		return "Testeur"
	func createLobby(kind: int, maxm: int) -> void:
		calls.append("createLobby %d %d" % [kind, maxm])
		lobby_created.emit.call_deferred(create_result, 777)
	func setLobbyData(id: int, key: String, value: String) -> bool:
		if not data.has(id):
			data[id] = {}
		data[id][key] = value
		return true
	func getLobbyData(id: int, key: String) -> String:
		return str(data.get(id, {}).get(key, ""))
	func setLobbyJoinable(id: int, open: bool) -> bool:
		calls.append("joinable %d %s" % [id, str(open)])
		return true
	func setRichPresence(k: String, v: String) -> bool:
		calls.append("rich %s=%s" % [k, v])
		return true
	func activateGameOverlayInviteDialog(id: int) -> void:
		calls.append("overlay %d" % id)
	func addRequestLobbyListStringFilter(k: String, v: String, _c: int) -> void:
		calls.append("filter %s=%s" % [k, v])
	func addRequestLobbyListDistanceFilter(d: int) -> void:
		calls.append("distance %d" % d)
	func addRequestLobbyListResultCountFilter(n: int) -> void:
		calls.append("count %d" % n)
	func requestLobbyList() -> void:
		calls.append("requestLobbyList")
		lobby_match_list.emit.call_deferred([555])
	func getNumLobbyMembers(_id: int) -> int:
		return 3
	func getLobbyMemberLimit(_id: int) -> int:
		return 16
	func getLobbyOwner(_id: int) -> int:
		return 123456
	func joinLobby(id: int) -> void:
		calls.append("joinLobby %d" % id)
		lobby_joined.emit.call_deferred(id, 0, false, join_response)
	func leaveLobby(id: int) -> void:
		calls.append("leaveLobby %d" % id)
	func run_callbacks() -> void:
		pass


class FakePeer extends OfflineMultiplayerPeer:
	var host_port := -1
	var client_to := -1
	func create_host(vport: int) -> int:
		host_port = vport
		return OK
	func create_client(steam_id: int, _vport: int) -> int:
		client_to = steam_id
		return OK


func _ready() -> void:
	await get_tree().process_frame
	var nm := NetManager

	# --- sans les add-ons : le jeu tourne, le jeu en ligne est simplement indisponible
	check(not SteamBackend.is_available(), "sans les add-ons, Steam est indisponible (le jeu solo tourne normalement)")
	check(not nm.steam_active() and nm.unavailable_reason() != "", "...NetManager l'explique en clair : « %s »" % nm.unavailable_reason())
	var early := []
	nm.host_result.connect(func(ok: bool, why: String): early.append([ok, why]), CONNECT_ONE_SHOT)
	nm.host_lobby({"name": "x"})
	await get_tree().process_frame
	check(early.size() == 1 and early[0][0] == false and not nm.is_online(), "héberger sans Steam échoue proprement")

	# --- avec un faux Steam
	var fake := FakeSteam.new()
	add_child(fake)
	var made: Array = []
	nm.steam.peer_factory = func() -> Object:
		var p := FakePeer.new()
		made.append(p)
		return p
	check(nm.steam.start(fake), "démarre contre le faux client Steam")
	check(fake.calls.has("steamInitEx %d" % SteamBackend.APP_ID), "initialisation avec l'App ID configuré (%d)" % SteamBackend.APP_ID)
	check(nm.steam_active() and nm.steam.persona_name == "Testeur", "Steam actif, pseudo Steam connu")
	check(NetManager.sanitize_name("  A[b]c  ") == "Abc", "les pseudos sont assainis")

	# --- héberger : lobby « amis seulement » avec mot de passe
	var res := []
	nm.host_result.connect(func(ok: bool, why: String): res.append([ok, why]), CONNECT_ONE_SHOT)
	nm.host_lobby({"name": "Arène", "password": "pw", "max_players": 4, "seed": 42, "public": false, "host_name": "Hôte", "host_kind": "Knight"})
	await get_tree().process_frame
	await get_tree().process_frame
	check(res.size() == 1 and res[0][0] == true, "créer un lobby Steam réussit (%s)" % str(res))
	check(fake.calls.has("createLobby 1 4"), "lobby de type « amis seulement » (1) pour 4 joueurs")
	var d: Dictionary = fake.data.get(777, {})
	check(d.get("game", "") == SteamBackend.GAME_KEY and d.get("open", "") == "1", "données : clé du jeu + ouvert")
	check(d.get("name", "") == "Arène" and d.get("pwd", "") == "1" and d.get("public", "") == "0", "données : nom, mot de passe, visibilité")
	check(d.get("ver", "") == NetManager.GAME_VERSION and d.get("seed", "") == "42" and d.get("max", "") == "4", "données : version, graine, capacité")
	check(fake.calls.has("rich connect=777"), "présence enrichie « connect » : « Rejoindre la partie » chez les amis")
	check((made[0] as FakePeer).host_port == 0, "le peer Steam héberge sur le port virtuel 0")
	check(nm.is_host() and nm.players.has(1) and nm.lobby["name"] == "Arène", "NetManager enregistre l'hôte")
	nm.players[2] = {"name": "Ami", "kind": "Mage", "ready": false, "ping": 0}
	nm.players_changed.emit()
	check(fake.data[777].get("players", "") == "2", "le nombre de joueurs du lobby Steam suit la liste")
	nm.invite_friends()
	check(fake.calls.has("overlay 777"), "« Inviter des amis » ouvre l'overlay Steam du lobby")
	nm.steam.set_open(false)
	check(fake.data[777].get("open", "") == "0" and fake.calls.has("joinable 777 false"), "fermer le lobby le retire de la liste et le verrouille")

	# --- parcourir la liste
	fake.setLobbyData(555, "game", SteamBackend.GAME_KEY)
	fake.setLobbyData(555, "name", "Taverne")
	fake.setLobbyData(555, "host", "Bob")
	fake.setLobbyData(555, "pwd", "1")
	fake.setLobbyData(555, "public", "1")
	fake.setLobbyData(555, "ver", NetManager.GAME_VERSION)
	fake.setLobbyData(555, "seed", "99")
	var listed := []
	nm.lobbies_updated.connect(func(l: Array): listed.append_array(l), CONNECT_ONE_SHOT)
	nm.refresh_lobbies()
	await get_tree().process_frame
	await get_tree().process_frame
	check(fake.calls.has("filter game=%s" % SteamBackend.GAME_KEY) and fake.calls.has("filter open=1") and fake.calls.has("distance 3"), "la liste ne demande que les lobbys ouverts de ce jeu, dans le monde entier")
	check(listed.size() == 1 and listed[0]["id"] == 555 and listed[0]["name"] == "Taverne" and listed[0]["host"] == "Bob", "une fiche porte id / nom / hôte")
	check(listed[0]["password"] == true and listed[0]["players"] == 3 and listed[0]["max"] == 16 and listed[0]["seed"] == 99, "...mot de passe / joueurs / capacité / graine")

	nm.close()
	check(fake.calls.has("leaveLobby 777") and not nm.is_online() and nm.players.is_empty(), "fermer la session quitte le lobby Steam")

	# --- rejoindre
	var jr := []
	nm.join_result.connect(func(ok: bool, why: String, _d: Dictionary): jr.append([ok, why]), CONNECT_ONE_SHOT)
	nm.join_lobby(listed[0], "pw", "Invité", "Mage")
	check(nm.is_client() and not nm.joined, "rejoindre : mode client, bienvenue pas encore reçue")
	await get_tree().process_frame
	await get_tree().process_frame
	check(fake.calls.has("joinLobby 555") and made.size() == 2, "rejoindre interroge Steam puis crée le peer client")
	check((made[1] as FakePeer).client_to == 123456, "le client se connecte à l'identifiant Steam du propriétaire du lobby")
	nm._join_timeout = 0.05
	await get_tree().create_timer(0.3).timeout
	check(jr.size() == 1 and jr[0][0] == false and not nm.is_online(), "sans réponse de l'hôte : délai dépassé, retour hors ligne (%s)" % str(jr))

	# --- refus de Steam
	for pair in [[4, "plein"], [2, "n'existe plus"]]:
		fake.join_response = pair[0]
		var jf := []
		nm.join_result.connect(func(ok: bool, why: String, _d: Dictionary): jf.append([ok, why]), CONNECT_ONE_SHOT)
		nm.join_lobby(listed[0], "", "Invité", "Mage")
		await get_tree().process_frame
		await get_tree().process_frame
		check(jf.size() == 1 and jf[0][0] == false and String(jf[0][1]).contains(pair[1]) and not nm.is_online(), "réponse Steam %d -> message « %s »" % [pair[0], jf[0][1] if jf.size() > 0 else "?"])
	fake.join_response = 1

	# --- erreur à la création
	fake.create_result = 2
	var hf := []
	nm.host_result.connect(func(ok: bool, why: String): hf.append([ok, why]), CONNECT_ONE_SHOT)
	nm.host_lobby({"name": "Raté"})
	await get_tree().process_frame
	await get_tree().process_frame
	check(hf.size() == 1 and hf[0][0] == false and not nm.is_online(), "Steam ne peut pas créer le lobby : échec propre (%s)" % str(hf))
	fake.create_result = 1

	# --- invitation d'un ami
	var inv := []
	nm.invite_received.connect(func(e: Dictionary): inv.append(e), CONNECT_ONE_SHOT)
	fake.join_requested.emit(555, 1)
	check(inv.size() == 1 and inv[0]["id"] == 555 and inv[0]["invite"] == true and nm.pending_invite.get("id", 0) == 555, "« Rejoindre la partie » d'un ami est transmis (invitation en attente)")
	nm.pending_invite = {}

	nm.close()
	print("RESULTAT : ", "PASS" if fails == 0 else "ÉCHEC (%d)" % fails)
	get_tree().quit(1 if fails else 0)
