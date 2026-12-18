class_name FactionsPanel
extends MenuPage
## V2.1 : onglet Factions. Réputation de -100 à +100 et ce qu'elle change.

var _box: VBoxContainer


func _ready() -> void:
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	add_child(_box)
	Rpg.changed.connect(refresh)


func _on_open() -> void:
	refresh()


func refresh() -> void:
	if not is_open:
		return
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var effects := {
		"villages": "Prix dans les villages. Monte avec leurs quêtes et les bandits vaincus.",
		"crown": "Prix au château. Monte avec les quêtes du château et les Cendrés vaincus.",
		"port": "Prix à Port-Sel. Dépend surtout de vos décisions sur les quais.",
		"smiths": "Ouvre les paliers de l'arbre de technologie. Monte en forgeant.",
	}
	var sites := {"villages": "aldermere", "crown": "castle", "port": "port_sel"}
	for f in Rpg.FACTIONS.keys():
		var v := Rpg.rep(f)
		var col := Color(0.62, 0.82, 0.55) if v >= 15 else (Color(0.88, 0.48, 0.42) if v <= -15 else UIStyle.PARCHMENT)
		_box.add_child(UIStyle.label("%s   %+d   %s" % [Rpg.FACTIONS[f], v, Rpg.rank_name(v)], 19, col))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.min_value = -100
		bar.max_value = 100
		bar.value = v
		bar.custom_minimum_size = Vector2(0, 14)
		_box.add_child(bar)
		var txt: String = effects[f]
		if sites.has(f):
			txt += "  Achats : %+d %%." % int(round((Rpg.price_mult(sites[f]) - 1.0) * 100.0))
		var info := UIStyle.label(txt, 13, Color(0.72, 0.7, 0.62))
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.custom_minimum_size = Vector2(590, 0)
		_box.add_child(info)
