UAV Phase 3: Margin-vs-Observation Heatmap

This result package studies the threshold-margin UAV strategy over a 2D grid of
margin values and observation-error values in a tighter, gravity-biased benchmark.

Question

How does the verification result change as we vary controller margin m and
observation error epsilon?

Fixed model parameters

- strategy_kind = threshold_margin
- L = 480
- U = 520
- T = 500
- u = 10
- delta_down = 8
- delta_up = 2

Grid explored

- m in {0, 2, 4, 6, 8, 10, 12, 14}
- epsilon in {0, 2, 4, 6, 8, 10, 12}

Outputs

- results.csv: raw grid results
- margin_heatmap.svg: simple thesis-ready heatmap

How to regenerate

Run:

zsh run_uav_phase3_margin_heatmap.sh

Interpretation

- green cell = unsat = verified
- red cell = sat = verification fails

Notes

This package intentionally uses the tighter safety band and asymmetric disturbance
settings that produced nontrivial behavior during exploration.
