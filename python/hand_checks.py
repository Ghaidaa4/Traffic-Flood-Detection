"""
hand_checks.py - tiny cases you can also solve on paper (verification, C3).
Run:  python python/hand_checks.py
Member 1 hand-checks Member 3's Simpson and AUC (cases 1-2).
Cases 3-4 are for Member 2, who hand-checks Member 1's differences and pchip.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import netflood as nf  # noqa: E402

# 1) Simpson on f(x) = x^2 over [0, 2], 2 intervals (h = 1):
#    (h/3)(f0 + 4 f1 + f2) = (1/3)(0 + 4 + 4) = 8/3, exact for a parabola.
x = np.array([0.0, 1.0, 2.0])
tr, si = nf.volume_mb(x, x ** 2 * 1e6, 0, 2)     # volume_mb divides by 1e6
print(f"1) Simpson  x^2 on [0,2]: code {si:.6f}  hand 8/3 = {8/3:.6f}")
print(f"   Trapezoid x^2 on [0,2]: code {tr:.6f}  hand (1/2)(0+2*1+4) = 3")

# 2) AUC: scores 0.9 0.8 0.4 0.3, labels 1 0 1 0.
#    Pairs (positive, negative): (0.9,0.8) ok, (0.9,0.3) ok, (0.4,0.8) wrong,
#    (0.4,0.3) ok  ->  AUC = 3/4 = 0.75
_, _, auc = nf.roc_auc(np.array([0.9, 0.8, 0.4, 0.3]), np.array([1, 0, 1, 0]))
print(f"2) AUC: code {auc:.4f}  hand 0.75")

# 3) Differences: counter 0, 100, 300, 600 bytes at t = 0, 1, 2, 3 s.
#    At t = 1: forward (300-100)/1 = 200, backward (100-0)/1 = 100,
#    centered (300-0)/2 = 150 B/s.
G = np.array([[0.0], [100.0], [300.0], [600.0]])
f, b, c = (nf.rate(G, 1, s)[1, 0] for s in ("forward", "backward", "centered"))
print(f"3) rates at t=1: forward {f:.0f} (200), backward {b:.0f} (100), centered {c:.0f} (150)")

# 4) Monotone data stays monotone with pchip, not always with a spline:
#    counter 0, 0, 0, 1000, 1000, 1000 (a 1-s burst).
t = np.arange(6.0)
C = np.array([0, 0, 0, 1000, 1000, 1000.0])[:, None]
rep = nf.monotonicity_report(t, C)
print(f"4) burst: spline negative steps {rep['spline']['negative_steps']}, "
      f"pchip {rep['pchip']['negative_steps']} (must be 0)")

# 5) 32-bit wrap: true counter 2^32 - 10, then +30 bytes -> shows 20.
cw = np.array([2.0 ** 32 - 10, 20.0])
print(f"5) wrap: raw difference {cw[1]-cw[0]:.0f}, repaired {np.diff(nf.unwrap32(cw))[0]:.0f} (30)")
