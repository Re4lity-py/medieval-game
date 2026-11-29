class_name InvitePanel
extends UIPanel
## Pause > « Inviter » : ouvre la partie en cours aux autres joueurs. Votre PC devient l'hôte (vous continuez à jouer) et
## écoute en TCP sur le port choisi ; les autres se connectent avec l'adresse affichée ici. Aucun service tiers.
## Quand une session est déjà ouverte, le panneau affiche son état (adresse à partager, joueurs) et permet de la fermer.

signal host_requested(opts: Dictionary)
signal back_requested

var _form: VBoxContainer
var _info: VBoxContainer
var _pseudo: LineEdit
var _name_edit: LineEdit
var _pwd: LineEdit
var _port: SpinBox
var _relay: LineEdit
var _max: SpinBox
var _error: Label
var _open_btn: Button

var _info_title: Label
var _info_addr: Label
var _info_locals: Label
var _info_players: Label
var _info_help: Label
var _copy_btn: Button


func _ready() -> void:
	center_with_size(Vector2(620, 0))
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	root.add_child(UIStyle.label("Inviter des joueurs", 28, UIStyle.GOLD))

	_form = VBoxContainer.new()
	_form.add_theme_constant_override("separation", 8)
	root.add_child(_form)
	_build_form()

	_info = VBoxContainer.new()
	_info.add_theme_constant_override("separation", 8)
	_info.visible = false
	root.add_child(_info)
	_build_info()

	NetManager.players_changed.connect(_on_net_changed)
	NetManager.public_ip_found.connect(func(_ip: String) -> void: _on_net_changed())
	NetManager.relay_ready.connect(func(_l: String) -> void: _on_net_changed())


# ------------------------------------------------------------------ construction

func _row(parent: Control, text: String, field: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	var l := UIStyle.label(text, 16)
	l.custom_minimum_size.x = 190
	r.add_child(l)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(field)
	parent.add_child(r)
	return r


func _spin(min_v: float, max_v: float, value: float) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = min_v
	s.max_value = max_v
	s.value = value
	return s


func _hint(text: String) -> Label:
	var h := UIStyle.label(text, 14, Color(0.75, 0.75, 0.75))
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.custom_minimum_size.x = 560
	return h


func _build_form() -> void:
	_pseudo = LineEdit.new()
	_pseudo.max_length = NetManager.MAX_NAME
	_row(_form, "Votre pseudo :", _pseudo)

	_name_edit = LineEdit.new()
	_name_edit.max_length = 40
	_name_edit.placeholder_text = "Nom de la session"
	_row(_form, "Nom de la session :", _name_edit)

	_pwd = LineEdit.new()
	_pwd.secret = true
	_pwd.placeholder_text = "(aucun)"
	_row(_form, "Mot de passe (optionnel) :", _pwd)

	_port = _spin(1024, 65535, NetManager.DEFAULT_PORT)
	_row(_form, "Port TCP :", _port)

	_relay = LineEdit.new()
	_relay.placeholder_text = "(vide = connexion directe)  ex. wss://relais.exemple.org"
	_row(_form, "Relais (sans redirection) :", _relay)

	_max = _spin(2, 16, 8)
	_row(_form, "Joueurs maximum :", _max)

	_form.add_child(_hint("Votre PC héberge la partie (vous continuez à jouer) ; les autres se connectent directement à vous, en TCP. " +
		"Par Internet : soit vous redirigez ce port TCP sur votre box (ou VPN type Tailscale / ZeroTier), " +
		"soit vous indiquez l'adresse d'un relais (server/relay.js) et il n'y a plus rien à rediriger. " +
		"L'adresse / le lien à donner s'affiche une fois la session ouverte. Votre progression solo est sauvegardée avant l'ouverture."))

	_error = UIStyle.label("", 15, Color(1.0, 0.45, 0.35))
	_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error.custom_minimum_size.x = 560
	_form.add_child(_error)

	_open_btn = UIStyle.button("Ouvrir la session", 300)
	_open_btn.pressed.connect(_confirm)
	_form.add_child(_open_btn)
	var back := UIStyle.button("Retour", 300)
	back.pressed.connect(func() -> void: back_requested.emit())
	_form.add_child(back)


func _build_info() -> void:
	_info_title = UIStyle.label("", 20, UIStyle.GOLD)
	_info.add_child(_info_title)
	_info_addr = UIStyle.label("", 18)
	_info_addr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_addr.custom_minimum_size.x = 560
	_info.add_child(_info_addr)
	_copy_btn = UIStyle.button("Copier l'adresse", 300)
	_copy_btn.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(NetManager.share_address())
		EventBus.notify.emit("Adresse copiée : %s" % NetManager.share_address(), 3.0))
	_info.add_child(_copy_btn)
	_info_locals = _hint("")
	_info.add_child(_info_locals)
	_info_players = UIStyle.label("", 16)
	_info.add_child(_info_players)
	_info_help = _hint("")
	_info.add_child(_info_help)
	var cont := UIStyle.button("Continuer la partie", 300)
	cont.pressed.connect(close)
	_info.add_child(cont)
	var stop := UIStyle.button("Fermer la session", 300)
	stop.pressed.connect(_close_session)
	_info.add_child(stop)


# ------------------------------------------------------------------ vues

func _on_open() -> void:
	refresh_view()


## Formulaire si aucune session n'est ouverte, état de la session sinon.
func refresh_view() -> void:
	var hosting := NetManager.is_host()
	_form.visible = not hosting
	_info.visible = hosting
	if hosting:
		_update_info()
		return
	_pseudo.text = NetManager.local_name
	if _relay.text == "":
		_relay.text = NetManager.relay_url
	if _name_edit.text.strip_edges() == "":
		_name_edit.text = "Partie de %s" % NetManager.local_name
	_error.text = ""


func show_error(text: String) -> void:
	_error.text = text


func _update_info() -> void:
	var l: Dictionary = NetManager.lobby
	var port := int(l.get("port", NetManager.DEFAULT_PORT))
	_info_title.text = "« %s »" % String(l.get("name", ""))
	var relay := bool(l.get("relay", false))
	if relay:
		_info_addr.text = ("Lien à donner : %s" % NetManager.relay_link) if NetManager.relay_link != "" else "Connexion au relais..."
		_info_locals.text = "Mode relais : rien à rediriger sur votre box. Les joueurs se connectent à %s avec ce lien." % NetManager.relay_url
	elif NetManager.public_ip != "":
		_info_addr.text = "Adresse à donner (Internet) : %s" % NetManager.format_address(NetManager.public_ip, port)
	else:
		_info_addr.text = "IP publique : recherche en cours... (port TCP %d)" % port
	if not relay:
		var parts: Array = []
		for a in NetManager.local_addresses():
			parts.append(NetManager.format_address(String(a), port))
		_info_locals.text = ("Même réseau local / VPN : %s. " % ", ".join(parts) if not parts.is_empty() else "") + \
			"Par Internet : redirigez le port TCP %d de votre box vers ce PC." % port
	_copy_btn.disabled = NetManager.share_address() == ""
	_info_players.text = "Joueurs : %d / %d%s" % [NetManager.player_count(), int(l.get("max_players", 0)),
		"  (mot de passe demandé)" if bool(l.get("password", false)) else ""]
	_info_help.text = "Si personne ne peut se connecter : vérifiez le lien / l'adresse donnés" + \
		("." if relay else ", la redirection du port TCP et le pare-feu.")


func _on_net_changed() -> void:
	if is_open and NetManager.is_host():
		_update_info()


# ------------------------------------------------------------------ actions

func _confirm() -> void:
	NetManager.local_name = NetManager.sanitize_name(_pseudo.text)
	NetManager.save_config()
	var nm := _name_edit.text.strip_edges()
	if nm == "":
		nm = "Partie de %s" % NetManager.local_name
	host_requested.emit({
		"name": nm,
		"password": _pwd.text,
		"max_players": int(_max.value),
		"port": int(_port.value),
		"relay_url": _relay.text.strip_edges(),
		"host_name": NetManager.local_name,
	})


func _close_session() -> void:
	NetManager.close()
	EventBus.notify.emit("Session fermée : la partie continue en solo.", 4.0)
	close()
