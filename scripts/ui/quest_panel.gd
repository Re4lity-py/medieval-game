class_name QuestPanel
extends MenuPage
## Onglet Quêtes : actives, disponibles (qui les donne, où) et terminées. Détail de la quête choisie,
## étapes, et bouton pour suivre / ne plus suivre la quête dans le HUD (QuestTracker).

var _list: ItemList
var _detail: RichTextLabel
var _track_btn: Button
var _ids: Array = []          # index de la liste -> id de quête ("" pour les en-têtes)
var _selected_id := ""


func _ready() -> void:
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 8)
	add_child(cols)

	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(235, 0)
	_list.item_selected.connect(_on_selected)
	cols.add_child(_list)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.custom_minimum_size = Vector2(350, 0)
	right.add_child(_detail)
	_track_btn = UIStyle.button("Ne plus suivre", 200)
	_track_btn.focus_mode = Control.FOCUS_NONE
	_track_btn.pressed.connect(_on_track_pressed)
	right.add_child(_track_btn)

	EventBus.quest_started.connect(_on_quest_signal)
	EventBus.quest_updated.connect(_on_quest_signal)
	EventBus.quest_completed.connect(_on_quest_signal)


func _on_quest_signal(_id: String) -> void:
	if is_open:
		refresh()


func _on_open() -> void:
	refresh()


func refresh() -> void:
	var keep := _selected_id
	_list.clear()
	_ids.clear()

	# Histoire principale (« Les Veilleurs de l'Aube ») : toutes les étapes déjà débloquées, dans l'ordre du récit
	var main_list: Array = []
	for id in QuestDB.main_ids():
		if QuestManager.status(id) != "locked":
			main_list.append(id)
	# Quêtes secondaires : en cours, disponibles, terminées
	var actives: Array = []
	for id in QuestManager.active.keys():
		if not QuestDB.is_main(String(id)):
			actives.append(id)
	var available: Array = []
	for id in QuestDB.all_ids():
		if not QuestDB.is_main(String(id)) and QuestManager.status(id) == "available":
			available.append(id)
	var finished: Array = []
	for id in QuestManager.completed:
		if not QuestDB.is_main(String(id)):
			finished.append(id)
	_add_section("Histoire principale", main_list)
	_add_section("Secondaires en cours", actives)
	_add_section("Secondaires disponibles", available)
	_add_section("Secondaires terminées", finished)

	# sélection : garder l'ancienne, sinon la première quête sélectionnable
	var target := -1
	for i in _ids.size():
		if _ids[i] != "" and (_ids[i] == keep or target == -1):
			target = i
			if _ids[i] == keep:
				break
	if target >= 0:
		_list.select(target)
		_show_quest(String(_ids[target]))
	else:
		_selected_id = ""
		_detail.text = "[i]Aucune quête pour l'instant. Parle aux habitants : Aldric, à Aldermere, a besoin d'aide.[/i]"
		_track_btn.disabled = true
		_track_btn.text = "Suivre cette quête"


func _add_section(title: String, ids: Array) -> void:
	if ids.is_empty():
		return
	var h := _list.add_item("— %s (%d) —" % [title, ids.size()], null, false)
	_list.set_item_custom_fg_color(h, UIStyle.GOLD)
	_ids.append("")
	for id in ids:
		var q := QuestDB.get_quest(id)
		var label: String = ("★ " if q.get("main", false) else "") + String(q.title)
		if QuestManager.status(id) == "active" and not QuestManager.is_tracked(id):
			label += "  (masquée)"
		var i := _list.add_item(label)
		if QuestManager.status(id) == "done":
			_list.set_item_custom_fg_color(i, Color(0.55, 0.55, 0.5))
		elif q.get("main", false):
			_list.set_item_custom_fg_color(i, Color(1.0, 0.85, 0.35))
		_ids.append(String(id))


func _on_selected(index: int) -> void:
	if index >= 0 and index < _ids.size() and _ids[index] != "":
		_show_quest(String(_ids[index]))


func _show_quest(id: String) -> void:
	_selected_id = id
	var q := QuestDB.get_quest(id)
	var st := QuestManager.status(id)
	var t := "[b][color=#e0b94c]%s%s[/color][/b]\n" % ["★ " if q.get("main", false) else "", q.title]
	if q.has("chapter"):
		t += "[i][color=#b0a890]%s%s[/color][/i]\n" % ["Histoire principale · " if q.get("main", false) else "Quête secondaire · ", q["chapter"]]
	elif q.get("main", false):
		t += "[i][color=#b0a890]Histoire principale[/color][/i]\n"
	t += "\n%s\n\n" % q.get("summary", "")
	match st:
		"active":
			var cur := int(QuestManager.active[id].step)
			var objectives: Array = q.objectives
			for i in objectives.size():
				var txt := String(objectives[i].text)
				if i < cur:
					t += "[color=#7a7a70][s]%s[/s][/color]\n" % txt
				elif i == cur:
					t += "[color=#9fd18b]-> %s[/color]\n" % QuestManager.objective_text(id)
				else:
					t += "[color=#b0a890]   %s[/color]\n" % txt
			_track_btn.disabled = false
			_track_btn.text = "Ne plus suivre" if QuestManager.is_tracked(id) else "Suivre cette quête"
		"available":
			t += _giver_text(id)
			_track_btn.disabled = true
			_track_btn.text = "Pas encore commencée"
		_:
			t += "[color=#9fd18b]Quête terminée.[/color]"
			_track_btn.disabled = true
			_track_btn.text = "Terminée"
	_detail.text = t


## « À proposer par X, à Y » pour une quête disponible (d'après DialogueDB.GIVERS).
func _giver_text(quest_id: String) -> String:
	for npc_id in DialogueDB.GIVERS.keys():
		for g in DialogueDB.GIVERS[npc_id]:
			if g["quest"] == quest_id and g.has("offer"):
				var nm := NpcDB.name_of(String(npc_id))
				var site := QuestDB.site_name(NpcDB.site_of(String(npc_id)))
				if nm != "":
					return "[color=#b0a890]Proposée par [b]%s[/b], à %s.[/color]" % [nm, site]
	return "[color=#b0a890]Parle aux habitants pour la débloquer.[/color]"


func _on_track_pressed() -> void:
	if _selected_id == "" or not QuestManager.active.has(_selected_id):
		return
	QuestManager.toggle_tracked(_selected_id)
	AudioManager.play("ui_click")
	refresh()
