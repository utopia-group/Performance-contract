UAV Tight-Band Strategy Comparison

This playground pack captures a nontrivial regime where three simple UAV
strategies separate under the verifier.

Model choices

- tighter safety band: L = 480, U = 520
- target: T = 500
- control magnitude: u = 10
- asymmetric disturbance: delta_down = 8, delta_up = 2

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

Interesting outcome

For epsilon = 4:
- threshold_margin verifies
- threshold_no_hold fails
- biased_threshold verifies

For epsilon = 6 and 8:
- threshold_margin fails
- threshold_no_hold fails
- biased_threshold still verifies

So in this tighter, gravity-biased benchmark, the biased threshold strategy is
strictly more robust than the other two on these cases.
