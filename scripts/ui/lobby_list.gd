class_name LobbyList
extends VBoxContainer
## Liste des lobbys Steam + mot de passe + bouton « Rejoindre ». Utilisée par le menu « Jouer en ligne » (écran titre)
## et par le panneau « Rejoindre » du menu pause. La liste vient de NetManager.lobbies_updated (Steam) ;
## ce composant ne fait que l'afficher et vérifier version / capacité / mot de passe avant de demander la connexion.

signal join_requested(lobby: Dictionary, password: String)
signal refresh_requested
signal notice(text: String, is_error: bool)

var _tree: Tree
var _pwd: LineEdit
var _join_btn: Button
var _refresh_btn: Button
var _hint: Label
var _busy := false
var _lobbies: Array = []
var _invite: Dictionary = {}       # invitation d'un ami : affichée même si elle n'est pas dans la liste (lobby « amis seulement »)


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	add_child(top)
	_hint = UIStyle.label("Lobbys Steam ouverts. Un lobby « amis seulement » ne s'affiche pas ici : rejoignez-le depuis la liste d'amis Steam.", 14, Color(0.75, 0.75, 0.75))
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_hint)
	_refresh_btn = UIStyle.button("Actualiser", 110)
	_refresh_btn.pressed.connect(func() -> void: refresh_requested.emit())
	top.add_child(_refresh_btn)

	_tree = Tree.new()
	_tree.columns = 5
	_tree.column_titles_visible = true
	_tree.hide_root = true
	_tree.select_mode = Tree.SELECT_ROW
	var titles := ["Lobby", "Hôte", "Joueurs", "Mot de passe", "Version"]
	var widths := [280, 160, 80, 110, 70]
	for i in titles.size():
		_tree.set_column_title(i, titles[i])
		_tree.set_column_custom_minimum_width(i, widths[i])
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.custom_minimum_size.y = 200
	_tree.item_activated.connect(_join_selected)
	_tree.item_selected.connect(_update_buttons)
	add_child(_tree)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	row.add_child(UIStyle.label("Mot de passe (si demandé) :", 15))
	_pwd = LineEdit.new()
	_pwd.secret = true
	_pwd.custom_minimum_size.x = 180
	row.add_child(_pwd)
	_join_btn = UIStyle.button("Rejoindre", 160)
	_join_btn.disabled = true
	_join_btn.pressed.connect(_join_selected)
	row.add_child(_join_btn)


## Remplace la liste affichée (la sélection est conservée si le lobby y est toujours).
func set_lobbies(list: Array) -> void:
	_lobbies = list
	_render()


## Une invitation d'ami : on l'ajoute en tête de liste, sélectionnée, et on place le curseur sur le mot de passe.
func show_invite(entry: Dictionary) -> void:
	_invite = entry
	_render(int(entry.get("id", 0)))
	_pwd.grab_focus()
	notice.emit("Invitation de %s : saisissez le mot de passe s'il y en a un, puis « Rejoindre »." % String(entry.get("host", "un ami")), false)


func clear_password() -> void:
	_pwd.text = ""


func set_busy(busy: bool) -> void:
	_busy = busy
	_refresh_btn.disabled = busy
	_update_buttons()


func _render(select_id: int = 0) -> void:
	if _tree == null:
		return
	var keep_id := select_id
	var cur := _tree.get_selected()
	if keep_id == 0 and cur != null:
		keep_id = int((cur.get_metadata(0) as Dictionary).get("id", 0))
	_tree.clear()
	var root := _tree.create_item()
	var rows: Array = []
	if not _invite.is_empty():
		rows.append(_invite)
	for l in _lobbies:
		if int((l as Dictionary).get("id", 0)) != int(_invite.get("id", -1)):
			rows.append(l)
	for l in rows:
		var it := _tree.create_item(root)
		it.set_text(0, String(l.get("name", "?")))
		it.set_text(1, String(l.get("host", "?")))
		it.set_text(2, "%d / %d" % [int(l.get("players", 0)), int(l.get("max", 0))])
		it.set_text(3, ("Oui" if bool(l.get("password", false)) else "Non") if not bool(l.get("invite", false)) else "?")
		it.set_text(4, String(l.get("version", "?")))
		it.set_metadata(0, l)
		if int(l.get("id", 0)) == keep_id:
			it.select(0)
		if String(l.get("version", "")) != NetManager.GAME_VERSION and String(l.get("version", "")) != "":
			it.set_custom_color(4, Color(1.0, 0.4, 0.3))
		if int(l.get("max", 0)) > 0 and int(l.get("players", 0)) >= int(l.get("max", 0)):
			it.set_custom_color(2, Color(1.0, 0.4, 0.3))
	_update_buttons()


func _update_buttons() -> void:
	if _join_btn != null:
		_join_btn.disabled = _busy or _tree.get_selected() == null


func _join_selected() -> void:
	var it := _tree.get_selected()
	if it == null or _busy:
		return
	var l: Dictionary = it.get_metadata(0)
	var ver := String(l.get("version", ""))
	if ver != "" and ver != NetManager.GAME_VERSION:
		notice.emit("Version incompatible : le lobby est en %s, vous êtes en %s." % [ver, NetManager.GAME_VERSION], true)
		return
	if int(l.get("max", 0)) > 0 and int(l.get("players", 0)) >= int(l.get("max", 0)):
		notice.emit("Ce lobby est plein.", true)
		return
	if bool(l.get("password", false)) and _pwd.text == "":
		notice.emit("Ce lobby est protégé : saisissez le mot de passe puis rejoignez.", true)
		_pwd.grab_focus()
		return
	join_requested.emit(l, _pwd.text)
