class_name ControlsPanel
extends UIPanel
## Menu Pause > Contrôles : changer les touches (clavier/souris et manette). Clique sur une touche puis appuie
## sur la nouvelle ; Échap annule. Sauvegardé par InputSetup (user://bindings.cfg).

signal back_requested

var _rows: Dictionary = {}          # "device:action" -> Button
var _info: Label
var _cap_action := ""
var _cap_device := ""


func _ready() -> void:
	center_with_size(Vector2(660, 0))
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	add_child(root)
	root.add_child(UIStyle.label("Contrôles", 26, UIStyle.GOLD))

	var head := HBoxContainer.new()
	root.add_child(head)
	var h0 := UIStyle.label("Action", 14, Color(0.7, 0.62, 0.45))
	h0.custom_minimum_size = Vector2(250, 0)
	head.add_child(h0)
	for t in ["Clavier / souris", "Manette"]:
		var h := UIStyle.label(t, 14, Color(0.7, 0.62, 0.45))
		h.custom_minimum_size = Vector2(190, 0)
		head.add_child(h)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 3)
	scroll.add_child(list)
	for d in InputSetup.DEFS:
		if not bool(d["rebind"]):
			continue
		var row := HBoxContainer.new()
		var l := UIStyle.label(String(d["label"]), 14)
		l.custom_minimum_size = Vector2(250, 0)
		row.add_child(l)
		for device in ["kb", "pad"]:
			var b := Button.new()
			b.custom_minimum_size = Vector2(185, 28)
			b.focus_mode = Control.FOCUS_NONE
			var fixed: bool = device == "pad" and (bool(d.get("pad_fixed", false)))
			b.disabled = fixed
			var action: String = d["a"]
			var dev: String = device
			b.pressed.connect(func(): _begin_capture(action, dev))
			row.add_child(b)
			_rows["%s:%s" % [device, action]] = b
		list.add_child(row)

	_info = UIStyle.label("", 14, Color(0.85, 0.85, 0.7))
	root.add_child(_info)
	var btns := HBoxContainer.new()
	root.add_child(btns)
	var reset := UIStyle.button("Valeurs par défaut", 200)
	reset.pressed.connect(func():
		_cancel_capture()
		InputSetup.reset_all()
		_info.text = "Touches réinitialisées."
		_refresh())
	btns.add_child(reset)
	var back := UIStyle.button("Retour", 140)
	back.pressed.connect(func():
		_cancel_capture()
		back_requested.emit())
	btns.add_child(back)


func _on_open() -> void:
	_info.text = "Clique sur une touche, puis appuie sur la nouvelle. Échap : annuler."
	_cancel_capture()
	_refresh()


func is_capturing() -> bool:
	return _cap_action != ""


func _refresh() -> void:
	for key in _rows.keys():
		var parts := String(key).split(":")
		var b: Button = _rows[key]
		var specs := InputSetup.specs_of(parts[1], parts[0])
		var txt := ""
		for s in specs:
			txt += (" / " if txt != "" else "") + InputSetup.spec_text(s)
		if parts[0] == "pad" and txt == "" and not b.disabled:
			txt = "—"
		if b.disabled and parts[0] == "pad":
			txt = "Stick gauche"
		b.text = txt if txt != "" else "—"


func _begin_capture(action: String, device: String) -> void:
	_cancel_capture()
	_cap_action = action
	_cap_device = device
	var b: Button = _rows["%s:%s" % [device, action]]
	b.text = "Appuie sur une touche..."
	_info.text = "Nouvelle touche pour « %s » (Échap : annuler)" % String(InputSetup.def_of(action).get("label", action))


func _cancel_capture() -> void:
	if _cap_action != "":
		_cap_action = ""
		_cap_device = ""
		_refresh()


func _input(event: InputEvent) -> void:
	if not is_open or _cap_action == "":
		return
	var spec: Array = []
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.physical_keycode == KEY_ESCAPE or k.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_info.text = "Annulé."
			_cancel_capture()
			return
		spec = InputSetup.spec_of(k)
	elif event is InputEventMouseButton:
		var m := event as InputEventMouseButton
		if not m.pressed or m.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
			return
		spec = InputSetup.spec_of(m)
	elif event is InputEventJoypadButton:
		if not (event as InputEventJoypadButton).pressed:
			return
		spec = InputSetup.spec_of(event)
	elif event is InputEventJoypadMotion:
		var j := event as InputEventJoypadMotion
		# seules les gâchettes sont assignables (les sticks servent au déplacement et à la caméra)
		if not (j.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]) or absf(j.axis_value) < 0.6:
			return
		spec = InputSetup.spec_of(j)
	else:
		return
	if spec.is_empty() or InputSetup.device_of(spec) != _cap_device:
		return                       # ex. bouton de manette pendant la capture d'une touche clavier : on ignore
	get_viewport().set_input_as_handled()
	var action := _cap_action
	_cap_action = ""
	_cap_device = ""
	var displaced := InputSetup.set_binding(action, spec)
	_info.text = "« %s » = %s" % [String(InputSetup.def_of(action).get("label", action)), InputSetup.spec_text(spec)]
	if displaced != "":
		_info.text += "  (retirée de « %s »)" % String(InputSetup.def_of(displaced).get("label", displaced))
	_refresh()
