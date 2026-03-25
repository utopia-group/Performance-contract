"""
PROPERTY BEING ANALYZED

We search for the smallest controller margin that makes the UAV safe
for K steps.

For each candidate margin m, we ask:

    Does there exist a counterexample trace?

If SAT:
    margin m is not safe

If UNSAT:
    margin m is safe

The first margin that gives UNSAT is the minimum safe margin
within the tested range.
"""

import json
from z3 import *

# ------------------------------------------------
# Load parameters from OCaml-generated JSON
# ------------------------------------------------

with open("uav_instance.json") as f:
    cfg = json.load(f)

L = cfg["L"]
U = cfg["U"]
TARGET = cfg["target"]
STEP = cfg["step"]
DELTA = cfg["delta"]
EPS = cfg["epsilon"]
K = cfg["horizon"]
INIT_LO = cfg["init_lo"]
INIT_HI = cfg["init_hi"]

UP = 1
HOLD = 0
DOWN = -1

# ------------------------------------------------
# Safety predicate
# ------------------------------------------------

def safe(a):
    return And(a >= L, a <= U)

# ------------------------------------------------
# Build and check solver for a specific margin
# ------------------------------------------------

def check_margin(margin_value):
    """
    Returns:
        sat   -> there exists a bad trace, so this margin is unsafe
        unsat -> no bad trace exists, so this margin is safe
    """

    alt = [Real(f"alt_{i}") for i in range(K + 1)]
    obs = [Real(f"obs_{i}") for i in range(K + 1)]
    dist = [Real(f"d_{i}") for i in range(K)]
    act = [Int(f"a_{i}") for i in range(K)]

    solver = Solver()

    def controller(o):
        return If(o < TARGET - margin_value,
                  UP,
                  If(o > TARGET + margin_value,
                     DOWN,
                     HOLD))

    def action_effect(a):
        return If(a == UP, STEP,
               If(a == DOWN, -STEP,
                  0))

    # Initial conditions
    solver.add(alt[0] >= INIT_LO)
    solver.add(alt[0] <= INIT_HI)

    solver.add(obs[0] >= alt[0] - EPS)
    solver.add(obs[0] <= alt[0] + EPS)

    # Transitions
    for i in range(K):
        solver.add(act[i] == controller(obs[i]))

        solver.add(dist[i] >= -DELTA)
        solver.add(dist[i] <= DELTA)

        solver.add(alt[i + 1] == alt[i] + action_effect(act[i]) + dist[i])

        solver.add(obs[i + 1] >= alt[i + 1] - EPS)
        solver.add(obs[i + 1] <= alt[i + 1] + EPS)

    # Counterexample query:
    # Is there ANY step where altitude is unsafe?
    solver.add(
        Or(
            *[Not(safe(alt[i])) for i in range(K + 1)]
        )
    )

    return solver.check()

# ------------------------------------------------
# Search over candidate margins
# ------------------------------------------------

found_safe_margin = None

for m in range(0, 21):   # try margins 0,1,2,...,20
    result = check_margin(m)
    print(f"margin = {m:2d} -> {result}")

    if result == unsat:
        found_safe_margin = m
        break

# ------------------------------------------------
# Print result
# ------------------------------------------------

if found_safe_margin is None:
    print("\nNo safe margin found in the tested range.")
else:
    print(f"\nMinimum safe margin found: {found_safe_margin}")