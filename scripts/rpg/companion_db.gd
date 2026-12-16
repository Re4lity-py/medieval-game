class_name CompanionDB
extends RefCounted
## Compagnons PNJ (V1.6) : trois personnages à recruter, chacun avec son style de combat, un avantage passif et une
## histoire en trois chapitres qui se débloquent avec la confiance (voir Companions). Textes des dialogues ici.

const IDS := ["maelle", "oswin", "isolde"]
const THRESH := [6, 14, 24]            # confiance requise pour les chapitres 1, 2, 3

const DATA := {
	"maelle": {
		"name": "Maëlle Vance", "site": "brookham", "role": "villager", "color": "Éclaireuse",
		"kind": "Rogue_Hooded", "right": "1H_Crossbow", "left": "", "cape": true, "head": false, "height": 1.7,
		"dmg": 11.0, "range": 14.0, "cooldown": 1.6,
		"perk": "Tire à distance sur vos ennemis. Chaque jour de voyage, elle vous rapporte à manger de ses battues.",
		"daily": ["apple", "cheese", "bread"],
		"intro": "Une éclaireuse de la Couronne, il y a longtemps. Aujourd'hui je chasse pour vivre, et je regarde les routes. Les routes disent toujours la vérité à qui sait lire.",
	},
	"oswin": {
		"name": "Oswin Hale", "site": "stonefield", "role": "guard", "color": "Ancien garde",
		"kind": "Knight", "right": "1H_Sword", "left": "Spike_Shield", "cape": false, "head": true, "height": 1.86,
		"dmg": 15.0, "range": 2.0, "cooldown": 1.3,
		"perk": "Combat au corps à corps et prend les coups à votre place : +2 de défense tant qu'il est avec vous.",
		"defense": 2.0,
		"intro": "Garde au château de Roderick pendant onze ans. J'ai rendu mon épée un soir d'hiver, et pourtant la voilà qui me suit encore partout.",
	},
	"isolde": {
		"name": "Isolde Verne", "site": "ravenhollow", "role": "villager", "color": "Herboriste",
		"kind": "Mage", "right": "2H_Staff", "left": "", "cape": true, "head": false, "height": 1.68,
		"dmg": 7.0, "range": 12.0, "cooldown": 1.4,
		"perk": "Vous soigne de 18 PV toutes les 40 s quand vous êtes blessé, et frappe de loin avec son bâton.",
		"heal": 18.0, "heal_every": 40.0,
		"intro": "Je soigne ce que je peux, avec ce que je trouve. Les plantes ne posent pas de questions. Les gens, si.",
	},
}

# chapitres : {"title", "text", "reward": {gold, item, n}, "need": condition textuelle ("" = aucune)}
const STORY := {
	"maelle": [
		{"title": "La route brûlée",
			"text": "Mon père tenait un relais dans les bois, au nord. Une nuit, des hommes sont venus avec des torches. Je n'ai vu que leurs manteaux noirs, ornés d'un corbeau. Depuis, je regarde chaque route en cherchant ce manteau.",
			"reward": {"gold": 40}},
		{"title": "Ce que disent les marais",
			"text": "J'ai suivi leur piste jusqu'au sud, vers des marais sans nom. Ils s'y cachaient à l'époque, avant de monter vers Ravenhollow. Je n'y suis jamais retournée. Il y a des endroits où la brume vous rend vos souvenirs trop nets.",
			"reward": {"item": "healing_potion", "n": 2}},
		{"title": "Le marais de Morne",
			"need": "marsh",
			"text": "Tu m'as emmenée dans ce marais, finalement. Rien n'y a changé : la même brume, le même silence. Mais pour la première fois j'y ai respiré sans avoir peur. Merci. Prends ceci : c'était l'arc de mon père. Il ne tire plus droit, mais il porte chance.",
			"reward": {"gold": 120, "item": "bow_hunter", "n": 1}},
	],
	"oswin": [
		{"title": "Onze ans de garde",
			"text": "Je montais la garde sur la muraille est. Je connaissais chaque pierre, chaque ronde. Je croyais qu'on gardait quelque chose de bien. J'ai appris ce que le seigneur cachait derrière ses portes closes, et je n'ai plus su qui je protégeais.",
			"reward": {"gold": 40}},
		{"title": "Le soir de l'épée",
			"text": "J'ai posé mon épée sur la table du capitaine et je suis parti sous la neige. Personne ne m'a retenu. Le plus dur, ce n'est pas de désobéir : c'est de sentir sa main chercher la poignée chaque matin.",
			"reward": {"item": "healing_potion", "n": 2}},
		{"title": "Un toit à soi",
			"need": "domain",
			"text": "Une terre à toi, avec un toit et un lit... Je n'ai jamais rien possédé que mon armure. Laisse-moi monter la garde ici, parfois. Ce serait une garde que je choisis. Prends mon écu de capitaine : il a servi onze ans, il servira encore.",
			"reward": {"gold": 120, "item": "mail", "n": 1}},
	],
	"isolde": [
		{"title": "Le frère de la rivière",
			"text": "Mon frère Edric était marchand sur la rivière. Une barque, quelques sacs de sel, un rire trop fort. Un matin d'orage, la barque n'est pas rentrée. On a dit qu'elle avait coulé. Personne n'a cherché plus de trois jours.",
			"reward": {"gold": 40}},
		{"title": "Ce qu'on ne retrouve pas",
			"text": "Je sais soigner les corps. Je ne sais pas soigner une absence sans lieu : pas de tombe, pas de date. Je descends parfois sur la berge, et je regarde l'eau comme si elle allait finir par répondre.",
			"reward": {"item": "healing_potion", "n": 2}},
		{"title": "L'anneau d'argent",
			"need": "ring",
			"text": "Cet anneau... E. V. Edric Verne. Il le portait au doigt, à son dernier voyage. Alors c'est là qu'il repose, sous la rivière. Merci de m'avoir rendu ce que je cherchais depuis des années : un endroit. Je viendrai le voir. Prends cette fiole : c'est la meilleure que j'aie jamais brassée.",
			"reward": {"gold": 150, "item": "healing_potion", "n": 4}},
	],
}

const NEED_HINT := {
	"marsh": "Elle semble hésiter : « Un jour, peut-être... quand tu auras vu le marais de Morne, au sud. »",
	"domain": "Il hésite : « Reviens me parler quand tu auras une terre à toi, un toit, un endroit à défendre. »",
	"ring": "Elle regarde l'eau : « Il y a un secret dans cette rivière. Si tu plonges un jour, cherche une chevalière d'argent gravée E. V. »",
}


static func def(id: String) -> Dictionary:
	return DATA.get(id, {})


static func chapters(id: String) -> Array:
	return STORY.get(id, [])


## La condition particulière du chapitre est-elle remplie ?
static func need_met(need: String) -> bool:
	match need:
		"marsh":
			return RegionManager.discovered("marsh")
		"domain":
			return DomainDB.owned()
		"ring":
			return Inventory.count("captain_ring") > 0
	return true
