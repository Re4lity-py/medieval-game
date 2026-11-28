# Jeu en ligne : connexion directe au PC de l'hôte

Pas de Steam, pas de serveur maître, pas d'annuaire, pas de découverte LAN, **pas d'UDP**.
Le joueur qui crée la partie l'**héberge sur son PC** (il joue aussi) et les autres s'y connectent **directement**, en **TCP** (WebSocket, `WebSocketMultiplayerPeer` de Godot). Aucun add-on à installer.

## Héberger
- **Menu principal > Jouer en ligne > Héberger**, ou en pleine partie **Échap > Inviter des joueurs** (la partie en cours devient la session ; la progression solo est d'abord sauvegardée).
- Choisissez nom, mot de passe (optionnel), joueurs max, **port TCP** (défaut `24565`).
- Une fois la session ouverte, Échap > Inviter affiche l'adresse à donner (bouton « Copier l'adresse »).

## Se faire rejoindre
| Situation | Adresse à donner | À faire |
|---|---|---|
| Même réseau / VPN (Tailscale, ZeroTier, Radmin...) | adresse privée de l'hôte (affichée dans Inviter) | rien |
| Par Internet | IP publique de l'hôte (affichée dans Inviter) + port | **rediriger le port TCP** choisi de la box vers le PC de l'hôte, autoriser le pare-feu |

L'IP publique est cherchée par un simple GET HTTPS sur `https://api.ipify.org` (constante `NetManager.IP_LOOKUP_URL`) ; c'est facultatif et ne sert qu'à l'afficher. Si la recherche échoue, donnez votre IP publique à la main. Une adresse IPv6 ou un nom de domaine fonctionnent aussi (`[2001:db8::1]:24565`, `jeu.exemple.org`).

## Rejoindre
**Jouer en ligne > Rejoindre** (écran titre) ou **Échap > Rejoindre une partie** : saisissez `adresse:port` (le port est facultatif, défaut `24565`) et le mot de passe si l'hôte en a mis un. Les 8 derniers serveurs sont mémorisés. En pleine partie, la connexion est tentée **avant** de quitter la partie solo : en cas d'échec vous restez dans votre monde.

## Code
| Fichier | Rôle |
|---|---|
| `scripts/net/net_manager.gd` (autoload `NetManager`) | héberger / rejoindre (WebSocket), RPC de jeu (joueurs, PNJ, météo, chat, ping), adresses |
| `scripts/net/remote_player.gd` | avatars des autres joueurs |
| `scripts/ui/connect_form.gd` | formulaire « adresse + récents + mot de passe » partagé |
| `scripts/ui/online_menu.gd`, `join_panel.gd`, `invite_panel.gd` | écrans |

## Tests
- `godot --headless --path . res://tools/net_test.tscn` : adresses, ouverture réelle du port TCP, port déjà pris, hôte absent.
- `GODOT=/chemin/godot tools/net_e2e.sh` : **bout en bout réel** — un processus hôte et deux processus clients se connectent en TCP sur 127.0.0.1 (mauvais mot de passe refusé, bon mot de passe accepté, graine reçue, chat reçu par l'hôte).

Non testé ici : la redirection de port sur une vraie box, le pare-feu Windows et la connexion à travers un vrai Internet (seul le bouclage local 127.0.0.1 a pu être essayé).
