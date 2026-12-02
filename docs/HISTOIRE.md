# Les Veilleurs de l'Aube — histoire et lore

Bible de l'histoire principale d'Aldermere. Les 5 quêtes principales (★) forment la trame ; toutes les quêtes plus anciennes (« Le Corbeau d'Aldermere » et les annexes) sont des **quêtes secondaires**.

## Lore

Il y a trois siècles, le royaume de **Vaelmor** s'étendait sur ces terres. Son dernier roi, **Aldémar le Pâle**, craignait la mort plus que tout. Il passa un pacte avec une puissance sans nom : il ne mourrait pas tant que l'aube ne se lèverait pas sur son trône. La nuit tomba sur Vaelmor pour ne jamais se lever tout à fait, et le royaume s'effaça.

Les **Veilleurs de l'Aube**, un ordre de moines-chevaliers, brisèrent le pacte au prix de leur vie. Ils scellèrent le roi dans les ruines de sa cité, puis dispersèrent la clé du sceau en trois **éclats** gardés dans trois lieux : la chapelle (le *Serment*), la tour (la *Veille*) et le temple (l'*Aube*, gardé à l'origine par le grand prêtre). Les cercles de pierres dressées sont leurs balises : elles chantent quand le sceau faiblit.

Aujourd'hui, la secte des **Cendrés**, menée par le prêtre **Vorgane**, cherche à réveiller le Roi Pâle (le Roi Sans Aube).

## Les cinq quêtes principales

| # | Quête | Lieu | Idée |
|---|-------|------|------|
| I | *Le matin sans oiseaux* | cercle de pierres, puis frère Anselme | Vision des pierres ; Anselme révèle la chronique de Vaelmor. |
| II | *L'Éclat du Serment* | chapelle antique | Vaincre les Cendrés, récupérer le premier éclat. |
| III | *L'Éclat de la Veille* | tour antique (de nuit) | Vaincre les Cendrés, prendre l'éclat de la Veille et le porter à l'intendant Edmund. |
| IV | *Le Sceau de l'Aube* | temple antique | Tuer Vorgane, prendre le dernier éclat, forger le **Sceau de l'Aube** chez Gareth. Sa mort réveille le Roi Pâle. |
| V | *L'Aube sur Vaelmor* | ruines du royaume | Tuer le Roi Sans Aube, ramener la nouvelle à l'ancien Aldric. Récompense : 600 or, plastron, +30 PV max. |

Prérequis : chaque quête s'ouvre à la fin de la précédente ; la première est proposée par Aldric à Aldermere.

## Cinématiques

Onze scènes : `intro`, `stones_vision`, `chronique_vaelmor`, `chapelle_cendres`, `tour_veille`, `temple_vorgane`, `sceau_forge`, `roi_eveil`, `vaelmor_arrivee`, `roi_chute`, `epilogue` (voir `scripts/rpg/cinematic_db.gd`).

- Déclenchées au début ou à la fin d'un objectif (clé `cinematic` / `cinematic_end`) et jouées **une seule fois** par partie (drapeau `cine_seen_<id>`).
- Contrôles : Espace / Entrée / clic = suivant ; Échap = passer.
- Désactivées en jeu en ligne.
- Ajouter une cinématique : écrire la liste d'étapes dans `CinematicDB._build`, puis y faire référence depuis un objectif de `QuestDB`.

## Drapeaux

`main_1_done` … `main_5_done`, `seal_lore` (débloque la recette du Sceau), `pale_king_risen` (fait apparaître le Roi Sans Aube aux ruines).
