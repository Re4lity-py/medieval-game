class_name HintManager
extends Node
## Astuces de tutoriel contextuelles : chacune ne s'affiche qu'une fois (mémorisé dans user://hints.cfg),
## via EventBus.notify. Les touches citées suivent les réglages de l'utilisateur (InputSetup).
## Désactivables / réinitialisables dans Pause > Options.

const PATH := "user://hints.cfg"
const MIN_GAP := 5.0                   # secondes entre deux astuces

static var enabled := true
static var seen: Dictionary = {}
static var _loaded := false

var _queue: Array = []
var _gap := 0.0
var _check := 0.0
var _session := 0.0


static func load_state() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	enabled = bool(cfg.get_value("hints", "enabled", true))
	for id in cfg.get_value("hints", "seen", []):
		seen[String(id)] = true


static func save_state() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("hints", "enabled", enabled)
	cfg.set_value("hints", "seen", seen.keys())
	cfg.save(PATH)


static func reset_seen() -> void:
	seen.clear()
	save_state()


static func _k(action: String) -> String:
	var t := InputSetup.label_of(action, "kb")
	return t if t != "" else "?"


## Texte d'une astuce (touches actuelles incluses).
static func text_for(id: String) -> String:
	match id:
		"move":
			return "Déplacement : %s %s %s %s  -  Course : %s  -  Saut : %s  -  Aide : F1" % [
				_k("move_forward"), _k("move_left"), _k("move_back"), _k("move_right"), _k("sprint"), _k("jump")]
		"interact":
			return "%s : interagir (parler, ramasser, ouvrir, piocher)." % _k("interact")
		"quest":
			return "%s : journal de quêtes  -  %s : carte  -  le suivi de quête est affiché en haut à droite." % [_k("quest_log"), _k("map")]
		"combat":
			return "Armes : %s épée, %s arc, %s mains nues  -  %s : attaquer  -  %s : se soigner." % [
				_k("weapon_melee"), _k("weapon_ranged"), _k("weapon_none"), _k("attack"), _k("use_potion")]
		"pickaxe":
			return "Approche d'une veine de minerai (ruines, repaires) et appuie sur %s pour piocher. Gareth fond le minerai à la forge." % _k("interact")
		"horse":
			return "%s : siffler ton cheval, puis %s près de lui pour monter." % [_k("call_horse"), _k("interact")]
		"night":
			return "La nuit tombe : les fleurs de lune s'ouvrent près des cercles de pierres, mais les routes sont moins sûres."
	return ""


func _ready() -> void:
	load_state()
	EventBus.quest_started.connect(func(_id): queue_hint("quest"))
	EventBus.player_damaged.connect(func(_a): queue_hint("combat"))
	EventBus.item_added.connect(func(item_id, _n):
		if item_id == "pickaxe":
			queue_hint("pickaxe"))


func queue_hint(id: String) -> void:
	if not enabled or seen.has(id) or _queue.has(id):
		return
	_queue.append(id)


func _process(delta: float) -> void:
	if not GameState.in_game:
		_session = 0.0
		return
	_session += delta
	_gap -= delta
	_check -= delta
	if _check <= 0.0:
		_check = 0.5
		_poll()
	if _gap <= 0.0 and not _queue.is_empty() and not GameState.is_ui_open():
		var id: String = _queue.pop_front()
		seen[id] = true
		save_state()
		var t := text_for(id)
		if t != "":
			EventBus.notify.emit("Astuce - " + t, 8.0)
		_gap = MIN_GAP


func _poll() -> void:
	if _session > 3.0:
		queue_hint("move")
	var p: PlayerController = GameState.player as PlayerController
	if p != null and is_instance_valid(p):
		if p.current_interactable != null and _session > 12.0:
			queue_hint("interact")
	if _session > 150.0:
		queue_hint("horse")
	if WorldClock.is_night() and _session > 60.0:
		queue_hint("night")
