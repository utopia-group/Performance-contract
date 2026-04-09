#!/bin/zsh

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENGINE_SRC="$ROOT_DIR/robust_engine.ml"
ENGINE_BIN="$ROOT_DIR/robust_engine"
EXP_DIR="$ROOT_DIR/thesis_results/uav_phase3_margin_heatmap"
RESULTS_CSV="$EXP_DIR/results.csv"
FIGURE_SVG="$EXP_DIR/margin_heatmap.svg"

if [[ ! -x "$ENGINE_BIN" || "$ENGINE_SRC" -nt "$ENGINE_BIN" ]]; then
  ocamlc -o "$ENGINE_BIN" "$ENGINE_SRC"
fi

echo "strategy_kind,L,U,T,u,delta_down,delta_up,epsilon,m,result" > "$RESULTS_CSV"

for m in 0 2 4 6 8 10 12 14; do
  for epsilon in 0 2 4 6 8 10 12; do
    cfg="$(mktemp /tmp/uav_phase3_margin.XXXXXX.cfg)"
    cat > "$cfg" <<EOF
game = uav
strategy_kind = threshold_margin
L = 480
U = 520
T = 500
u = 10
delta_down = 8
delta_up = 2
epsilon = $epsilon
m = $m
EOF
    result="$("$ENGINE_BIN" "$cfg" | z3 -in | awk 'NF { print $1; exit }')"
    echo "threshold_margin,480,520,500,10,8,2,$epsilon,$m,$result" >> "$RESULTS_CSV"
    rm -f "$cfg"
  done
done

python3 "$EXP_DIR/make_margin_heatmap.py" "$RESULTS_CSV" "$FIGURE_SVG"

echo "Wrote:"
echo "  $RESULTS_CSV"
echo "  $FIGURE_SVG"
