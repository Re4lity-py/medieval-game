class_name WorldState
extends RefCounted
## État « vivant » du monde : ce que les lieux nouveaux (mine, chantier, relais, champ de bataille, moulin, poste de
## garde, champ de foire) montrent à un instant donné. Tout est déduit du JOUR (caravane, foire) ou de drapeaux de
## GameState.flags (donc sauvegardé) : aucune donnée en plus à stocker. Les changements au fil des jours sont
## déclenchés par WorldEvents (autoload) ; SiteManager reconstruit un lieu quand sa signature() change.

const CARAVAN_PERIOD := 6        # une caravane passe au Relais du Gué : présente 2 jours sur 6
const CARAVAN_OFFSET := 3        # première arrivée : jour 3
const FAIR_PERIOD := 8           # foire de 2 jours tous les 8 jours (jours 5 et 6, 13 et 14...)
const RAID_DAY := 8              # premier jour où des bandits peuvent attaquer le poste de garde
const WORKS_COSTS := [120, 250, 420]
const WORKS_DAYS := 2            # jours de travaux après chaque financement
const RAIDER_COUNT := 4


static func day() -> int:
	return WorldClock.day


static func flag(name: String) -> bool:
	return bool(GameState.flags.get(name, false))


# ------------------------------------------------------------------ caravane et foire (déduites du jour)

static func caravan_present(d: int = -1) -> bool:
	if d < 0:
		d = day()
	return (d + CARAVAN_OFFSET) % CARAVAN_PERIOD < 2


## Prochain jour d'arrivée de la caravane (le jour même si elle est déjà là).
static func caravan_next_day(d: int = -1) -> int:
	if d < 0:
		d = day()
	for k in range(0, CARAVAN_PERIOD + 1):
		if caravan_present(d + k):
			return d + k
	return d


static func fair_present(d: int = -1) -> bool:
	if d < 0:
		d = day()
	return d % FAIR_PERIOD >= 5 and d % FAIR_PERIOD <= 6


static func fair_next_day(d: int = -1) -> int:
	if d < 0:
		d = day()
	for k in range(0, FAIR_PERIOD + 1):
		if fair_present(d + k):
			return d + k
	return d


# ------------------------------------------------------------------ chantier de Saint-Éloi

## Étape visible (0 = piquets, 1 = fondations, 2 = murs, 3 = chapelle terminée).
static func works_stage() -> int:
	return clampi(int(GameState.flags.get("works_stage", 0)), 0, 3)


## Étape financée (≥ works_stage : les ouvriers rattrapent leur retard).
static func works_target() -> int:
	return clampi(int(GameState.flags.get("works_target", 0)), 0, 3)


static func works_next_cost() -> int:
	var t := works_target()
	return int(WORKS_COSTS[t]) if t < 3 else 0


## Finance l'étape suivante. Retourne vrai si le paiement a eu lieu.
static func works_pay() -> bool:
	var t := works_target()
	if t >= 3 or works_stage() < t:
		return false
	if not Inventory.spend_gold(works_next_cost()):
		return false
	GameState.flags["works_target"] = t + 1
	GameState.flags["works_day"] = day()
	return true


# ------------------------------------------------------------------ poste de garde

## "none" | "active" (bandits à l'attaque) | "lost" (les bandits tiennent le poste) | "saved"
static func raid_state() -> String:
	return String(GameState.flags.get("raid_state", "none"))


static func raider_ids() -> Array:
	var out: Array = []
	for i in RAIDER_COUNT:
		out.append("outpost_raid_%d" % i)
	return out


static func raiders_alive() -> int:
	var n := 0
	for id in raider_ids():
		if not GameState.dead_npcs.has(id):
			n += 1
	return n


# ------------------------------------------------------------------ signature : détecte qu'un lieu doit être reconstruit

static func signature(site_type: String) -> String:
	match site_type:
		"mine":
			return "m%d" % int(flag("mine_reopened"))
		"buildsite":
			return "w%d" % works_stage()
		"relay":
			return "c%d" % int(caravan_present())
		"mill":
			return "k%d" % int(flag("mill_fixed"))
		"outpost":
			return raid_state()
		"fairground":
			return "f%d" % int(fair_present())
		# Histoire principale : les ruines changent de habitants (Cendrés, Roi Sans Aube) selon l'avancement
		"ruins":
			return "v%d%d" % [int(flag("pale_king_risen")), int(flag("main_5_done"))]
		"ancient":
			return "a%d%d%d%d" % [int(flag("main_1_done")), int(flag("main_2_done")), int(flag("main_3_done")), int(flag("main_4_done"))]
	return ""
