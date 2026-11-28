class_name JoinPanel
extends UIPanel
## Pause > « Rejoindre » : liste des lobbys Steam ouverts (ceux dont les hôtes ont cliqué sur « Inviter »), ou invitation d'un ami Steam.
## L'action de rejoindre est faite par Main (signal) : la partie solo n'est quittée qu'une fois la connexion réussie.

signal join_requested(lobby: Dictionary, password: String, player_name: String, kind: String)
signal back_requested

var _pseudo: LineEdit
var _kind_opt: OptionButton
var _list: LobbyList
var _steam_label: Label
var _status: Label
var _back_btn: Button
var _timer: Timer
var _busy := false


func _ready() -> void:
	center_with_size(Vector2(780, 0))
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	root.add_child(UIStyle.label("Rejoindre une partie", 28, UIStyle.GOLD))

	var id_row := HBoxContainer.new()
	id_row.add_theme_constant_override("separation", 10)
	root.add_child(id_row)
	id_row.add_child(UIStyle.label("Pseudo :", 16))
	_pseudo = LineEdit.new()
	_pseudo.max_length = NetManager.MAX_NAME
	_pseudo.custom_minimum_size.x = 180
	id_row.add_child(_pseudo)
	id_row.add_child(UIStyle.label("Personnage :", 16))
	_kind_opt = OptionButton.new()
	var idx := 0
	for k in CharacterLib.PLAYER_KINDS:
		_kind_opt.add_item(CharacterLib.PLAYER_KINDS[k])
		_kind_opt.set_item_metadata(idx, k)
		idx += 1
	id_row.add_child(_kind_opt)

	_steam_label = UIStyle.label("", 15)
	_steam_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_steam_label.custom_minimum_size.x = 740
	root.add_child(_steam_label)

	_list = LobbyList.new()
	_list.custom_minimum_size = Vector2(740, 300)
	root.add_child(_list)
	_list.refresh_requested.connect(refresh)
	_list.notice.connect(func(text: String, is_error: bool) -> void: _say(text, is_error))
	_list.join_requested.connect(_on_join)

	_status = UIStyle.label("", 15, Color(1.0, 0.85, 0.5))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(740, 40)
	root.add_child(_status)

	_back_btn = UIStyle.button("Retour", 200)
	_back_btn.pressed.connect(func() -> void: back_requested.emit())
	root.add_child(_back_btn)

	_timer = Timer.new()
	_timer.wait_time = 8.0
	_timer.timeout.connect(func() -> void: if is_open and not _busy: refresh())
	add_child(_timer)
	NetManager.lobbies_updated.connect(_on_lobbies)


# ------------------------------------------------------------------ ouverture / fermeture

func _on_open() -> void:
	_pseudo.text = NetManager.local_name
	for i in _kind_opt.item_count:
		if String(_kind_opt.get_item_metadata(i)) == NetManager.local_kind:
			_kind_opt.select(i)
	_list.clear_password()
	_update_steam_state()
	_list.set_lobbies(NetManager.steam_lobbies)
	_timer.start()
	if not NetManager.pending_invite.is_empty():
		show_invite(NetManager.pending_invite)
	else:
		refresh()


func _on_close() -> void:
	_timer.stop()


func is_busy() -> bool:
	return _busy


## Invitation d'un ami Steam : son lobby est ajouté en tête de liste.
func show_invite(entry: Dictionary) -> void:
	NetManager.pending_invite = {}
	_list.show_invite(entry)


# ------------------------------------------------------------------ liste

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
	_list.set_busy(_busy or not ok)


func _apply_identity() -> void:
	NetManager.local_name = NetManager.sanitize_name(_pseudo.text)
	_pseudo.text = NetManager.local_name
	NetManager.local_kind = String(_kind_opt.get_item_metadata(_kind_opt.selected))
	NetManager.save_config()


func refresh() -> void:
	_apply_identity()
	if not NetManager.steam_active():
		return
	_say("Recherche des lobbys Steam...", false)
	NetManager.refresh_lobbies()


func _on_lobbies(list: Array) -> void:
	if not is_open:
		return
	_list.set_lobbies(list)
	if not _busy and NetManager.steam_active():
		_say("%d lobby(s) disponible(s)." % list.size() if not list.is_empty() else "Aucun lobby public pour le moment.", false)


# ------------------------------------------------------------------ état

func set_busy(busy: bool, text: String = "") -> void:
	_busy = busy
	_back_btn.disabled = busy
	_update_steam_state()
	if text != "":
		_say(text, false)


func show_error(text: String) -> void:
	set_busy(false)
	_say(text, true)


# ------------------------------------------------------------------ actions

func _on_join(lobby: Dictionary, password: String) -> void:
	if _busy:
		return
	_apply_identity()
	join_requested.emit(lobby, password, NetManager.local_name, NetManager.local_kind)
