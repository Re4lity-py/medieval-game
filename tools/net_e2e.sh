#!/usr/bin/env bash
# Test de bout en bout du jeu en ligne : un hôte et trois clients (bon mot de passe, mauvais mot de passe, partie pleine)
# se connectent réellement en TCP sur 127.0.0.1. Usage : GODOT=/chemin/vers/godot tools/net_e2e.sh
set -u
GODOT="${GODOT:-godot}"
PORT="${PORT:-24993}"
cd "$(dirname "$0")/.."
run() { "$GODOT" --headless --path . res://tools/net_e2e.tscn -- "$@" 2>&1 | grep -E "^  (ok|FAIL)|RESULTAT|HOST_READY"; return "${PIPESTATUS[0]}"; }

echo "== hôte"
"$GODOT" --headless --path . res://tools/net_e2e.tscn -- host "$PORT" 22 > /tmp/net_e2e_host.log 2>&1 &
HOST=$!
for _ in $(seq 1 60); do grep -q HOST_READY /tmp/net_e2e_host.log 2>/dev/null && break; sleep 0.5; done

echo "== client avec un mauvais mot de passe"; run client "$PORT" mauvais "refus:Mot de passe incorrect"; R1=$?
echo "== client avec le bon mot de passe";     run client "$PORT" secret ok; R2=$?
wait $HOST; RH=$?
echo "== sortie de l'hôte"; grep -E "^  (ok|FAIL)|RESULTAT" /tmp/net_e2e_host.log

if [ $R1 -eq 0 ] && [ $R2 -eq 0 ] && [ $RH -eq 0 ]; then echo "E2E : PASS"; exit 0; fi
echo "E2E : ECHEC (mauvais mdp=$R1, bon mdp=$R2, hôte=$RH)"; exit 1
