extends Node
## Test unitaire du réseau direct (TCP / WebSocket) : adresses, ouverture du port par l'hôte, refus propres.
## Lancer : godot --headless --path . res://tools/net_test.tscn
## Le test de bout en bout (deux processus : hôte + clients) est tools/net_e2e.sh.
var fails := 0


func check(ok: bool, msg: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func _ready() -> void:
	await get_tree().process_frame
	var nm := NetManager

	# --- adresses
	var a := NetManager.parse_address("203.0.113.5:25000")
	check(a == {"address": "203.0.113.5", "port": 25000}, "ip:port")
	check(NetManager.parse_address("jeu.exemple.org") == {"address": "jeu.exemple.org", "port": NetManager.DEFAULT_PORT}, "adresse seule -> port par défaut")
	check(NetManager.parse_address("  ws://10.0.0.2:1234/ ") == {"address": "10.0.0.2", "port": 1234}, "préfixe ws:// et espaces ignorés")
	check(NetManager.parse_address("[::1]:5000") == {"address": "::1", "port": 5000}, "IPv6 entre crochets avec port")
	check(NetManager.parse_address("[2001:db8::1]") == {"address": "2001:db8::1", "port": NetManager.DEFAULT_PORT}, "IPv6 sans port")
	for bad in ["", "   ", "host:abc", "host:0", "host:70000", "a b:1", "[::1", "[::1]x", "a/b"]:
		check(NetManager.parse_address(bad).is_empty(), "adresse invalide refusée : « %s »" % bad)
	check(NetManager.parse_relay_link(" wss://relais.exemple.org/AB3K9Q/ ") == "wss://relais.exemple.org/AB3K9Q", "lien de relais wss://hôte/CODE")
	check(NetManager.parse_relay_link("ws://127.0.0.1:8080/ABCD") == "ws://127.0.0.1:8080/ABCD", "lien de relais avec port")
	for bad in ["", "1.2.3.4:24565", "ws://1.2.3.4:24565", "wss://relais.org/AB", "wss://relais.org/a/b", "http://relais.org/ABCD"]:
		check(NetManager.parse_relay_link(bad) == "", "pas un lien de relais : « %s »" % bad)
	check(NetManager.parse_relay_base("wss://relais.exemple.org/") == "wss://relais.exemple.org" and NetManager.parse_relay_base("relais.org") == "" and NetManager.parse_relay_base("wss://r.org/CODE12") == "", "adresse de base du relais")
	check(NetManager.format_address("wss://r.org/ABCD", 0) == "wss://r.org/ABCD", "format : un lien (port 0) reste tel quel")
	check(nm.host_lobby({"port": 24989, "relay_url": "pas-une-url"}) == ERR_INVALID_PARAMETER and not nm.is_online(), "adresse de relais invalide refusée")
	# relais injoignable : la session se ferme proprement et le signal est émis
	var rf := []
	nm.relay_failed.connect(func(r: String): rf.append(r), CONNECT_ONE_SHOT)
	check(nm.host_lobby({"port": 24988, "relay_url": "ws://127.0.0.1:1"}) == OK and nm.is_host(), "hôte en mode relais : serveur local démarré")
	var tr := 0.0
	while rf.is_empty() and tr < 15.0:
		await get_tree().create_timer(0.1).timeout
		tr += 0.1
	check(rf.size() == 1 and not nm.is_online(), "relais injoignable : session fermée proprement (%s)" % str(rf))
	check(NetManager.format_address("1.2.3.4", 80) == "1.2.3.4:80" and NetManager.format_address("::1", 80) == "[::1]:80", "formatage (IPv6 entre crochets)")
	check(NetManager.sanitize_name("  A[b]c  ") == "Abc", "pseudos assainis")

	# --- héberger : le port TCP s'ouvre vraiment
	var port := 24990
	check(nm.host_lobby({"name": "Arène", "port": port, "password": "pw", "max_players": 4, "seed": 42, "host_name": "Hôte"}) == OK, "l'hôte ouvre le port TCP %d" % port)
	check(nm.is_host() and nm.players.has(1) and nm.lobby["port"] == port and nm.lobby["password"] == true, "NetManager enregistre l'hôte")
	var probe := WebSocketPeer.new()
	check(probe.connect_to_url("ws://127.0.0.1:%d" % port) == OK, "une connexion WebSocket directe est acceptée sur ce port")
	var t := 0.0
	while probe.get_ready_state() != WebSocketPeer.STATE_OPEN and t < 5.0:
		probe.poll()
		await get_tree().create_timer(0.05).timeout
		t += 0.05
	check(probe.get_ready_state() == WebSocketPeer.STATE_OPEN, "...et elle s'ouvre (TCP, aucun UDP)")
	probe.close()

	# --- le même port ne peut pas être ouvert deux fois : erreur propre
	var other := WebSocketMultiplayerPeer.new()
	check(other.create_server(port, "*") != OK, "un port déjà utilisé est refusé")
	nm.close()
	check(not nm.is_online() and nm.players.is_empty(), "fermer la session referme l'hôte")
	var again := WebSocketMultiplayerPeer.new()
	check(again.create_server(port, "*") == OK, "le port est libéré après fermeture")
	again.close()

	# --- rejoindre un hôte inexistant : échec propre, pas de blocage
	var res := []
	nm.join_result.connect(func(ok: bool, why: String, _d: Dictionary): res.append([ok, why]), CONNECT_ONE_SHOT)
	check(nm.join("127.0.0.1", 24991, "", "Invité", "Mage") == OK, "rejoindre démarre la connexion")
	check(nm.is_client() and not nm.joined, "mode client, bienvenue pas encore reçue")
	t = 0.0
	while res.is_empty() and t < 20.0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	check(res.size() == 1 and res[0][0] == false and not nm.is_online(), "hôte absent : échec clair et retour hors ligne (%s)" % str(res))
	check(nm.recent_servers.has("127.0.0.1:24991"), "le serveur est mémorisé dans les récents")
	nm.recent_servers.erase("127.0.0.1:24991")
	nm.save_config()

	print("RESULTAT : ", "PASS" if fails == 0 else "ÉCHEC (%d)" % fails)
	get_tree().quit(1 if fails else 0)
