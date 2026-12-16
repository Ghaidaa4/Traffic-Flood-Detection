# Team 2 – Mission B: Red Team / Blue Team (BSCS 3330)

Detecting traffic floods on a laptop from its network counters alone.

## Folder layout
| Path | What it is |
|---|---|
| `netlog.py`, `verify_log.py` | the logger and a check that a raw log is intact |
| `session1/netlog.csv`, `session2/netlog.csv` | raw logs, **never edited** |
| `sessionN/key.csv` | Red Team answer key, added only after the blind test |
| `python/run_all.py` | Python twin: rebuilds every Python number and figure |
| `python/netflood.py` | the functions it uses |
| `python/thresholds.json` | detector settings, **frozen after Session 1** |
| `python/hand_checks.py` | tiny cases checked by hand |
| `octave/` | Octave engine (`run_all.m` and one function per detector) |
| `results/`, `figures/` | everything the code writes |

## How to run
Python 3.13 with NumPy, SciPy, Matplotlib (`pip install -r requirements.txt`).
From this folder:

    python python/run_all.py
    python python/hand_checks.py

Octave (GNU Octave 9 or Octave Online), from this folder:

    run_all

## Software versions
Fill in: Python 3.13.9, NumPy 2.3.5, SciPy 1.16.3, Matplotlib 3.10.6, Octave ___

## Video
Link: ___
