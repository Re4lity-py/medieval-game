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

## V1.5 : domaine, mémoire des PNJ, fêtes saisonnières, nouvelles régions
(Complète la liste : saisons = V1.3, économie et agriculture = V1.4.)

**Construction de domaine** (`scripts/rpg/domain_db.gd`, `scripts/world/domain_manager.gd`, `domain_prop.gd`)
- Le seigneur Edmund vend une terre (600 or) à 125-215 m d'Aldermere ; l'emplacement est choisi à la génération du monde (`WorldGen._define_domain`), la végétation y est dégagée.
- Bâtiments commandables au registre du domaine (livrés le lendemain) : maison (lit), jardin (6 parcelles, +1 récolte), poulailler (œufs), verger (pommes selon la saison), cuisine, forge. Œufs et pommes se ramassent (plafonnés).

**PNJ avec mémoire** (`scripts/autoload/npc_memory.gd`)
- Chaque PNJ retient : conversations (+1 par jour), cadeaux (plats, fruits, poisson), coups (-6) et meurtres (-30), quêtes accomplies (+8). Les témoins se vengent sur le **village** (réputation de site).
- Effets : phrase d'accroche qui rappelle vos actes, prix de -15 % (ami fidèle) à +25 % (hostile), refus de commercer à -40.

**Événements saisonniers** (`scripts/autoload/seasonal_events.gd`, `festival_manager.gd`)
- Quatre fêtes de 2 jours : semailles (printemps 7-8), fête d'été (4-5), moissons (automne 9-10), solstice (hiver 3-4). Bannières, lanternes, étals, marchand de fête, villageois rassemblés sur la place, prix modifiés, concours annuel (prix en or + réputation).

**Nouvelles régions** (`scripts/world/region_db.gd`, `scripts/autoload/region_manager.gd`, `region_resource.gd`)
- Marais de Morne (brume, arbres morts), Hautes Landes (chaudes, rocheuses, clairsemées), Val Gelé (-14 °C, neige permanente, pins ; la pluie y tombe en neige).
- Annonce à l'entrée, +60 or à la première découverte, ressources à cueillir (repoussent en 3 jours), recette de ragoût de champignons, disques colorés sur la carte.
- **Limite honnête** : le monde n'est pas physiquement agrandi. Les régions sont des zones d'ambiance et de végétation distinctes à l'intérieur de la carte existante.
- Non vérifié à l'écran : rendu des teintes, du brouillard et de la neige, placement visuel du domaine, équilibrage.

## V1.6 : exploration sous-marine, compagnons PNJ

**Exploration sous-marine** (`scripts/autoload/diving.gd`, `scripts/world/wreck_manager.gd`, `sunken_find.gd`)
- Sous la surface : souffle de 25 s (+1,5 s par trouvaille, jusqu'à +20 s), barre de souffle au HUD, écran teinté, brouillard épaissi ; à bout de souffle, 7 PV par seconde. On nage vers le haut en maintenant « saut », on coule doucement sinon.
- 4 épaves déterministes dans la rivière (barque, navire marchand, piles de pont, statue ancienne), chacune avec un coffre englouti (butin de niveau 1) et 3 trouvailles uniques (perle, pièce ancienne, idole engloutie). Découvrir une épave : +25 or ; toutes les découvrir : +150 or et 2 éclats de relique.
- La première épave cache l'anneau du capitaine (voir Isolde).

**Compagnons PNJ** (`scripts/autoload/companions.gd`, `scripts/rpg/companion_db.gd`, `scripts/npc/companion.gd`, `scripts/world/companion_manager.gd`)
- Trois compagnons à recruter (2 au plus dans le groupe) : Maëlle Vance (Brookham, éclaireuse à distance, rapporte à manger), Oswin Hale (Stonefield, ancien garde, corps à corps, +2 défense), Isolde Verne (Ravenhollow, herboriste, soigne 18 PV toutes les 40 s sous 65 % de vie).
- Ils suivent le joueur, se téléportent s'ils sont trop loin, attaquent les hostiles proches et sont invulnérables.
- Chacun a une histoire en 3 chapitres débloqués par la **confiance** (réputation de NpcMemory : voyages, combats, conversations, cadeaux). Le chapitre 3 demande un acte : découvrir le marais de Morne (Maëlle), posséder un domaine (Oswin), rapporter l'anneau du capitaine trouvé dans la première épave (Isolde). Chaque chapitre donne une récompense.
- **Limites** : les compagnons ne fonctionnent qu'en solo ou sur l'hôte (pas chez les clients en ligne) ; les attaques ne lancent pas de projectile visible ; rendu, animations et équilibrage non vérifiés à l'écran.

## V1.7 : monde agrandi, mer et village portuaire

**Monde agrandi** (`scripts/world/world_gen.gd`)
- Le monde passe de 2304 m à **3072 m** (12 x 12 régions de 256 m). L'ancien monde ([-1024, 1280]) garde ses montagnes au nord et à l'ouest ; au **sud et à l'est s'étend la mer** (côte sinueuse : `coast_z`, `coast_x`, `coast_dist`), avec plage en pente douce puis fonds de 0 à 9 m.
- La rivière coule désormais jusqu'à la côte et se jette dans la mer. Le plan d'eau est recentré sur le nouveau monde. Le joueur et le cheval peuvent aller jusqu'à `PLAY_MAX` (230 m au large de la côte est, ~350 m au sud).
- Le cache du terrain est invalidé (`CACHE_VERSION` 3) : la première génération est plus longue (terrain 1,8 fois plus grand). Les plages et petits fonds sont peints en sable.
- **Compatibilité** : le relief et les villages d'origine sont conservés (les montagnes du sud et de l'est laissent place à la côte), mais les points d'intérêt générés au hasard peuvent changer de place sur une graine existante ; une **nouvelle partie** est recommandée.

**Port-Sel** (`scripts/world/port_builder.gd`, `port_prop.gd`)
- Village portuaire au bord de la mer (9 maisons), relié à Brookham par une route. Deux pontons sur pilotis qui avancent en mer, avec garde-corps, torches et caisses ; bateaux amarrés qui tanguent ; voilier qui croise au large ; **phare** dont le faisceau tourne la nuit.
- PNJ : Aldous (maître du port : rumeurs sur les épaves, rachète perles, pièces anciennes et idoles à +30 %), Maëlis la poissonnière (boutique : poissons, sel, poisson fumé, cannes), marins et gardes.
- **Pêche en mer** : un coin de pêche au bout de chaque ponton (maquereau, bar, thon). Nouveaux objets : maquereau, bar, thon, poisson fumé, sel marin.
- La plongée fonctionne en mer : de nouvelles épaves reposent au large.
- **Limites** : on peut marcher sur le fond marin (pas de bateau jouable) ; rendu, éclairage du phare et équilibrage non vérifiés à l'écran.

## Migration vers Godot 4.8
- `project.godot` passe à la fonctionnalité « 4.8 ». Les fichiers `.import` sont régénérés par Godot 4.8 (nouvelles clés ajoutées, sans changement de comportement).
- Vérifié sous **Godot 4.8-stable** en mode sans écran : import sans erreur de script, test `tools/v13_v14_test.tscn` (192 vérifications) et `tools/net_test.tscn` passent, génération du terrain (144 régions, hauteurs identiques à WorldGen) puis rechargement depuis le cache OK.
- **Terrain3D 1.0.2 est conservé** : sous 4.8 il affiche 5 messages d'erreur à l'import (`already has member 'set_name'`, `'get_name'`, `'duplicate'`), dus à une règle plus stricte des GDExtensions ; ils sont sans effet ici (le projet n'utilise pas ces membres). Terrain3D 1.1.0 (compatible 4.5 à 4.8) supprime ces messages, mais lors du test le rechargement du terrain depuis le cache a planté en mode sans écran : mise à jour non retenue tant que ce n'est pas vérifié avec un affichage.
- Non vérifié : rendu à l'écran sous 4.8, performances.

## Tests
`godot --headless --path . res://tools/v13_v14_test.tscn` : saisons, météo, cultures, cuisine, économie, placement des champs, PNJ, mémoire des PNJ, fêtes, domaine, régions, plongée, compagnons, côte, mer et port (code de sortie 0 si tout passe). Lancer d'abord `godot --headless --path . --import` une fois. **Non testé** : le rendu (shaders saisonniers, neige, parcelles), les valeurs d'équilibrage et le jeu en ligne.

## Compatibilité
- `GAME_VERSION` passe à « 1.4 » (la météo a un nouvel état) : les parties en ligne exigent la même version des deux côtés.
- Anciennes sauvegardes : chargées sans changement (saison calculée d'après le jour, économie créée au premier besoin).
