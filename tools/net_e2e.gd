extends Node
## Test de bout en bout réel (utilisé par tools/net_e2e.sh) : un processus HÔTE et des processus CLIENTS se parlent
## vraiment en TCP / WebSocket sur 127.0.0.1, avec les vraies RPC de NetManager (hello, bienvenue, refus, chat, état).
## Arguments (après « -- ») :  host <port> <secondes> [url_du_relais]   |   client <port> <mot_de_passe> <attendu: ok|refus:<texte>> [lien_relais]
var fails := 0


func _ready() -> void:
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		print("usage: host <port> <s> | client <port> <pwd> <ok|refus:texte>")
		get_tree().quit(2)
		return
	if args[0] == "host":
		await _host(int(args[1]), float(args[2]), String(args[3]) if args.size() > 3 else "")
	else:
		await _client(int(args[1]), String(args[2]), String(args[3]) if args.size() > 3 else "ok", String(args[4]) if args.size() > 4 else "")


func check(ok: bool, msg: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + msg)
	if not ok:
		fails += 1


func _host(port: int, seconds: float, relay: String) -> void:
	var nm := NetManager
	var chats: Array = []
	nm.chat_message.connect(func(sender: String, text: String, system: bool) -> void: chats.append([sender, text, system]))
	check(nm.host_lobby({"name": "E2E", "port": port, "password": "secret", "max_players": 2, "seed": 777, "host_name": "Hôte", "relay_url": relay}) == OK, "[hôte] écoute sur le port TCP %d%s" % [port, " (relais %s)" % relay if relay != "" else ""])
	if relay != "":
		var t0 := 0.0
		while nm.relay_link == "" and t0 < 10.0:
			await get_tree().create_timer(0.1).timeout
			t0 += 0.1
		check(nm.relay_link != "" and nm.share_address() == nm.relay_link, "[hôte] le relais a donné un lien : %s" % nm.relay_link)
		print("SHARE ", nm.relay_link)
	print("HOST_READY")
	var t := 0.0
	var saw_guest := false
	while t < seconds:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
		if nm.players.size() == 2:
			saw_guest = true
	check(saw_guest, "[hôte] un client a été accepté (2 joueurs à un moment)")
	var said := chats.any(func(c): return c[1] == "bonjour de l'invité")
	check(said, "[hôte] a reçu le message de chat du client (%s)" % str(chats))
	print("RESULTAT HOTE : ", "PASS" if fails == 0 else "ÉCHEC")
	nm.close()
	get_tree().quit(1 if fails else 0)


func _client(port: int, pwd: String, expected: String, link: String) -> void:
	var nm := NetManager
	var res := []
	nm.join_result.connect(func(ok: bool, why: String, d: Dictionary) -> void: res.append([ok, why, d]), CONNECT_ONE_SHOT)
	var err: int = nm.join(link, 0, pwd, "Invité", "Mage") if link != "" else nm.join("127.0.0.1", port, pwd, "Invité", "Mage")
	check(err == OK, "[client] connexion lancée vers %s" % (link if link != "" else "127.0.0.1:%d" % port))
	var t := 0.0
	while res.is_empty() and t < 20.0:
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	check(res.size() == 1, "[client] une réponse est arrivée en %.1f s" % t)
	if res.size() == 1:
		if expected == "ok":
			check(bool(res[0][0]), "[client] accepté par l'hôte (%s)" % String(res[0][1]))
			var d: Dictionary = res[0][2]
			check(int(d["lobby"]["seed"]) == 777 and String(d["lobby"]["name"]) == "E2E", "[client] reçoit la graine et le nom de la partie")
			check(d["players"].size() == 2 and nm.players.size() == 2, "[client] voit les 2 joueurs")
			check(nm.my_id() != 1 and nm.is_client() and nm.joined, "[client] identifiant propre, connecté")
			nm.send_chat("bonjour de l'invité")
			await get_tree().create_timer(1.5).timeout       # laisse le temps au chat d'arriver chez l'hôte
		else:
			var want := expected.trim_prefix("refus:")
			check(not bool(res[0][0]) and String(res[0][1]).contains(want), "[client] refusé : « %s »" % String(res[0][1]))
			check(not nm.is_online(), "[client] retour hors ligne après le refus")
	print("RESULTAT CLIENT : ", "PASS" if fails == 0 else "ÉCHEC")
	nm.close()
	get_tree().quit(1 if fails else 0)
