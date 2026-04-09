UAV Phase 2: Strategy Comparison Under Gravity-Biased Disturbance

This result package captures a nontrivial UAV comparison where strategy design
matters under observation error.

Question

How do different simple threshold-based UAV strategies compare when the safety
band is tighter and the disturbance is biased downward?

Fixed model parameters

- L = 480
- U = 520
- T = 500
- u = 10
- delta_down = 8
- delta_up = 2

Strategies compared

1. threshold_margin
   if alt_hat >= T + 8 then Down
   else if alt_hat <= T - 8 then Up
   else Hold

2. threshold_no_hold
   if alt_hat >= T then Down
   else Up

3. biased_threshold
   if alt_hat >= T + 10 then Down
   else if alt_hat <= T - 2 then Up
   else Hold

Observation-error values tested

- epsilon in {4, 6, 8}

Expected pattern from the generated results

- threshold_no_hold fails on all tested epsilon values
- threshold_margin succeeds at epsilon = 4 and fails at 6 and 8
- biased_threshold succeeds on all tested epsilon values

Files

- configs/: concrete experiment configurations
- results.csv: solver outputs
- strategy_compare.svg: simple thesis-ready figure

How to regenerate

Run:

zsh run_uav_phase2_strategy_compare.sh

Interpretation

- unsat means the strategy is verified robust for that configuration
- sat means verification fails for that configuration
