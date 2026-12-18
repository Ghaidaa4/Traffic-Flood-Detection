# Team 2 – Mission B: Red Team / Blue Team (BSCS 3330)

Detecting traffic floods on a laptop from its network counters alone.
Report: Team2_MissionB_Report.pdf · Video: [video link]

## How to run (no manual steps)
**Python** (from this folder; Python 3.13 with NumPy, SciPy, Matplotlib: `pip install -r requirements.txt`)

    python python/run_all.py        # every Python number and figure -> results/, figures/
    python python/twin_member3.py   # Python twin of Member 3's Octave engine -> results/octave_vs_python.csv
    python python/hand_checks.py    # small cases checked by hand

**Octave** (tested in GNU Octave 11.3.0): open Octave inside the `run_all (octave)` folder and type

    run_all                          # Member 3's engine -> run_all (octave)/out/

The top-level `run_all.m` (with the functions in `octave/`) is an Octave version of the frozen
detectors. It was written last and was not tested in Octave before submission; no number in the
report depends on it.

## Folder layout
| Path | What it is |
|---|---|
| `netlog.py`, `verify_log.py` | the logger and a check that a raw log is intact (SHA-256, monotone counters) |
| `session0/netlog.csv` | practice log, 14 Dec (Member 3's Windows laptop); no planned floods; used only to tune the settings |
| `session1/`, `session2/` | blind sessions, 17 Dec (Member 1's MacBook Air): raw `netlog.csv` (never edited) and the Red Team `key.csv` |
| `python/` | Python twin: `run_all.py`, `netflood.py`, `twin_member3.py`, `hand_checks.py`, `thresholds.json` (frozen after Session 0) |
| `octave/`, `run_all.m` | Octave functions for Member 1's lectures and the frozen detectors |
| `run_all (octave)/` | Member 3's Octave engine (level detector, ROC, volumes, convergence study), with copies of the raw logs |
| `results/`, `figures/` | outputs of `run_all.py` and `twin_member3.py` |
| `out/`, `session2/out/`, `m3_*.m`, `functions/` | Member 3's blind detections and scoring, uploaded before each key was shared |
| `Group2_MissionB.zip` | the first upload (Session 0 log and logger), kept for the version history |

## Software versions
Octave 11.3.0 · Python 3.13.9, NumPy 2.3.5, SciPy 1.16.3, Matplotlib 3.10.6 · psutil 7.0.0 (Mac), 7.2.2 (Windows)


Video Link: https://streamable.com/9ld9pm
