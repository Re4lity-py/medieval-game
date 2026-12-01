class_name HorsePanel
extends UIPanel
## Menu du cheval (touche K, près de la monture ou en selle) : améliorer vitesse, endurance et saut
## contre de l'or et des objets. Les niveaux sont sauvegardés (voir HorseUpgrades).

var _gold: Label
var _info: Label
var _rows: VBoxContainer
var _stats: Label


func _ready() -> void:
	center_with_size(Vector2(700, 0))
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	root.add_child(UIStyle.label("Votre cheval", 26, UIStyle.GOLD))
	_gold = UIStyle.label("", 17, UIStyle.GOLD)
	root.add_child(_gold)
	_stats = UIStyle.label("", 14, Color(0.85, 0.85, 0.7))
	root.add_child(_stats)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 10)
	root.add_child(_rows)
	_info = UIStyle.label("", 14, Color(0.85, 0.85, 0.7))
	root.add_child(_info)
	var hint := UIStyle.label("Les éclats de relique se trouvent dans les coffres des ruines et des donjons.", 13, Color(0.7, 0.7, 0.6))
	root.add_child(hint)
	var close_btn := UIStyle.button("Fermer", 120)
	close_btn.pressed.connect(close)
	root.add_child(close_btn)
	EventBus.inventory_changed.connect(refresh)


func _on_open() -> void:
	_info.text = ""
	refresh()


func refresh() -> void:
	if not is_open:
		return
	_gold.text = "Votre or : %d" % Inventory.gold
	_stats.text = "Galop : %.1f m/s   |   Saut : x%.2f   |   Endurance : consommation x%.2f" % [
		Horse.GAIT_SPEED[Horse.Gait.GALLOP] * HorseUpgrades.speed_mult(),
		HorseUpgrades.jump_mult(), HorseUpgrades.drain_mult()]
	for c in _rows.get_children():
		c.queue_free()
	for id in HorseUpgrades.ORDER:
		_rows.add_child(_make_row(id))


func _make_row(id: String) -> Control:
	var def: Dictionary = HorseUpgrades.DEFS[id]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(430, 0)
	row.add_child(left)
	var lvl := HorseUpgrades.level(id)
	var mx := HorseUpgrades.max_level(id)
	left.add_child(UIStyle.label("%s   (niveau %d / %d)" % [def["name"], lvl, mx], 17))
	left.add_child(UIStyle.label(String(def["desc"]), 13, Color(0.8, 0.8, 0.7)))
	var btn: Button
	if HorseUpgrades.is_maxed(id):
		left.add_child(UIStyle.label("Niveau maximum atteint.", 14, UIStyle.GOLD))
		btn = UIStyle.button("Maxi", 200)
		btn.disabled = true
	else:
		var c := HorseUpgrades.cost(id)
		var item_name: String = ItemDB.get_item(String(c["item"])).display_name
		var have := Inventory.count(String(c["item"]))
		left.add_child(UIStyle.label("Prochain niveau : %d or + %d× %s (vous en avez %d)" % [
			int(c["gold"]), int(c["count"]), item_name, have], 14, Color(0.85, 0.85, 0.7)))
		btn = UIStyle.button("Améliorer", 200)
		btn.disabled = HorseUpgrades.why_not(id) != ""
		btn.pressed.connect(_on_upgrade.bind(id))
	row.add_child(btn)
	return row


func _on_upgrade(id: String) -> void:
	var err := HorseUpgrades.buy(id)
	if err != "":
		_info.text = err
		return
	AudioManager.play("ui_click")
	_info.text = "%s : niveau %d !" % [HorseUpgrades.DEFS[id]["name"], HorseUpgrades.level(id)]
	refresh()
