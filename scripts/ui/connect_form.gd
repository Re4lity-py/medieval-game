class_name ConnectForm
extends VBoxContainer
## Formulaire « rejoindre » partagé (menu « Jouer en ligne » et pause > Rejoindre) : adresse de l'hôte (« ip:port »),
## serveurs récents, mot de passe, bouton Rejoindre. Aucun annuaire : on se connecte directement au PC de l'hôte
## avec l'adresse qu'il vous a donnée.

signal join_requested(address: String, port: int, password: String)
signal notice(text: String, is_error: bool)

var _addr: LineEdit
var _recent: OptionButton
var _pwd: LineEdit
var _btn: Button
var _busy := false


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	var hint := UIStyle.label("Saisissez ce que l'hôte vous a donné : une adresse (ex. 203.0.113.5:24565, port par défaut %d) ou un lien de relais (ex. wss://relais.exemple.org/AB3K9Q)." % NetManager.DEFAULT_PORT, 14, Color(0.75, 0.75, 0.75))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 600
	add_child(hint)

	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	add_child(r1)
	var l1 := UIStyle.label("Adresse de l'hôte :", 16)
	l1.custom_minimum_size.x = 190
	r1.add_child(l1)
	_addr = LineEdit.new()
	_addr.placeholder_text = "ip:port  ou  wss://relais/CODE"
	_addr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_addr.custom_minimum_size.x = 280
	_addr.text_submitted.connect(func(_t: String) -> void: _submit())
	r1.add_child(_addr)

	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 10)
	add_child(r2)
	var l2 := UIStyle.label("Récents :", 16)
	l2.custom_minimum_size.x = 190
	r2.add_child(l2)
	_recent = OptionButton.new()
	_recent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recent.item_selected.connect(func(i: int) -> void:
		if i > 0:
			_addr.text = _recent.get_item_text(i))
	r2.add_child(_recent)

	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 10)
	add_child(r3)
	var l3 := UIStyle.label("Mot de passe (si demandé) :", 16)
	l3.custom_minimum_size.x = 190
	r3.add_child(l3)
	_pwd = LineEdit.new()
	_pwd.secret = true
	_pwd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pwd.text_submitted.connect(func(_t: String) -> void: _submit())
	r3.add_child(_pwd)

	_btn = UIStyle.button("Rejoindre", 240)
	_btn.pressed.connect(_submit)
	add_child(_btn)
	reload_recent()


## Recharge la liste des serveurs récents (à appeler à l'ouverture).
func reload_recent() -> void:
	if _recent == null:
		return
	_recent.clear()
	_recent.add_item("(choisir un serveur récent)")
	for e in NetManager.recent_servers:
		_recent.add_item(String(e))
	if _addr.text == "" and NetManager.recent_servers.size() > 0:
		_addr.text = String(NetManager.recent_servers[0])


func clear_password() -> void:
	_pwd.text = ""


func set_busy(busy: bool) -> void:
	_busy = busy
	_btn.disabled = busy


func _submit() -> void:
	if _busy:
		return
	var link := NetManager.parse_relay_link(_addr.text)
	if link != "":                    # lien de relais : port 0 = « l'adresse est déjà complète »
		join_requested.emit(link, 0, _pwd.text)
		return
	var target := NetManager.parse_address(_addr.text)
	if target.is_empty():
		notice.emit("Adresse invalide : utilisez « ip:port » ou un lien de relais « wss://relais/CODE ».", true)
		_addr.grab_focus()
		return
	join_requested.emit(String(target["address"]), int(target["port"]), _pwd.text)
