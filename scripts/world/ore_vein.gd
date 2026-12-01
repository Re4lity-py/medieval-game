class_name OreVein
extends Node3D
## Veine de minerai (fer) ou de charbon : [E] pour piocher (une pioche est nécessaire).
## Chaque veine a MAX_CHARGES coups ; épuisée, elle se reconstitue RESPAWN_DAYS jours plus tard.
## L'état est mémorisé dans GameState.flags["vein_<id>"] = {left, day} (donc sauvegardé).
## Comme les coffres, les veines sont locales à chaque joueur (non synchronisées en ligne).
## Placement : SiteManager._spawn_ore_veins() (ruines, repaires, belvédères, fermes).

const MAX_CHARGES := 4
const RESPAWN_DAYS := 3
const STRIKE_COOLDOWN := 0.75

var vid := ""
var kind := "iron"          # "iron" | "coal"
var _visual: Node3D
var _cooldown := 0.0
var _check := 0.0
var _shown := true


## Veines d'un site : [{vid, kind}, ...]. Ids stables (graine du monde + site).
static func defs_for_site(site: Dictionary) -> Array:
	var sid := String(site["id"])
	var kinds: Array = []
	match String(site["type"]):
		"ruins":
			kinds = ["iron", "iron", "coal"]
		"bandits":
			kinds = ["iron", "coal"]
		"ancient":
			kinds = ["iron", "coal"]
		"dungeon":
			kinds = ["iron", "iron"]
		"lookout":
			kinds = ["iron"]
		"farm":
			kinds = ["coal"]
		"mine":
			# la mine de Hautepierre : 2 veines accessibles, 3 de plus une fois la galerie rouverte
			kinds = ["iron", "iron", "coal"]
			if bool(GameState.flags.get("mine_reopened", false)):
				kinds.append_array(["iron", "iron", "coal"])
	var out: Array = []
	for i in kinds.size():
		out.append({"vid": "%s_%d" % [sid, i], "kind": String(kinds[i])})
	return out


func setup(def: Dictionary) -> void:
	vid = String(def["vid"])
	kind = String(def["kind"])


func _flag() -> String:
	return "vein_" + vid


func _ready() -> void:
	_visual = Node3D.new()
	add_child(_visual)
	_build()
	_refresh(true)


## Coups restants (gère la reconstitution au fil des jours).
func charges() -> int:
	var st: Variant = GameState.flags.get(_flag(), null)
	if st == null or not (st is Dictionary):
		return MAX_CHARGES
	var left := int(st.get("left", MAX_CHARGES))
	if left <= 0 and WorldClock.day >= int(st.get("day", 0)) + RESPAWN_DAYS:
		GameState.flags.erase(_flag())
		return MAX_CHARGES
	return left


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_check -= delta
	if _check <= 0.0:
		_check = 1.0
		_refresh(false)


func _refresh(force: bool) -> void:
	var on := charges() > 0
	if on == _shown and not force:
		return
	_shown = on
	_visual.visible = on
	if on:
		if not is_in_group("interactable"):
			add_to_group("interactable")
	else:
		remove_from_group("interactable")


func can_interact(_player: Node) -> bool:
	return _shown


func get_prompt() -> String:
	var nm := "Veine de minerai de fer" if kind == "iron" else "Veine de charbon"
	if not Inventory.has("pickaxe"):
		return "%s (il faut une pioche)" % nm
	return "Piocher : %s (%d coup%s restant%s)" % [nm, charges(), "s" if charges() > 1 else "", "s" if charges() > 1 else ""]


func interact(_player: Node) -> void:
	if not _shown or _cooldown > 0.0:
		return
	if not Inventory.has("pickaxe"):
		EventBus.notify.emit("Il vous faut une pioche (le forgeron Gareth ou Otto en vendent).", 3.5)
		return
	_cooldown = STRIKE_COOLDOWN
	var left := charges() - 1
	GameState.flags[_flag()] = {"left": left, "day": WorldClock.day}
	var item := "iron_ore" if kind == "iron" else "coal"
	var n := 1
	if randf() < 0.3:
		n = 2
	Inventory.add(item, n)
	AudioManager.play("hit")
	EventBus.notify.emit("%s x%d" % [ItemDB.get_item(item).display_name, n], 1.8)
	_shake()
	if left <= 0:
		EventBus.notify.emit("La veine est épuisée. Elle se reconstituera dans quelques jours.", 3.5)
		_refresh(true)


func _shake() -> void:
	var tw := create_tween()
	tw.tween_property(_visual, "scale", Vector3(1.06, 0.92, 1.06), 0.06)
	tw.tween_property(_visual, "scale", Vector3.ONE, 0.12)


# ------------------------------------------------------------------ apparence

func _build() -> void:
	if kind == "iron":
		var rock := ProcBuildings.mat(Color(0.30, 0.28, 0.29), 0.95)
		var rust := ProcBuildings.mat(Color(0.68, 0.32, 0.12), 0.7)
		ProcBuildings._box(_visual, Vector3(1.3, 1.0, 1.0), Vector3(0, 0.5, 0), rock, Vector3(0.05, 0.4, 0.08))
		ProcBuildings._box(_visual, Vector3(0.8, 0.7, 0.7), Vector3(0.7, 0.3, 0.45), rock, Vector3(0.15, 1.0, 0.1))
		ProcBuildings._box(_visual, Vector3(0.6, 0.5, 0.6), Vector3(-0.6, 0.25, -0.4), rock, Vector3(0.1, 2.0, 0.05))
		for p in [Vector3(0.1, 0.85, 0.5), Vector3(-0.35, 0.6, 0.52), Vector3(0.45, 0.45, 0.58), Vector3(0.75, 0.35, 0.8)]:
			ProcBuildings._box(_visual, Vector3(0.22, 0.18, 0.12), p, rust, Vector3(0.3, 0.5, 0.2))
	else:
		var coal := ProcBuildings.mat(Color(0.08, 0.08, 0.09), 0.55)
		var sheen := ProcBuildings.mat(Color(0.18, 0.2, 0.26), 0.3)
		ProcBuildings._box(_visual, Vector3(1.2, 0.9, 1.0), Vector3(0, 0.45, 0), coal, Vector3(0.05, 0.6, 0.1))
		ProcBuildings._box(_visual, Vector3(0.7, 0.6, 0.65), Vector3(0.65, 0.3, 0.4), coal, Vector3(0.1, 1.4, 0.15))
		ProcBuildings._box(_visual, Vector3(0.55, 0.45, 0.5), Vector3(-0.55, 0.22, -0.35), coal, Vector3(0.0, 2.1, 0.1))
		for p in [Vector3(0.0, 0.8, 0.5), Vector3(0.5, 0.45, 0.6), Vector3(-0.3, 0.5, 0.5)]:
			ProcBuildings._box(_visual, Vector3(0.2, 0.16, 0.1), p, sheen, Vector3(0.2, 0.6, 0.3))
