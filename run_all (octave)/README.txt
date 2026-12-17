BSCS 3330 - Mission B - Member 3 (level detector, integration, ROC)
Software: GNU Octave (tested with 8.4.0). Run from this folder.

ONE COMMAND:   run_all        rebuilds every number and figure of this part from the raw data -> out/

Inputs:
  data/raw/session1/netlog.csv, data/raw/session2/netlog.csv   raw logs, never edited
  The Red Team keys are HARD-CODED at the top of run_all.m (no key file is read).
  data/key/session*_key.csv hold the same numbers for the other scripts (m3_score_vs_key, m3_reconcile).

Blind workflow (before a key exists): SESSION='session2'; m3_blind_detect  -> freeze out/session2_detections.csv
Scoring and checks: m3_score_vs_key, m3_reconcile, test_functions (hand checks: AUC 0.75, Simpson 8/3)
Detector settings K=6, W=5, GAP=10, MINLEN=10 are frozen at the top of run_all.m and identical for both sessions.
