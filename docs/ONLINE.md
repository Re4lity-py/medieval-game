# Jeu en ligne : le PC de l'hôte est le serveur

Pas de Steam, pas d'annuaire, pas de découverte LAN, **pas d'UDP**.
Le joueur qui crée la partie l'**héberge sur son PC** (il joue aussi), en **TCP** (WebSocket, `WebSocketMultiplayerPeer` de Godot). Aucun add-on à installer. Deux façons d'être joignable :
1. **Connexion directe** : les joueurs se connectent à `adresse:port` (il faut rediriger un port TCP sur la box, ou utiliser un VPN).
2. **Mode relais** : un petit serveur Node.js (`server/`) hébergé sur une machine publique relaie les octets ; tout le monde se connecte **en sortie** et **rien n'est à rediriger**. Voir `server/README.md`.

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

## Mode relais (sans toucher à la box)
1. Quelqu'un héberge `server/relay.js` sur une machine joignable depuis Internet (VPS, PaaS... ; voir `server/README.md`), idéalement en `wss://`.
2. L'hôte renseigne le champ **Relais** en créant la partie (ex. `wss://relais.exemple.org`). Son serveur de jeu local n'écoute alors que sur `127.0.0.1` ; le jeu ouvre une connexion sortante vers le relais, qui renvoie un code.
3. Le jeu affiche le **lien à donner** (`wss://relais.exemple.org/AB3K9Q`) ; les joueurs le collent dans **Rejoindre**. Le relais ne connaît pas le jeu : le mot de passe, les versions et les limites de joueurs sont toujours vérifiés par l'hôte.
4. Si le relais est injoignable ou tombe, la session se ferme et la partie continue en solo (message à l'écran).

Limites : il faut un relais public (ce n'est pas gratuit à héberger partout) ; le trafic passe par lui (latence en plus, et lisible par son opérateur si ce n'est pas du `wss://`).

## Rejoindre
**Jouer en ligne > Rejoindre** (écran titre) ou **Échap > Rejoindre une partie** : saisissez `adresse:port` (le port est facultatif, défaut `24565`) **ou un lien de relais**, et le mot de passe si l'hôte en a mis un. Les 8 derniers serveurs sont mémorisés. En pleine partie, la connexion est tentée **avant** de quitter la partie solo : en cas d'échec vous restez dans votre monde.

## Code
| Fichier | Rôle |
|---|---|
| `scripts/net/net_manager.gd` (autoload `NetManager`) | héberger / rejoindre (WebSocket), RPC de jeu (joueurs, PNJ, météo, chat, ping), adresses |
| `scripts/net/relay_bridge.gd` | mode relais : relie le serveur local de l'hôte au relais (un client local par joueur) |
| `server/relay.js` | le relais Node.js (hébergé à part) |
| `scripts/net/remote_player.gd` | avatars des autres joueurs |
| `scripts/ui/connect_form.gd` | formulaire « adresse + récents + mot de passe » partagé |
| `scripts/ui/online_menu.gd`, `join_panel.gd`, `invite_panel.gd` | écrans |

## Tests
- `godot --headless --path . res://tools/net_test.tscn` : adresses, ouverture réelle du port TCP, port déjà pris, hôte absent.
- `cd server && npm test` : le protocole du relais seul.
- `GODOT=/chemin/godot tools/net_e2e.sh` : **bout en bout réel** en processus séparés — (1) hôte + clients en TCP direct, (2) hôte + clients **à travers le relais Node.js** (mauvais mot de passe refusé, bon mot de passe accepté, graine reçue, chat reçu par l'hôte, code de relais inconnu refusé).

Non testé ici : la redirection de port sur une vraie box, le pare-feu Windows, un relais hébergé sur un vrai serveur avec `wss://` et la connexion à travers un vrai Internet (seul le bouclage local 127.0.0.1 a pu être essayé).
