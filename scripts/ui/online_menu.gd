class_name OnlineMenu
extends Control
## Menu « Jouer en ligne » (écran titre) : rejoindre un hôte par son adresse, créer une partie hébergée sur son PC, aide.
## Connexion directe en TCP : pas de Steam, pas d'annuaire, pas de LAN, pas d'UDP. Les actions réelles sont faites par Main (signaux).

signal back_requested
signal host_requested(opts: Dictionary)
signal join_requested(address: String, port: int, password: String)

var _name_edit: LineEdit
var _kind_opt: OptionButton
var _status: Label
var _tabs: TabContainer
var _form: ConnectForm
var _busy := false
var _create_btn: Button
var _back_btn: Button

# onglet « Héberger »
var _c_name: LineEdit
var _c_pwd: LineEdit
var _c_max: SpinBox
var _c_port: SpinBox
var _c_relay: LineEdit
var _c_seed: SpinBox


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.07, 0.06)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.panel_box(0.96))
	UIStyle.center(panel)
	panel.custom_minimum_size = Vector2(820, 560)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	panel.add_child(root)

	var title := UIStyle.label("JOUER EN LIGNE", 32, UIStyle.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 10)
	root.add_child(id_row)
	id_row.add_child(UIStyle.label("Pseudo :", 16))
	_name_edit = LineEdit.new()
	_name_edit.text = NetManager.local_name
	_name_edit.max_length = NetManager.MAX_NAME
	_name_edit.custom_minimum_size.x = 200
	id_row.add_child(_name_edit)
	id_row.add_child(UIStyle.label("Personnage :", 16))
	_kind_opt = OptionButton.new()
	var idx := 0
	for k in CharacterLib.PLAYER_KINDS:
		_kind_opt.add_item(CharacterLib.PLAYER_KINDS[k])
		_kind_opt.set_item_metadata(idx, k)
		if k == NetManager.local_kind:
			_kind_opt.select(idx)
		idx += 1
	id_row.add_child(_kind_opt)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)
	_build_join_tab()
	_build_host_tab()
	_build_help_tab()

	_status = UIStyle.label("", 15, Color(1.0, 0.85, 0.5))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 40
	root.add_child(_status)

	_back_btn = UIStyle.button("Retour", 160)
	_back_btn.pressed.connect(func(): back_requested.emit())
	root.add_child(_back_btn)


# ------------------------------------------------------------------ onglets

func _build_join_tab() -> void:
	_form = ConnectForm.new()
	_form.name = "Rejoindre"
	_tabs.add_child(_form)
	_form.notice.connect(func(text: String, is_error: bool) -> void: _say(text, is_error))
	_form.join_requested.connect(func(address: String, port: int, password: String) -> void:
		_apply_identity()
		join_requested.emit(address, port, password))


func _spin(min_v: float, max_v: float, value: float) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = min_v
	s.max_value = max_v
	s.value = value
	s.custom_minimum_size.x = 140
	return s


func _row(parent: Control, text: String, field: Control) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	var l := UIStyle.label(text, 16)
	l.custom_minimum_size.x = 230
	r.add_child(l)
	r.add_child(field)
	parent.add_child(r)


func _build_host_tab() -> void:
	var v := VBoxContainer.new()
	v.name = "Héberger"
	v.add_theme_constant_override("separation", 8)
	_tabs.add_child(v)
	_c_name = LineEdit.new()
	_c_name.text = "Partie de %s" % NetManager.local_name
	_c_name.max_length = 40
	_c_name.custom_minimum_size.x = 320
	_row(v, "Nom de la partie :", _c_name)
	_c_pwd = LineEdit.new()
	_c_pwd.secret = true
	_c_pwd.placeholder_text = "(aucun)"
	_c_pwd.custom_minimum_size.x = 200
	_row(v, "Mot de passe (optionnel) :", _c_pwd)
	_c_max = _spin(2, 16, 8)
	_row(v, "Joueurs maximum :", _c_max)
	_c_port = _spin(1024, 65535, NetManager.DEFAULT_PORT)
	_row(v, "Port TCP :", _c_port)
	_c_relay = LineEdit.new()
	_c_relay.placeholder_text = "(vide = connexion directe)  ex. wss://relais.exemple.org"
	_c_relay.text = NetManager.relay_url
	_c_relay.custom_minimum_size.x = 380
	_row(v, "Relais (sans redirection) :", _c_relay)
	_c_seed = _spin(1, 2147483647, GameState.world_seed)
	_row(v, "Graine du monde :", _c_seed)
	var hint := UIStyle.label("Votre PC héberge la partie (vous jouez aussi) : les autres se connectent directement à vous, en TCP. " +
		"Pour être joignable depuis Internet : redirigez ce port TCP sur votre box (ou VPN type Tailscale / ZeroTier), ou indiquez un relais (server/relay.js) : plus rien à rediriger. " +
		"Une fois en jeu, Échap > « Inviter des joueurs » affiche l'adresse à donner.", 14, Color(0.75, 0.75, 0.75))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 740
	v.add_child(hint)
	_create_btn = UIStyle.button("Créer la partie et la lancer", 340)
	_create_btn.pressed.connect(_create)
	v.add_child(_create_btn)


func _build_help_tab() -> void:
	var v := VBoxContainer.new()
	v.name = "Aide"
	_tabs.add_child(v)
	var t := UIStyle.label(
		"Comment ça marche ?\n\n" +
		"• Pas de serveur central, pas de Steam : le créateur de la partie l'héberge sur son PC et vous donne son adresse (ip:port).\n" +
		"• La connexion est directe, en TCP (WebSocket). Aucun port UDP, aucune découverte sur le réseau local.\n" +
		"• Même réseau local ou VPN : l'adresse privée de l'hôte suffit (elle est affichée dans « Inviter des joueurs »).\n" +
		"• Par Internet : l'hôte redirige le port TCP choisi (défaut " + str(NetManager.DEFAULT_PORT) + ") vers son PC dans sa box, puis donne son IP publique.\n" +
		"• Sans toucher à la box : un relais Node.js (dossier server/, à héberger sur un serveur public) ; l'hôte l'indique en créant la partie et donne le lien « wss://relais/CODE ».\n" +
		"• Chacun garde son propre inventaire, ses quêtes et ses coffres ; le monde, l'heure, la météo, les autres joueurs et les ennemis (bandits) sont partagés.\n" +
		"• La sauvegarde est désactivée en ligne.", 15)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 760
	v.add_child(t)


# ------------------------------------------------------------------ état

func _say(text: String, is_error: bool) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35) if is_error else Color(0.9, 0.9, 0.6))


func _apply_identity() -> void:
	NetManager.local_name = NetManager.sanitize_name(_name_edit.text)
	_name_edit.text = NetManager.local_name
	NetManager.local_kind = String(_kind_opt.get_item_metadata(_kind_opt.selected))
	NetManager.save_config()


func set_busy(busy: bool, text: String = "") -> void:
	_busy = busy
	_form.set_busy(busy)
	_create_btn.disabled = busy
	_back_btn.disabled = busy
	if text != "":
		_say(text, false)


func show_error(text: String) -> void:
	set_busy(false)
	_say(text, true)


func _create() -> void:
	if _busy:
		return
	_apply_identity()
	host_requested.emit({
		"name": _c_name.text.strip_edges(),
		"password": _c_pwd.text,
		"max_players": int(_c_max.value),
		"port": int(_c_port.value),
		"relay_url": _c_relay.text.strip_edges(),
		"seed": int(_c_seed.value),
		"host_name": NetManager.local_name,
		"host_kind": NetManager.local_kind,
	})
