class_name CinematicDB
extends RefCounted
## Scénarios des cinématiques de l'histoire principale « Les Veilleurs de l'Aube » (voir docs/HISTOIRE.md).
## Chaque cinématique est une liste d'étapes exécutées dans l'ordre par CinematicDirector.
##
## Étapes (champ "t") :
##   fade      {to, dur}                   fondu au noir (to = 1) ou retour à l'image (to = 0)
##   wait      {dur}                       pause
##   line      {who, text, hold?}          sous-titre (who = "" : narration en italique). Espace : phrase suivante
##   title     {text, sub, dur}            carton-titre au centre de l'écran
##   cam       {at, from, to, look, look_to?, look_site?, dur, fov, fov_to?}
##                                         plan de caméra (non bloquant : dure `dur` secondes pendant les étapes suivantes).
##                                         look_site : id de site regardé (look / look_to deviennent des décalages à partir de lui)
##   notify    {text}                      message à l'écran, affiché à la fin de la cinématique
##   beacon    {at, off, color, height, life}   colonne de lumière + lueur (effet de décor)
##   shake     {amp, dur}                  tremblement de caméra
##   time      {hour}                      règle l'heure du monde
##   lapse     {from, to, dur}             accéléré du temps (lever de soleil), non bloquant
##   weather   {state}                     CLEAR | CLOUDY | RAIN | STORM | FOG
##   sfx       {name}                      effet sonore
##
## Ancres ("at") : "player", "npc:<id>", "site:<id>" (ids de site ou jetons @stones, @chapel, @tower, @temple).
## Les décalages (from / to / off) sont exprimés dans le repère de l'ancre, tourné vers le joueur :
##   x = droite, y = haut, z = vers le joueur / derrière lui.
## Chaque cinématique n'est jouée qu'une fois par partie (drapeau « cine_seen_<id> », sauvegardé).

static var _cache: Dictionary = {}


static func has(id: String) -> bool:
	_ensure()
	return _cache.has(id)


static func steps(id: String) -> Array:
	_ensure()
	return _cache.get(id, [])


## Vrai si la cinématique commence sur un écran noir (évite un flash de l'image au démarrage).
static func starts_black(id: String) -> bool:
	var s := steps(id)
	return not s.is_empty() and String(s[0].get("t", "")) == "fade" and float(s[0].get("to", 0.0)) >= 1.0 and float(s[0].get("dur", 1.0)) <= 0.0


static func _ensure() -> void:
	if _cache.is_empty():
		_build()


# ------------------------------------------------------------------ constructeurs d'étapes

static func _fade(to: float, dur: float) -> Dictionary:
	return {"t": "fade", "to": to, "dur": dur}


static func _wait(dur: float) -> Dictionary:
	return {"t": "wait", "dur": dur}


static func _say(who: String, text: String, hold: float = 0.0) -> Dictionary:
	return {"t": "line", "who": who, "text": text, "hold": hold}


static func _title(text: String, sub: String = "", dur: float = 4.0) -> Dictionary:
	return {"t": "title", "text": text, "sub": sub, "dur": dur}


static func _cam(at: String, from: Vector3, to: Vector3, dur: float, look: Vector3 = Vector3(0.0, 1.5, 0.0), fov: float = 60.0, extra: Dictionary = {}) -> Dictionary:
	var d := {"t": "cam", "at": at, "from": from, "to": to, "dur": dur, "look": look, "fov": fov}
	d.merge(extra, true)
	return d


static func _beacon(at: String, off: Vector3, color: Color, height: float, life: float) -> Dictionary:
	return {"t": "beacon", "at": at, "off": off, "color": color, "height": height, "life": life}


static func _shake(amp: float, dur: float) -> Dictionary:
	return {"t": "shake", "amp": amp, "dur": dur}


static func _time(hour: float) -> Dictionary:
	return {"t": "time", "hour": hour}


static func _lapse(from_h: float, to_h: float, dur: float) -> Dictionary:
	return {"t": "lapse", "from": from_h, "to": to_h, "dur": dur}


static func _weather(state: String) -> Dictionary:
	return {"t": "weather", "state": state}


static func _sfx(sfx_name: String) -> Dictionary:
	return {"t": "sfx", "name": sfx_name}


# ------------------------------------------------------------------ scénarios

static func _build() -> void:
	var cyan := Color(0.45, 0.85, 1.0)
	var ember := Color(1.0, 0.55, 0.25)
	var gold := Color(1.0, 0.88, 0.55)
	var ashred := Color(0.9, 0.25, 0.15)
	var me := "Voyageur"

	# ---------------------------------------------------------------- Prologue (nouvelle partie)
	_cache["intro"] = [
		_fade(1.0, 0.0),
		_time(5.7),
		_weather("FOG"),
		_wait(1.5),
		_say("", "Il y a trois cents ans, avant les villages et avant les routes, il y avait un royaume : Vaelmor."),
		_say("", "Son roi pleurait une reine. Un soir, il descendit sous le temple d'Ormeval, où dort une voix plus ancienne que les dieux."),
		_say("", "La voix promit de rendre sa reine au roi. En échange, elle demanda l'aube."),
		_say("", "Pendant sept jours, le soleil ne se leva pas. Puis sept chevaliers-prêtres, les Veilleurs, scellèrent le roi sous sa propre capitale."),
		_say("", "On a oublié leurs noms. On a oublié le roi. Seules les pierres dressées bourdonnent encore, la nuit, pour qui sait les écouter."),
		_title("LES VEILLEURS DE L'AUBE", "Acte I — Le matin sans oiseaux", 5.0),
		_cam("player", Vector3(0.0, 22.0, 30.0), Vector3(0.0, 3.0, 4.4), 15.0, Vector3(0.0, 1.5, 0.0), 68.0, {"fov_to": 60.0}),
		_lapse(5.7, 7.2, 24.0),
		_fade(0.0, 3.5),
		_say("", "Ce matin-là, à Aldermere, les oiseaux ne chantèrent pas."),
		_say(me, "Quel silence... Même le vent semble retenir son souffle."),
		_say(me, "On m'a dit que l'ancien du village, Aldric, accueille les voyageurs. Allons le trouver."),
		{"t": "notify", "text": "Parlez à Aldric, l'ancien d'Aldermere. (F1 : aide des contrôles, J : journal de quêtes)"},
	]

	# ---------------------------------------------------------------- Acte I : la vision des pierres
	_cache["stones_vision"] = [
		_weather("FOG"),
		_cam("site:@stones", Vector3(10.0, 5.0, 26.0), Vector3(3.0, 2.2, 9.0), 10.0, Vector3(0.0, 1.8, 0.0), 60.0),
		_beacon("site:@stones", Vector3(0.0, 0.0, 0.0), cyan, 36.0, 26.0),
		_shake(0.04, 4.0),
		_wait(1.5),
		_say("Voix des pierres", "... écoute ..."),
		_say("Voix des pierres", "Nous étions sept. Nous veillons encore."),
		_cam("site:@stones", Vector3(3.0, 2.2, 9.0), Vector3(-5.0, 3.2, 5.0), 9.0, Vector3(0.0, 2.6, 0.0), 54.0),
		_say("Voix des pierres", "L'Aube s'amincit. Le Sceau cède. Et sous Vaelmor, quelqu'un se réveille."),
		_say("Voix des pierres", "Va à Stonefield. Il reste un homme qui se souvient de nos noms. Frère Anselme."),
		_say(me, "Les pierres s'éteignent une à une. Le silence qui suit est pire que le chant."),
	]

	# ---------------------------------------------------------------- Acte I : la chronique (fin de quête)
	_cache["chronique_vaelmor"] = [
		_fade(1.0, 1.0),
		_title("LA CHRONIQUE DE VAELMOR", "Ce que raconte frère Anselme", 3.5),
		_cam("npc:monk_anselme", Vector3(3.0, 1.8, 5.5), Vector3(1.0, 1.7, 3.2), 40.0, Vector3(0.0, 1.6, 0.0), 52.0),
		_fade(0.0, 1.2),
		_say("Frère Anselme", "Le roi Aldémar était juste. On l'a dit longtemps. Puis la reine Ysolde est morte de la fièvre grise, et sa justice est morte avec elle."),
		_say("Frère Anselme", "Sous le temple d'Ormeval dormait la Voix. Elle lui a promis Ysolde, et elle lui a pris l'Aube. Pendant sept jours, le soleil n'a pas franchi l'horizon de Vaelmor, et les morts ont marché."),
		_say("Frère Anselme", "Les sept Veilleurs de la Dame Grise ont combattu sept nuits. Ils n'ont pas pu tuer le roi : sa vie est liée à la terre, et le tuer aurait ouvert la porte à la Voix."),
		_say("Frère Anselme", "Alors ils ont forgé le Sceau de l'Aube, un disque d'argent et d'acier, et ils l'ont pressé sur sa poitrine. Puis ils l'ont brisé en trois éclats, cachés loin les uns des autres : le Serment, la Veille et l'Aube."),
		_say("Frère Anselme", "Aujourd'hui, les Cendrés les cherchent. Ce sont des gens d'ici, que le deuil a vidés. Ils croient que le roi leur rendra leurs morts. Il ne rendra rien. Il prendra le reste."),
		_say("Frère Anselme", "Les trois éclats doivent être retrouvés avant eux. Si tu veux bien m'écouter encore, je te dirai par où commencer."),
	]

	# ---------------------------------------------------------------- Acte II : la chapelle
	_cache["chapelle_cendres"] = [
		_cam("site:@chapel", Vector3(6.0, 2.0, 24.0), Vector3(1.5, 1.8, 13.0), 11.0, Vector3(0.0, 2.4, -4.0), 56.0),
		_beacon("site:@chapel", Vector3(0.0, 0.0, -5.4), ember, 16.0, 22.0),
		_say("Cendré", "Frères, sœurs, la première chaîne tombe. L'Aube n'est qu'un mensonge de plus. Brisons-la !"),
		_say("Cendré", "Rendez-nous nos morts ! Rendez-nous nos enfants !"),
		_say("Cendré", "Qui va là ? Un voyageur ? Alors il ne repartira pas."),
	]

	# ---------------------------------------------------------------- Acte III : la tour
	_cache["tour_veille"] = [
		_cam("site:@tower", Vector3(-8.0, 4.0, 22.0), Vector3(0.0, 2.4, 12.0), 9.0, Vector3(0.0, 3.5, 0.0), 58.0),
		_beacon("site:@tower", Vector3(2.4, 0.0, -1.8), cyan, 10.0, 16.0),
		_say("Voix des Veilleurs", "Veille avec nous. La nuit est longue, mais elle a une fin."),
		_say(me, "Entre les murs brisés, une lueur pâle se devine, trop faible pour le jour. Il faudra attendre la nuit."),
	]

	# ---------------------------------------------------------------- Acte IV : le temple de Vorgane
	_cache["temple_vorgane"] = [
		_cam("site:@temple", Vector3(-6.0, 2.5, 26.0), Vector3(3.0, 2.0, 14.0), 13.0, Vector3(0.0, 2.2, -2.0), 56.0),
		_beacon("site:@temple", Vector3(0.0, 0.0, -1.2), cyan, 14.0, 26.0),
		_say("Vorgane", "Tu es allé loin, voyageur. Plus loin que tous mes frères."),
		_say("Vorgane", "J'ai tenu trois enfants contre moi pendant qu'ils s'éteignaient, un à un. La Dame Grise n'a rien fait. Les Veilleurs n'ont rien fait. Personne n'a rien fait."),
		_say("Vorgane", "Le roi, lui, a eu le courage de demander. Et toi, tu veux le renfermer dans le noir pour que le monde continue d'enterrer ses enfants ?"),
		_say("Vorgane", "Donne-moi les éclats, ou donne-moi ta vie. Je n'ai plus de patience pour le reste."),
	]

	# ---------------------------------------------------------------- Acte IV : la forge
	_cache["sceau_forge"] = [
		_cam("player", Vector3(2.0, 1.9, 3.6), Vector3(0.4, 2.0, 2.4), 12.0, Vector3(0.0, 1.5, 0.0), 54.0),
		_beacon("player", Vector3(0.0, 0.0, -1.0), gold, 8.0, 12.0),
		_sfx("hit"),
		_say("Gareth", "Les éclats ne fondent pas dans la braise. Ils chantent."),
		_say("Gareth", "Sept lames, une seule voix... Je n'avais jamais forgé quelque chose qui me regardait."),
		_say("Gareth", "Tiens, il est à toi. Ne le perds pas, voyageur : c'est tout ce qu'il y a entre nous et le noir."),
	]

	# ---------------------------------------------------------------- Acte IV : le réveil du roi
	_cache["roi_eveil"] = [
		_cam("player", Vector3(0.0, 3.0, 7.0), Vector3(0.0, 2.2, 3.5), 12.0, Vector3(0.0, 1.8, 0.0), 58.0),
		_say("Frère Anselme", "Le Sceau. Les trois éclats ne font plus qu'un... Je croyais que ce jour ne viendrait pas."),
		_shake(0.25, 6.0),
		_weather("STORM"),
		_sfx("hit"),
		_say("Frère Anselme", "Tu sens cela ? Le sol, le ciel... Ils l'ont fait. Les frères de Vorgane ont achevé le rituel sans elle."),
		_cam("player", Vector3(0.0, 2.6, 5.0), Vector3(0.0, 2.0, 5.0), 12.0, Vector3(0.0, 0.0, 0.0), 62.0, {"look_site": "ruins_1", "look_to": Vector3(0.0, 260.0, 0.0)}),
		_beacon("site:ruins_1", Vector3(0.0, 0.0, 0.0), ashred, 900.0, 40.0),
		_say("Frère Anselme", "Là-bas, à l'ouest. Vaelmor. Il s'est réveillé."),
		_say("Frère Anselme", "Tu as le Sceau. Moi, mes genoux ne tiennent plus. Reviens me voir quand tu seras prêt à veiller, toi aussi."),
	]

	# ---------------------------------------------------------------- Acte V : l'arrivée à Vaelmor
	_cache["vaelmor_arrivee"] = [
		_weather("STORM"),
		_cam("site:ruins_1", Vector3(0.0, 5.0, 50.0), Vector3(0.0, 3.0, 24.0), 13.0, Vector3(0.0, 3.0, 0.0), 60.0),
		_beacon("site:ruins_1", Vector3(0.0, 0.0, 0.0), ashred, 80.0, 40.0),
		_shake(0.06, 5.0),
		_say("Aldémar", "Trois cents ans."),
		_say("Aldémar", "Trois cents ans à compter les pierres de ma propre tombe. Et voilà que quelqu'un traverse mon royaume sans en demander la permission."),
		_say("Aldémar", "Tu portes le Sceau. Je le sens d'ici, comme une écharde. Ysolde m'attend de l'autre côté de cette porte, voyageur. Tu comprendras que je ne te laisse pas m'en priver."),
	]

	# ---------------------------------------------------------------- Acte V : la chute du roi
	_cache["roi_chute"] = [
		_cam("player", Vector3(3.0, 2.2, 6.0), Vector3(1.2, 1.8, 3.4), 12.0, Vector3(0.0, 1.3, -1.5), 54.0),
		_say("", "Aldémar tombe à genoux. La couronne de cendre glisse de son front."),
		_say("Aldémar", "Ysolde ?"),
		_say(me, "Vous pressez le Sceau de l'Aube sur sa poitrine. Une lumière pâle monte en vous, dans le roi, dans la terre."),
		_beacon("player", Vector3(0.0, 0.0, -1.5), gold, 120.0, 18.0),
		_shake(0.12, 4.0),
		_sfx("hit"),
		_fade(1.0, 1.5),
		_time(4.9),
		_weather("CLEAR"),
		_lapse(4.9, 7.0, 16.0),
		_fade(0.0, 2.5),
		_say("Aldémar", "Un souffle. Presque un sourire. Elle n'est pas de l'autre côté... Elle n'y a jamais été."),
		_say("Aldémar", "Fuis la Voix, voyageur. Elle n'a pas fini d'avoir faim."),
		_say(me, "Le roi n'est plus. À l'est, le soleil se lève sur Vaelmor pour la première fois depuis trois siècles."),
	]

	# ---------------------------------------------------------------- Épilogue
	_cache["epilogue"] = [
		_cam("npc:elder_aldric", Vector3(3.0, 1.9, 6.0), Vector3(1.4, 1.7, 3.4), 18.0, Vector3(0.0, 1.6, 0.0), 54.0),
		_say("Aldric", "Les oiseaux. Tu les entends ? Ils sont revenus ce matin, avant même le lever du jour."),
		_say("Aldric", "On disait que les Veilleurs étaient sept. Moi, je dis qu'ils étaient huit, et que le dernier a veillé jusqu'à l'aube."),
		_say("Aldric", "Reste, si tu veux. Ou repars. Le pays est plus grand que nos peurs, maintenant."),
		_fade(1.0, 2.5),
		_title("FIN DE L'ACTE I", "Les Veilleurs de l'Aube", 4.5),
		_say("", "Très loin, sous une pierre que la lumière n'a jamais touchée, quelque chose sourit dans le noir."),
		_say("La Voix", "Il a tenu parole... mais je n'ai jamais promis de te rendre ta reine, Aldémar."),
		_title("À SUIVRE...", "", 3.5),
		_fade(0.0, 2.0),
	]
