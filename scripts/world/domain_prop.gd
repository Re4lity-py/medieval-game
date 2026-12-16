class_name DomainProp
extends Node3D
## Élément interactif du domaine (V1.5) : panneau de vente, registre (commande des bâtiments), lit, poulailler,
## verger, cuisine, forge. Le registre se comporte comme un PNJ de dialogue (id « domain_ledger »).

var kind := ""
# champs lus par DialoguePanel / NpcMemory (le registre est traité comme un PNJ)
var npc_id := "domain_ledger"
var display_name := "Registre du domaine"
var role := "ledger"
var site_id := ""
var hostile := false


func setup(k: String) -> void:
	kind = k


func _ready() -> void:
	add_to_group("interactable")


func can_interact(_p: Node) -> bool:
	return true


func get_prompt() -> String:
	match kind:
		"sign":
			return "Terre à vendre : %d or (intendant Edmund, au château)" % DomainDB.PRICE
		"ledger":
			return "Registre du domaine (bâtir)"
		"bed":
			return "Dormir jusqu'au matin (gratuit)"
		"henhouse":
			var n := DomainDB.pending("henhouse")
			return "Ramasser %d œuf%s" % [n, "s" if n > 1 else ""] if n > 0 else "Poulailler (pas d'œuf pour l'instant)"
		"orchard":
			var m := DomainDB.pending("orchard")
			return "Cueillir %d pomme%s" % [m, "s" if m > 1 else ""] if m > 0 else "Verger (rien à cueillir pour l'instant)"
		"kitchen":
			return "Cuisiner"
		"forge":
			return "Utiliser la forge"
		"site":
			return "Chantier : prêt demain"
	return ""


func interact(_player: Node) -> void:
	match kind:
		"ledger":
			EventBus.dialogue_requested.emit(self)
		"bed":
			_sleep()
		"henhouse", "orchard":
			var n := DomainDB.collect(kind)
			if n > 0:
				AudioManager.play("pickup")
				EventBus.notify.emit("Récolte du domaine : %d %s." % [n, "œuf(s)" if kind == "henhouse" else "pomme(s)"], 3.0)
		"kitchen":
			EventBus.cooking_requested.emit(self)
		"forge":
			EventBus.forge_requested.emit(self)
		"sign":
			EventBus.notify.emit("Une belle terre plate à l'écart. L'intendant Edmund, au château, tient l'acte de vente.", 5.0)
		"site":
			EventBus.notify.emit("Les ouvriers terminent demain matin.", 3.0)


func _sleep() -> void:
	var p: PlayerController = GameState.player as PlayerController
	if p == null:
		return
	WorldClock.set_time(7.0, WorldClock.day + (1 if WorldClock.hour > 7.0 else 0))
	p.health.heal(p.health.max_health)
	if DomainDB.built("house"):
		Buffs.apply("regen", 120.0)
	EventBus.notify.emit("Vous avez bien dormi chez vous. Il est 7h00.", 4.0)
