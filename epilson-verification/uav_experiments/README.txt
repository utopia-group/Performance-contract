UAV Experiment Pack

This folder contains a thesis-ready experiment pack for the UAV altitude
control benchmark encoded in robust_engine.ml.

Experiment families

1. Baseline cases
These are a few readable reference points that include likely safe,
borderline, and likely failing parameter settings.

2. Margin sweep
This sweep fixes epsilon = 4 and delta = 2, then varies m across:
0, 2, 4, 6, 8, 10, 12

3. Epsilon sweep
This sweep fixes delta = 2 and m = 8, then varies epsilon across:
0, 1, 2, 3, 4, 5, 6, 7, 8

4. Disturbance sweep
This sweep fixes epsilon = 4 and m = 8, then varies delta across:
0, 1, 2, 3, 4, 5, 6

5. Mixed stress cases
These cases combine higher observation error, stronger disturbance, and
smaller margin to produce a few additional stress-test points.

Default parameter family

L = 450
U = 550
T = 500
u = 10

How to run

From the repository root, run:

./run_uav_sweep.sh

What the script does

- Compiles robust_engine.ml into ./robust_engine if needed
- Runs every UAV config under uav_experiments/configs/
- Pipes the generated SMT-LIB to Z3
- Writes a summary CSV to:
  uav_experiments/results.csv

CSV format

config,delta,epsilon,m,result

Interpretation

- unsat means the invariant proof succeeded for that configuration
- sat means either there is a counterexample or the handwritten invariant
  is not strong enough for that parameter setting

Notes

- Config files contain parameters only, consistent with the thesis plan
- The engine remains generic and the UAV game remains parameterized
- No parser or architecture redesign was introduced
