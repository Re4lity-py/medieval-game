# Versions

| Version | Contenu |
|---|---|
| V1.3 | Saisons, météo améliorée, PNJ plus vivants |
| V1.4 | Agriculture, cuisine, économie dynamique |

## V1.3 : saisons, météo améliorée, PNJ plus vivants

**Saisons** (`scripts/autoload/season_manager.gd`, autoload `SeasonManager`)
- Une année = 4 saisons de 12 jours ; le jour 1 est le premier jour du printemps. Tout est dérivé du jour et de l'heure (`WorldClock`), rien de plus à sauvegarder que la couverture de neige (`flags["snow_cover"]`).
- Jours plus longs l'été, plus courts l'hiver (décalage du soleil dans `SkyController`).
- Température (HUD : « Printemps - jour 3 12:00 / Nuageux, 14 °C ») : saison + cycle jour/nuit + météo.
- Feuillage : teinte saisonnière (rouge/orangé à l'automne), chute des feuilles des feuillus (érables, bouleaux, chênes ; pins et buissons restent verts), herbe jaunie puis givrée, sol Terrain3D éclairci sous la neige. Variables globales de shader : `season_foliage`, `season_grass`, `season_snow`, `season_leafdrop` (déclarées dans `project.godot`).
- Annonces « Nouvelles du royaume » à chaque changement de saison ; oiseaux plus discrets l'hiver, grillons seulement au printemps et en été.

**Météo** (`weather_manager.gd`)
- Nouvel état **Neige** (particules de flocons, brouillard, accumulation au sol). Il neige quand il gèle, il pleut quand il fait doux.
- Probabilités de transition par saison (printemps pluvieux, été chaud et orageux, automne brumeux, hiver neigeux).
- **Brume matinale** (forte à l'automne), **rafales de vent** variables.

**PNJ plus vivants** (`scripts/npc/npc_life.gd`, composant ajouté à chaque PNJ non hostile)
- Ils **rentrent à l'abri** sous la pluie forte, l'orage et la neige froide (gardes et marchands restent à leur poste).
- Ils **saluent** le joueur à proximité (bulle de texte, se tournent vers lui, animation de joie).
- Ils **bavardent** à deux pendant les pauses (bulles alternées) et lâchent des **remarques** sur la saison, la météo et les nouvelles du royaume.

## V1.4 : agriculture, cuisine, économie dynamique

**Agriculture** (`farm_manager.gd`, `farm_plot.gd`, `scripts/rpg/crop_db.gd`)
- Chaque village / hameau (Aldermere, Brookham, Stonefield, Ravenhollow) a un **champ de 6 parcelles** en bordure, placé de façon déterministe (sans maison, route, pente ni eau).
- **[E]** : semer (la graine est choisie selon la saison et le stock), **[E]** à nouveau : récolter quand c'est mûr. Cultures : blé, carottes, choux, citrouilles. La pousse suit les saisons (rien ne pousse l'hiver sauf les choux, lentement), même quand la parcelle est loin. Récolte : 2 à 4 unités, 50 % de chance de récupérer une graine.
- Graines vendues par Lina, Brenna, Otto et Perrin. État sauvegardé dans `flags["farm"]`.

**Cuisine** (`RecipeDB.KITCHEN`, panneau `ForgePanel` en mode « kitchen »)
- Dialogue > « Cuisiner à l'âtre » chez Tom (et aubergistes) et « Cuisiner à la ferme » chez Lina.
- Recettes : farine, pain, soupe de légumes, truite grillée, ragoût de poisson, tarte aux pommes, tarte à la citrouille.
- Les plats donnent des **effets temporaires** (`scripts/autoload/buffs.gd`) : régénération, souffle (endurance x2), force (+15 % de dégâts).

**Économie dynamique** (`scripts/autoload/economy.gd`)
- Prix = valeur x saison (récoltes bon marché à l'automne, chères l'hiver) x **événement** (bonne / mauvaise récolte, routes peu sûres, mine généreuse, taxe royale, fièvre) x monde (caravane, foire, poste perdu) x **pression du joueur** (vendre beaucoup fait baisser le prix, acheter beaucoup le fait monter, retour à la normale en quelques jours) x petite fluctuation.
- La boutique affiche ▲ (cher) / ▼ (bon marché). Les marchands **se réapprovisionnent** chaque jour ; les PNJ évoquent les événements en rumeur.

## Tests
`godot --headless --path . res://tools/v13_v14_test.tscn` : saisons, météo, cultures, cuisine, économie, placement des champs, PNJ (code de sortie 0 si tout passe). Lancer d'abord `godot --headless --path . --import` une fois. **Non testé** : le rendu (shaders saisonniers, neige, parcelles), les valeurs d'équilibrage et le jeu en ligne.

## Compatibilité
- `GAME_VERSION` passe à « 1.4 » (la météo a un nouvel état) : les parties en ligne exigent la même version des deux côtés.
- Anciennes sauvegardes : chargées sans changement (saison calculée d'après le jour, économie créée au premier besoin).
