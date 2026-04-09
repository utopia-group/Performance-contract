#!/bin/zsh

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
ENGINE_SRC="$ROOT_DIR/robust_engine.ml"
ENGINE_BIN="$ROOT_DIR/robust_engine"
EXP_DIR="$ROOT_DIR/thesis_results/uav_phase2_strategy_compare"
CONFIG_DIR="$EXP_DIR/configs"
RESULTS_CSV="$EXP_DIR/results.csv"
FIGURE_SVG="$EXP_DIR/strategy_compare.svg"

if [[ ! -x "$ENGINE_BIN" || "$ENGINE_SRC" -nt "$ENGINE_BIN" ]]; then
  ocamlc -o "$ENGINE_BIN" "$ENGINE_SRC"
fi

echo "config,strategy_kind,delta_down,delta_up,epsilon,m,m_up,m_down,result" > "$RESULTS_CSV"

find "$CONFIG_DIR" -type f -name '*.cfg' | sort | while IFS= read -r cfg; do
  config_name="$(basename "$cfg")"
  strategy_kind="$(awk -F '=' '/^[[:space:]]*strategy_kind[[:space:]]*=/{gsub(/^[[:space:]]+|[[:space:]]+$/, "", $2); print $2}' "$cfg")"
  delta_down="$(awk -F '=' '/^[[:space:]]*delta_down[[:space:]]*=/{gsub(/[[:space:]]*/, "", $2); print $2}' "$cfg")"
  delta_up="$(awk -F '=' '/^[[:space:]]*delta_up[[:space:]]*=/{gsub(/[[:space:]]*/, "", $2); print $2}' "$cfg")"
  epsilon="$(awk -F '=' '/^[[:space:]]*epsilon[[:space:]]*=/{gsub(/[[:space:]]*/, "", $2); print $2}' "$cfg")"
  margin="$(awk -F '=' '/^[[:space:]]*m[[:space:]]*=/{gsub(/[[:space:]]*/, "", $2); print $2}' "$cfg")"
  margin_up="$(awk -F '=' '/^[[:space:]]*m_up[[:space:]]*=/{gsub(/[[:space:]]*/, "", $2); print $2}' "$cfg")"
  margin_down="$(awk -F '=' '/^[[:space:]]*m_down[[:space:]]*=/{gsub(/[[:space:]]*/, "", $2); print $2}' "$cfg")"
  result="$("$ENGINE_BIN" "$cfg" | z3 -in | awk 'NF { print $1; exit }')"
  echo "$config_name,$strategy_kind,$delta_down,$delta_up,$epsilon,$margin,$margin_up,$margin_down,$result" >> "$RESULTS_CSV"
done

python3 "$EXP_DIR/make_strategy_compare_figure.py" "$RESULTS_CSV" "$FIGURE_SVG"

echo "Wrote:"
echo "  $RESULTS_CSV"
echo "  $FIGURE_SVG"
