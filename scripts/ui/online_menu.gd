class_name OnlineMenu
extends Control
## Menu « Jouer en ligne » (écran titre) : liste des lobbys Steam, création d'un lobby hébergé sur son PC, aide.
## Tout passe par Steam : pas d'adresse IP, pas de port, pas de serveur maître. Les actions réelles sont faites par Main (signaux).

signal back_requested
signal host_requested(opts: Dictionary)
signal join_requested(lobby: Dictionary, password: String)

var _name_edit: LineEdit
var _kind_opt: OptionButton
var _steam_label: Label
var _status: Label
var _tabs: TabContainer
var _list: LobbyList
var _timer: Timer
var _busy := false
var _create_btn: Button
var _back_btn: Button

# onglet « Créer »
var _c_name: LineEdit
var _c_pwd: LineEdit
var _c_max: SpinBox
var _c_seed: SpinBox
var _c_vis: OptionButton


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.07, 0.06)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.panel_box(0.96))
	UIStyle.center(panel)
	panel.custom_minimum_size = Vector2(900, 600)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	panel.add_child(root)

	var title := UIStyle.label("JOUER EN LIGNE", 32, UIStyle.GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)

	# --- identité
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

	_steam_label = UIStyle.label("", 15)
	_steam_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_steam_label.custom_minimum_size.x = 840
	root.add_child(_steam_label)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)
	_build_list_tab()
	_build_create_tab()
	_build_help_tab()

	_status = UIStyle.label("", 15, Color(1.0, 0.85, 0.5))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y = 40
	root.add_child(_status)

	_back_btn = UIStyle.button("Retour", 160)
	_back_btn.pressed.connect(func(): back_requested.emit())
	root.add_child(_back_btn)

	_timer = Timer.new()
	_timer.wait_time = 8.0
	_timer.timeout.connect(func(): if visible and _tabs.current_tab == 0 and not _busy: refresh())
	add_child(_timer)
	_timer.start()
	NetManager.lobbies_updated.connect(_on_lobbies)
	_update_steam_state()
	_list.set_lobbies(NetManager.steam_lobbies)
	if not NetManager.pending_invite.is_empty():
		show_invite(NetManager.pending_invite)
	else:
		refresh()


func _exit_tree() -> void:
	if NetManager.lobbies_updated.is_connected(_on_lobbies):
		NetManager.lobbies_updated.disconnect(_on_lobbies)


# ------------------------------------------------------------------ onglets

func _build_list_tab() -> void:
	_list = LobbyList.new()
	_list.name = "Lobbys Steam"
	_tabs.add_child(_list)
	_list.refresh_requested.connect(refresh)
	_list.notice.connect(func(text: String, is_error: bool) -> void: _say(text, is_error))
	_list.join_requested.connect(func(lobby: Dictionary, password: String) -> void:
		_apply_identity()
		join_requested.emit(lobby, password))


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


func _build_create_tab() -> void:
	var v := VBoxContainer.new()
	v.name = "Créer un lobby"
	v.add_theme_constant_override("separation", 8)
	_tabs.add_child(v)
	_c_name = LineEdit.new()
	_c_name.text = "Lobby de %s" % NetManager.local_name
	_c_name.max_length = 40
	_c_name.custom_minimum_size.x = 320
	_row(v, "Nom du lobby :", _c_name)
	_c_vis = OptionButton.new()
	_c_vis.add_item("Public : visible par tous les joueurs Steam")
	_c_vis.add_item("Amis uniquement : invitation / liste d'amis Steam")
	_row(v, "Visibilité :", _c_vis)
	_c_pwd = LineEdit.new()
	_c_pwd.secret = true
	_c_pwd.placeholder_text = "(aucun)"
	_c_pwd.custom_minimum_size.x = 200
	_row(v, "Mot de passe (optionnel) :", _c_pwd)
	_c_max = _spin(2, 16, 8)
	_row(v, "Joueurs maximum :", _c_max)
	_c_seed = _spin(1, 2147483647, GameState.world_seed)
	_row(v, "Graine du monde :", _c_seed)
	var hint := UIStyle.label("Votre PC héberge la partie (vous jouez aussi). Les autres joueurs vous rejoignent par Steam : aucun port à ouvrir, aucune adresse à partager. " +
		"Une fois en jeu, Échap > « Inviter des joueurs » ouvre la liste d'amis Steam pour les inviter.", 14, Color(0.75, 0.75, 0.75))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 820
	v.add_child(hint)
	_create_btn = UIStyle.button("Créer le lobby et lancer la partie", 360)
	_create_btn.pressed.connect(_create)
	v.add_child(_create_btn)


func _build_help_tab() -> void:
	var v := VBoxContainer.new()
	v.name = "Aide"
	_tabs.add_child(v)
	var t := UIStyle.label(
		"Comment ça marche ?\n\n" +
		"• Le jeu en ligne passe uniquement par Steam : le client Steam doit être lancé et vous devez y être connecté.\n" +
		"• Le créateur du lobby héberge la partie sur son PC (il joue aussi). Les autres rejoignent par la liste des lobbys, ou depuis la liste d'amis Steam (« Rejoindre la partie »).\n" +
		"• Pas de port à ouvrir, pas d'adresse IP, pas de serveur : Steam relie les joueurs.\n" +
		"• Chacun garde son propre inventaire, ses quêtes et ses coffres ; le monde, l'heure, la météo, les autres joueurs et les ennemis (bandits) sont partagés.\n" +
		"• La sauvegarde est désactivée en ligne.\n\n" +
		"Lobby « amis uniquement » : il n'apparaît pas dans la liste publique ; vos amis Steam le rejoignent par une invitation (Échap > Inviter des joueurs > Inviter des amis Steam).", 15)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 840
	v.add_child(t)


# ------------------------------------------------------------------ état

func _say(text: String, is_error: bool) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35) if is_error else Color(0.9, 0.9, 0.6))


func _update_steam_state() -> void:
	var ok := NetManager.steam_active()
	if ok:
		_steam_label.text = NetManager.steam_status()
		_steam_label.add_theme_color_override("font_color", Color(0.7, 0.95, 0.7))
	else:
		_steam_label.text = "Jeu en ligne indisponible : %s" % NetManager.unavailable_reason()
		_steam_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35))
	_create_btn.disabled = _busy or not ok
	_list.set_busy(_busy or not ok)


func _apply_identity() -> void:
	NetManager.local_name = NetManager.sanitize_name(_name_edit.text)
	_name_edit.text = NetManager.local_name
	NetManager.local_kind = String(_kind_opt.get_item_metadata(_kind_opt.selected))
	NetManager.save_config()


func set_busy(busy: bool, text: String = "") -> void:
	_busy = busy
	_back_btn.disabled = busy
	_update_steam_state()
	if text != "":
		_say(text, false)


func show_error(text: String) -> void:
	set_busy(false)
	_say(text, true)


## Invitation d'un ami Steam : on affiche son lobby en tête de liste.
func show_invite(entry: Dictionary) -> void:
	_tabs.current_tab = 0
	NetManager.pending_invite = {}
	_list.show_invite(entry)


func refresh() -> void:
	_apply_identity()
	if not NetManager.steam_active():
		return
	_say("Recherche des lobbys Steam...", false)
	NetManager.refresh_lobbies()


func _on_lobbies(list: Array) -> void:
	_list.set_lobbies(list)
	if not NetManager.steam_active():
		return
	if list.is_empty():
		_say("Aucun lobby public pour le moment : créez le vôtre !", false)
	else:
		_say("%d lobby(s) disponible(s)." % list.size(), false)
		_status.add_theme_color_override("font_color", Color(0.7, 0.95, 0.7))


func _create() -> void:
	if _busy:
		return
	_apply_identity()
	host_requested.emit({
		"name": _c_name.text.strip_edges(),
		"password": _c_pwd.text,
		"max_players": int(_c_max.value),
		"seed": int(_c_seed.value),
		"public": _c_vis.selected == 0,
		"host_name": NetManager.local_name,
		"host_kind": NetManager.local_kind,
	})
