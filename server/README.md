# Relais du jeu en ligne (Node.js)

Petit serveur qui permet de jouer **sans rediriger de port sur la box**. Ce n'est pas un serveur de jeu : l'hôte garde son PC comme serveur, le relais ne fait que faire passer les octets entre l'hôte et ses joueurs. Tout le monde (hôte compris) se connecte **en sortie** vers le relais.

**Important : le relais doit tourner sur une machine joignable depuis Internet** (un petit VPS, un hébergeur type Fly.io / Render / Railway, etc.). S'il tourne sur ton PC derrière ta box, il faut de nouveau rediriger son port : on retombe sur le problème de départ. Il n'y a pas de liste de parties : on rejoint avec un lien `wss://relais/CODE` que l'hôte donne à ses amis.

## Lancer
```bash
cd server
npm install
npm start                # écoute sur 0.0.0.0:8080
```
Ou avec Docker : `docker build -t jeu-relais server && docker run -p 8080:8080 jeu-relais`.

Dans le jeu, l'hôte renseigne le champ **Relais** (Héberger / Inviter) : `ws://IP_DU_SERVEUR:8080` (ouvrir le port 8080 TCP sur le serveur), ou `wss://relais.exemple.org` si le serveur est derrière HTTPS. Le jeu affiche ensuite le lien à donner (`wss://relais.exemple.org/AB3K9Q`) ; les joueurs le collent dans **Rejoindre**.

### Sur Fly.io
Le dépôt contient déjà `Dockerfile`, `.dockerignore` et `fly.toml` à la racine (le contexte de build ne contient que le relais, pas les assets du jeu).
```bash
fly launch --copy-config --no-deploy   # garde fly.toml ; changez `app` si le nom est pris
fly scale count 1                      # UNE seule machine : les parties vivent en mémoire
fly deploy
```
Ou depuis le tableau de bord Fly (« Launch from GitHub ») : il lit le `Dockerfile` et le `fly.toml` de la racine. Le relais est alors joignable en `wss://NOM-DE-VOTRE-APP.fly.dev` (HTTPS fourni par Fly) : c'est ce qu'il faut mettre dans le champ **Relais** du jeu. `auto_stop_machines = "off"` est voulu : une machine arrêtée ferait tomber les parties en cours. Région : `cdg` (Paris) par défaut, changez `primary_region` si vos joueurs sont ailleurs.

### HTTPS / `wss://` (recommandé)
Sans HTTPS, le trafic (dont le mot de passe de la partie) circule en clair entre les joueurs et le relais. Avec Caddy, c'est une ligne de config (certificat automatique) :
```
relais.exemple.org {
    reverse_proxy localhost:8080
}
```
Les hébergeurs de type PaaS fournissent déjà le `wss://`. Derrière un proxy, mettez `TRUST_PROXY=1` pour que les limites par IP voient la vraie adresse des joueurs.

## Réglages (variables d'environnement)
| Variable | Défaut | Rôle |
|---|---|---|
| `PORT` / `HOST` | `8080` / `0.0.0.0` | écoute |
| `MAX_SESSIONS` | `200` | parties simultanées |
| `MAX_PER_SESSION` | `16` | joueurs par partie |
| `MAX_PER_IP` | `20` | connexions simultanées par IP |
| `MAX_MESSAGE` | `1048576` | taille maximale d'un message (octets) |
| `HOST_TOKEN` | *(vide)* | si défini, seuls les hôtes qui présentent `?token=...` peuvent créer une partie (pour un relais privé) |
| `TRUST_PROXY` | `0` | `1` : lire l'IP dans `X-Forwarded-For` |

`GET /health` répond `{"ok":true,"sessions":N}` (pour les sondes des hébergeurs).

## Protocole (pour info)
- Hôte : `ws(s)://relais/host` → `{"t":"hosted","code":"AB3K9Q"}` ; puis `{"t":"open","id":N}` / `{"t":"close","id":N}` (texte) pour chaque joueur, et des messages binaires = 4 octets d'id (uint32 gros-boutiste) + paquet, dans les deux sens. L'hôte peut expulser avec `{"t":"close","id":N}`.
- Joueur : `ws(s)://relais/join?code=AB3K9Q` ou `ws(s)://relais/AB3K9Q`. Les messages passent tels quels.
- Quand l'hôte part, la partie disparaît et ses joueurs sont déconnectés. Le code est tiré au hasard côté relais (6 caractères sans 0/O/1/I).

## Tests
`npm test` (protocole du relais seul) ; `tools/net_e2e.sh` à la racine du projet fait le test complet avec Godot (hôte + clients) à travers le relais.
