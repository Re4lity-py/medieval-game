extends Node
## Déclare toutes les actions d'entrée par code (pas besoin de les créer dans l'éditeur), clavier/souris ET manette.
## Touches PHYSIQUES : sur un clavier AZERTY, "W" physique = Z, "A" = Q, donc ZQSD marche automatiquement.
## Les touches peuvent être changées en jeu (Pause > Contrôles) ; les changements sont sauvegardés dans
## user://bindings.cfg (seuls les écarts par rapport aux valeurs par défaut sont stockés).

const PATH := "user://bindings.cfg"

## Une entrée = ["key", Key] | ["mouse", MouseButton] | ["btn", JoyButton] | ["axis", JoyAxis, signe].
## a : action ; label : texte du menu Contrôles ; kb / pad : entrées par défaut ;
## rebind : visible et modifiable dans le menu Contrôles ; pad_fixed : pas de modification manette (sticks).
const DEFS := [
	{"a": "move_forward", "label": "Avancer", "rebind": true, "pad_fixed": true,
		"kb": [["key", KEY_W], ["key", KEY_UP]], "pad": [["axis", JOY_AXIS_LEFT_Y, -1.0]]},
	{"a": "move_back", "label": "Reculer", "rebind": true, "pad_fixed": true,
		"kb": [["key", KEY_S], ["key", KEY_DOWN]], "pad": [["axis", JOY_AXIS_LEFT_Y, 1.0]]},
	{"a": "move_left", "label": "Aller à gauche", "rebind": true, "pad_fixed": true,
		"kb": [["key", KEY_A], ["key", KEY_LEFT]], "pad": [["axis", JOY_AXIS_LEFT_X, -1.0]]},
	{"a": "move_right", "label": "Aller à droite", "rebind": true, "pad_fixed": true,
		"kb": [["key", KEY_D], ["key", KEY_RIGHT]], "pad": [["axis", JOY_AXIS_LEFT_X, 1.0]]},
	{"a": "look_left", "rebind": false, "kb": [], "pad": [["axis", JOY_AXIS_RIGHT_X, -1.0]]},
	{"a": "look_right", "rebind": false, "kb": [], "pad": [["axis", JOY_AXIS_RIGHT_X, 1.0]]},
	{"a": "look_up", "rebind": false, "kb": [], "pad": [["axis", JOY_AXIS_RIGHT_Y, -1.0]]},
	{"a": "look_down", "rebind": false, "kb": [], "pad": [["axis", JOY_AXIS_RIGHT_Y, 1.0]]},
	{"a": "jump", "label": "Sauter", "rebind": true, "kb": [["key", KEY_SPACE]], "pad": [["btn", JOY_BUTTON_A]]},
	{"a": "sprint", "label": "Courir (sprint)", "rebind": true, "kb": [["key", KEY_SHIFT]], "pad": [["btn", JOY_BUTTON_LEFT_STICK]]},
	{"a": "slow", "label": "Marcher lentement", "rebind": true, "kb": [["key", KEY_CTRL]], "pad": [["btn", JOY_BUTTON_B]]},
	{"a": "interact", "label": "Interagir", "rebind": true, "kb": [["key", KEY_E]], "pad": [["btn", JOY_BUTTON_X]]},
	{"a": "call_horse", "label": "Siffler le cheval", "rebind": true, "kb": [["key", KEY_H]], "pad": [["btn", JOY_BUTTON_DPAD_RIGHT]]},
	{"a": "horse_menu", "label": "Menu du cheval (améliorations)", "rebind": true, "kb": [["key", KEY_K]], "pad": [["btn", JOY_BUTTON_LEFT_SHOULDER]]},
	{"a": "attack", "label": "Attaquer / tirer", "rebind": true, "kb": [["mouse", MOUSE_BUTTON_LEFT]], "pad": [["axis", JOY_AXIS_TRIGGER_RIGHT, 1.0]]},
	{"a": "aim", "label": "Viser (arc)", "rebind": true, "kb": [["mouse", MOUSE_BUTTON_RIGHT]], "pad": [["axis", JOY_AXIS_TRIGGER_LEFT, 1.0]]},
	{"a": "weapon_melee", "label": "Arme : épée", "rebind": true, "kb": [["key", KEY_1]], "pad": [["btn", JOY_BUTTON_DPAD_LEFT]]},
	{"a": "weapon_ranged", "label": "Arme : arc", "rebind": true, "kb": [["key", KEY_2]], "pad": [["btn", JOY_BUTTON_DPAD_UP]]},
	{"a": "weapon_none", "label": "Mains nues", "rebind": true, "kb": [["key", KEY_3]], "pad": [["btn", JOY_BUTTON_DPAD_DOWN]]},
	{"a": "use_potion", "label": "Se soigner (potion / nourriture)", "rebind": true, "kb": [["key", KEY_F]], "pad": [["btn", JOY_BUTTON_Y]]},
	{"a": "inventory", "label": "Menu : inventaire", "rebind": true, "kb": [["key", KEY_I], ["key", KEY_TAB]], "pad": [["btn", JOY_BUTTON_BACK]]},
	{"a": "quest_log", "label": "Menu : quêtes", "rebind": true, "kb": [["key", KEY_J]], "pad": [["btn", JOY_BUTTON_RIGHT_SHOULDER]]},
	{"a": "map", "label": "Menu : carte", "rebind": true, "kb": [["key", KEY_M], ["key", KEY_CAPSLOCK]], "pad": [["btn", JOY_BUTTON_RIGHT_STICK]]},
	{"a": "skills", "label": "Menu : compétences", "rebind": true, "kb": [["key", KEY_C]], "pad": []},
	{"a": "chat", "label": "Chat (en ligne)", "rebind": true, "kb": [["key", KEY_T], ["key", KEY_ENTER], ["key", KEY_KP_ENTER]], "pad": []},
	{"a": "quick_save", "label": "Sauvegarde rapide", "rebind": true, "kb": [["key", KEY_F5]], "pad": []},
	{"a": "quick_load", "label": "Chargement rapide", "rebind": true, "kb": [["key", KEY_F9]], "pad": []},
	{"a": "pause", "rebind": false, "kb": [["key", KEY_ESCAPE]], "pad": [["btn", JOY_BUTTON_START]]},
	{"a": "debug_overlay", "rebind": false, "kb": [["key", KEY_F3]], "pad": []},
	{"a": "help", "rebind": false, "kb": [["key", KEY_F1]], "pad": []},
	{"a": "time_faster", "rebind": false, "kb": [["key", KEY_PAGEUP]], "pad": []},
	{"a": "time_slower", "rebind": false, "kb": [["key", KEY_PAGEDOWN]], "pad": []},
	{"a": "weather_next", "rebind": false, "kb": [["key", KEY_F7]], "pad": []},
	{"a": "zoom_in", "rebind": false, "kb": [["mouse", MOUSE_BUTTON_WHEEL_UP]], "pad": []},
	{"a": "zoom_out", "rebind": false, "kb": [["mouse", MOUSE_BUTTON_WHEEL_DOWN]], "pad": []},
]

const KEY_NAMES := {
	KEY_SPACE: "Espace", KEY_SHIFT: "Maj", KEY_CTRL: "Ctrl", KEY_ALT: "Alt", KEY_TAB: "Tab", KEY_ENTER: "Entrée",
	KEY_KP_ENTER: "Entrée (pavé)", KEY_CAPSLOCK: "Verr. Maj.", KEY_ESCAPE: "Échap", KEY_UP: "Flèche haut",
	KEY_DOWN: "Flèche bas", KEY_LEFT: "Flèche gauche", KEY_RIGHT: "Flèche droite", KEY_BACKSPACE: "Retour arrière",
}
const BTN_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "Retour",
	JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "Croix haut",
	JOY_BUTTON_DPAD_DOWN: "Croix bas", JOY_BUTTON_DPAD_LEFT: "Croix gauche", JOY_BUTTON_DPAD_RIGHT: "Croix droite",
}

var _overrides: Dictionary = {}     # "kb:action" / "pad:action" -> [spec, ...]


func _ready() -> void:
	apply_defaults()
	load_bindings()


# ------------------------------------------------------------------ construction des événements

static func make_event(spec: Array) -> InputEvent:
	match String(spec[0]):
		"key":
			var ev := InputEventKey.new()
			ev.physical_keycode = int(spec[1]) as Key
			return ev
		"mouse":
			var m := InputEventMouseButton.new()
			m.button_index = int(spec[1]) as MouseButton
			return m
		"btn":
			var b := InputEventJoypadButton.new()
			b.button_index = int(spec[1]) as JoyButton
			return b
	var a := InputEventJoypadMotion.new()
	a.axis = int(spec[1]) as JoyAxis
	a.axis_value = float(spec[2])
	return a


## Spécification (sérialisable) d'un événement capturé, ou [] s'il n'est pas utilisable.
static func spec_of(ev: InputEvent) -> Array:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code: int = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		return ["key", code]
	if ev is InputEventMouseButton:
		return ["mouse", int((ev as InputEventMouseButton).button_index)]
	if ev is InputEventJoypadButton:
		return ["btn", int((ev as InputEventJoypadButton).button_index)]
	if ev is InputEventJoypadMotion:
		var j := ev as InputEventJoypadMotion
		return ["axis", int(j.axis), 1.0 if j.axis_value >= 0.0 else -1.0]
	return []


## "kb" (clavier / souris) ou "pad" (manette).
static func device_of(spec: Array) -> String:
	return "kb" if String(spec[0]) in ["key", "mouse"] else "pad"


static func spec_text(spec: Array) -> String:
	match String(spec[0]):
		"key":
			var code := int(spec[1])
			if KEY_NAMES.has(code):
				return KEY_NAMES[code]
			# Libellé selon la disposition réelle du clavier (AZERTY : W physique -> Z). Absent en headless.
			var shown: Key = KEY_NONE
			if DisplayServer.get_name() != "headless":
				shown = DisplayServer.keyboard_get_keycode_from_physical(code as Key)
			return OS.get_keycode_string(shown if shown != KEY_NONE else code as Key)
		"mouse":
			match int(spec[1]):
				MOUSE_BUTTON_LEFT: return "Clic gauche"
				MOUSE_BUTTON_RIGHT: return "Clic droit"
				MOUSE_BUTTON_MIDDLE: return "Clic molette"
			return "Souris %d" % int(spec[1])
		"btn":
			return "Manette " + String(BTN_NAMES.get(int(spec[1]), "Bouton %d" % int(spec[1])))
		"axis":
			match int(spec[1]):
				JOY_AXIS_TRIGGER_LEFT: return "Manette LT"
				JOY_AXIS_TRIGGER_RIGHT: return "Manette RT"
			return "Manette stick %d" % int(spec[1])
	return "?"


# ------------------------------------------------------------------ valeurs par défaut et personnalisation

static func def_of(action: String) -> Dictionary:
	for d in DEFS:
		if d["a"] == action:
			return d
	return {}


func apply_defaults() -> void:
	for d in DEFS:
		var action: String = d["a"]
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.2)
		InputMap.action_erase_events(action)
		for s in d["kb"]:
			InputMap.action_add_event(action, make_event(s))
		for s in d["pad"]:
			InputMap.action_add_event(action, make_event(s))


## Spécifications actuelles d'une action pour un type de périphérique.
func specs_of(action: String, device: String) -> Array:
	var out: Array = []
	for ev in InputMap.action_get_events(action):
		var s := spec_of(ev)
		if not s.is_empty() and device_of(s) == device:
			out.append(s)
	return out


## Texte du bouton principal d'une action ("" s'il n'y en a pas).
func label_of(action: String, device: String = "kb") -> String:
	var specs := specs_of(action, device)
	return spec_text(specs[0]) if not specs.is_empty() else ""


## Associe `spec` à `action` (remplace les entrées du même type de périphérique). Si une autre action
## modifiable utilisait déjà cette entrée, elle la perd : retourne son id (sinon "").
func set_binding(action: String, spec: Array) -> String:
	var device := device_of(spec)
	var displaced := ""
	for d in DEFS:
		var other: String = d["a"]
		if other == action or not bool(d["rebind"]):
			continue
		var current := specs_of(other, device)
		var keep: Array = []
		var lost := false
		for s in current:
			if s[0] == spec[0] and s[1] == spec[1] and (s[0] != "axis" or s[2] == spec[2]):
				lost = true
			else:
				keep.append(s)
		if lost:
			displaced = other
			_store(other, device, keep)
	_store(action, device, [spec])
	save_bindings()
	return displaced


func _store(action: String, device: String, specs: Array) -> void:
	for ev in InputMap.action_get_events(action):
		var s := spec_of(ev)
		if not s.is_empty() and device_of(s) == device:
			InputMap.action_erase_event(action, ev)
	for s in specs:
		InputMap.action_add_event(action, make_event(s))
	_overrides["%s:%s" % [device, action]] = specs.duplicate(true)


func reset_all() -> void:
	_overrides.clear()
	apply_defaults()
	save_bindings()


func save_bindings() -> void:
	var cfg := ConfigFile.new()
	for k in _overrides.keys():
		cfg.set_value("overrides", k, _overrides[k])
	cfg.save(PATH)


func load_bindings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK or not cfg.has_section("overrides"):
		return
	for k in cfg.get_section_keys("overrides"):
		var parts := String(k).split(":")
		if parts.size() != 2 or not InputMap.has_action(parts[1]) or not bool(def_of(parts[1]).get("rebind", false)):
			continue
		var specs: Array = []
		for s in cfg.get_value("overrides", k, []):
			if s is Array and s.size() >= 2:
				specs.append(s)
		_store(parts[1], parts[0], specs)
