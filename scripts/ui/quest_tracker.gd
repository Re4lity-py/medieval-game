class_name QuestTracker
extends PanelContainer
## Suivi des quêtes dans le HUD (sous l'horloge, en haut à droite) : jusqu'à 3 quêtes actives avec leur objectif.
## Reste affiché en permanence (y compris menus ouverts). On masque une quête depuis l'onglet Quêtes du menu.

const WIDTH := 280.0

var _box: VBoxContainer
var _last := "\u0001"
var _timer := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDTH, 0)
	UIStyle.place(self, Control.PRESET_TOP_RIGHT, Vector2(-(WIDTH + 20.0), 78.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.03, 0.45)
	sb.border_color = Color(0.65, 0.5, 0.2, 0.9)
	sb.border_width_left = 3
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 7.0
	add_theme_stylebox_override("panel", sb)
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 2)
	add_child(_box)
	visible = false


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.35
	if not GameState.in_game:
		visible = false
		return
	var ids := QuestManager.tracked_ids()
	var sig := ""
	for id in ids:
		sig += "%s|%s\n" % [id, QuestManager.objective_text(id)]
	if sig == _last:
		return
	_last = sig
	_rebuild(ids)


func _rebuild(ids: Array) -> void:
	for c in _box.get_children():
		c.queue_free()
	visible = not ids.is_empty()
	if ids.is_empty():
		return
	_box.add_child(_label("Quêtes", 13, Color(0.7, 0.62, 0.45)))
	for id in ids:
		var q := QuestDB.get_quest(id)
		var is_main := bool(q.get("main", false))
		_box.add_child(_label("%s%s" % ["★ " if is_main else "", q.title], 15, Color(1.0, 0.85, 0.35) if is_main else UIStyle.GOLD))
		_box.add_child(_label("- " + QuestManager.objective_text(id), 13, Color(0.66, 0.85, 0.58)))


func _label(text: String, size: int, color: Color) -> Label:
	var l := UIStyle.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(WIDTH - 20.0, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
