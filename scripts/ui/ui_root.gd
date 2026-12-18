class_name UIRoot
extends CanvasLayer
## Conteneur de toute l'interface en jeu : HUD, fenêtres, overlays, et raccourcis globaux.

signal quit_to_title_requested
signal host_session_requested(opts: Dictionary)
signal join_session_requested(address: String, port: int, password: String, player_name: String, kind: String)

var hud: Hud
var menu: GameMenu                # menu à onglets : carte / quêtes / inventaire
var inventory: InventoryPanel     # page « Inventaire » du menu
var quests: QuestPanel            # page « Quêtes » du menu
var map: MapPanel                 # page « Carte » du menu
var dialogue: DialoguePanel
var shop: ShopPanel
var forge: ForgePanel
var kitchen: ForgePanel           # cuisine (V1.4)
var tech: TechPanel               # arbre de technologie du forgeron (V2.1)
var horse_panel: HorsePanel
var controls: ControlsPanel
var pause: PauseMenu
var invite_panel: InvitePanel
var join_panel: JoinPanel
var overlays: Overlays


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	hud = Hud.new()
	inventory = InventoryPanel.new()
	quests = QuestPanel.new()
	map = MapPanel.new()
	menu = GameMenu.new()
	menu.setup(map, quests, inventory)
	dialogue = DialoguePanel.new()
	shop = ShopPanel.new()
	forge = ForgePanel.new()
	kitchen = ForgePanel.new()
	kitchen.station = "kitchen"
	tech = TechPanel.new()
	horse_panel = HorsePanel.new()
	controls = ControlsPanel.new()
	pause = PauseMenu.new()
	invite_panel = InvitePanel.new()
	join_panel = JoinPanel.new()
	overlays = Overlays.new()
	for c in [hud, menu, dialogue, shop, forge, kitchen, tech, horse_panel, pause, controls, invite_panel, join_panel, overlays]:
		root.add_child(c)
	root.add_child(NetHud.new())     # liste des joueurs (visible seulement en ligne)
	root.add_child(ChatBox.new())    # chat (T / Entrée)

	forge.tech_requested.connect(func():
		tech.open()
		forge.close())
	tech.back_requested.connect(func():
		forge.open()
		tech.close())
	pause.quit_to_title_requested.connect(func(): quit_to_title_requested.emit())
	# Pause > Inviter / Rejoindre : on ouvre le panneau avant de fermer la pause (le blocage des entrées ne retombe jamais à 0)
	pause.invite_requested.connect(func():
		invite_panel.open()
		pause.close())
	pause.join_requested.connect(func():
		join_panel.open()
		pause.close())
	pause.controls_requested.connect(func():
		controls.open()
		pause.close())
	controls.back_requested.connect(func():
		pause.open()
		controls.close())
	invite_panel.back_requested.connect(func():
		pause.open()
		invite_panel.close())
	join_panel.back_requested.connect(func():
		pause.open()
		join_panel.close())
	invite_panel.host_requested.connect(func(opts: Dictionary): host_session_requested.emit(opts))
	join_panel.join_requested.connect(func(address: String, port: int, password: String, player_name: String, kind: String):
		join_session_requested.emit(address, port, password, player_name, kind))
	EventBus.ui_state_changed.connect(_on_ui_state)


func _on_ui_state(open: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED


func _any_modal_open() -> bool:
	return dialogue.is_open or shop.is_open or forge.is_open or kitchen.is_open or tech.is_open or horse_panel.is_open or controls.is_open or pause.is_open or invite_panel.is_open or join_panel.is_open or menu.is_open


func _unhandled_input(event: InputEvent) -> void:
	if not GameState.in_game:
		return
	var player: PlayerController = GameState.player as PlayerController
	if player != null and player.health.is_dead:
		return
	if event.is_action_pressed("pause"):
		if dialogue.is_open:
			dialogue.close()
		elif shop.is_open:
			shop.close()
		elif forge.is_open:
			forge.close()
		elif kitchen.is_open:
			kitchen.close()
		elif tech.is_open:
			tech.close()
		elif horse_panel.is_open:
			horse_panel.close()
		elif menu.is_open:
			menu.close()
		elif controls.is_open:
			if not controls.is_capturing():
				pause.open()
				controls.close()
		elif invite_panel.is_open:
			invite_panel.close()
		elif join_panel.is_open:
			if not join_panel.is_busy():      # pas de fermeture pendant une tentative de connexion
				join_panel.close()
		elif pause.is_open:
			pause.close()
		else:
			pause.open()
	elif event.is_action_pressed("horse_menu"):
		if horse_panel.is_open:
			horse_panel.close()
		elif not _any_modal_open():
			_open_horse_menu()
	elif event.is_action_pressed("inventory"):
		if menu.is_open or not _any_modal_open():
			menu.toggle_tab(GameMenu.Tab.INVENTORY)
	elif event.is_action_pressed("quest_log"):
		if menu.is_open or not _any_modal_open():
			menu.toggle_tab(GameMenu.Tab.QUESTS)
	elif event.is_action_pressed("skills"):
		if menu.is_open or not _any_modal_open():
			menu.toggle_tab(GameMenu.Tab.SKILLS)
	elif event.is_action_pressed("map"):
		if menu.is_open or not _any_modal_open():
			menu.toggle_tab(GameMenu.Tab.MAP)
	elif event.is_action_pressed("quick_save") and not _any_modal_open():
		SaveManager.save_game("manual")
	elif event.is_action_pressed("quick_load") and not dialogue.is_open:
		SaveManager.load_latest()


## Menu du cheval : disponible en selle, ou à moins de 12 m de la monture.
func _open_horse_menu() -> void:
	var player: PlayerController = GameState.player as PlayerController
	var horse: Node3D = GameState.horse
	if player == null or horse == null or not is_instance_valid(horse):
		EventBus.notify.emit("Vous n'avez pas de cheval ici.", 2.5)
		return
	if player.mounted_horse == null and player.global_position.distance_to(horse.global_position) > 12.0:
		EventBus.notify.emit("Votre cheval est trop loin : sifflez-le avec [H].", 3.0)
		return
	horse_panel.open()
