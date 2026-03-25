"""
PROPERTY BEING VERIFIED

We check whether the UAV controller keeps the drone within
a tighter altitude band:

    480 ≤ altitude ≤ 520

for K steps.

If solver returns:
    UNSAT → controller keeps altitude within this tighter band
    SAT   → controller can leave this band
"""

import json
from z3 import *

# ------------------------------------------------
# Load parameters
# ------------------------------------------------

with open("uav_instance.json") as f:
    cfg = json.load(f)

TARGET = cfg["target"]
STEP = cfg["step"]
DELTA = cfg["delta"]
EPS = cfg["epsilon"]
MARGIN = cfg["margin"]
K = cfg["horizon"]

INIT_LO = cfg["init_lo"]
INIT_HI = cfg["init_hi"]

# tighter band we want to prove
LOW = 480
HIGH = 520

# ------------------------------------------------
# Create symbolic execution variables
# ------------------------------------------------

alt = [Real(f"alt_{i}") for i in range(K+1)]
obs = [Real(f"obs_{i}") for i in range(K+1)]
dist = [Real(f"d_{i}") for i in range(K)]
act = [Int(f"a_{i}") for i in range(K)]

solver = Solver()

# ------------------------------------------------
# Safety definition for tighter band
# ------------------------------------------------

def safe(a):
    return And(a >= LOW, a <= HIGH)

# ------------------------------------------------
# Controller
# ------------------------------------------------

UP = 1
HOLD = 0
DOWN = -1

def controller(o):
    return If(o < TARGET - MARGIN,
              UP,
              If(o > TARGET + MARGIN,
                 DOWN,
                 HOLD))

# ------------------------------------------------
# Action effect
# ------------------------------------------------

def action_effect(a):
    return If(a == UP, STEP,
           If(a == DOWN, -STEP,
              0))

# ------------------------------------------------
# Initial state
# ------------------------------------------------

solver.add(alt[0] >= INIT_LO)
solver.add(alt[0] <= INIT_HI)

solver.add(obs[0] >= alt[0] - EPS)
solver.add(obs[0] <= alt[0] + EPS)

# ------------------------------------------------
# Transitions
# ------------------------------------------------

for i in range(K):

    solver.add(act[i] == controller(obs[i]))

    solver.add(dist[i] >= -DELTA)
    solver.add(dist[i] <= DELTA)

    solver.add(alt[i+1] == alt[i] + action_effect(act[i]) + dist[i])

    solver.add(obs[i+1] >= alt[i+1] - EPS)
    solver.add(obs[i+1] <= alt[i+1] + EPS)

# ------------------------------------------------
# Counterexample query
# ------------------------------------------------

solver.add(
    Or(
        *[Not(safe(alt[i])) for i in range(K+1)]
    )
)

# ------------------------------------------------
# Solve
# ------------------------------------------------

result = solver.check()

print("Solver result:", result)

if result == sat:

    print("\nController can leave the tighter band.\n")

    model = solver.model()

    for i in range(K+1):

        print("Step", i)
        print(" altitude =", model.eval(alt[i]))

        if i < K:
            print(" disturbance =", model.eval(dist[i]))

        print()

else:

    print("\nAltitude always stays within 480–520.")