class_name ForgePanel
extends UIPanel
## Forge de Gareth : fondre le minerai en lingots et forger armes et armures (RecipeDB).
## Ouverte par l'action de dialogue « forge » (EventBus.forge_requested).

signal tech_requested

var _list: ItemList
var _detail: RichTextLabel
var _craft_btn: Button
var _info: Label
var _recipes: Array = []
var _selected := -1
## « forge » (Gareth) ou « kitchen » (cuisine, V1.4) : à définir avant add_child().
var station := "forge"


func _ready() -> void:
	center_with_size(Vector2(720, 440))
	var root := VBoxContainer.new()
	add_child(root)
	root.add_child(UIStyle.label("Forge de Gareth" if station == "forge" else "Cuisine", 24, UIStyle.GOLD))
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 10)
	root.add_child(cols)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(300, 290)
	_list.item_selected.connect(_on_selected)
	_list.item_activated.connect(func(_i): _on_craft())
	cols.add_child(_list)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.custom_minimum_size = Vector2(360, 230)
	right.add_child(_detail)
	_craft_btn = UIStyle.button("Forger" if station == "forge" else "Cuisiner", 140)
	_craft_btn.pressed.connect(_on_craft)
	right.add_child(_craft_btn)
	if station == "forge":
		var tech_btn := UIStyle.button("Arbre de technologie", 200)
		tech_btn.pressed.connect(func(): tech_requested.emit())
		right.add_child(tech_btn)
	_info = UIStyle.label("", 14, Color(0.85, 0.85, 0.7))
	root.add_child(_info)
	var close_btn := UIStyle.button("Fermer", 120)
	close_btn.pressed.connect(close)
	root.add_child(close_btn)

	if station == "forge":
		EventBus.forge_requested.connect(_on_forge_requested)
	else:
		EventBus.cooking_requested.connect(_on_forge_requested)
	EventBus.inventory_changed.connect(refresh)


func _on_forge_requested(_npc: Node) -> void:
	# Le dialogue qui a déclenché la forge se ferme juste après : on ouvre au frame suivant
	if is_open:
		refresh()
	else:
		call_deferred("open")


func _on_open() -> void:
	_info.text = "Les ingrédients sont consommés. Double-clic : %s." % ("forger" if station == "forge" else "cuisiner")
	_selected = -1
	refresh()


func refresh() -> void:
	if not is_open:
		return
	var keep := _selected
	_list.clear()
	_recipes = RecipeDB.for_station(station)
	for r in _recipes:
		var it := ItemDB.get_item(String(r["out"]))
		var n := int(r["out_count"])
		var label := "%s%s" % [it.display_name, " x%d" % n if n > 1 else ""]
		if not RecipeDB.is_unlocked(r):
			label += "  (verrouillé)"
		var i := _list.add_item(label)
		if not RecipeDB.is_unlocked(r):
			_list.set_item_custom_fg_color(i, Color(0.5, 0.5, 0.5))
		elif RecipeDB.can_craft(r):
			_list.set_item_custom_fg_color(i, Color(0.65, 1.0, 0.65))
	if keep >= 0 and keep < _recipes.size():
		_list.select(keep)
		_on_selected(keep)
	else:
		_detail.text = "[i]Choisis ce que tu veux %s.[/i]" % ("forger" if station == "forge" else "cuisiner")
		_craft_btn.disabled = true


func _on_selected(index: int) -> void:
	_selected = index
	var r: Dictionary = _recipes[index]
	var it := ItemDB.get_item(String(r["out"]))
	var t := "[b]%s[/b]\n[i]%s[/i]\n\n%s\n" % [it.display_name, it.type_name(), it.description]
	if it.damage > 0.0:
		t += "Dégâts : %d\n" % int(it.damage)
	if it.defense > 0.0:
		t += "Défense : %d\n" % int(it.defense)
	if it.type == ItemData.Type.CONSUMABLE and it.heal > 0.0:
		t += "Soin : %d PV\n" % int(it.heal)
	if it.buff != "":
		t += "Effet : %s (%d s)\n" % [Buffs.NAMES.get(it.buff, it.buff), int(it.buff_time)]
	t += "\n[b]Nécessite :[/b]\n"
	for id in r["inputs"].keys():
		var need := int(r["inputs"][id])
		var have := Inventory.count(String(id))
		var col := "#9fd18b" if have >= need else "#e07a6a"
		t += "[color=%s]  %s : %d / %d[/color]\n" % [col, ItemDB.get_item(String(id)).display_name, have, need]
	if not RecipeDB.is_unlocked(r):
		t += "\n[color=#e0b94c]%s[/color]" % (String(r.get("locked_hint", "Recette verrouillée.")) if not r.has("tech") else "Technologie requise : %s (bouton « Arbre de technologie »)." % TechDB.TECHS[r["tech"]]["name"])
	_detail.text = t
	_craft_btn.disabled = not RecipeDB.can_craft(r)


func _on_craft() -> void:
	if _selected < 0 or _selected >= _recipes.size():
		return
	var r: Dictionary = _recipes[_selected]
	if RecipeDB.craft(r):
		var it := ItemDB.get_item(String(r["out"]))
		var verb := "Forgé" if station == "forge" else "Cuisiné"
		_info.text = "%s : %s" % [verb, it.display_name]
		EventBus.notify.emit("%s : %s" % [verb, it.display_name], 3.0)
		AudioManager.play("hit")
	else:
		_info.text = "Il manque des ingrédients."
