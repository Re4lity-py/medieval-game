class_name ChoiceDB
extends RefCounted
## V2.1 : dialogues conditionnels. Chaque PNJ peut avoir une « affaire » : une décision unique, avec des réponses
## dont certaines exigent une réputation, une compétence, de l'or ou des objets, et dont les effets sont permanents.
## req : {"rep": [faction, min]} | {"skill": [id, rang]} | {"gold": n} | {"item": [id, n]} (plusieurs clés = toutes requises)
## effets : rep {faction: delta}, gold (delta), take {objet: n}, give {objet: n}

const AFFAIRS := {
	"elder_aldric": {"id": "winter_stores", "ask": "Quelque chose vous préoccupe ?", "title": "Les réserves d'hiver",
		"text": "Le grenier est à moitié vide et l'hiver sera long. Certains vieux ne verront pas le printemps si personne ne fait rien.",
		"options": [
			{"text": "Prenez ces cinq pains.", "req": {"item": ["bread", 5]}, "take": {"bread": 5}, "rep": {"villages": 25},
				"reply": "Tu n'étais pas obligé. Je m'en souviendrai, et eux aussi.", "log": "Vous avez donné vos vivres aux anciens d'Aldermere."},
			{"text": "Voici 150 pièces, achetez du grain.", "req": {"gold": 150}, "gold": -150, "rep": {"villages": 35},
				"reply": "Cent cinquante... Il y aura du pain dans chaque maison cet hiver.", "log": "Vous avez payé le grain de l'hiver pour Aldermere."},
			{"text": "Je vais faire écrire au château de payer.", "req": {"rep": ["crown", 25]}, "rep": {"villages": 30, "crown": -10},
				"reply": "Ils t'écoutent donc, là-haut ? Alors use de ce crédit, il ne sert à rien de le garder.", "log": "Vous avez usé de votre crédit à la Couronne pour nourrir Aldermere."},
			{"text": "Ce n'est pas mon problème.", "rep": {"villages": -15},
				"reply": "Non. Bien sûr que non.", "log": "Vous avez laissé Aldermere affronter seul l'hiver."},
		]},
	"steward_edmund": {"id": "war_tax", "ask": "Ces registres ont l'air de vous peser.", "title": "La taille de guerre",
		"text": "Le seigneur veut doubler la taille pour payer ses soldats. Il me demande un avis avant de signer. Entre nous, j'aimerais entendre le vôtre.",
		"options": [
			{"text": "Levez l'impôt. Et ma part de conseiller ?", "gold": 250, "rep": {"crown": 25, "villages": -30},
				"reply": "Vous ne perdez pas le nord. Voici votre part. Ne la dépensez pas à Aldermere.", "log": "Vous avez soutenu la taille de guerre, contre 250 pièces."},
			{"text": "Les villages ne survivront pas à ça.", "req": {"rep": ["villages", 20]}, "rep": {"villages": 30, "crown": -15},
				"reply": "Venant de quelqu'un qu'ils respectent, cet argument pèse. Je ferai déchirer l'ordonnance.", "log": "Vous avez fait abandonner la taille de guerre au nom des villages."},
			{"text": "[Langue d'or] Taxez plutôt les grands marchands.", "req": {"skill": ["silver_tongue", 1]}, "rep": {"villages": 20, "crown": 20},
				"reply": "... Le trésor est rempli et personne ne brûle le château. Vous auriez dû être intendant.", "log": "Vous avez détourné l'impôt vers les grands marchands : tout le monde y gagne."},
		]},
	"harbor_aldous": {"id": "smugglers", "ask": "Des bateaux accostent la nuit, non ?", "title": "Les barques de nuit",
		"text": "Tu as de bons yeux. Du sel et du vin, sans le sceau du château. Ça fait manger quarante familles. Alors, qu'est-ce que tu comptes faire de ce que tu sais ?",
		"options": [
			{"text": "Rien. Je n'ai rien vu.", "rep": {"port": 30, "crown": -15},
				"reply": "Voilà une vue bien basse. Port-Sel n'oublie pas ses amis.", "log": "Vous avez couvert les contrebandiers de Port-Sel."},
			{"text": "Le château doit le savoir.", "gold": 180, "rep": {"crown": 30, "port": -40},
				"reply": "Alors prends ta prime. Et ne tourne pas le dos à l'eau.", "log": "Vous avez dénoncé les contrebandiers de Port-Sel (prime : 180 pièces)."},
			{"text": "[Marchandage 2] Je veux une part.", "req": {"skill": ["haggle", 2]}, "gold": 400, "rep": {"port": 10, "crown": -25},
				"reply": "Un voyageur qui sait compter. Que Dieu nous garde.", "log": "Vous avez pris une part dans la contrebande de Port-Sel (400 pièces)."},
		]},
	"smith_gareth": {"id": "blade_order", "ask": "Cette commande, là, c'est pour qui ?", "title": "La commande de lames",
		"text": "Deux clients, un seul stock d'acier. La garde du château veut quarante lames. Les villages en veulent quarante aussi, contre les bandits, et paient moitié moins. Tu choisirais qui, toi ?",
		"options": [
			{"text": "La garde. Elle sait s'en servir.", "gold": 120, "rep": {"crown": 25, "villages": -15, "smiths": 10},
				"reply": "C'est le choix qui paie. Tiens, pour le conseil.", "log": "Vous avez fait livrer les lames de Gareth à la garde."},
			{"text": "Les villages. Ce sont eux qu'on égorge.", "rep": {"villages": 30, "crown": -15, "smiths": 10},
				"reply": "Mon père aurait dit pareil. Je rallume les fourneaux.", "log": "Vous avez fait livrer les lames de Gareth aux villages."},
			{"text": "Les deux. Je fournis l'acier.", "req": {"item": ["iron_ingot", 10]}, "take": {"iron_ingot": 10}, "rep": {"villages": 25, "crown": 25, "smiths": 30},
				"reply": "Dix lingots sur mon enclume. La guilde va entendre parler de toi.", "log": "Vous avez fourni l'acier pour armer la garde et les villages."},
		]},
	"merchant_maelis": {"id": "widow_debt", "ask": "Vous avez l'air soucieuse.", "title": "La dette de la veuve",
		"text": "Une veuve de marin me doit trois saisons de poisson. La guilde veut que je saisisse sa barque. Sans barque, elle ne remboursera jamais, et avec, je passe pour une idiote.",
		"options": [
			{"text": "Je paie sa dette (90 pièces).", "req": {"gold": 90}, "gold": -90, "rep": {"port": 35},
				"reply": "Vous ne la connaissez même pas... Ça se saura, sur les quais.", "log": "Vous avez payé la dette d'une veuve de Port-Sel."},
			{"text": "[Respecté à Port-Sel] Effacez-la, pour moi.", "req": {"rep": ["port", 40]}, "rep": {"port": 15},
				"reply": "Pour vous, oui. Il n'y a pas grand monde à qui je dirais ça.", "log": "Une dette a été effacée sur votre seule parole."},
			{"text": "Une dette est une dette.", "rep": {"port": -20, "smiths": 5},
				"reply": "C'est ce que je craignais que vous disiez.", "log": "Vous avez conseillé de saisir la barque de la veuve."},
		]},
}


static func meets(req: Dictionary) -> bool:
	for k in req.keys():
		var v: Variant = req[k]
		match String(k):
			"rep":
				if Rpg.rep(String(v[0])) < int(v[1]): return false
			"skill":
				if Rpg.rank(String(v[0])) < int(v[1]): return false
			"gold":
				if Inventory.gold < int(v): return false
			"item":
				if not Inventory.has(String(v[0]), int(v[1])): return false
	return true


static func req_text(req: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k in req.keys():
		var v: Variant = req[k]
		match String(k):
			"rep": parts.append("%s %d/%d" % [Rpg.FACTIONS[v[0]], Rpg.rep(String(v[0])), int(v[1])])
			"skill": parts.append("%s rang %d" % [Rpg.SKILLS[v[0]]["name"], int(v[1])])
			"gold": parts.append("%d or" % int(v))
			"item": parts.append("%s %d/%d" % [ItemDB.get_item(String(v[0])).display_name, Inventory.count(String(v[0])), int(v[1])])
	return ", ".join(parts)


## Choix d'entrée ajouté au dialogue du PNJ tant que son affaire n'est pas tranchée ({} sinon).
static func entry_for(npc_id: String, speaker: String) -> Dictionary:
	if not AFFAIRS.has(npc_id):
		return {}
	var a: Dictionary = AFFAIRS[npc_id]
	if Rpg.decided(String(a["id"])):
		return {}
	var choices: Array = []
	var opts: Array = a["options"]
	for i in opts.size():
		var o: Dictionary = opts[i]
		var req: Dictionary = o.get("req", {})
		var c := {"text": String(o["text"]), "action": "decide:%s:%d" % [npc_id, i],
			"next": {"speaker": speaker, "text": String(o["reply"]), "choices": [{"text": "..."}]}}
		if not meets(req):
			c["locked"] = req_text(req)
		choices.append(c)
	choices.append({"text": "Laissez-moi y réfléchir."})
	return {"text": String(a["ask"]), "next": {"speaker": speaker, "text": String(a["text"]), "choices": choices}}


static func resolve(npc_id: String, index: int) -> bool:
	var a: Dictionary = AFFAIRS[npc_id]
	var o: Dictionary = a["options"][index]
	if Rpg.decided(String(a["id"])) or not meets(o.get("req", {})):
		return false
	var take: Dictionary = o.get("take", {})
	for id in take.keys():
		Inventory.remove(String(id), int(take[id]))
	var gold := int(o.get("gold", 0))
	if gold != 0:
		Inventory.add_gold(gold)
	Rpg.log_decision(String(a["id"]), String(a["title"]), String(o["log"]))
	var rep: Dictionary = o.get("rep", {})
	for f in rep.keys():
		Rpg.add_rep(String(f), int(rep[f]))
	Rpg.add_xp(75)
	return true
