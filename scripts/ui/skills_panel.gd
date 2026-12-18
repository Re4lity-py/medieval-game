class_name SkillsPanel
extends MenuPage
## V2.1 : onglet Compétences (touche C). Trois branches, les points viennent des niveaux.

var _head: Label
var _bar: ProgressBar
var _cols: HBoxContainer
var _detail: RichTextLabel


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	_head = UIStyle.label("", 19, UIStyle.GOLD)
	add_child(_head)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 12)
	add_child(_bar)
	_cols = HBoxContainer.new()
	_cols.add_theme_constant_override("separation", 10)
	add_child(_cols)
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.custom_minimum_size = Vector2(0, 120)
	add_child(_detail)
	Rpg.changed.connect(refresh)


func _on_open() -> void:
	_detail.text = "[i]Survole une compétence pour la lire, clique pour dépenser un point. Les points se gagnent en montant de niveau : quêtes, combats, forge, décisions.[/i]"
	refresh()


func refresh() -> void:
	if not is_open:
		return
	var l := Rpg.level()
	var lo := Rpg.xp_for_level(l)
	var hi := Rpg.xp_for_level(l + 1)
	_head.text = "Niveau %d   ·   %d / %d XP   ·   Points disponibles : %d" % [l, Rpg.xp(), hi, Rpg.points()]
	_bar.min_value = lo
	_bar.max_value = hi
	_bar.value = Rpg.xp()
	for c in _cols.get_children():
		_cols.remove_child(c)
		c.queue_free()
	for b in Rpg.BRANCHES.size():
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cols.add_child(col)
		var head := UIStyle.label(Rpg.BRANCHES[b], 17, UIStyle.GOLD)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(head)
		var first := true
		for id in Rpg.SKILLS.keys():
			var s: Dictionary = Rpg.SKILLS[id]
			if int(s["branch"]) != b:
				continue
			if not first:
				var link := UIStyle.label("|", 14, Color(0.65, 0.5, 0.2))
				link.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				col.add_child(link)
			first = false
			var btn := UIStyle.button("%s  %d/%d" % [s["name"], Rpg.rank(id), int(s["max"])], 200)
			btn.custom_minimum_size.y = 52
			btn.focus_mode = Control.FOCUS_NONE
			if Rpg.rank(id) >= int(s["max"]):
				btn.modulate = Color(0.65, 1.0, 0.65)
			elif not Rpg.can_learn(id):
				btn.modulate = Color(0.62, 0.62, 0.62)
			btn.mouse_entered.connect(_describe.bind(String(id)))
			btn.pressed.connect(_learn.bind(String(id)))
			col.add_child(btn)


func _describe(id: String) -> void:
	var s: Dictionary = Rpg.SKILLS[id]
	var t := "[b]%s[/b]  (rang %d / %d)\n%s\n" % [s["name"], Rpg.rank(id), int(s["max"]), s["desc"]]
	var req := String(s["req"])
	if req != "" and Rpg.rank(req) == 0:
		t += "\n[color=#e07a6a]Demande d'abord « %s ».[/color]" % Rpg.SKILLS[req]["name"]
	elif Rpg.points() <= 0 and Rpg.rank(id) < int(s["max"]):
		t += "\n[color=#e07a6a]Aucun point disponible.[/color]"
	_detail.text = t


func _learn(id: String) -> void:
	if Rpg.learn(id):
		AudioManager.play("ui_click")
	_describe(id)
