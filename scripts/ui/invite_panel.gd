class_name InvitePanel
extends UIPanel
## Pause > « Inviter » : ouvre la partie en cours aux autres joueurs, par Steam (votre PC est l'hôte, vous continuez à jouer).
## - Publique : le lobby apparaît dans la liste « Rejoindre » de tous les joueurs Steam.
## - Amis uniquement : hors liste ; vos amis Steam le rejoignent par une invitation ou par « Rejoindre la partie » dans leur liste d'amis.
## Quand une session est déjà ouverte, le panneau affiche son état (joueurs) et permet d'inviter des amis Steam ou de la fermer.

signal host_requested(opts: Dictionary)
signal back_requested

var _form: VBoxContainer
var _info: VBoxContainer
var _pseudo: LineEdit
var _name_edit: LineEdit
var _vis: OptionButton
var _pwd: LineEdit
var _max: SpinBox
var _error: Label
var _open_btn: Button

var _info_title: Label
var _info_kind: Label
var _info_players: Label
var _info_steam: Label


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

	_vis = OptionButton.new()
	_vis.add_item("Publique : visible par tous les joueurs Steam")
	_vis.add_item("Amis uniquement : invitation Steam")
	_row(_form, "Visibilité :", _vis)

	_pwd = LineEdit.new()
	_pwd.secret = true
	_pwd.placeholder_text = "(aucun)"
	_row(_form, "Mot de passe (optionnel) :", _pwd)

	_max = _spin(2, 16, 8)
	_row(_form, "Joueurs maximum :", _max)

	_form.add_child(_hint("Votre PC héberge la partie (vous continuez à jouer) ; les autres se connectent par Steam : aucun port à ouvrir, aucune adresse à partager. " +
		"Une fois la session ouverte, un bouton ouvre la liste d'amis Steam pour les inviter. " +
		"Votre progression solo est sauvegardée avant l'ouverture."))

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
	_info_kind = _hint("")
	_info.add_child(_info_kind)
	_info_players = UIStyle.label("", 16)
	_info.add_child(_info_players)
	_info_steam = _hint("")
	_info.add_child(_info_steam)
	var friends := UIStyle.button("Inviter des amis Steam", 300)
	friends.pressed.connect(func() -> void: NetManager.invite_friends())
	_info.add_child(friends)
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
	if _name_edit.text.strip_edges() == "":
		_name_edit.text = "Partie de %s" % NetManager.local_name
	if NetManager.steam_active():
		_error.text = ""
		_open_btn.disabled = false
	else:
		_error.text = "Jeu en ligne indisponible : %s" % NetManager.unavailable_reason()
		_open_btn.disabled = true


func show_error(text: String) -> void:
	_error.text = text
	_open_btn.disabled = not NetManager.steam_active()


func _update_info() -> void:
	var l: Dictionary = NetManager.lobby
	_info_title.text = "« %s »" % String(l.get("name", ""))
	if bool(l.get("public", false)):
		_info_kind.text = "Session publique : visible dans la liste « Rejoindre » de tous les joueurs Steam. Vos amis peuvent aussi la rejoindre depuis leur liste d'amis."
	else:
		_info_kind.text = "Session « amis uniquement » : hors liste. Invitez vos amis Steam avec le bouton ci-dessous ou depuis votre liste d'amis."
	if bool(l.get("password", false)):
		_info_kind.text += " Un mot de passe est demandé."
	_info_players.text = "Joueurs : %d / %d" % [NetManager.player_count(), int(l.get("max_players", 0))]
	_info_steam.text = NetManager.steam_status()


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
	_error.text = "Création du lobby Steam..."
	_open_btn.disabled = true
	host_requested.emit({
		"name": nm,
		"password": _pwd.text,
		"max_players": int(_max.value),
		"public": _vis.selected == 0,
		"host_name": NetManager.local_name,
	})


func _close_session() -> void:
	NetManager.close()
	EventBus.notify.emit("Session fermée : la partie continue en solo.", 4.0)
	close()
