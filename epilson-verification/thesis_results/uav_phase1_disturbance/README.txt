UAV Phase 1: Disturbance Sweep

This is the first thesis-focused result slice for the UAV benchmark.

Question

How robust is the threshold-margin UAV strategy as the disturbance bound grows?

Fixed parameters

- strategy_kind = threshold_margin
- L = 450
- U = 550
- T = 500
- u = 10
- epsilon = 4
- m = 8

Sweep parameter

- delta in {0, 2, 4, 6, 8, 10, 12, 15}

Files

- configs/: concrete UAV configs used in this sweep
- results.csv: solver results
- disturbance_sweep.svg: simple thesis-ready figure

How to regenerate

Run:

zsh run_uav_phase1_disturbance.sh

Interpretation

- unsat means the strategy is verified robust for that disturbance level
- sat means verification fails for that disturbance level
