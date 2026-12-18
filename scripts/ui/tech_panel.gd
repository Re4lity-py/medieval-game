class_name TechPanel
extends UIPanel
## V2.1 : arbre de technologie du forgeron (ouvert depuis la forge de Gareth).

signal back_requested

var _cols: HBoxContainer
var _detail: RichTextLabel
var _btn: Button
var _selected := ""


func _ready() -> void:
	center_with_size(Vector2(900, 560))
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	root.add_child(UIStyle.label("Arbre de technologie", 24, UIStyle.GOLD))
	_cols = HBoxContainer.new()
	_cols.add_theme_constant_override("separation", 12)
	root.add_child(_cols)
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.custom_minimum_size = Vector2(860, 190)
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_detail)
	var row := HBoxContainer.new()
	root.add_child(row)
	_btn = UIStyle.button("Étudier", 160)
	_btn.pressed.connect(_on_research)
	row.add_child(_btn)
	var back := UIStyle.button("Retour à la forge", 180)
	back.pressed.connect(func(): back_requested.emit())
	row.add_child(back)
	EventBus.inventory_changed.connect(refresh)


func _on_open() -> void:
	refresh()


func refresh() -> void:
	if not is_open:
		return
	for c in _cols.get_children():
		_cols.remove_child(c)
		c.queue_free()
	for b in TechDB.BRANCHES.size():
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(278, 0)
		_cols.add_child(col)
		var head := UIStyle.label(TechDB.BRANCHES[b], 18, UIStyle.GOLD)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(head)
		var first := true
		for id in TechDB.TECHS.keys():
			var t: Dictionary = TechDB.TECHS[id]
			if int(t["branch"]) != b:
				continue
			if not first:
				var link := UIStyle.label("|", 14, Color(0.65, 0.5, 0.2))
				link.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				col.add_child(link)
			first = false
			var btn := UIStyle.button(("✓ " if TechDB.owned(id) else "") + String(t["name"]), 270)
			var why := TechDB.why_not(id)
			if TechDB.owned(id):
				btn.modulate = Color(0.65, 1.0, 0.65)
			elif why != "":
				btn.modulate = Color(0.62, 0.62, 0.62)
			btn.pressed.connect(_select.bind(String(id)))
			col.add_child(btn)
	_show_detail()


func _select(id: String) -> void:
	_selected = id
	_show_detail()


func _show_detail() -> void:
	if _selected == "":
		_detail.text = "[i]Choisis une technologie. Chacune débloque de nouvelles armes à la forge.[/i]"
		_btn.disabled = true
		return
	var t: Dictionary = TechDB.TECHS[_selected]
	var s := "[b]%s[/b]   Coût : %d or" % [t["name"], TechDB.gold_cost(_selected)]
	for item in t["inputs"].keys():
		s += ", %s %d/%d" % [ItemDB.get_item(String(item)).display_name, Inventory.count(String(item)), int(t["inputs"][item])]
	s += "\n\n[b]Débloque :[/b]\n"
	for w in t["unlocks"]:
		var it := ItemDB.get_item(String(w))
		s += "  [color=#e0b94c]%s[/color]  -  dégâts %d" % [it.display_name, int(it.damage)]
		if it.type == ItemData.Type.WEAPON:
			s += ", un coup / %.2f s, portée %.1f m" % [it.cooldown, it.reach]
		s += "\n     [i]%s[/i]\n" % it.description
	var why := TechDB.why_not(_selected)
	if why != "":
		s += "\n[color=%s]%s[/color]" % ["#9fd18b" if TechDB.owned(_selected) else "#e07a6a", why]
	_detail.text = s
	_btn.disabled = why != ""


func _on_research() -> void:
	if TechDB.research(_selected):
		AudioManager.play("hit")
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()
