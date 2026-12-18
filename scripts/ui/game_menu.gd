class_name GameMenu
extends UIPanel
## Menu à onglets : Carte (M / Verr. Maj.), Quêtes (J), Inventaire (I / Tab).
## Chaque touche ouvre son onglet ; la même touche (ou Échap) referme le menu ; une autre touche change d'onglet.

enum Tab { MAP, QUESTS, INVENTORY, SKILLS, FACTIONS, JOURNAL }

const TAB_NAMES := ["Carte [M]", "Quêtes [J]", "Inventaire [I]", "Compétences [C]", "Factions", "Journal"]

var current: int = Tab.INVENTORY
var _pages: Array[MenuPage] = []
var _buttons: Array[Button] = []
var _content: Control


func setup(map_page: MenuPage, quest_page: MenuPage, inventory_page: MenuPage) -> void:
	_pages = [map_page, quest_page, inventory_page, SkillsPanel.new(), FactionsPanel.new(), JournalPanel.new()]


func _ready() -> void:
	center_with_size(Vector2(880, 640))
	var root := VBoxContainer.new()
	add_child(root)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	root.add_child(tabs)
	var group := ButtonGroup.new()
	for i in TAB_NAMES.size():
		var b := UIStyle.button(TAB_NAMES[i], 0)
		b.add_theme_font_size_override("font_size", 14)
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE      # espace / entrée ne doivent pas déclencher un onglet
		var idx := i
		b.pressed.connect(func(): _switch_to(idx))
		tabs.add_child(b)
		_buttons.append(b)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(spacer)
	var close_btn := UIStyle.button("Fermer", 80)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(close)
	tabs.add_child(close_btn)

	_content = Control.new()
	_content.custom_minimum_size = Vector2(852, 560)
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_content)
	for p in _pages:
		p.visible = false
		_content.add_child(p)
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Touche d'un onglet : ouvre le menu sur cet onglet, change d'onglet, ou referme si c'est déjà l'onglet courant.
func toggle_tab(tab: int) -> void:
	if is_open and current == tab:
		close()
	elif is_open:
		_switch_to(tab)
	else:
		current = tab
		open()


func _on_open() -> void:
	_show_current()


func _on_close() -> void:
	for p in _pages:
		if p.is_open:
			p.hide_page()


func _switch_to(tab: int) -> void:
	if tab == current and _pages[tab].is_open:
		_buttons[tab].set_pressed_no_signal(true)
		return
	current = tab
	_show_current()


func _show_current() -> void:
	for i in _pages.size():
		if i == current:
			if not _pages[i].is_open:
				_pages[i].show_page()
		elif _pages[i].is_open:
			_pages[i].hide_page()
		_buttons[i].set_pressed_no_signal(i == current)
