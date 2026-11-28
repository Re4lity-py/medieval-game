# Jeu en ligne avec Steam (GodotSteam)

Le multijoueur de ce jeu passe **uniquement par Steam**, sur le même principe que le projet `Nalooff/spacegame` :

- **lobbys Steam** pour trouver / créer une partie (liste publique ou « amis seulement ») ;
- **relais Steam** (SteamNetworkingSockets, via GodotSteam MultiplayerPeer) pour jouer : **aucun port à ouvrir, aucun UPnP, aucune adresse IP à échanger** ;
- **liste d'amis Steam** : « Rejoindre la partie » et overlay d'invitation ;
- **ni LAN, ni serveur maître, ni UDP direct** : tout cela a été supprimé (`lan_discovery.gd`, `lobby_client.gd`, `server/`).

Sans les add-ons ou sans client Steam, le jeu se lance et se joue normalement en solo ; les boutons en ligne sont grisés et expliquent pourquoi.

## Ce qu'il y a dans le projet

| Fichier | Rôle |
|---|---|
| `scripts/net/steam_backend.gd` (`SteamBackend`) | **Le seul fichier qui parle aux add-ons** (appels écrits en chaînes : `api.call("createLobby", ...)`), donc le projet compile avec ou sans eux. Si un add-on change un nom, c'est le seul fichier à corriger. |
| `scripts/net/net_manager.gd` (autoload `NetManager`) | Hôte / client, RPC de jeu (joueurs, PNJ, météo, chat), ping, invitations. Utilise le peer Steam comme n'importe quel `MultiplayerPeer`. |
| `scripts/ui/lobby_list.gd` | Liste de lobbys + mot de passe + « Rejoindre » (menu principal et menu pause). |
| `scripts/ui/online_menu.gd`, `join_panel.gd`, `invite_panel.gd` | Écrans : Jouer en ligne, Rejoindre, Inviter. |
| `tools/net_test.tscn` | Test de notre côté contre un **faux Steam**. |

## Mise en route

1. **Steamworks** : créez l'application (vous obtenez un App ID). Pendant le développement, utilisez l'App ID **480** (« Spacewar », l'application de test de Valve) : c'est la valeur par défaut de `SteamBackend.APP_ID`. Changez-la quand vous avez votre propre App ID.
2. **Add-ons** dans `res://addons/` (prenez la version qui correspond à votre version de Godot, ici 4.7) :
   - **GodotSteam (GDExtension)** : enregistre le singleton `Steam` ;
   - **GodotSteam MultiplayerPeer** : enregistre la classe `SteamMultiplayerPeer`.

   D'après la documentation de `spacegame` : le dépôt GitHub `GodotSteam/GodotSteam` n'est plus qu'un panneau indicateur, le projet est sur **Codeberg** (https://codeberg.org/godotsteam/godotsteam), la doc et les téléchargements sur https://godotsteam.com ; le MultiplayerPeer est sur GitHub (`GodotSteam/multiplayerpeer`) avec ses fichiers précompilés dans les releases. Les deux sont aussi dans l'Asset Library de Godot (cherchez « GodotSteam »). Redémarrez l'éditeur ensuite. Vérification : `Engine.has_singleton("Steam")` et `ClassDB.class_exists("SteamMultiplayerPeer")` doivent être vrais (c'est exactement ce que teste `SteamBackend.is_available()`).
3. **`steam_appid.txt`** : un fichier texte contenant uniquement votre App ID (480 pour tester), à côté de l'éditeur / de l'exécutable exporté, pour lancer le jeu hors de Steam. Ne l'expédiez pas dans la version finale (Steam fournit l'ID). Il est ignoré par git.
4. Lancez le **client Steam**, connectez-vous, lancez le jeu : le menu affiche « Steam : <votre pseudo> ». Créez un lobby ; un second PC avec **un autre compte Steam** (ou un ami) le voit et le rejoint.
5. **Publication** : SteamPipe (`steamcmd` + script `.vdf`) ; incluez avec l'exécutable la bibliothèque Steam redistribuable fournie par l'add-on (la doc de l'add-on liste les fichiers pour Windows / Linux / macOS).

## Comment ça se passe en jeu

- **Créer** (menu principal ou Échap > Inviter) : Steam crée un lobby (public = type « public », sinon « amis seulement »), le jeu y inscrit nom, version, graine, mot de passe (oui/non), nombre de joueurs, puis démarre l'hôte (`SteamMultiplayerPeer.create_host(0)`). La présence enrichie `connect` permet « Rejoindre la partie » chez vos amis.
- **Rejoindre** : `joinLobby` puis `SteamMultiplayerPeer.create_client(<id Steam du propriétaire du lobby>, 0)`. L'hôte vérifie ensuite version, protocole, mot de passe et capacité (message d'erreur clair en cas de refus). Délai de connexion : 25 s.
- **Mot de passe** : vérifié par l'hôte ; la liaison Steam est chiffrée par le relais.
- **Invitations** : un ami clique sur « Rejoindre la partie » (jeu ouvert) ou lance le jeu par l'invitation (`+connect_lobby <id>`) : son lobby apparaît en tête de la liste, sélectionné. Un lobby « amis seulement » ne se trouve que par ce chemin.
- **Fermeture** : l'hôte qui quitte ferme le lobby ; les clients reviennent au menu avec « L'hôte a fermé la partie. ».

## Ce qui est testé, et ce qui ne l'est pas

`godot --headless --path . res://tools/net_test.tscn` passe (29 vérifications) : disponibilité sans add-ons, ordre des appels Steam, données du lobby, filtres de liste, parsing des fiches, hôte, client, refus (plein / inexistant), échec de création, délai dépassé, invitations.

**Non vérifié ici** (pas de vrais add-ons ni de vrai client Steam dans l'environnement de développement) : les noms et signatures exacts de GodotSteam à votre version, la création de lobbys et la connexion par relais sur le vrai Steam, les invitations d'amis, et le comportement des modes de transfert RPC (`unreliable_ordered`, etc.) sur `SteamMultiplayerPeer`. Les appels utilisés sont `steamInitEx`, `run_callbacks`, `createLobby`, `setLobbyData` / `getLobbyData`, `setLobbyJoinable`, `addRequestLobbyList*Filter`, `requestLobbyList`, `joinLobby`, `leaveLobby`, `getLobbyOwner`, `getNumLobbyMembers`, `getLobbyMemberLimit`, `setRichPresence`, `activateGameOverlayInviteDialog`, les signaux `lobby_created`, `lobby_match_list`, `lobby_joined`, `join_requested`, et `SteamMultiplayerPeer.create_host(0)` / `create_client(id, 0)`. Si quelque chose diffère, l'erreur pointera sur `steam_backend.gd`.
