#!/usr/bin/env bash
# Downloads free open-source building models into Godot/assets/models/
# Licenses: Vinish CC BY 4.0 (credit vinish.dev), Kenney CC0, Innerscene CC0
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/Godot/assets/models"
mkdir -p "$OUT"
BASE="https://vinish-models.pages.dev/strategy-game-buildings"
declare -A MAP=(
  [citadel]="$BASE/rts-town-center.glb"
  [barracks]="$BASE/rts-barracks.glb"
  [tower]="$BASE/rts-watchtower.glb"
  [market]="$BASE/rts-market.glb"
  [farm]="$BASE/rts-farm.glb"
  [lumber]="$BASE/rts-lumber-mill.glb"
  [storehouse]="$BASE/rts-granary.glb"
  [gold_mine]="$BASE/rts-gold-mine.glb"
  [academy]="$BASE/rts-temple.glb"
  [iron_mine]="$BASE/rts-gold-mine.glb"
  [silver_mine]="$BASE/rts-gold-mine.glb"
)
echo "Downloading Vinish RTS buildings (CC BY 4.0 — credit vinish.dev)..."
for kind in "${!MAP[@]}"; do
  url="${MAP[$kind]}"
  dest="$OUT/${kind}.glb"
  echo "  $kind"
  curl -fsSL -o "$dest" "$url"
done
# Kenney gate + square tower (CC0)
KENNEY="https://raw.githubusercontent.com/shorepine/kenney/main/3d/castle"
echo "Downloading Kenney castle pieces (CC0)..."
curl -fsSL -o "$OUT/gate.glb" "$KENNEY/gate.glb"
curl -fsSL -o "$OUT/spy_tower.glb" "$KENNEY/tower-square.glb"
echo "Optional Innerscene palace (CC0) as citadel_persian.glb..."
curl -fsSL -o "$OUT/citadel_persian.glb" \
  "https://www.innerscene.com/api/library/middle-eastern-palace-with-iwan-and-courtyard-generic-c82e393c/download" \
  || echo "(palace download skipped)"
echo "Done. Models in $OUT"
ls -la "$OUT"/*.glb
