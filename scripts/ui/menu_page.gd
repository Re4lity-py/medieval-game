class_name MenuPage
extends VBoxContainer
## Base d'une page du menu à onglets (GameMenu) : carte, quêtes, inventaire.
## Le menu appelle show_page() / hide_page() ; les pages surchargent _on_open() / _on_close().

var is_open := false


func show_page() -> void:
	is_open = true
	visible = true
	_on_open()


func hide_page() -> void:
	is_open = false
	visible = false
	_on_close()


func _on_open() -> void:
	pass


func _on_close() -> void:
	pass
