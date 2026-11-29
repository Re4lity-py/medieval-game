#!/usr/bin/env bash
# Test de bout en bout du jeu en ligne, en vrai : processus Godot hôte + clients (+ relais Node.js pour le 2e scénario).
#   1) connexion DIRECTE en TCP sur 127.0.0.1
#   2) via le RELAIS Node.js (server/relay.js) : l'hôte et les clients se connectent tous en sortie au relais
# Usage : GODOT=/chemin/vers/godot tools/net_e2e.sh   (le scénario 2 demande node et « npm install » dans server/)
set -u
GODOT="${GODOT:-godot}"
PORT="${PORT:-24993}"
RELAY_PORT="${RELAY_PORT:-24994}"
cd "$(dirname "$0")/.."
LOG=$(mktemp -d)
run() { "$GODOT" --headless --path . res://tools/net_e2e.tscn -- "$@" 2>&1 | grep -E "^  (ok|FAIL)|RESULTAT|HOST_READY"; return "${PIPESTATUS[0]}"; }
FAIL=0

echo "######## 1) connexion directe (TCP)"
"$GODOT" --headless --path . res://tools/net_e2e.tscn -- host "$PORT" 20 > "$LOG/host1.log" 2>&1 &
HOST=$!
for _ in $(seq 1 60); do grep -q HOST_READY "$LOG/host1.log" 2>/dev/null && break; sleep 0.5; done
echo "== client, mauvais mot de passe"; run client "$PORT" mauvais "refus:Mot de passe incorrect" || FAIL=1
echo "== client, bon mot de passe";     run client "$PORT" secret ok || FAIL=1
wait $HOST || FAIL=1
echo "== hôte"; grep -E "^  (ok|FAIL)|RESULTAT" "$LOG/host1.log"

if command -v node >/dev/null 2>&1 && [ -d server/node_modules/ws ]; then
  echo; echo "######## 2) via le relais Node.js (rien à rediriger)"
  PORT=$RELAY_PORT HOST=127.0.0.1 node server/relay.js > "$LOG/relay.log" 2>&1 &
  RELAY=$!
  for _ in $(seq 1 20); do grep -q "Relais pret" "$LOG/relay.log" 2>/dev/null && break; sleep 0.3; done
  "$GODOT" --headless --path . res://tools/net_e2e.tscn -- host 24995 25 "ws://127.0.0.1:$RELAY_PORT" > "$LOG/host2.log" 2>&1 &
  HOST=$!
  for _ in $(seq 1 60); do grep -q HOST_READY "$LOG/host2.log" 2>/dev/null && break; sleep 0.5; done
  LINK=$(grep -m1 "^SHARE " "$LOG/host2.log" | cut -d' ' -f2)
  echo "lien de partie : ${LINK:-<aucun>}"
  if [ -z "$LINK" ]; then FAIL=1; else
    echo "== client via le relais, mauvais mot de passe"; run client 0 mauvais "refus:Mot de passe incorrect" "$LINK" || FAIL=1
    echo "== client via le relais, bon mot de passe";     run client 0 secret ok "$LINK" || FAIL=1
  fi
  echo "== client via le relais, code inconnu"; run client 0 secret "refus:Impossible de joindre" "ws://127.0.0.1:$RELAY_PORT/ZZZZZZ" || FAIL=1
  wait $HOST || FAIL=1
  echo "== hôte"; grep -E "^  (ok|FAIL)|RESULTAT" "$LOG/host2.log"
  kill $RELAY 2>/dev/null
else
  echo "(scénario relais ignoré : node ou server/node_modules absent)"
fi

rm -rf "$LOG"
if [ $FAIL -eq 0 ]; then echo "E2E : PASS"; exit 0; fi
echo "E2E : ECHEC"; exit 1
