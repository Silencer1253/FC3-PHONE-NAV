#!/bin/bash
# Cockpit views of the phone from several head positions (needs sim/su25_cockpit.npz,
# made by tools/edm_mesh.py from the game's Cockpit_Su-25.EDM, and a device run).
# usage: bash tests/views3d.sh [params.json] [prefix] [view names...]
ROOT=$(cd "$(dirname "$0")/.." && pwd)
S=$ROOT/sim
E=$S/elements.json
P=${1:-$S/p3d.json}
PRE=${2:-$S/v}
shift 2 2>/dev/null
N=$S/su25_cockpit.npz
cd $ROOT/tests
declare -A V
# eye points: the new cockpit (2026-12) has its head at connector head_cpt (0.095, 0.034, 0)
V[default]="0.095 0.034 0.0 auto auto auto 42 1000 760|default eye point"
V[wide]="0.095 0.034 0.0 1.0 -0.30 0.05 78 1000 700|default view (FOV 78)"
V[right]="0.12 0.01 0.20 auto auto auto 45 900 700|head 20 cm right"
V[left]="0.12 0.01 -0.20 auto auto auto 45 900 700|head 20 cm left"
V[up]="0.12 0.14 0.03 auto auto auto 45 900 700|head 11 cm up"
V[down]="0.14 -0.19 0.02 auto auto auto 45 900 700|head 22 cm down"
V[close]="0.33 -0.10 -0.08 auto auto auto 34 1000 1000|close-up from the left"
V[lean]="0.36 -0.05 0.10 auto auto auto 55 900 700|leaning in, 26 cm forward"
V[ring]="0.40 0.00 0.20 0.67 -0.12 0.08 40 900 700|leaning in right: arm and clamp"
V[side]="0.44 -0.08 -0.18 auto auto auto 55 900 700|leaning in left: case thickness"
names=${@:-default wide right left up down lean ring side}
for v in $names; do
    spec=${V[$v]}
    args=${spec%%|*}; title=${spec#*|}
    python3 -I render3d.py $E $P $N ${PRE}_$v.png $args "$title" &
done
wait
