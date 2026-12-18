class_name ItemData
extends Resource
## Définition d'un objet. Les objets du jeu sont déclarés dans ItemDB (code).
## Tu peux aussi créer des .tres de ce type dans data/items/ et les enregistrer dans ItemDB.

enum Type { WEAPON, BOW, ARMOR, CONSUMABLE, AMMO, QUEST, MISC, MATERIAL, TOOL }

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var type: Type = Type.MISC
@export var value: int = 1          # valeur de base en pièces d'or
@export var damage: float = 0.0     # armes / arcs
@export var heal: float = 0.0       # consommables
@export var defense: float = 0.0    # armures
@export var buff: String = ""         # effet temporaire (voir Buffs) : regen / stamina / strength
@export var buff_time: float = 0.0  # durée de l'effet en secondes
@export var cooldown: float = 0.55  # mêlée : secondes entre deux coups
@export var reach: float = 1.5      # mêlée : distance du centre de frappe (m, à pied)
@export var knockback: float = 9.0  # mêlée : force du recul infligé
@export var model: String = ""      # mêlée : modèle procédural tenu en main ("" = épée du personnage)
@export var icon_color: Color = Color(0.7, 0.7, 0.7)


func type_name() -> String:
	match type:
		Type.WEAPON: return "Arme"
		Type.BOW: return "Arc"
		Type.ARMOR: return "Armure"
		Type.CONSUMABLE: return "Consommable"
		Type.AMMO: return "Munition"
		Type.QUEST: return "Objet de quête"
		Type.MATERIAL: return "Matériau"
		Type.TOOL: return "Outil"
	return "Divers"
