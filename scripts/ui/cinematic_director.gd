class_name CinematicDirector
extends CanvasLayer
## Lecteur de cinématiques : bandes noires, fondus, sous-titres, cartons-titres et caméra scénarisée.
## Les scénarios (listes d'étapes) sont décrits dans CinematicDB. Une cinématique se déclenche :
##   - depuis une quête (QuestManager -> EventBus.cinematic_requested), après la fermeture des dialogues / menus ;
##   - directement par play("id") (ex. le prologue d'une nouvelle partie).
## Pendant la lecture : entrées du jeu bloquées, joueur invulnérable, HUD masqué.
## Espace / Entrée / clic : phrase suivante.   Échap : passer toute la cinématique.
## En ligne, les cinématiques sont désactivées (les autres joueurs continueraient d'agir autour de vous).

const TYPE_SPEED := 46.0          # caractères affichés par seconde

## Surcouche d'interface (UIRoot) masquée pendant la lecture.
var ui_root: CanvasLayer = null

var _root: Control
var _fade: ColorRect
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _title_box: VBoxContainer
var _title_label: Label
var _sub_label: Label
var _line_panel: PanelContainer
var _speaker: Label
var _text: RichTextLabel
var _hint: Label

var _queue: Array = []
var _running := false
var _active := false
var _aborted := false
var _skip := false
var _advance := false
var _current_id := ""
var _bar_h := 80.0
var _end_notes: Array = []

var _cam: Camera3D = null
var _shot: Dictionary = {}
var _shot_t := 0.0
var _shake_amp := 0.0
var _shake_left := 0.0
var _lapse: Dictionary = {}
var _lapse_t := 0.0
var _was_invulnerable := false
var _ui_pushed := false
var _fx: Array = []


func _ready() -> void:
	layer = 40
	_build_ui()
	_root.visible = false
	EventBus.cinematic_requested.connect(play)


# ------------------------------------------------------------------ interface

func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade)

	_bar_top = ColorRect.new()
	_bar_top.color = Color(0, 0, 0, 1)
	_bar_top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_bar_top.offset_bottom = 0.0
	_bar_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bar_top)

	_bar_bottom = ColorRect.new()
	_bar_bottom.color = Color(0, 0, 0, 1)
	_bar_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_bar_bottom.offset_top = 0.0
	_bar_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bar_bottom)

	_title_box = VBoxContainer.new()
	UIStyle.center(_title_box)
	_title_box.add_theme_constant_override("separation", 10)
	_title_box.modulate.a = 0.0
	_title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_title_box)
	_title_label = UIStyle.label("", 52, UIStyle.GOLD)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_box.add_child(_title_label)
	_sub_label = UIStyle.label("", 22)
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_box.add_child(_sub_label)

	_line_panel = PanelContainer.new()
	_line_panel.add_theme_stylebox_override("panel", UIStyle.panel_box(0.7))
	_line_panel.anchor_left = 0.5
	_line_panel.anchor_right = 0.5
	_line_panel.anchor_top = 1.0
	_line_panel.anchor_bottom = 1.0
	_line_panel.offset_left = -450.0
	_line_panel.offset_right = 450.0
	_line_panel.offset_bottom = -96.0
	_line_panel.offset_top = -190.0
	_line_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_line_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_panel.visible = false
	_root.add_child(_line_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_line_panel.add_child(v)
	_speaker = UIStyle.label("", 20, UIStyle.GOLD)
	v.add_child(_speaker)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(860.0, 0.0)
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_font_size_override("normal_font_size", 21)
	_text.add_theme_color_override("default_color", UIStyle.PARCHMENT)
	v.add_child(_text)

	_hint = UIStyle.label("Espace : suivant     Échap : passer", 14, Color(0.75, 0.75, 0.7))
	_hint.anchor_left = 1.0
	_hint.anchor_right = 1.0
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = -300.0
	_hint.offset_right = -14.0
	_hint.offset_top = -30.0
	_hint.offset_bottom = -6.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hint)


# ------------------------------------------------------------------ file d'attente

## Demande la lecture d'une cinématique (ignorée si déjà vue, inconnue, ou en ligne).
func play(id: String) -> void:
	if _aborted or not GameState.in_game or not CinematicDB.has(id):
		return
	if NetManager.is_online():
		return
	if bool(GameState.flags.get("cine_seen_" + id, false)) or _queue.has(id) or id == _current_id:
		return
	_queue.append(id)
	if not _running:
		_run_queue()


func _run_queue() -> void:
	_running = true
	while not _queue.is_empty() and not _aborted:
		var id: String = _queue.pop_front()
		await _play_one(id)
	_running = false


## Arrêt immédiat (retour au titre) : rend la caméra et les entrées, puis se libère.
func shutdown() -> void:
	_aborted = true
	_skip = true
	_queue.clear()
	_finish_visuals()
	get_tree().create_timer(0.3).timeout.connect(queue_free)


func _alive() -> bool:
	return not _aborted and is_inside_tree()


# ------------------------------------------------------------------ lecture d'une cinématique

func _play_one(id: String) -> void:
	# Un dialogue ou un menu est ouvert : on attend qu'il se ferme avant de commencer.
	while GameState.is_ui_open() and _alive():
		await get_tree().create_timer(0.25).timeout
	if not _alive() or not GameState.in_game:
		return
	GameState.flags["cine_seen_" + id] = true
	_current_id = id
	_begin(CinematicDB.starts_black(id))
	for step in CinematicDB.steps(id):
		if _skip or not _alive():
			_apply_skipped(step)
			continue
		await _run_step(step)
	await _end()
	_current_id = ""
	EventBus.cinematic_finished.emit(id)


func _begin(black: bool) -> void:
	_skip = false
	_advance = false
	_active = true
	_end_notes.clear()
	_shot = {}
	_lapse = {}
	_shake_left = 0.0
	_root.visible = true
	_fade.color.a = 1.0 if black else 0.0
	_title_box.modulate.a = 0.0
	_line_panel.visible = false
	_hint.visible = true
	_bar_h = maxf(get_viewport().get_visible_rect().size.y * 0.11, 40.0)
	_line_panel.offset_bottom = -(_bar_h + 14.0)
	_line_panel.offset_top = _line_panel.offset_bottom - 90.0
	if ui_root != null and is_instance_valid(ui_root):
		ui_root.visible = false
	var pl := GameState.player as PlayerController
	if pl != null and is_instance_valid(pl) and pl.health != null:
		_was_invulnerable = pl.health.invulnerable
		pl.health.invulnerable = true
	if not _ui_pushed:
		_ui_pushed = true
		GameState.push_ui()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_ensure_cam()
	_slide_bars(true)


func _end() -> void:
	# Fin : le dernier plan se fige, fondu au noir bref, puis retour à la caméra du joueur.
	if _alive() and _fade.color.a < 0.99:
		await _do_fade(1.0, 0.6)
	_finish_visuals()
	if _alive():
		await get_tree().process_frame
		await _do_fade(0.0, 0.5)
		_root.visible = false
	for n in _end_notes:
		EventBus.notify.emit(String(n), 8.0)


## Remet tout en l'état : caméra du joueur, HUD, entrées, invulnérabilité.
func _finish_visuals() -> void:
	_active = false
	if not _lapse.is_empty():
		WorldClock.set_time(float(_lapse["to"]))
		_lapse = {}
	_shot = {}
	for fx in _fx:
		if is_instance_valid(fx):
			fx.queue_free()
	_fx.clear()
	var pl := GameState.player as PlayerController
	if pl != null and is_instance_valid(pl):
		if pl.camera_rig != null and is_instance_valid(pl.camera_rig.camera):
			pl.camera_rig.camera.make_current()
		if pl.health != null:
			pl.health.invulnerable = _was_invulnerable
	if _cam != null and is_instance_valid(_cam):
		_cam.queue_free()
	_cam = null
	_bar_top.offset_bottom = 0.0
	_bar_bottom.offset_top = 0.0
	_line_panel.visible = false
	_title_box.modulate.a = 0.0
	if ui_root != null and is_instance_valid(ui_root):
		ui_root.visible = true
	if _ui_pushed:
		_ui_pushed = false
		GameState.pop_ui()
	if _aborted:
		_root.visible = false


# ------------------------------------------------------------------ étapes

func _run_step(step: Dictionary) -> void:
	match String(step.get("t", "")):
		"fade":
			await _do_fade(float(step["to"]), float(step.get("dur", 1.0)))
		"wait":
			await _wait(float(step.get("dur", 1.0)))
		"line":
			await _say(String(step.get("who", "")), String(step.get("text", "")), float(step.get("hold", 0.0)))
		"title":
			await _show_title(String(step.get("text", "")), String(step.get("sub", "")), float(step.get("dur", 4.0)))
		"cam":
			_start_shot(step)
		"beacon":
			_spawn_beacon(step)
		"shake":
			_shake_amp = float(step.get("amp", 0.1))
			_shake_left = float(step.get("dur", 1.0))
		"time":
			WorldClock.set_time(float(step.get("hour", 9.0)))
		"lapse":
			_lapse = {"from": float(step["from"]), "to": float(step["to"]), "dur": maxf(float(step["dur"]), 0.1)}
			_lapse_t = 0.0
		"weather":
			_set_weather(String(step.get("state", "CLEAR")))
		"sfx":
			AudioManager.play(String(step.get("name", "hit")))
		"notify":
			_end_notes.append(String(step.get("text", "")))


## Étapes sautées (Échap) : on applique quand même celles qui changent l'état du monde.
func _apply_skipped(step: Dictionary) -> void:
	match String(step.get("t", "")):
		"time":
			WorldClock.set_time(float(step.get("hour", 9.0)))
		"lapse":
			_lapse = {"from": float(step["from"]), "to": float(step["to"]), "dur": 1.0}
		"weather":
			_set_weather(String(step.get("state", "CLEAR")))
		"notify":
			_end_notes.append(String(step.get("text", "")))


func _set_weather(state_name: String) -> void:
	var s: int = WeatherManager.State.CLEAR
	match state_name:
		"CLOUDY": s = WeatherManager.State.CLOUDY
		"RAIN": s = WeatherManager.State.RAIN
		"STORM": s = WeatherManager.State.STORM
		"FOG": s = WeatherManager.State.FOG
		"SNOW": s = WeatherManager.State.SNOW
	WeatherManager.set_state(s, _fade.color.a > 0.99)    # changement instantané seulement si l'écran est noir


func _wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds and not _skip and _alive():
		await get_tree().process_frame
		t += get_process_delta_time()


func _do_fade(to: float, seconds: float) -> void:
	var from := _fade.color.a
	if seconds <= 0.0:
		_fade.color.a = to
		return
	var t := 0.0
	while t < seconds and not _skip and _alive():
		await get_tree().process_frame
		t += get_process_delta_time()
		_fade.color.a = lerpf(from, to, clampf(t / seconds, 0.0, 1.0))
	_fade.color.a = to


func _slide_bars(show_bars: bool) -> void:
	var target := _bar_h if show_bars else 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_bar_top, "offset_bottom", target, 0.8)
	tw.tween_property(_bar_bottom, "offset_top", -target, 0.8)


func _show_title(text: String, sub: String, seconds: float) -> void:
	_title_label.text = text
	_sub_label.text = sub
	_sub_label.visible = sub != ""
	var t := 0.0
	while t < seconds and not _skip and _alive():
		await get_tree().process_frame
		t += get_process_delta_time()
		var k := minf(t / 1.0, minf((seconds - t) / 1.0, 1.0))
		_title_box.modulate.a = clampf(k, 0.0, 1.0)
	_title_box.modulate.a = 0.0


## Sous-titre : apparaît lettre à lettre ; Espace complète la phrase, puis passe à la suivante.
func _say(who: String, text: String, hold: float) -> void:
	_speaker.text = who
	_speaker.visible = who != ""
	_text.text = ("[i]%s[/i]" % text) if who == "" else text
	_text.visible_ratio = 0.0
	_line_panel.visible = true
	var total := float(maxi(text.length(), 1))
	var shown := 0.0
	_advance = false
	while shown < total and not _skip and not _advance and _alive():
		await get_tree().process_frame
		shown += get_process_delta_time() * TYPE_SPEED
		_text.visible_ratio = clampf(shown / total, 0.0, 1.0)
	_text.visible_ratio = 1.0
	_advance = false
	var auto_time := hold if hold > 0.0 else clampf(total * 0.045 + 2.2, 3.0, 11.0)
	var t := 0.0
	while t < auto_time and not _advance and not _skip and _alive():
		await get_tree().process_frame
		t += get_process_delta_time()
	_advance = false
	_line_panel.visible = false


# ------------------------------------------------------------------ caméra

func _ensure_cam() -> void:
	if _cam != null and is_instance_valid(_cam):
		return
	var world := GameState.world
	if world == null or not is_instance_valid(world):
		return
	_cam = Camera3D.new()
	_cam.far = 4000.0
	_cam.near = 0.1
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(_cam)
	var pl := GameState.player as PlayerController
	if pl != null and pl.camera_rig != null and is_instance_valid(pl.camera_rig.camera):
		_cam.global_transform = pl.camera_rig.camera.global_transform
		_cam.fov = pl.camera_rig.camera.fov
	_cam.make_current()


func _player_pos() -> Vector3:
	var pl := GameState.player as Node3D
	return pl.global_position if pl != null and is_instance_valid(pl) else Vector3.ZERO


## Position monde d'une ancre ("player", "npc:<id>", "site:<id|jeton>"). `ok` = faux si introuvable.
func _anchor_pos(at: String) -> Vector3:
	if at.begins_with("npc:"):
		var world := GameState.world
		if world != null and is_instance_valid(world):
			var n := world.find_child("Npc_" + at.substr(4), true, false) as Node3D
			if n != null and is_instance_valid(n):
				return n.global_position
	elif at.begins_with("site:"):
		var p := _site_pos(at.substr(5))
		if p.is_finite():
			return p
	return _player_pos()


func _site_pos(token: String) -> Vector3:
	var id := token
	match token:
		"@stones": id = QuestDB.main_stones()
		"@chapel": id = QuestDB.ancient_site(2)
		"@tower": id = QuestDB.ancient_site(1)
		"@temple": id = QuestDB.ancient_site(0)
	var wg := GameState.worldgen
	if wg == null or not wg.site_by_id.has(id):
		return Vector3(INF, INF, INF)
	var s: Dictionary = wg.site_by_id[id]
	var p: Vector2 = s["pos"]
	return Vector3(p.x, float(s["height"]), p.y)


func _start_shot(step: Dictionary) -> void:
	_ensure_cam()
	_shot = step.duplicate()
	_shot_t = 0.0
	# Repère du plan : +Z pointe de l'ancre vers le joueur (le plan se place « de notre côté »)
	var anchor := _anchor_pos(String(step["at"]))
	var to_pl := _player_pos() - anchor
	to_pl.y = 0.0
	var yaw := 0.0
	var pl := GameState.player as PlayerController
	if to_pl.length() > 1.0:
		yaw = atan2(to_pl.x, to_pl.z)
	elif pl != null and pl.camera_rig != null:
		yaw = pl.camera_rig.yaw
	_shot["yaw"] = yaw


func _update_shot(delta: float) -> void:
	if _cam == null or not is_instance_valid(_cam) or _shot.is_empty():
		return
	_shot_t += delta
	var dur := maxf(float(_shot["dur"]), 0.01)
	var k := clampf(_shot_t / dur, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k)
	var basis := Basis(Vector3.UP, float(_shot["yaw"]))
	var anchor := _anchor_pos(String(_shot["at"]))
	var from_off: Vector3 = _shot["from"]
	var to_off: Vector3 = _shot["to"]
	var pos := anchor + basis * from_off.lerp(to_off, e)
	# La caméra ne passe jamais sous le terrain
	pos.y = maxf(pos.y, GameState.height_at(pos.x, pos.z) + 0.6)
	var look_from: Vector3 = _shot["look"]
	var look_to: Vector3 = _shot.get("look_to", look_from)
	var look_off := look_from.lerp(look_to, e)
	var target: Vector3
	if _shot.has("look_site"):
		var sp := _site_pos(String(_shot["look_site"]))
		target = (sp if sp.is_finite() else anchor) + look_off
	else:
		target = anchor + basis * look_off
	if _shake_left > 0.0:
		_shake_left -= delta
		var a := _shake_amp * clampf(_shake_left, 0.0, 1.0)
		pos += Vector3(randf_range(-a, a), randf_range(-a, a), randf_range(-a, a))
	if pos.distance_to(target) < 0.05:
		target += Vector3(0.0, 0.0, -1.0)
	_cam.global_position = pos
	_cam.look_at(target, Vector3.UP)
	var f0 := float(_shot.get("fov", 60.0))
	_cam.fov = lerpf(f0, float(_shot.get("fov_to", f0)), e)


# ------------------------------------------------------------------ décor : colonnes de lumière

func _spawn_beacon(step: Dictionary) -> void:
	var world := GameState.world
	if world == null or not is_instance_valid(world):
		return
	var at := String(step["at"])
	var anchor := _anchor_pos(at)
	var off: Vector3 = step.get("off", Vector3.ZERO)
	var yaw := 0.0
	if at.begins_with("site:") or at.begins_with("npc:"):
		var to_pl := _player_pos() - anchor
		if to_pl.length() > 1.0:
			yaw = atan2(to_pl.x, to_pl.z)
	var pos := anchor + Basis(Vector3.UP, yaw) * off
	pos.y = GameState.height_at(pos.x, pos.z)
	var color: Color = step.get("color", Color(0.5, 0.85, 1.0))
	var height := float(step.get("height", 20.0))
	var life := float(step.get("life", 10.0))

	var root := Node3D.new()
	root.position = pos
	world.add_child(root)
	_fx.append(root)

	var mesh := CylinderMesh.new()
	mesh.top_radius = clampf(height * 0.012, 0.25, 6.0)
	mesh.bottom_radius = mesh.top_radius * 1.6
	mesh.height = height
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color.r, color.g, color.b, 0.0)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position.y = height * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 0.0
	light.omni_range = clampf(height * 0.5, 8.0, 30.0)
	light.position.y = 1.6
	light.shadow_enabled = false
	root.add_child(light)

	var tw := root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mat, "albedo_color:a", 0.38, 2.0)
	tw.tween_property(light, "light_energy", 4.0, 2.0)
	tw.chain().tween_interval(maxf(life - 4.0, 0.5))
	tw.chain().tween_property(mat, "albedo_color:a", 0.0, 2.0)
	tw.tween_property(light, "light_energy", 0.0, 2.0)
	tw.chain().tween_callback(root.queue_free)


# ------------------------------------------------------------------ boucle

func _process(delta: float) -> void:
	if not _active:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_HIDDEN:
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_update_shot(delta)
	if not _lapse.is_empty():
		_lapse_t += delta
		var k := clampf(_lapse_t / float(_lapse["dur"]), 0.0, 1.0)
		WorldClock.set_time(lerpf(float(_lapse["from"]), float(_lapse["to"]), k))


func _input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_ESCAPE:
				_skip = true
			elif key.keycode == KEY_SPACE or key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER:
				_advance = true
		get_viewport().set_input_as_handled()       # aucun raccourci du jeu (menus, sauvegarde...) pendant une cinématique
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_advance = true
		get_viewport().set_input_as_handled()
