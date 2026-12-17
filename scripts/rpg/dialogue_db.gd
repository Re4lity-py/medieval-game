class_name DialogueDB
extends RefCounted
## Dialogues. Chaque noeud : {"speaker": String, "text": String, "choices": [ {"text", "action"?, "next"?} ]}
## Les dialogues sont construits à la demande selon l'état des quêtes, les choix faits, l'heure et la météo.
## Actions de choix (plusieurs possibles, séparées par « | ») :
##   "start_quest:<id>", "turn_in", "shop", "forge", "works_pay", "gamble", "raid_reward", "heal", "rest", "set_flag:<flag>", "give_gold:<n>", "give_item:<id>:<n>",
##   "reveal_poi:<id>" (jetons : @ledger, @chief, @treasures, @shrines, @stones0, @chapel, @tower, @temple), "close".
## Les PNJ qui donnent / reçoivent des quêtes sont décrits dans GIVERS (voir _quest_dialogue).

## PNJ -> liste de quêtes. Champs : quest, offer?, accept, reply, remind?, waiting?, turnin?, done?, action?, done_action?
const GIVERS := {
	"elder_aldric": [
		# --- Histoire principale : « Les Veilleurs de l'Aube » (voir docs/HISTOIRE.md)
		{"quest": "main_1",
			"offer": "Voyageur... Je suis trop vieux pour mentir : j'ai peur. Depuis trois nuits, les pierres dressées chantent plus fort que de coutume, et ce matin, regarde, pas un oiseau. Mon père disait : le jour où les pierres crient, il faut aller les écouter. Mes jambes ne me portent plus jusque là-bas. Les tiennes, si. Irais-tu ?",
			"accept": "J'irai écouter ces pierres.", "reply": "Merci. Le cercle est noté sur ta carte. Écoute-les jusqu'au bout, voyageur, même si elles te disent ce que tu n'as pas envie d'entendre.",
			"action": "reveal_poi:@stones0",
			"remind": "Le cercle de pierres est sur ta carte, voyageur. Écoute-les, c'est tout ce que je te demande."},
		{"quest": "main_5",
			"waiting": "Voyageur ! Tu entends ? Les oiseaux... Dis-moi que c'est toi.", "turnin": "Le Roi Sans Aube est scellé. L'aube est revenue.",
			"done": "(Ses yeux brillent.) Alors Aldermere se souviendra de ton nom. On dit que les Veilleurs étaient sept. Moi, je dirai qu'ils étaient huit, et que le dernier a fini sa veille ce matin."},
		{"quest": "bandits",
			"offer": "Étranger... Des bandits se terrent dans les ruines à l'ouest et détroussent nos marchands. Pourrais-tu nous en débarrasser ? Quatre suffiront à les faire fuir.",
			"accept": "J'accepte, je m'en occupe.", "reply": "Les ruines sont à l'ouest, au-delà des collines. Prends garde : ils sont armés.",
			"remind": "Les ruines sont à l'ouest. Reviens me voir quand les bandits ne seront plus un danger.",
			"waiting": "Alors ? Les bandits des ruines ont-ils été châtiés ?", "turnin": "Les bandits ne menaceront plus personne.",
			"done": "Que les anciens dieux te protègent ! Voici ta récompense. Le village te doit beaucoup."},
		{"quest": "letter",
			"offer": "Tu as fait honneur à Aldermere. Une dernière faveur : porte cette lettre à l'intendant Edmund, au château, de l'autre côté de la rivière.",
			"accept": "Donne-moi la lettre.", "reply": "Suis la route vers l'est : il y a un gué sur la rivière. Merci à toi.",
			"remind": "Edmund t'attend au château, à l'est. Le gué est sur la route."},
	],
	"steward_edmund": [
		# --- Histoire principale
		{"quest": "main_3",
			"offer": "Frère Anselme m'a écrit : Veilleurs, sceau brisé, éclats... Je prenais ces histoires pour des contes d'enfants. Mais la Chronique de Vaelmor, que ma charge m'oblige à garder, dit la même chose, et elle situe le deuxième éclat dans la Tour du Veilleur. Il ne se montre que dans le noir, « quand la veille est seule ». Je ne peux pas quitter le château. Iras-tu à ma place ?",
			"accept": "J'irai à la tour, à la nuit.", "reply": "Je l'ai marquée sur ta carte. Les Cendrés y seront peut-être déjà : on dit qu'ils chantent en travaillant.",
			"action": "reveal_poi:@tower",
			"remind": "La Tour du Veilleur est sur ta carte. L'éclat ne se montre qu'une fois la nuit complète tombée.",
			"waiting": "Alors, cette tour ? Vous avez vu l'éclat ?", "turnin": "J'ai l'Éclat de la Veille.",
			"done": "(Il pose la main sur le parchemin, comme pour s'assurer qu'il est réel.) Merci. Et maintenant, je dois vous dire ce que j'ai tu : la femme qui conduit les Cendrés, Vorgane, tenait les archives de ce château. C'était mon amie. La fièvre grise lui a pris ses trois enfants, et un matin elle est partie sans un mot. Revenez me voir quand vous serez prêt."},
		{"quest": "main_4",
			"offer": "Vorgane est au Temple d'Ormeval, là où le roi a signé son pacte il y a trois siècles. Elle y garde le dernier éclat. Je n'ai pas le courage de vous demander de la tuer. Je vous demande de l'arrêter. Avec les trois éclats, Gareth pourra reforger le Sceau : les Veilleurs l'ont fait dans cette même forge, d'après la Chronique. Il vous faudra deux lingots de fer et deux charbons de plus.",
			"accept": "J'irai au temple.", "reply": "Le temple est sur ta carte, et la Chronique dit où poser les éclats : Gareth sait lire un plan. Que la Dame Grise vous garde.",
			"action": "reveal_poi:@temple|set_flag:seal_lore",
			"remind": "Le temple est sur votre carte. Gareth vous attend, avec sa forge, quand vous aurez les trois éclats."},
		{"quest": "letter",
			"waiting": "Un messager d'Aldermere ? Qu'avez-vous là ?", "turnin": "J'ai une lettre d'Aldric pour vous.",
			"done": "Le sceau est authentique. Merci, voici de quoi payer votre peine. Le forgeron Gareth sert aussi les voyageurs. Revenez me voir : cette lettre parle de choses qui m'inquiètent."},
		{"quest": "raven_insignias",
			"offer": "La lettre d'Aldric parle de brigands qui portent un corbeau noir cousu sur le col. Nos patrouilles disent la même chose. Si vous croisez ces bandits, rapportez-moi trois de leurs insignes : il me faut des preuves avant d'alerter le seigneur.",
			"accept": "Je vous en rapporterai trois.", "reply": "Ceux des ruines en portent presque tous. Soyez prudent.",
			"remind": "Trois insignes de bandits, voyageur. Je vous attends.",
			"waiting": "Alors, ces insignes ?", "turnin": "Voici trois insignes de bandits.",
			"done": "Un corbeau noir brodé de fil rouge... Les Corbeaux. Mon père ne prononçait ce nom qu'à voix basse. Voici votre récompense. Si vous voulez comprendre, je crois que je vais avoir besoin de vous encore."},
		{"quest": "raven_whispers",
			"offer": "J'ai une demande délicate. À Ravenhollow, au nord-ouest, vit Wulf, un chasseur qui connaît les bois mieux que personne. Les Corbeaux ont des complices, j'en suis sûr, et lui a peut-être vu quelque chose. Voulez-vous l'interroger pour moi ?",
			"accept": "J'irai le voir.", "reply": "Suivez la rivière vers l'ouest puis grimpez dans les bois du nord. Dites-lui que vous venez de ma part.",
			"remind": "Wulf vous attend à Ravenhollow, au nord-ouest."},
		{"quest": "raven_ledger",
			"waiting": "Vous avez trouvé quelque chose au repaire ?", "turnin": "Voici le registre du Corbeau.",
			"done": "(Il feuillette, et pâlit.) Des sommes versées chaque mois depuis des années... et en marge ce sceau, ce « R. ». Non. Ce n'est pas possible."},
		{"quest": "raven_confront",
			"offer": "Le sceau du château n'est apposé que par une seule personne : le seigneur Roderick. Je ne peux pas l'accuser sans le regarder dans les yeux. Montrez-lui ce registre, voyageur, et regardez son visage. Il vous croira plus qu'il ne me croirait.",
			"accept": "Je lui parlerai.", "reply": "Il est dans la grande salle. Que les saints vous gardent.",
			"remind": "Le seigneur Roderick est dans la grande salle du château."},
	],
	"healer_mara": [
		{"quest": "herbs",
			"offer": "Je manque d'herbes médicinales. Elles poussent autour du village. Peux-tu m'en rapporter trois bottes ?",
			"accept": "Bien sûr.", "reply": "Cherche près des lisières, tu les reconnaîtras facilement.",
			"remind": "Les herbes poussent autour du village. Je t'attends.",
			"waiting": "Tu as les herbes ?", "turnin": "J'ai les herbes que vous cherchiez.",
			"done": "Merveilleux ! Tiens, cette cotte de mailles appartenait à mon défunt mari. Prends-la."},
		{"quest": "moonflower",
			"offer": "La petite Isabeau est prise d'une fièvre étrange. Rien n'y fait... sauf la fleur de lune, qui ne s'ouvre qu'à la nuit, près des cercles de pierres dressées. Deux fleurs suffiraient. Peux-tu m'en cueillir ?",
			"accept": "Je les trouverai cette nuit.", "reply": "Cherche près des pierres dressées, une fois la nuit tombée. Elles luisent faiblement. Ne tarde pas.",
			"remind": "Les fleurs de lune ne s'ouvrent que la nuit, près des cercles de pierres. Dépêche-toi, Isabeau s'affaiblit.",
			"waiting": "Tu as les fleurs de lune ?", "turnin": "Voici deux fleurs de lune.",
			"done": "(Elle les serre contre elle.) Tu viens de sauver Isabeau. Prends ceci, et toute ma gratitude."},
	],
	"innkeeper_tom": [
		{"quest": "ale_barrel",
			"offer": "Ah, voyageur ! Des brigands ont pillé un chariot de ma brasserie sur la route. Ils ont embarqué mon meilleur tonneau, la « Réserve ». Si tu me le rapportes, tu auras ma reconnaissance... et ma table.",
			"accept": "Je retrouverai ton tonneau.", "reply": "Je parie qu'il est dans leur butin, du côté des ruines de l'est. Fais attention !",
			"remind": "Mon tonneau doit se trouver près des ruines de l'est. Fais attention aux brigands.",
			"waiting": "Alors, ce tonneau ?", "turnin": "Voici ton tonneau de bière.",
			"done": "Par tous les saints ! Tu es un as ! Désormais ta chambre est offerte, et prends de quoi te régaler."},
		{"quest": "trout_feast",
			"offer": "Dis-moi, voyageur, tu sais tenir une canne ? J'ai un banquet à préparer et plus une écaille en cuisine. Trois belles truites de la rivière, et je te les paie bien. Elles mordent surtout à l'aube. J'ai des cannes à vendre, si tu n'en as pas.",
			"accept": "Va pour trois truites.", "reply": "Cherche les pontons le long de la rivière. Lance, patiente, et ferre dès que le flotteur plonge !",
			"remind": "Trois truites, ami. Les pontons de pêche sont le long de la rivière, et il y a des cannes dans mes provisions.",
			"waiting": "Alors, ça a mordu ?", "turnin": "Voici tes trois truites.",
			"done": "Magnifiques ! Le banquet sera mémorable. Voici de quoi te remercier."},
	],
	"merchant_brenna": [
		{"quest": "parcel",
			"offer": "Voyageur, rends-moi service : porte ce colis à Lina, la fermière de Stonefield, au sud-ouest. Elle l'attend depuis des jours, et je n'ai personne de confiance pour y aller.",
			"accept": "Je le lui apporterai.", "reply": "Merci ! Reviens me voir ensuite, que je sache que tout s'est bien passé.",
			"remind": "Le colis est pour Lina, à Stonefield, au sud-ouest.",
			"waiting": "Alors, Lina a bien reçu le colis ?", "turnin": "Oui, elle vous fait dire que le compte est bon.",
			"done": "Parfait ! Voici ta part, voyageur."},
	],
	"merchant_lina": [
		{"quest": "parcel",
			"waiting": "Un colis de Brenna ? Enfin !", "turnin": "Voici le colis de Brenna.",
			"done": "Mille mercis ! Dis à Brenna que le compte est bon."},
		{"quest": "grain",
			"offer": "Les bandits m'ont volé trois sacs de blé sur la route. Sans eux, pas de pain pour l'hiver. Ils les cachent dans leurs repaires et leurs ruines... Pourrais-tu les récupérer ?",
			"accept": "Je vous les rapporterai.", "reply": "Ils portent mon sceau, tu les reconnaîtras. Sois prudent.",
			"remind": "Trois sacs de blé, voyageur. Les bandits les cachent dans leurs repaires.",
			"waiting": "Tu les as retrouvés, mes sacs ?", "turnin": "Voici vos trois sacs de grain.",
			"done": "Tu nous sauves l'hiver ! Prends ça, et reviens quand tu veux."},
	],
	"miner_brann": [
		{"quest": "mine_reopen",
			"offer": "Un éboulement a fermé la grande galerie, et mes étais sont tous brisés. Il me faut six morceaux de minerai pour payer du bois et des bras. Les veines de l'entrée sont à portée de pioche : sers-toi, mais ramène-m'en six.",
			"accept": "Six minerais, d'accord.", "reply": "Les veines sont au pied de la colline, tout autour de l'entrée. Frappe fort ! Si la galerie rouvre, la forge de Gareth n'aura plus jamais faim.",
			"remind": "Six minerais de fer, pioche en main. Les veines sont autour de l'entrée.",
			"waiting": "Alors, ce minerai ?", "turnin": "Voici six minerais de fer.",
			"done": "Parfait ! Les étais seront posés dès demain. Hautepierre rouvre : tu verras la forge de Gareth se remplir, jour après jour. Voici ta part."},
	],
	"miller_perrin": [
		{"quest": "mill_repair",
			"offer": "Voyageur, regarde mes ailes : immobiles. Les engrenages se sont brisés pendant la dernière tempête, et sans moulin il n'y a plus de farine, donc plus de pain dans la vallée. Il me faut trois lingots de fer pour les refaire. Gareth, au château, sait les fondre.",
			"accept": "Je vous rapporte trois lingots.", "reply": "Merci ! Gareth t'en vendra peut-être, sinon fonds-les toi-même avec du minerai et du charbon.",
			"remind": "Trois lingots de fer pour les engrenages. Gareth connaît le métier.",
			"waiting": "Les lingots ? Dis-moi que tu les as !", "turnin": "Voici trois lingots de fer.",
			"done": "(Il court à la meule.) ... Écoute ! Elle tourne ! Les boulangers de la vallée auront du pain frais chaque jour. Voici de quoi te remercier."},
	],
	"veteran_hilaire": [
		{"quest": "relics",
			"offer": "Voilà dix ans que je garde ce champ. Ma compagnie y est tombée, et leurs insignes sont encore dans l'herbe : on ne peut pas enterrer des hommes sans leur nom. Si tu en retrouves cinq, je pourrai enfin leur rendre un peu de paix.",
			"accept": "Je les chercherai.", "reply": "Ils brillent d'un éclat rouillé, au pied des lances brisées et des tertres. Respecte le lieu, voyageur.",
			"remind": "Cinq insignes, dans l'herbe, autour des tertres et des lances brisées.",
			"waiting": "Tu as trouvé leurs noms ?", "turnin": "Voici cinq insignes de soldats.",
			"done": "(Il les serre contre lui.) Gauthier... Perrin... Les voilà, tous. Merci. Cette nuit, pour la première fois, je dormirai. Prends ceci, c'est tout ce que j'ai."},
	],
	"smith_gareth": [
		{"quest": "iron_ore",
			"offer": "Mon stock de fer est à sec. Les vieux murs des ruines sont pleins de veines de minerai, mais les bandits m'empêchent d'y aller. Rapporte-moi quatre morceaux et je ferai de toi mon meilleur client : plus jamais de prix plein pour toi.",
			"accept": "Je m'en occupe.", "reply": "Cherche dans les ruines, des blocs sombres tachés de rouille. Et reviens entier !",
			"remind": "Quatre morceaux de minerai, tous dans les ruines. Je t'attends à la forge.",
			"waiting": "Alors, ce minerai ?", "turnin": "Voici quatre blocs de minerai de fer.",
			"done": "De la belle ouvrage ! Dorénavant, mes prix sont à ta mesure : un cinquième de moins pour toi. Tiens, prends aussi cette pioche : les veines de minerai sont à qui sait les chercher."},
		{"quest": "forge_basics",
			"offer": "Tu as de bons bras. Si tu veux, je t'apprends le métier. Avec ta pioche, extrais quatre minerais de fer dans les veines (ruines, repaires, endroits isolés) et deux charbons dans les veines noires. Ensuite, à ma forge, tu fondras deux lingots : deux minerais et un charbon par lingot.",
			"accept": "Apprenez-moi.", "reply": "Pioche sur les veines avec [E]. Quand tu auras tout, viens me voir et choisis « Utiliser la forge ».",
			"remind": "Minerai, charbon, puis la forge : deux lingots. Je t'attends.",
			"waiting": "Montre-moi ces lingots.", "turnin": "Voici deux lingots de fer.",
			"done": "Propre, régulier... Tu as la main. Tiens, une épée de fer, et je t'apprends la trempe : l'épée d'acier est à ta portée désormais."},
		{"quest": "forge_masterwork",
			"offer": "J'ai une dernière ambition : forger une lame dont on parlera encore dans cent ans. Il me faut cinq lingots de ta façon. Si tu me les rapportes, la lame est à toi, et je te forgerai aussi des armures de plates.",
			"accept": "Cinq lingots, c'est promis.", "reply": "Dix minerais et cinq charbons, à la forge. Ne ménage pas ta peine.",
			"remind": "Cinq lingots de fer, à fondre à la forge. Je t'attends.",
			"waiting": "Alors, ces cinq lingots ?", "turnin": "Voici cinq lingots de fer.",
			"done": "(Il les soupèse en silence.) ... Regarde bien. (Il frappe, il trempe. La lame chante.) Elle est à toi. Et mes plates aussi, désormais."},
	],
	"hunter_wulf": [
		{"quest": "raven_whispers",
			"waiting": "Un étranger à Ravenhollow ? Les cerfs se font rares, et les visiteurs aussi. Que voulez-vous ?",
			"turnin": "Edmund m'envoie : il enquête sur les Corbeaux.",
			"done": "Les Corbeaux, hein... Je les ai vus. Des cavaliers aux couleurs du château, une nuit, au repaire des Loups Gris, dans les bois. Ils ne chassaient pas, voyageur. Je vous ai marqué l'endroit sur votre carte : si ces gens tiennent des comptes, c'est là-bas qu'ils les gardent.",
			"done_action": "reveal_poi:@ledger"},
		{"quest": "raven_ledger",
			"offer": "Le repaire est gardé : trois gaillards au moins. Si vous voulez ce registre, il faudra d'abord les éliminer, puis fouiller le camp. Je ne vous cache pas que c'est risqué. Vous êtes prêt ?",
			"accept": "Je suis prêt.", "reply": "Gardez la tête froide et visez bien. Revenez vivant.",
			"remind": "Le repaire est sur votre carte. Éliminez les gardes, puis fouillez le camp."},
		{"quest": "treasure_map",
			"offer": "Un vieux contrebandier cachait son butin le long de la rivière. J'ai noté ses cachettes sur mes cartes. Je suis trop vieux pour y aller : si vous les trouvez, ce qui y reste est à vous. Moi, je veux juste savoir si j'avais raison.",
			"accept": "Montrez-moi vos cartes.", "reply": "Voilà. Je les ai marquées pour vous.", "action": "reveal_poi:@treasures",
			"remind": "Les cachettes sont sur votre carte. Allez-y, je ne bouge pas d'ici.",
			"waiting": "Alors ? Elles existaient, mes cachettes ?", "turnin": "J'ai trouvé toutes les cachettes.",
			"done": "Ha ! Je le savais ! Tenez, cette bourse, vous l'avez bien gagnée."},
	],
	"monk_anselme": [
		# --- Histoire principale
		{"quest": "main_1",
			"waiting": "Un voyageur... Tu as dans les yeux ce que j'ai vu chez les rares qui se sont arrêtés devant les pierres. Qui t'envoie ?", "turnin": "Les pierres m'ont parlé. Elles m'ont envoyé vers vous.",
			"done": "(Il pose très lentement son bâton.) Alors elles se souviennent encore. Assieds-toi, voyageur : ce que je vais te dire, des moines me l'ont confié de bouche à oreille pendant trois cents ans. Il est temps que quelqu'un d'autre le porte avec moi."},
		{"quest": "main_2",
			"offer": "Le Sceau de l'Aube est brisé en trois éclats, chacun caché en un lieu. Les Cendrés, qui sont des gens d'ici que le deuil a rendus fous, ont atteint le premier : la Chapelle des Lames oubliées. L'Éclat du Serment, voilà ce qu'il faut leur arracher. Je n'ai plus les jambes, mais toi...",
			"accept": "Je pars pour la chapelle.", "reply": "Je l'ai marquée sur ta carte. Prends garde : ils chantent, et ce chant donne du courage aux lâches.",
			"action": "reveal_poi:@chapel",
			"remind": "La chapelle est sur ta carte. L'éclat repose dans la nef, devant l'autel.",
			"waiting": "L'éclat... Tu l'as ? Montre-le moi.", "turnin": "Voici l'Éclat du Serment.",
			"done": "(Il le tient dans ses mains tremblantes. L'éclat luit, puis s'apaise.) Il te reconnaît. Garde-le : moi, je suis trop faible pour être son gardien. Edmund, l'intendant du château, détient la Chronique de Vaelmor. Va le voir : il saura où chercher le deuxième éclat."},
		{"quest": "main_4",
			"waiting": "Tu portes quelque chose de lourd. Pose-le devant moi.", "turnin": "Voici le Sceau de l'Aube, reforgé.",
			"done": "(Il pleure sans bruit.) Les sept lames, la veille, l'aube... réunies. Je pensais mourir sans le revoir. Mais écoute, mon fils : le Sceau seul ne suffit pas, et je sens que le jour approche où il faudra s'en servir..."},
		{"quest": "main_5",
			"offer": "Il s'est éveillé. Vaelmor, à l'ouest. Les Cendrés ont achevé le rituel sans Vorgane. Écoute-moi bien : on ne peut pas détruire le roi, sa vie est liée à la terre. Les Veilleurs savaient seulement le vaincre, puis presser le Sceau sur sa poitrine. Veux-tu veiller à leur place ?",
			"accept": "Je veillerai.", "reply": "Alors va. Vaelmor est sur ta carte. Ce n'est pas un rôle de héros, voyageur : c'est un rôle de veilleur. Tiens bon jusqu'à l'aube.",
			"action": "reveal_poi:ruins_1",
			"remind": "Vaelmor est à l'ouest, sur ta carte. Garde le Sceau sur toi, et tiens bon jusqu'à l'aube."},
		{"quest": "pilgrimage",
			"offer": "Mon fils, les sanctuaires de ce pays dépérissent d'oubli. Personne ne s'y recueille plus. Si tu prenais la route des pèlerins et priais devant eux, la bénédiction te serait donnée... et ils s'en souviendraient.",
			"accept": "Je ferai ce pèlerinage.", "reply": "Je les ai notés sur ta carte. Prie devant chacun d'eux, puis reviens me voir.", "action": "reveal_poi:@shrines",
			"remind": "Tous les sanctuaires, mon fils. Ils sont sur ta carte.",
			"waiting": "Tu as accompli le pèlerinage ?", "turnin": "J'ai prié devant tous les sanctuaires.",
			"done": "Alors la lumière est avec toi. Reçois la bénédiction des anciens : tu en porteras la force. Va en paix."},
	],
}


## Dialogue d'un PNJ + mémoire (V1.5) : phrase d'accroche selon ce qu'il se rappelle, et choix « Offrir un présent ».
static func get_dialogue(npc: Node) -> Dictionary:
	var d := _get_dialogue_base(npc)
	if npc.hostile or d.is_empty() or not d.has("choices"):
		return d
	var line := NpcMemory.memory_line(npc)
	if line != "":
		d["text"] = "[i]%s[/i]\n%s" % [line, d["text"]]
	var choices: Array = d["choices"]
	if choices.size() <= 4 and not String(npc.npc_id).begins_with("trav_") and npc.npc_id != "domain_ledger":
		choices.insert(maxi(0, choices.size() - 1), _c("Offrir un présent.", "gift"))
	var affair := ChoiceDB.entry_for(String(npc.npc_id), String(npc.display_name))
	if not affair.is_empty():
		choices.insert(maxi(0, choices.size() - 1), affair)
	return d


static func _get_dialogue_base(npc: Node) -> Dictionary:
	var npc_id: String = npc.npc_id
	var nm: String = npc.display_name
	if npc_id.begins_with("trav_"):
		return _traveler(nm, npc)
	if npc_id.begins_with("comp_"):
		return _companion(npc, nm)
	var landmark := LandmarkDialogue.dialogue(npc, nm)
	if not landmark.is_empty():
		return landmark
	match npc_id:
		"festival_vendor":
			return _festival_vendor(nm)
		"domain_ledger":
			return _domain_ledger(nm)
		"harbor_aldous":
			return _harbor(nm)
		"merchant_maelis":
			return _quest_dialogue(npc, nm, "Poisson du matin, sel de la côte ! Rien ne vaut ce que la mer apporte.", _shop_choices())
		"elder_aldric":
			return _quest_dialogue(npc, nm, _elder_greeting(), [_c("Rien, bonne journée.")])
		"steward_edmund":
			var steward_extra: Array = []
			if not DomainDB.owned() and GameState.worldgen != null and GameState.worldgen.domain_pos != Vector2.INF:
				steward_extra.append(_c("Acheter une terre (%d or)." % DomainDB.PRICE, "dom_buy"))
			steward_extra.append(_c("Bonne journée."))
			return _quest_dialogue(npc, nm, _steward_greeting(), steward_extra)
		"healer_mara":
			return _quest_dialogue(npc, nm, "Je peux soigner tes blessures pour 10 pièces d'or.", [_c("Soignez-moi (10 or).", "heal"), _c("Non merci.")])
		"innkeeper_tom":
			var free := bool(GameState.flags.get("tom_friend", false))
			return _quest_dialogue(npc, nm, "Pour toi, la chambre est offerte, ami !" if free else "Bienvenue à l'auberge ! Un lit pour la nuit ne coûte que 5 pièces d'or.", [
				_c("Dormir jusqu'au matin (gratuit)." if free else "Dormir jusqu'au matin (5 or).", "rest"),
				_c("Voir les provisions.", "shop"), _c("Cuisiner à l'âtre.", "cook"), _c("Non merci.")])
		"merchant_lina":
			return _quest_dialogue(npc, nm, _lina_greeting(), _lina_choices())
		"smith_gareth":
			return _quest_dialogue(npc, nm, _shop_greeting(npc_id), _smith_choices())
		"merchant_brenna", "hunter_wulf":
			return _quest_dialogue(npc, nm, _shop_greeting(npc_id), _shop_choices())
		"monk_anselme":
			return _quest_dialogue(npc, nm, _anselme_greeting(), [_c("Que la paix soit avec vous.")])
		"lord_roderick":
			return _roderick(nm)
		"raven_chief":
			return _n(nm, "Tu as cru pouvoir m'atteindre ? Mon frère t'a envoyé... Il ne gagnera pas.", [_c("...")])
	match npc.role:
		"merchant":
			return _merchant(nm)
		"innkeeper":
			return _innkeeper(nm)
		"guard":
			return _guard(nm, npc.faction)
		"noble":
			return _n(nm, "Le château vous accueille, voyageur. Soyez bref, les affaires du royaume m'attendent.", [_c("Je prends congé.")])
		"bandit":
			return _n(nm, "Dégage ou tu finiras comme les autres !", [_c("...")])
	return _villager(nm)


static func run_action(action: String, npc: Node) -> void:
	for one in action.split("|"):
		_run_one(one, npc)


static func _resolve_poi_token(token: String) -> Array:
	match token:
		"@ledger": return [QuestDB.ledger_camp()]
		"@chief": return [QuestDB.chief_camp()]
		"@treasures": return QuestDB.pois_of("poi_treasure_")
		"@shrines": return QuestDB.pois_of("poi_shrine_")
		"@stones0": return [QuestDB.main_stones()]
		"@chapel": return [QuestDB.ancient_site(2)]
		"@tower": return [QuestDB.ancient_site(1)]
		"@temple": return [QuestDB.ancient_site(0)]
	return [token]


static func _run_one(action: String, npc: Node) -> void:
	var parts := action.split(":")
	if parts[0] == "dom_build":
		if DomainDB.start_build(parts[1]):
			EventBus.notify.emit("%s commandé : les ouvriers terminent demain." % DomainDB.BUILDINGS[parts[1]]["name"], 5.0)
		else:
			EventBus.notify.emit(DomainDB.why_not(parts[1]), 4.0)
		return
	match parts[0]:
		"decide":
			ChoiceDB.resolve(parts[1], int(parts[2]))
		"comp_recruit":
			if Companions.recruit(parts[1]):
				EventBus.notify.emit("%s vous accompagne désormais." % CompanionDB.def(parts[1])["name"], 5.0)
			else:
				EventBus.notify.emit("Votre groupe est complet (2 compagnons au plus). Renvoyez-en un d'abord.", 5.0)
		"comp_dismiss":
			Companions.dismiss(parts[1])
			EventBus.notify.emit("%s retourne au village." % CompanionDB.def(parts[1])["name"], 4.0)
		"comp_chapter":
			Companions.complete_chapter(parts[1])
		"start_quest":
			QuestManager.start(parts[1])
		"turn_in":
			QuestManager.talk(npc.npc_id)
		"set_flag":
			GameState.set_flag(parts[1])
		"give_gold":
			Inventory.add_gold(int(parts[1]))
		"give_item":
			Inventory.add(parts[1], int(parts[2]) if parts.size() > 2 else 1)
		"reveal_poi":
			var names: PackedStringArray = []
			for id in _resolve_poi_token(parts[1]):
				GameState.flags["poi_reveal_" + String(id)] = true
				var site: Dictionary = GameState.worldgen.site_by_id.get(String(id), {})
				names.append(String(site.get("name", "?")))
			if not names.is_empty():
				EventBus.notify.emit("Noté sur votre carte (touche M) : %s." % ", ".join(names), 5.0)
		"shop":
			EventBus.shop_requested.emit(npc)
		"forge":
			EventBus.forge_requested.emit(npc)
		"cook":
			EventBus.cooking_requested.emit(npc)
		"gift":
			NpcMemory.give_gift(npc)
		"sell_finds":
			var total := 0
			for fid in ["pearl", "old_coin", "ancient_idol"]:
				var cnt := Inventory.count(fid)
				if cnt > 0:
					var itd := ItemDB.get_item(fid)
					total += int(round(float(itd.value) * 1.3)) * cnt
					Inventory.remove(fid, cnt)
			if total > 0:
				Inventory.add_gold(total)
				EventBus.notify.emit("Aldous vous rachète vos trouvailles de la rivière : +%d or." % total, 4.0)
			else:
				EventBus.notify.emit("Vous n'avez ni perle, ni pièce ancienne, ni idole à vendre.", 3.5)
		"contest":
			SeasonalEvents.run_contest()
		"dom_buy":
			if DomainDB.buy():
				EventBus.notify.emit("L'acte est signé : une terre est à vous, au bord de la route d'Aldermere. Cherchez le panneau.", 7.0)
			else:
				EventBus.notify.emit("Il vous faut %d or pour acheter la terre." % DomainDB.PRICE, 4.0)
		"works_pay", "gamble", "raid_reward":
			LandmarkDialogue.run(parts[0])
		"heal":
			var player: PlayerController = GameState.player as PlayerController
			if player == null:
				return
			if Inventory.spend_gold(10):
				player.health.heal(player.health.max_health)
				EventBus.notify.emit("Mara vous soigne (-10 or).", 3.0)
			else:
				EventBus.notify.emit("Il vous faut 10 pièces d'or.", 3.0)
		"rest":
			var player2: PlayerController = GameState.player as PlayerController
			if player2 == null:
				return
			var cost := 0 if bool(GameState.flags.get("tom_friend", false)) else 5
			if cost == 0 or Inventory.spend_gold(cost):
				WorldClock.set_time(7.0, WorldClock.day + (1 if WorldClock.hour > 7.0 else 0))
				player2.health.heal(player2.health.max_health)
				EventBus.notify.emit("Vous avez bien dormi. Il est 7h00.%s" % (" (-5 or)" if cost > 0 else ""), 4.0)
			else:
				EventBus.notify.emit("Il vous faut 5 pièces d'or.", 3.0)


# ---------------------------------------------------------------- helpers

static func _n(speaker: String, text: String, choices: Array) -> Dictionary:
	return {"speaker": speaker, "text": text, "choices": choices}


static func _c(text: String, action: String = "", next: Dictionary = {}) -> Dictionary:
	var c := {"text": text}
	if action != "":
		c["action"] = action
	if not next.is_empty():
		c["next"] = next
	return c


# ---------------------------------------------------------------- PNJ de quête

## Dialogue générique d'un PNJ de GIVERS : remise de quête attendue > offre > rappel > salutation.
static func _quest_dialogue(npc: Node, nm: String, greeting: String, extra: Array) -> Dictionary:
	var givers: Array = GIVERS.get(npc.npc_id, [])
	var wait_q := QuestManager.waiting_for_talk(npc.npc_id)
	for g in givers:
		if g["quest"] == wait_q and g.has("turnin"):
			var act := "turn_in"
			if g.has("done_action"):
				act += "|" + String(g["done_action"])
			var choices: Array = [_c(g["turnin"], act, _n(nm, g["done"], [_c("Merci.")])), _c("Pas encore.")]
			choices.append_array(extra)
			return _n(nm, g["waiting"], choices)
	for g in givers:
		if g.has("offer") and QuestManager.is_available(g["quest"]):
			var act2 := "start_quest:" + String(g["quest"])
			if g.has("action"):
				act2 += "|" + String(g["action"])
			var choices2: Array = [_c(g["accept"], act2, _n(nm, g["reply"], [_c("À bientôt.")])), _c("Pas maintenant.")]
			choices2.append_array(extra)
			return _n(nm, g["offer"], choices2)
	for g in givers:
		if g.has("remind") and QuestManager.status(g["quest"]) == "active":
			var choices3: Array = [_c("J'y retourne.")]
			choices3.append_array(extra)
			return _n(nm, g["remind"], choices3)
	return _n(nm, greeting, extra)


static func _flag(name: String) -> bool:
	return bool(GameState.flags.get(name, false))


static func _elder_greeting() -> String:
	if _flag("main_5_done"):
		return "Écoute-les, voyageur : les oiseaux chantent depuis l'aube. Tu peux rester à Aldermere autant que tu voudras, ta chaise est à la table."
	if _flag("pale_king_risen"):
		return "Le ciel est noir à l'ouest, depuis des jours. Si c'est ce que je crains, il n'y a que toi pour y aller."
	if _flag("main_1_done"):
		return "Frère Anselme m'a fait porter un mot : les pierres t'ont parlé. Je ne te demanderai pas ce qu'elles ont dit. Que la Dame Grise te garde."
	if _flag("raven_done"):
		if _flag("raven_secret"):
			return "Les routes sont sûres, et le château se tait. Je devine qu'on a gardé le silence pour de bonnes raisons. Que les anciens dieux te protègent, voyageur."
		return "Le seigneur a tout avoué devant le village. Ça a fait du bruit... et puis une certaine paix. Tu as eu raison de ne pas te taire, voyageur."
	if _flag("raven_known"):
		return "Les Corbeaux... Edmund m'a écrit. Prends garde, voyageur : un oiseau noir a de longues serres."
	return "La paix revient grâce à toi. Que puis-je faire d'autre pour toi, voyageur ?"


static func _steward_greeting() -> String:
	if _flag("main_5_done"):
		return "Le soleil se lève à Vaelmor, paraît-il. J'ai ajouté une page à la Chronique : elle s'appelle « Le huitième Veilleur »."
	if _flag("main_3_done") and not _flag("main_4_done"):
		return "Vorgane... Si vous la croisez, rappelez-lui qu'elle me doit une partie d'échecs."
	if _flag("raven_done"):
		if _flag("raven_secret"):
			return "Le château est calme. Le seigneur ne parle plus de cette affaire, et moi non plus. Parfois le silence est un service rendu."
		return "Le seigneur a tout avoué sur la place. Les gens l'ont mal pris, puis mieux. Merci d'avoir eu ce courage."
	if _flag("raven_ledger_found"):
		return "Le seigneur Roderick... J'espère qu'il vous a parlé sans détour."
	return "Je gère les affaires du château. Les gardes surveillent les routes de près."


static func _anselme_greeting() -> String:
	if _flag("main_5_done"):
		return "Les pierres se sont tues, voyageur. C'est le plus beau silence que j'aie jamais entendu."
	if _flag("pale_king_risen"):
		return "Prends ton temps pour te préparer, mon fils. Mais pas trop : le ciel, là-bas, ne va pas s'éclaircir tout seul."
	if _flag("main_1_done") and not _flag("main_2_done"):
		return "Les éclats du Sceau, mon fils. Ne les laisse pas aux Cendrés."
	if _flag("pilgrim"):
		return "Les sanctuaires se souviennent de toi, mon fils. Chaque fois que tu les croiseras, tu seras chez toi."
	return "La paix de la route soit avec toi, voyageur. Stonefield est modeste, mais la prière n'y a jamais manqué."


static func _shop_greeting(npc_id: String) -> String:
	match npc_id:
		"hunter_wulf":
			return "Je chasse, je vends ce que j'ai. Pas de questions superflues."
		"smith_gareth":
			if QuestManager.status("main_4") == "active" and QuestManager.current_objective("main_4").get("type", "") == "craft":
				return "Ces éclats, dans ta bourse... je les entends d'ici. Ils veulent être un seul morceau. Sers-toi de la forge : deux lingots de fer, deux charbons, et je m'occupe du reste."
			return "Bienvenue à la forge. Ce que je fabrique, ça dure."
	return "Bienvenue ! Regardez mes marchandises, voyageur."


static func _domain_ledger(nm: String) -> Dictionary:
	var choices: Array = []
	var lines: PackedStringArray = []
	for id in DomainDB.ORDER:
		var b: Dictionary = DomainDB.BUILDINGS[id]
		match DomainDB.status(id):
			"built":
				lines.append("%s : terminé." % b["name"])
			"building":
				lines.append("%s : prêt demain." % b["name"])
			_:
				choices.append(_c("Bâtir : %s (%s)." % [b["name"], DomainDB.cost_text(id)], "dom_build:" + id))
	choices.append(_c("Fermer le registre."))
	var txt := "Votre domaine. Chaque bâtiment est prêt le lendemain de sa commande."
	if not lines.is_empty():
		txt += "\n" + "  ".join(lines)
	return _n(nm, txt, choices)


static func _companion(npc: Node, nm: String) -> Dictionary:
	var id: String = String(npc.npc_id).substr(5)
	var d := CompanionDB.def(id)
	var perk := _n(nm, String(d["perk"]), [_c("Compris.")])
	if not Companions.in_party(id):
		var about := _n(nm, String(d["intro"]), [_c("Voulez-vous voyager avec moi ?", "comp_recruit:" + id), _c("Bonne route.")])
		return _n(nm, "%s. %s" % [d["color"], "Vous cherchez quelqu'un ?" if Companions.trust(id) < 6 else "Content de vous revoir."], [
			_c("Parlez-moi de vous.", "", about),
			_c("Voulez-vous voyager avec moi ?", "comp_recruit:" + id),
			_c("Que savez-vous faire ?", "", perk),
			_c("Au revoir."),
		])
	var choices: Array = []
	var n := Companions.next_chapter(id)
	if n > 0:
		var ch: Dictionary = CompanionDB.chapters(id)[n - 1]
		var story := _n(nm, String(ch["text"]), [_c("Merci de me l'avoir confié.", "comp_chapter:" + id)])
		choices.append(_c("Racontez-moi votre histoire (%d/3) : %s." % [n, ch["title"]], "", story))
	choices.append(_c("Que savez-vous faire ?", "", perk))
	choices.append(_c("Retournez au village.", "comp_dismiss:" + id))
	choices.append(_c("En route."))
	var hint := Companions.locked_hint(id)
	var greet := "Je vous suis. %s" % ("" if hint == "" else hint)
	return _n(nm, greet.strip_edges(), choices)


static func _harbor(nm: String) -> Dictionary:
	var wm: WreckManager = GameState.world.wrecks if GameState.world != null and GameState.world.get("wrecks") != null else null
	var total := wm.site_count() if wm != null else 0
	var seen_n := wm.seen_count() if wm != null else 0
	var sea := _n(nm, "La mer est là, devant toi, et elle ne rend rien sans qu'on aille le lui prendre. On parle de %d épaves, de la rivière jusqu'au large. Tu en as vu %d. Plonge, et reste sous l'eau moins longtemps qu'elle ne le voudrait." % [total, seen_n], [_c("Je m'en souviendrai.")])
	var fishing := _n(nm, "Les pontons sont à tous. Maquereau, bar... et au large, paraît-il, un thon grand comme un chien. Il faut une canne, de la patience, et le matin ne fait pas de mal.", [_c("Merci.")])
	return _n(nm, "Port-Sel, seule porte du royaume sur la mer. La rivière descend jusqu'ici, et avec elle tout ce que les eaux ont perdu en chemin.", [
		_c("Que cache la mer ?", "", sea),
		_c("Parlons pêche.", "", fishing),
		_c("Vendre des trouvailles sous-marines (+30 %).", "sell_finds"),
		_c("Bon vent."),
	])


static func _festival_vendor(nm: String) -> Dictionary:
	var id := SeasonalEvents.active()
	if id == "":
		return _n(nm, "La fête est finie, voyageur. À l'année prochaine !", [_c("À l'année prochaine.")])
	var f := SeasonalEvents.info(id)
	var done := SeasonalEvents.contest_done(id)
	return _n(nm, "%s ! %s" % [f["name"], f["desc"]], [
		_c("Voir le marché de la fête.", "shop"),
		_c("%s%s." % [f["contest"], " (déjà fait)" if done else ""], "contest"),
		_c("Bonne fête !"),
	])


static func _lina_greeting() -> String:
	var tip := {
		SeasonManager.Season.SPRING: "C'est le temps des semis ! Blé, carottes, choux, citrouilles : j'ai les graines.",
		SeasonManager.Season.SUMMER: "L'été, ça pousse tout seul... enfin presque. Les citrouilles adorent ça.",
		SeasonManager.Season.AUTUMN: "Les récoltes, voilà le moment ! Et les choux supportent encore un semis.",
		SeasonManager.Season.WINTER: "Les champs dorment. Il n'y a que les choux qui osent encore pousser.",
	}
	return "%s Les parcelles du village sont à tout le monde : [E] pour semer et récolter." % String(tip.get(SeasonManager.season, ""))


static func _lina_choices() -> Array:
	if WorldClock.hour < 8.0 or WorldClock.hour >= 20.0:
		return [_c("Au revoir.")]
	return [_c("Voir les marchandises.", "shop"), _c("Cuisiner à la ferme.", "cook"), _c("Au revoir.")]


static func _smith_choices() -> Array:
	if WorldClock.hour < 8.0 or WorldClock.hour >= 20.0:
		return [_c("Au revoir.")]
	return [_c("Voir les marchandises.", "shop"), _c("Utiliser la forge.", "forge"), _c("Au revoir.")]


static func _shop_choices() -> Array:
	if WorldClock.hour < 8.0 or WorldClock.hour >= 20.0:
		return [_c("Au revoir.")]
	return [_c("Voir les marchandises.", "shop"), _c("Au revoir.")]


## Le seigneur Roderick : confession (choix secret / vérité), puis offre de la dernière quête, puis épilogue.
static func _roderick(nm: String) -> Dictionary:
	if QuestManager.waiting_for_talk("lord_roderick") == "raven_confront":
		return _n(nm, "Un messager d'Edmund ? ... Ce registre. (Il pâlit.) Où l'avez-vous trouvé ? ... Je vois. Alors vous savez. Il y a dix ans, mon frère Aubert a pris la tête d'une compagnie de mercenaires. Il n'a jamais accepté que le château me revienne. Il s'est fait appeler le Corbeau, et il a menacé de brûler nos villages. Alors j'ai payé. Chaque mois. J'ai honte, voyageur.", [
			_c("Je ne dirai rien au village.", "set_flag:raven_secret|turn_in",
				_n(nm, "Merci. Que Dieu vous le rende. Mais mon frère doit tomber, et je n'ai plus d'autre bras que le vôtre. Revenez me voir.", [_c("Je reviendrai.")])),
			_c("Les gens ont le droit de savoir.", "set_flag:raven_truth|turn_in",
				_n(nm, "Vous avez raison... Je le dirai moi-même, devant tous, quand ce sera fini. Mais d'abord, arrêtez-le. Revenez me voir.", [_c("Je reviendrai.")])),
			_c("Je dois y réfléchir."),
		])
	if QuestManager.waiting_for_talk("lord_roderick") == "raven_end":
		var secret := _flag("raven_secret")
		var text := "(Il tourne le masque entre ses doigts, longuement.) C'est fait, donc. Mon frère... Vous avez gardé le secret, comme promis, et je vous en serai éternellement redevable. Prenez cette chevalière : les portes du château vous seront toujours ouvertes."
		if not secret:
			text = "(Il tourne le masque entre ses doigts, longuement.) C'est fait, donc. Mon frère... Je dirai tout à Aldermere dès demain, comme je l'ai promis. Que les gens me jugent. Prenez l'épée de la garde : vous l'avez plus que méritée."
		return _n(nm, text, [
			_c("Voici le masque du Corbeau.", "turn_in", _n(nm, "Que mon frère repose en paix, enfin. Et que vous soyez béni, voyageur.", [_c("Prenez soin du pays.")])),
			_c("Pas encore."),
		])
	if QuestManager.is_available("raven_end"):
		var camp := QuestDB.site_name(QuestDB.chief_camp())
		return _n(nm, "Mon frère se terre à %s, avec ses hommes. Il ne se rendra jamais. Rapportez-moi son masque... ou ce qu'il en reste. Je ne vous demande pas de me pardonner : seulement de finir ce que j'ai laissé pourrir." % camp, [
			_c("Je m'en charge.", "start_quest:raven_end|reveal_poi:@chief", _n(nm, "Que les saints vous accompagnent. Le repaire est noté sur votre carte.", [_c("À bientôt.")])),
			_c("Laissez-moi un peu de temps."),
		])
	if QuestManager.status("raven_end") == "active":
		return _n(nm, "Mon frère se terre à %s. Rapportez-moi son masque quand ce sera fait." % QuestDB.site_name(QuestDB.chief_camp()), [_c("J'y retourne.")])
	if _flag("raven_done"):
		if _flag("raven_secret"):
			return _n(nm, "Le château est calme. Les villages sont en sûreté, et mon secret avec. Je ne l'oublierai pas.", [_c("Prenez soin du pays.")])
		return _n(nm, "J'ai tout dit à Aldermere. Beaucoup m'en veulent, certains me tendent la main. C'est déjà plus que je ne mérite.", [_c("Prenez soin du pays.")])
	return _n(nm, "Le château vous accueille, voyageur. Soyez bref, les affaires du royaume m'attendent.", [_c("Je prends congé.")])


# ---------------------------------------------------------------- rôles génériques

## Rumeurs qui évoluent avec l'histoire (progression de l'intrigue principale, quêtes annexes).
static func _rumors() -> Array:
	var r: Array = []
	if _flag("raven_known"):
		r.append("On murmure que des bandits portent un corbeau noir cousu sur le col. Le Corbeau... un nom qui glace le sang.")
	if _flag("raven_ledger_found") and not _flag("raven_done"):
		r.append("J'ai vu l'intendant Edmund pâle comme un linge. Il se passe quelque chose au château, ça ne fait aucun doute.")
	if _flag("raven_done"):
		if _flag("raven_secret"):
			r.append("Les routes sont sûres depuis que le Corbeau est tombé. On ne sait pas trop comment... mieux vaut ne pas trop demander.")
		else:
			r.append("Le seigneur a avoué devant tout le monde qu'il payait le Corbeau pour nous protéger. Beaucoup lui en veulent, d'autres le plaignent. Mais au moins, on sait.")
	if _flag("main_1_done") and not _flag("main_5_done"):
		r.append("Les pierres dressées d'Ormeval ont chanté toute une nuit. Mon grand-père disait que c'est le chant des Veilleurs, et qu'il ne s'élève que quand l'aube est en danger.")
	if _flag("main_2_done") and not _flag("main_5_done"):
		r.append("Des gens en capuchons gris chantent dans les ruines de la région. Les Cendrés, qu'on les appelle. Ils ont tous perdu quelqu'un.")
	if _flag("pale_king_risen") and not _flag("main_5_done"):
		r.append("Le ciel brûle à l'ouest depuis hier. On dit que le roi de Vaelmor s'est réveillé, et que ce n'est pas qu'une légende.")
	if _flag("main_5_done"):
		r.append("Les oiseaux sont revenus à Aldermere. Il paraît qu'un voyageur a veillé toute une nuit à Vaelmor pour qu'ils reviennent.")
	if _flag("pilgrim"):
		r.append("On dit qu'un voyageur a prié devant les trois sanctuaires et en a reçu la bénédiction. On l'envie un peu.")
	if _flag("isabeau_saved"):
		r.append("La petite Isabeau court de nouveau dans les rues de Brookham ! La guérisseuse dit que c'est grâce à un étranger.")
	if _flag("tom_friend"):
		r.append("Tom ne tarit pas d'éloges sur vous : il paraît que vous avez retrouvé son tonneau.")
	if _flag("gareth_discount"):
		r.append("Le forgeron Gareth dit que vous êtes son meilleur client. Pas un mot de plus, il est fier.")
	if _flag("treasure_hunter"):
		r.append("Il paraît qu'un étranger a retrouvé les cachettes du vieux contrebandier. Et moi qui cherche depuis des années !")
	return r


static func _merchant(nm: String) -> Dictionary:
	if WorldClock.hour < 8.0 or WorldClock.hour >= 20.0:
		return _n(nm, "La boutique est fermée. Revenez entre 8h et 20h.", [_c("D'accord.")])
	var rumors := _rumors()
	if not rumors.is_empty() and (absi(nm.hash()) + WorldClock.day) % 3 == 0:
		return _n(nm, rumors[(absi(nm.hash()) + WorldClock.day) % rumors.size()], [_c("Voir les marchandises.", "shop"), _c("Au revoir.")])
	return _n(nm, "Bienvenue ! Regardez mes marchandises, voyageur.", [
		_c("Voir les marchandises.", "shop"),
		_c("Au revoir."),
	])


static func _innkeeper(nm: String) -> Dictionary:
	return _n(nm, "Bienvenue à l'auberge ! Un lit pour la nuit ne coûte que 5 pièces d'or.", [
		_c("Dormir jusqu'au matin (5 or).", "rest"),
		_c("Voir les provisions.", "shop"),
		_c("Cuisiner à l'âtre.", "cook"),
		_c("Non merci."),
	])


static func _guard(nm: String, faction: String) -> Dictionary:
	var line := "Circulez, tout est calme."
	if WorldClock.is_night():
		line = "La nuit, mieux vaut rester près des torches. Les routes ne sont pas sûres."
	elif WeatherManager.state == WeatherManager.State.STORM:
		line = "Quel orage... Abritez-vous si vous le pouvez."
	elif faction == "castle":
		line = "Le seigneur Roderick veille sur ces terres. Ne causez pas d'ennuis."
		if _flag("raven_ledger_found") and not _flag("raven_done"):
			line = "Le seigneur reste cloîtré dans la grande salle depuis hier. Il n'a voulu voir personne, sauf vous, paraît-il."
		elif _flag("raven_done"):
			line = "Les patrouilles reprennent les routes sans crainte. On dit que c'est grâce à vous, voyageur. Salut."
	var rumors := _rumors()
	if not rumors.is_empty() and not WorldClock.is_night() and (absi(nm.hash()) + WorldClock.day) % 2 == 0:
		line = rumors[(absi(nm.hash()) + WorldClock.day) % rumors.size()]
	return _n(nm, line, [_c("Bonne garde.")])


## Voyageur des camps : indique (une fois) un lieu d'intérêt non découvert proche, et le note sur la carte.
static func _traveler(nm: String, npc: Node) -> Dictionary:
	var wg: WorldGen = GameState.worldgen
	var here := Vector2(npc.global_position.x, npc.global_position.z)
	var best: Dictionary = {}
	var best_d := 1e9
	for s in wg.sites:
		if not bool(s.get("poi", false)):
			continue
		var id: String = s["id"]
		if GameState.flags.has("visited_" + id) or GameState.flags.has("poi_reveal_" + id):
			continue
		var d := here.distance_to(s["pos"])
		if d < best_d:
			best_d = d
			best = s
	if best.is_empty():
		return _n(nm, "J'ai parcouru tout ce pays, et vous avez déjà l'air d'en connaître les secrets. Bonne route, voyageur !", [_c("Bonne route.")])
	var dir: String = PoiObject.compass(here, best["pos"])
	var dist: int = int(round(best_d / 50.0)) * 50
	var what: String = {
		"shrine": "un vieux sanctuaire où l'on dit qu'on guérit ses blessures",
		"stones": "un cercle de pierres dressées qui bourdonnent la nuit",
		"camp": "un autre camp de voyageurs",
		"farm": "une ferme abandonnée, pleine de choses oubliées",
		"lookout": "un belvédère d'où l'on voit tout le pays",
		"treasure": "un endroit où un contrebandier aurait enterré un coffre",
		"bandits": "un repaire de brigands — soyez prudent !",
		"ancient": "de vieilles ruines où dorment des reliques, et quelques pillards",
		"dungeon": "un donjon tenu par un chef de brigands, avec un trésor à la clé — venez bien armé !",
	}.get(String(best["type"]), "un lieu étrange")
	return _n(nm, "Si vous cherchez l'aventure : à environ %d pas vers le %s, il y a %s." % [dist, dir, what], [
		_c("Merci, je note ça sur ma carte.", "reveal_poi:" + String(best["id"])),
		_c("Pas aujourd'hui."),
	])


static func _villager(nm: String) -> Dictionary:
	var lines: Array = [
		"Belle journée pour travailler la terre, n'est-ce pas ?",
		"On dit que des bandits rôdent dans les ruines à l'ouest.",
		"Le gué est la seule façon de traverser la rivière à pied. Sinon, le cheval !",
		"Mon cousin a vu un cerf près de la forêt hier.",
		"Aldric, notre ancien, cherche quelqu'un de courageux.",
	]
	if WorldClock.is_night():
		lines = ["Il est tard... Rentrez chez vous, étranger.", "Chut, les enfants dorment."]
	elif WeatherManager.state == WeatherManager.State.RAIN or WeatherManager.state == WeatherManager.State.STORM:
		lines = ["Quelle pluie ! Les récoltes vont être contentes, au moins.", "Je file me mettre à l'abri."]
	elif WeatherManager.state == WeatherManager.State.FOG:
		lines = ["Ce brouillard... on n'y voit pas à dix pas."]
	else:
		lines.append_array(_rumors())       # les rumeurs s'ajoutent aux propos du jour selon l'avancée de l'histoire
	var idx := absi(nm.hash() + int(WorldClock.hour)) % lines.size()
	return _n(nm, lines[idx], [_c("Bonne journée.")])
