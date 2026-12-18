# Open World Médiéval — Godot 4.8.x

Monde ouvert médiéval 3D (3,07 × 3,07 km dont une grande part de mer) : villages, village portuaire, château, ruines, forêts,
rivière avec gués qui se jette dans la mer, routes, joueur à pied et à cheval, saisons et météo, jour/nuit, PNJ à emploi du temps
et à mémoire, compagnons, combat (épée, arc), inventaire, quêtes, dialogues, marchands, agriculture, cuisine, pêche, plongée,
sauvegarde/chargement.

### Versions
| Version | Contenu | Détails |
|---|---|---|
| V1.3 | Saisons, météo améliorée (neige, brume), PNJ plus vivants | `docs/VERSIONS.md` |
| V1.4 | Agriculture, cuisine, économie dynamique | `docs/VERSIONS.md` |
| V1.5 | Domaine, mémoire des PNJ, fêtes saisonnières, nouvelles régions | `docs/VERSIONS.md` |
| V1.6 | Exploration sous-marine, compagnons PNJ | `docs/VERSIONS.md` |
| V1.7 | Monde agrandi, mer, village portuaire Port-Sel | `docs/VERSIONS.md` |

## ⚠ État honnête du projet
- **Testé sans écran seulement** : tous les scripts passent l'analyse syntaxique (gdtoolkit) et un test Godot sans affichage
  (`godot --headless --path . res://tools/v13_v14_test.tscn`, après un `--import`) vérifie la logique des V1.3 à V1.7. Le **rendu**
  (ombres, eau, neige, brouillard, phare, animations), l'équilibrage et le jeu en ligne n'ont pas été vérifiés à l'écran : lis la console de Godot et signale ce qui cloche.
- **Addon Terrain3D non inclus** (binaires) : à télécharger (voir ci-dessous). Sans lui, le jeu affiche « addon introuvable ».
- Modèles, personnages, bâtiments et textures sont des **placeholders procéduraux** (remplaçables, voir plus bas).
- Les PNJ contournent les bâtiments grâce à un navmesh par lieu (voir « Navigation des PNJ »).
- Le 60 FPS sur RTX 3060 est visé, pas mesuré. Réglages graphiques dans le menu pause (Échap).

## Installation
1. Installe **Godot 4.8.x** (https://godotengine.org/download) ; le projet est migré depuis la 4.7 (voir `docs/VERSIONS.md`).
2. **Terrain3D** (≥ 1.0.2, MIT) est déjà dans `addons/` ; sinon télécharge-le : https://github.com/TokisanGames/Terrain3D/releases
   puis copie le dossier `addons/terrain_3d` dans ce projet (`res://addons/terrain_3d`).
3. Ouvre `project.godot`, laisse Godot importer, puis F5.
4. Au premier lancement, la génération du terrain peut prendre un moment ; elle est mise en cache dans `user://`.
   (Active le plugin Terrain3D dans Projet > Paramètres > Plugins seulement si tu veux ses outils d'édition.)

## Contrôles (touches physiques : ZQSD sur AZERTY)
Déplacement ZQSD · Souris : caméra · Shift : sprint · Espace : saut · E : interagir/monter/descendre · clic gauche : épée / tirer
· clic droit : viser à l'arc · H : siffler le cheval · menu à onglets : I/Tab inventaire · J quêtes · M/Verr. Maj. carte (touches modifiables : Pause > Contrôles ; manette supportée) · F1 : aide · F3 : debug
· PageUp/PageDown : vitesse du temps · Échap : pause/options.
Sous l'eau : maintenir Espace pour nager vers la surface (le souffle est limité, voir V1.6).
Cheval : W/S accélèrent/ralentissent (pas, trot, petit galop, galop), Espace saute.

## Structure
- `scripts/autoload/` : EventBus, réglages, état, horloge, météo, inventaire, quêtes, audio, sauvegarde.
- `scripts/world/` : génération déterministe (WorldGen), Terrain3D, ciel, eau, streaming de végétation (MultiMesh, LOD),
  sites (villages/château/ruines), bâtiments procéduraux.
- `scripts/player`, `horse`, `npc`, `combat`, `rpg` (données objets/quêtes/dialogues), `ui`, `util`. `shaders/` : ciel, eau, herbe, feuillage.

## Remplacer les placeholders
- **Modèles** : dépose des `.glb` dans `assets/models/...` (ex. `buildings/house_1.glb` … `house_4.glb`) ; voir `scripts/util/asset_lib.gd`.
- **Textures terrain** : `assets/textures/terrain/{grass,rock,dirt,sand}/` avec `*_albedo`, `*_normal`, `*_rough` (PNG/JPG).
  Constante `FLIP_GREEN_FOR_OPENGL` dans `terrain_textures.gd` si les normales semblent inversées.
- **Audio** : le projet inclut des sons et musiques (ogg) générés par synthèse (CC0) dans `assets/audio/`
  (bruitages d'épée/arc/pas, vent, pluie, grillons, oiseaux, musique de jour et de nuit de style médiéval).
  Régénérables avec `python3 tools/generate_audio.py` (numpy, scipy, ffmpeg). Pour de vrais enregistrements,
  remplace les fichiers en gardant les mêmes noms (voir `audio_manager.gd` et `CREDITS.md`).

## Sources d'assets gratuits
Voir `CREDITS.md` (licences CC0 : Poly Haven, ambientCG, Quaternius, Kenney, KayKit ; Mixamo, Freesound, OpenGameArt : vérifier chaque licence).

## Graphismes : ce qui est inclus et addons possibles
Inclus (sans addon supplémentaire) : tonemapping ACES + étalonnage, SSAO/SSIL (qualité Haute+), ombres douces,
brouillard volumétrique (Ultra), TAA, reflets du ciel et éclats sur l'eau, feuillage irrégulier avec lumière à
contre-jour, herbe dense avec fleurs, variation de teinte du terrain et texture double échelle (Terrain3D).
Addons optionnels que tu peux ajouter toi-même (non testés ici : je n'ai pas pu les télécharger) :
- **ProtonScatter** (MIT) : placer à la main des objets (arbres, rochers) sur le terrain.
- **Sky3D** / **Cozy Weather** : ciel et météo plus avancés (à brancher à la place de `sky_controller.gd`).
- **Godot Foliage / Spatial Gardener** : peinture de végétation dans l'éditeur.
- Fait : bâtiments (`VillageKit`) et végétation (`NatureLib`) en Quaternius. Reste : personnages et cheval animés (déposer `player.glb`, `npc_*.glb`, `horse.glb`).


## Graphismes Quaternius (ajout)
- `scripts/world/village_kit.gd` assemble les maisons à partir des modules du Medieval Village MegaKit (`assets/models/village/`) ; château et ruines utilisent ses textures.
- `scripts/util/nature_lib.gd` + `shaders/leaves.gdshader` : arbres, rochers, buissons, fleurs (`assets/models/vegetation/`).
- Si ces dossiers sont supprimés, le jeu revient aux placeholders procéduraux.
- Premier lancement : Godot réimporte les assets (quelques minutes). Non testé en Forward+ ni mesuré en performances.

## Maisons enterables (ajout)
- `scripts/world/house_door.gd` : porte interactive ([E] ouvrir/fermer), bloque le passage quand elle est fermée.
- `scripts/world/loot_chest.gd` : coffres à fouiller ([E]), butin déterministe par identifiant, état sauvegardé dans `GameState.flags` (`chest_<maison>_c<n>`).
- `VillageKit` génère murs collisionnés avec ouverture de porte, sol, mobilier (lit, armoire, cheminée, table, tonneaux, caisses), lumière intérieure. L'étage n'est pas accessible (plafond à 3 m).
- HouseDoor/LootChest accèdent aux autoloads dynamiquement (ils sont compilés avant leur enregistrement).

## Personnages et cheval (ajout)
- `scripts/util/character_lib.gd` : charge les personnages KayKit (CC0) ; accessoires affichés par rôle, animations en boucle, animations d'arc importées, arc procédural. Joueur = Knight ; PNJ selon leur rôle (`Npc._look()`).
- `scripts/horse/horse_model.gd` : cheval procédural lissé (5 robes via `Horse.coat_index`), jambes à genoux articulés, selle et harnais. Le joueur monté joue `Sit_Chair_Idle` (réglage : `MOUNT_SIT_OFFSET` dans player.gd).
- Si `assets/models/characters/Knight.glb` est absent, retour aux capsules d'origine. Un `player.glb`/`npc_*.glb`/`horse.glb` déposé reste prioritaire.

## Intérieurs : vue 1re personne, herbe, caméra à cheval (ajout)
- `HouseInterior` (zone par maison) : en entrant, fondu noir de ~0,3 s puis vue 1re personne ; en sortant, retour en 3e personne. Plafond collisionné (on ne le traverse plus en sautant).
- `VillageLayout` : plan déterministe des maisons calculé dans `WorldGen` ; l'herbe n'est plus générée dans l'emprise des maisons (`WorldGen.in_house`).
- À cheval : la caméra se replace derrière le cheval au moment de monter, puis le suit quand on avance sans toucher la souris (`CameraRig.follow_heading`).

## Performance / petites configurations (ajout)
- **Détection automatique** au premier lancement (`GameSettings.auto_quality`) : renderer, type de GPU (intégré / dédié / logiciel) et nombre de cœurs -> préréglage Bas / Moyen / Élevé. Modifiable dans le menu pause ; un changement de version des préréglages relance la détection.
- **Résolution dynamique** (menu pause) : l'échelle de rendu 3D baisse quand les FPS passent sous 40 et remonte quand la machine souffle moins (FSR 1.0 en Forward+/Mobile).
- Réglages dérivés du préréglage : distance des ombres, taille d'atlas et nombre de cascades, qualité du filtre, SSAO, anisotropie, seuil des LOD de maillages (`mesh_lod_threshold`), densité des arbres, fleurs, distances de détail des arbres, brins par touffe d'herbe, particules de pluie, maillage et collisions du terrain.
- Herbe : 1 touffe sur 3 (plus grosse) au-delà de ~55 m ; 3 / 4 / 6 brins par touffe selon la qualité.
- Maisons : mesh extérieur avec LOD automatiques + mesh d'intérieur séparé (masqué au-delà de 70 m, sans ombres) ; précalcul des variantes pendant le chargement.
- PNJ : animations en pause au-delà de 55 m ; fenêtre en arrière-plan limitée à 15 FPS.
- F3 : affiche FPS, appels de dessin, primitives, mémoire, qualité et échelle de rendu courante.
- Conseil GPU ancien : lancer avec `--rendering-method mobile` (ou `gl_compatibility` si Vulkan indisponible).

### Mesures (rendu logiciel Mesa/llvmpipe, 320x180 : seuls les compteurs par image sont significatifs)
| Scène | Avant | Après |
|---|---|---|
| Village, Bas | 1 700 appels de dessin, 1,95 M triangles | **609**, **0,43 M** |
| Village, Moyen | (n/a) | 1 035, 1,28 M |
| Village, Élevé | 2 405, 2,95 M | 2 059, 2,11 M |
| Forêt, Bas | (n/a) | 241, 0,48 M |
| Forêt, Élevé | 966, 2,69 M | 955, 1,98 M |
Ces chiffres ne remplacent pas un test sur une vraie petite machine : utilise F3 en jeu.

### Corrections de bugs (ajout)
- Erreurs au lancement : `global_shader_parameter_get_list()` est réservé à l'éditeur (le garde-fou échouait et les variables étaient « ajoutées » deux fois).
- Coffres : après chargement d'une sauvegarde, leur état est relu (un coffre déjà ouvert restait ouvert/inutilisable).
- PNJ : ils ne choisissent plus de destination à l'intérieur d'une maison.

## Points d'intérêt (ajout)
19 lieux générés de façon déterministe (`WorldGen._define_pois`, types dans `WorldGen.POI_TYPES`), traités comme des sites (terrain aplani, pas d'arbres/herbe dans l'emprise, chargement par distance, découverte « Vous découvrez : … », flag `visited_<id>`) :
| Type | Nb | Contenu |
|---|---|---|
| Sanctuaire (au bord des routes) | 3 | [E] Prier : soins complets + régénération 1 min (1 fois/jour), bougies la nuit |
| Cercle de pierres | 3 | 9 menhirs + autel à runes lumineuses (la nuit) ; [E] toucher : légende + or + potion (1 fois) |
| Camp de voyageur / colporteur | 3 | tentes, feu, [E] se réchauffer (1 fois/jour) ; voyageur = indique un lieu non découvert (le note sur la carte), colporteur = boutique |
| Ferme abandonnée | 2 | maison du kit enterable (coffres de valeur), clôtures, puits, foin, charrette |
| Belvédère | 3 | plate-forme + escalier ; [E] longue-vue : révèle les lieux dans 520 m ; panneau indicateur |
| Cache enterrée | 3 | coffre de valeur à demi enterré (dalle gravée, pelle) |
| Repaire de bandits | 2 | tentes, 3 bandits, coffre de valeur |
- La carte (M) n'affiche un lieu qu'une fois découvert (icône + nom) ou repéré (« ? ») ; compteur « Lieux d'intérêt : n / 19 ».
- Récompenses d'exploration à 3, 6, 10, 15 et 19 lieux découverts (or).
- Code : `poi_builder.gd` (construction), `poi_object.gd` (interactions), dialogues du voyageur dans `dialogue_db.gd`, rosters dans `npc_db.gd`. Le cache du terrain est invalidé à chaque changement de relief (`CACHE_VERSION` = 3 depuis la V1.7).

## Jeu en ligne (connexion directe)
Le créateur de la partie l'**héberge sur son PC** (il joue aussi), en **TCP** (WebSocket). **Ni Steam, ni annuaire, ni LAN, ni UDP**, aucun add-on. Deux façons d'être joignable : **connexion directe** (`adresse:port`, avec redirection d'un port TCP ou VPN) ou **mode relais** : un petit serveur Node.js (`server/`, à héberger sur une machine publique) relaie les octets, tout le monde se connecte en sortie et **rien n'est à rediriger sur la box**. Détails : **`docs/ONLINE.md`** et **`server/README.md`**.
- **Code** : `scripts/net/net_manager.gd` (autoload `NetManager` : héberger / rejoindre, toutes les RPC), `scripts/net/relay_bridge.gd` (mode relais côté hôte), `server/relay.js` (le relais), `scripts/net/remote_player.gd` (avatars), `scripts/ui/connect_form.gd` + `online_menu.gd` / `join_panel.gd` / `invite_panel.gd` (écrans).
- **Menu principal > Jouer en ligne** : *Rejoindre* (adresse + mot de passe, 8 serveurs récents mémorisés), *Héberger* (nom, mot de passe optionnel, joueurs max, port TCP, graine), *Aide*.
- **En pleine partie, Échap** : **Inviter des joueurs** (la partie en cours devient une session hébergée, même monde / même graine ; affiche l'adresse à donner et permet de fermer la session) et **Rejoindre une partie** (la connexion est tentée *avant* de quitter la partie solo : en cas d'échec on reste dans son monde). La progression solo est sauvegardée dans l'emplacement « auto » avant.
- **Partagé** : positions/animations des joueurs (15 Hz, interpolées), personnage choisi, cheval des autres joueurs, heure et météo (autorité de l'hôte), PNJ hostiles (bandits : simulés par l'hôte, « marionnettes » chez les clients ; les coups des clients sont envoyés à l'hôte, qui renvoie la mort et les récompenses au tueur), chat (T / Entrée), liste des joueurs avec ping.
- **Local à chaque joueur** : inventaire, quêtes, coffres, portes, boutiques, villageois. La **sauvegarde est désactivée en ligne**. Les bandits déjà tués par l'hôte sont transmis aux joueurs qui le rejoignent.
- **Sécurité de base** : version / protocole / mot de passe / capacité vérifiés par l'hôte, éjection si pas de « hello » sous 6 s, anti-spam du chat, coups de PNJ validés (distance, cadence, plafond de dégâts), pseudos assainis.
- **Versions** : `PROTOCOL_VERSION` = 3, `GAME_VERSION` = « 1.7 » (le mode relais ne change pas le protocole de jeu) : les versions précédentes (ENet/UDP, Steam) ne sont pas compatibles.
- **Tests** : `res://tools/net_test.tscn` (unitaire), `cd server && npm test` (relais) et `tools/net_e2e.sh` (bout en bout réel en processus séparés : direct puis via le relais, sur 127.0.0.1). **Non testé** : redirection de port sur une vraie box, pare-feu, relais hébergé sur un vrai serveur, Internet réel.
- Limites : l'hôte est le serveur (s'il quitte, la session se ferme) ; par Internet, il doit rediriger un port TCP (ou passer par un VPN) ; pas de liste de parties publiques (il n'y a volontairement aucun annuaire : on rejoint avec une adresse ou un lien de relais).

## Mode histoire : « Le Corbeau d'Aldermere » (ajout)
17 quêtes (3 à l'origine + 14 nouvelles), des dialogues qui évoluent avec l'histoire, des objets à ramasser dans le monde, un choix moral avec deux fins.

**Intrigue principale** (HUD : ★, anneau doré sur la carte) :
Prologue *Les bandits des ruines* -> *Une lettre pour le château* -> I. *Les insignes du Corbeau* (Edmund) -> II. *Murmures à Ravenhollow* (Wulf) -> III. *Le registre du Corbeau* (repaire des bois, registre à fouiller) -> IV. *Trahison au château* (confrontation du seigneur Roderick : **choix** « Je ne dirai rien au village » ou « Les gens ont le droit de savoir ») -> V. *La chute du Corbeau* (Aubert, frère de Roderick, chef des Corbeaux : 260 PV, masque). Récompense finale selon le choix : 300 or + chevalière de Roderick (silence) **ou** 180 or + épée de la garde (vérité). Les rumeurs des villageois et des gardes, ainsi que les épilogues d'Aldric, Edmund et Roderick, changent selon l'avancée et la fin choisie.

**Quêtes annexes** : *Le tonneau de Tom* (chambre gratuite ensuite), *Un colis pour Lina* (livraison en 2 étapes), *Le pain de l'hiver* (3 sacs de grain dans les repaires), *Minerai pour la forge* (4 minerais dans les ruines ; -20 % chez Gareth), *Fleurs de lune* (Mara ; fleurs visibles **la nuit** près des cercles de pierres ; +10 vie max), *Les cachettes du contrebandier* (Wulf ; marque les caches sur la carte), *Le pèlerinage* (nouveau PNJ frère Anselme à Stonefield ; visiter les sanctuaires ; +20 vie max).

**Mécanismes ajoutés**
- Quêtes : prérequis (`requires`), chapitres annoncés, récompenses par choix (`rewards_by_flag`), bonus de vie max (`max_hp`), objets rendus à l'étape (`take_items`), cible déjà tuée détectée, suivi de 3 quêtes dans le HUD (panneau sous l'horloge, quêtes masquables depuis l'onglet Quêtes), objectif `craft` (forger un objet), marqueurs d'objectif sur la carte (`QuestManager.objective_sites`).
- Objets de quête (`QuestPickup`, définis dans `QuestDB.PICKUP_DEFS`) : visibles seulement quand la quête est active ; ramassés une fois (flag `qp_<id>`).
- Dialogues : constructeur générique (`DialogueDB.GIVERS` : offre / rappel / remise de quête par PNJ), actions combinables (`set_flag`, `give_gold`, `give_item`, `reveal_poi`, séparées par `|`).
- Ajouter une quête : l'écrire dans `QuestDB._build`, l'ajouter à `GIVERS` du PNJ concerné (et à `PICKUP_DEFS` s'il y a des objets). Les lieux de l'intrigue s'adaptent à la graine du monde (repères de repli sur les ruines).

## Histoire principale : « Les Veilleurs de l'Aube » (ajout)
5 quêtes principales (★, en or dans le journal) racontent le réveil et la chute du Roi Pâle de Vaelmor ; les 17 quêtes de « Le Corbeau d'Aldermere » sont désormais des **quêtes secondaires**. Onze cinématiques (caméra, sous-titres, fondus, lumière, météo) accompagnent l'histoire : Espace / Entrée / clic = suivant, Échap = passer ; désactivées en ligne. Détails, lore et ajout de scènes : `docs/HISTOIRE.md`. Ce contenu n'a pas pu être testé dans Godot lors de sa rédaction.

### Navigation des PNJ (ajout)
Chaque lieu (villages, château, camps, ruines, repaires, fermes…) a son **NavigationMesh**, construit en tâche de fond au chargement du lieu (`SiteManager._bake_navmesh` : sol = relief du terrain, obstacles = colliders statiques du lieu). Les PNJ suivent des chemins sur ce navmesh (`Npc._nav_target_dir`) et contournent les bâtiments. Hors navmesh (routes entre lieux) ou avant la fin du bake, ils utilisent une navigation locale par rayons (`Npc._steer`). Un PNJ bloqué plus de 5 s traverse 1,5 s pour ne jamais rester coincé.

## Menu, minage et forge

- **Menu à onglets** (`GameMenu`) : *Carte* (M / Verr. Maj.), *Quêtes* (J), *Inventaire* (I / Tab). La même touche referme, une autre change d'onglet. L'onglet Quêtes liste les quêtes **actives** (étapes, bouton suivre / masquer dans le HUD), **disponibles** (qui les propose et où) et **terminées**.
- **Minage** (`OreVein`) : des veines de fer et de charbon se trouvent dans les ruines, les repaires de bandits, les belvédères et les fermes abandonnées. Il faut une **pioche** (donnée par la quête *Minerai pour la forge*, ou achetée chez Gareth / Otto). 4 coups par veine, qui se reconstitue 3 jours plus tard.
- **Forge de Gareth** (dialogue > « Utiliser la forge ») : fondre des lingots (2 minerais + 1 charbon), forger flèches, épée de fer, cotte de mailles ; épée d'acier et armure de plates déblocables par quêtes. Recettes dans `scripts/rpg/recipe_db.gd`.
- **Quêtes du forgeron** : *Minerai pour la forge* > *Les premiers lingots* > *Le chef-d'œuvre de Gareth* (récompense : la *Lame de Gareth*).

## Finitions : contrôles, manette, astuces

- **Manette** : stick gauche = déplacement, stick droit = caméra, A saut, X interagir, B marcher lentement, Y soin, RT attaquer, LT viser, croix = armes / cheval, Back inventaire, RB quêtes, R3 carte, Start pause. Les menus restent à la souris pour l'instant.
- **Remappage** (`Pause > Contrôles`, `ControlsPanel`) : clavier/souris et manette séparés, détection des conflits (la touche est retirée de l'ancienne action), réinitialisation, sauvegarde dans `user://bindings.cfg` (seuls les écarts sont stockés). Table des actions : `scripts/autoload/input_setup.gd`.
- **Astuces** (`HintManager`) : conseils contextuels affichés une seule fois (déplacement, interaction, quêtes, combat, pioche, cheval, nuit), qui citent les touches *actuelles*. Désactivables ou réinitialisables dans `Pause > Options`.

## Lieux vivants et événements du monde

Sept lieux d'intérêt à part (générés, positions déterministes selon la graine ; voir `WorldGen.POI_TYPES`, `WorldState`, `WorldEvents`, `LandmarkBuilder`) dont l'état change au fil des jours et des actions du joueur :

- **Mine de Hautepierre** : éboulée au départ. Quête *Rouvrir la mine* : galerie rouverte, 3 veines de plus, et la forge de Gareth reçoit du fer chaque jour.
- **Chantier de Saint-Éloi** : finance trois étapes (120 / 250 / 420 or), les ouvriers avancent 2 jours après chaque paiement : piquets > fondations > murs > chapelle terminée (prière quotidienne, +15 vie max la première fois).
- **Relais du Gué** : une caravane de marchands s'installe 2 jours sur 6 (jours 3-4, 9-10...) avec un stock rare.
- **Champ de la Dernière Lance** : 5 insignes à retrouver pour le sergent Hilaire, feux follets la nuit.
- **Moulin de Perrin** : ailes brisées jusqu'à la quête *Les ailes du moulin* (3 lingots) ; ensuite les marchands reçoivent du pain chaque jour.
- **Poste de la Garde du Val** : attaqué par 4 bandits le soir du jour 8. Si tu les tues, le poste est sauvé (récompense de la capitaine) ; sinon il tombe 2 jours plus tard, et peut être repris.
- **Champ de Foire** : foire de 2 jours tous les 8 jours (jours 5-6, 13-14...), avec étals, bouffon et roue de la fortune.

Les annonces s'affichent en « Nouvelles du royaume ». Tout l'état est dans `GameState.flags` (sauvegardé).

## Pêche (ajout)

- **Coins de pêche** : ~24 pontons déterministes le long de la rivière (`scripts/world/fishing_manager.gd`, streaming autour du joueur ; hors gués et hors villages). `[E]` lance la ligne, attends que le flotteur plonge (« Ça mord ! »), puis `[E]` à nouveau dans la seconde qui suit pour ferrer. Trop tôt = ligne ramenée, trop tard = poisson échappé ; s'éloigner de plus de 7 m ramène aussi la ligne.
- **Canne à pêche** (`fishing_rod`, 30 or) : en vente chez Tom, Wulf et Lina. Les anciennes sauvegardes la reçoivent une fois en stock (migration dans `ItemDB.get_stock`).
- **Poissons** : truite, carpe, brochet (consommables qui soignent) et **carpe dorée** (très rare, 150 or). L'aube/le crépuscule et la pluie raccourcissent l'attente ; la truite mord plus à l'aube, le brochet et la carpe dorée plus à la tombée de la nuit (`FishingSpot.roll_fish`).
- **Quête annexe** « La truite du banquet » (Tom, Aldermere) : 3 truites -> 70 or, 2 fromages, 1 potion.
- **Carnet** : `GameState.flags["fish_caught"]` / `["fish_record"]` (sauvegardés) ; paliers à 10, 25 et 50 prises (récompense en or, `FishingSpot.MILESTONES`).
- Test : ces scripts ont été chargés et exécutés en headless sous Godot 4.7.1 (cycle de pêche, quête, stock, placement). Le rendu (ponton, flotteur, fil) n'a pas été vu à l'écran.

## Discord Rich Presence (ajout)

- Pendant la partie, le profil Discord du joueur affiche « Joue à Open World Médiéval », avec le lieu (`À Aldermere`...), le mode (`Partie solo` / `En ligne : N joueurs`) et le temps écoulé. Mise à jour toutes les 15 s au plus.
- Autoload `DiscordPresence` (`scripts/autoload/discord_presence.gd`) + addon pur GDScript `addons/discord_rich_presence` (MIT, [SlayHorizon](https://github.com/SlayHorizon/discord-rich-presence-godot), aucune DLL).
- **Configuration** : créer une application sur <https://discord.com/developers/applications> (son nom est celui affiché par Discord), copier son *Application ID* dans `APP_ID` (ou dans la variable d'environnement `DISCORD_APP_ID`). Sans ID, la fonction est inactive. Image facultative : art asset `logo` (Rich Presence > Art Assets).
- Fonctionne avec l'app Discord de bureau lancée (Windows, macOS, Linux via `nc`) ; sans Discord ou sur Web / mobile / headless, ne fait rien.
- Test : non lancé dans Godot (pas d'éditeur disponible ici), à vérifier en jeu.

## Donjons, ruines antiques et cheval amélioré (ajout)

- **3 ruines antiques** (`ancient`) : Temple effondré d'Ormeval, Tour du Veilleur déchue, Chapelle des Lames oubliées. Colonnes brisées, autel, runes lumineuses la nuit, un coffre de valeur et 2-3 pillards qui campent au sud.
- **2 donjons** (`dungeon`) : Donjon de Morgrave et Donjon des Cendres. Enceinte avec porte au sud, quatre tours, donjon central (2 coffres de **palier 2**), 5 brigands et un chef (`boss_...`, 200 PV). Constructeur : `scripts/world/dungeon_builder.gd`. Placés de façon déterministe par `WorldGen.POI_TYPES` (ajoutés en fin de liste : les lieux existants ne bougent pas), visibles sur la carte, cités par les PNJ d'aventure. Palier d'exploration supplémentaire à 31 lieux (+1200 or).
- **Éclat de relique** (`relic_shard`) : butin des coffres des ruines (parfois) et des donjons (toujours).
- **Menu du cheval** : touche `K` (manette : LB, modifiable dans Pause > Contrôles), en selle ou à moins de 12 m de la monture. Trois améliorations payées en or **et** en objets (`scripts/horse/horse_upgrades.gd`, interface `scripts/ui/horse_panel.gd`) :
  - Fers renforcés (5 niveaux, +6 % de vitesse) : 100 or × niveau + lingots de fer ;
  - Ration de l'écuyer (5 niveaux, endurance) : 70 or × niveau + pommes ;
  - Sabots dressés (3 niveaux, +8 % de saut) : 150 or × niveau + éclats de relique.
  Niveaux sauvegardés dans `GameState.flags["horse_up"]`.
- Test : non lancé dans Godot (pas d'éditeur disponible ici). À vérifier en jeu : placement des 5 sites (une graine peut en refuser un si le terrain est trop accidenté), collisions des murs, rendu des lumières.

## V1.3 et V1.4 : saisons, vie des PNJ, agriculture, cuisine, économie (ajout)
Saisons de 12 jours (feuillage, neige, jours longs/courts, température), météo améliorée (neige, brume, rafales), PNJ qui s'abritent, saluent et bavardent ; champs de 6 parcelles par village (semer / récolter selon la saison), cuisine avec effets temporaires, économie dynamique (saisons, événements, offre et demande). Détails, limites et test : **`docs/VERSIONS.md`**. Test : `godot --headless --path . res://tools/v13_v14_test.tscn`. Rendu non vérifié à l'écran.

## V1.5 : domaine, mémoire des PNJ, fêtes saisonnières, nouvelles régions
Acheter une terre à Edmund (600 or) et y construire maison, jardin, poulailler, verger, cuisine et forge ; des PNJ qui se souviennent de vos actes (prix, accueil, refus) ; quatre fêtes saisonnières avec étals et concours ; trois régions à l'ambiance distincte (marais, landes, vallée gelée) avec ressources à cueillir. Les régions n'agrandissent pas la carte, elles la différencient. Détails dans **`docs/VERSIONS.md`**. Rendu non vérifié à l'écran.

## V1.6 : exploration sous-marine, compagnons PNJ
Plonger dans la rivière (souffle, nage, épaves avec coffres et trouvailles uniques) et recruter jusqu'à deux compagnons (Maëlle, Oswin, Isolde) qui suivent, combattent et racontent leur histoire en trois chapitres. Détails et limites dans **`docs/VERSIONS.md`**. Rendu non vérifié à l'écran.

## V1.7 : monde agrandi, mer et village portuaire
Monde de 3072 m avec la mer au sud et à l'est, rivière qui se jette dans la mer, village portuaire **Port-Sel** (pontons, bateaux, phare, pêche en mer, marchands) et épaves au large. Le premier lancement est plus long (terrain 1,8 fois plus grand, cache `user://` régénéré). Détails, compatibilité (nouvelle partie recommandée) et limites dans **`docs/VERSIONS.md`**. Rendu non vérifié à l'écran.


## V2.1 — Profondeur RPG

- **Arbre de compétences** (touche `C`) : XP via quêtes, combats, forge et décisions ; 12 compétences en 3 branches (Guerrier, Chasseur, Meneur).
- **Réputation par faction** (menu, onglet Factions) : Villages, Couronne, Port-Sel, Guilde des forgerons. Elle change les prix et ouvre des choix de dialogue.
- **Journal des décisions** (menu, onglet Journal).
- **Dialogues conditionnels** : Aldric, Edmund, Gareth, Aldous et Maëlis ont chacun une affaire à trancher, avec des réponses verrouillées par la réputation, les compétences, l'or ou les objets.
- **Arbre de technologie du forgeron** (Gareth > Utiliser la forge > Arbre de technologie) : 8 technologies, 10 nouvelles armes.
- Test : `godot --headless --path . res://tools/v21_test.tscn`
