class_name JoinPanel
extends UIPanel
## Pause > « Rejoindre » : connexion directe au PC d'un hôte (adresse « ip:port » + mot de passe éventuel).
## L'action de rejoindre est faite par Main (signal) : la partie solo n'est quittée qu'une fois la connexion réussie.

signal join_requested(address: String, port: int, password: String, player_name: String, kind: String)
signal back_requested

var _pseudo: LineEdit
var _kind_opt: OptionButton
var _form: ConnectForm
var _status: Label
var _back_btn: Button
var _busy := false


func _ready() -> void:
	center_with_size(Vector2(700, 0))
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

	_form = ConnectForm.new()
	root.add_child(_form)
	_form.notice.connect(func(text: String, is_error: bool) -> void: _say(text, is_error))
	_form.join_requested.connect(_on_join)

	_status = UIStyle.label("", 15, Color(1.0, 0.85, 0.5))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(640, 40)
	root.add_child(_status)

	_back_btn = UIStyle.button("Retour", 200)
	_back_btn.pressed.connect(func() -> void: back_requested.emit())
	root.add_child(_back_btn)


func _on_open() -> void:
	_pseudo.text = NetManager.local_name
	for i in _kind_opt.item_count:
		if String(_kind_opt.get_item_metadata(i)) == NetManager.local_kind:
			_kind_opt.select(i)
	_form.clear_password()
	_form.reload_recent()
	_status.text = ""


func is_busy() -> bool:
	return _busy


func _say(text: String, is_error: bool) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35) if is_error else Color(0.9, 0.9, 0.6))


func set_busy(busy: bool, text: String = "") -> void:
	_busy = busy
	_form.set_busy(busy)
	_back_btn.disabled = busy
	if text != "":
		_say(text, false)


func show_error(text: String) -> void:
	set_busy(false)
	_say(text, true)


func _on_join(address: String, port: int, password: String) -> void:
	if _busy:
		return
	NetManager.local_name = NetManager.sanitize_name(_pseudo.text)
	_pseudo.text = NetManager.local_name
	NetManager.local_kind = String(_kind_opt.get_item_metadata(_kind_opt.selected))
	join_requested.emit(address, port, password, NetManager.local_name, NetManager.local_kind)
