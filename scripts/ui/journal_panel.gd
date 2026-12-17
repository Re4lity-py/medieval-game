class_name JournalPanel
extends MenuPage
## V2.1 : onglet Journal des décisions, de la plus récente à la plus ancienne.

var _text: RichTextLabel


func _ready() -> void:
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_text)
	Rpg.changed.connect(refresh)


func _on_open() -> void:
	refresh()


func refresh() -> void:
	if not is_open:
		return
	var entries: Array = Rpg.journal()
	if entries.is_empty():
		_text.text = "[i]Aucune décision pour l'instant. Certains habitants ont une affaire à trancher : Aldric, Edmund, Gareth, Aldous, Maëlis.[/i]"
		return
	var t := ""
	for i in range(entries.size() - 1, -1, -1):
		var e: Dictionary = entries[i]
		t += "[color=#b0a890]Jour %d[/color]   [b][color=#e0b94c]%s[/color][/b]\n%s\n\n" % [int(e["day"]), e["title"], e["detail"]]
	_text.text = t
