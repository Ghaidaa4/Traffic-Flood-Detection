"""
twin_member3.py - Python twin of Member 3's Octave engine, run_all (octave)/run_all.m.
Recomputes her level detector (median + 6 robust sigma), incident table, false alarms,
per-second ROC/AUC and the flood-volume reconciliation from the raw logs, then
compares each number with her Octave output in run_all (octave)/out/.

Run from the project folder:   python python/twin_member3.py
Writes: results/octave_vs_python.csv
"""
import csv
import os

import numpy as np
from scipy.integrate import trapezoid
from scipy.signal import lfilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OCT = os.path.join(ROOT, "run_all (octave)", "out")
K, W, GAP, MINLEN = 6, 5, 10, 10                  # frozen settings, same as run_all.m
KEYS = {                                          # seconds from the first row (from sessionN/key.csv)
    "session1": [(271, 430), (538, 584), (793, 995), (1210, 1341), (1672, 1814), (2117, 2231)],
    "session2": [(207, 321), (560, 961), (1158, 1282), (1458, 1579), (1758, 1799), (2055, 2119)],
}


def load(path):
    D = np.genfromtxt(path, delimiter=",", skip_header=1, usecols=(2, 3, 4, 5, 6))
    return D[:, 0], D[:, 1:]


def detect_level(rate):
    score = lfilter(np.ones(W) / W, 1, rate)      # causal moving average
    score[: W - 1] = score[W - 1]
    m = np.median(score)
    s = max(1.4826 * np.median(np.abs(score - m)), 1000)
    thr = m + K * s
    return score > thr, score, thr


def events(alarm, tr):
    d = np.diff(np.r_[0, alarm.astype(int), 0])
    st, en = np.flatnonzero(d == 1), np.flatnonzero(d == -1) - 1
    ev = []
    for a, b in zip(st, en):
        if ev and tr[a] - ev[-1][1] < GAP:
            ev[-1][1] = tr[b]
        else:
            ev.append([tr[a], tr[b]])
    return [e for e in ev if e[1] - e[0] >= MINLEN]


def roc_auc(score, truth):
    thr = np.r_[np.inf, np.unique(score)[::-1]]
    P, N = truth.sum(), (~truth).sum()
    tpr = np.array([(score >= t)[truth].sum() / P for t in thr])
    fpr = np.array([(score >= t)[~truth].sum() / N for t in thr])
    return trapezoid(tpr, fpr)


def simpson(t, f):
    n = len(t) - 1
    if n < 1:
        return 0.0
    h = t[1] - t[0]
    if n % 2 == 1:
        return simpson(t[:-1], f[:-1]) + 0.5 * h * (f[-2] + f[-1])
    return h / 3 * (f[0] + 4 * f[1:-1:2].sum() + 2 * f[2:-1:2].sum() + f[-1])


def read_csv(name):
    with open(os.path.join(OCT, name), newline="") as fh:
        return list(csv.DictReader(fh))


rows = [["quantity", "octave", "python", "abs_diff"]]
summ = {r["session"]: r for r in read_csv("summary.csv")}
for s, key in KEYS.items():
    t, C = load(os.path.join(ROOT, s, "netlog.csv"))
    tot = C[:, 0] + C[:, 1]
    rate = np.diff(tot) / np.diff(t)
    tr = t[1:]
    alarm, score, thr = detect_level(rate)
    ev = events(alarm, tr)
    hit = np.zeros(len(ev), bool)
    delays = []
    for k1, k2 in key:
        j = [i for i, (a, b) in enumerate(ev) if a <= k2 and b >= k1]
        if j:
            hit[j] = True
            delays.append(ev[j[0]][0] - k1)
    truth = (tr > key[0][0]) & False
    for k1, k2 in key:
        truth |= (tr > k1) & (tr <= k2)
    auc = roc_auc(score, truth)
    py = {"floods detected": len(delays), "false-alarm events": int((~hit).sum()),
          "median delay (s)": float(np.median(delays)), "AUC per second": auc}
    oc = {"floods detected": float(summ[s]["detected"]), "false-alarm events": float(summ[s]["false_alarm_events"]),
          "median delay (s)": float(summ[s]["median_delay_s"]), "AUC per second": float(summ[s]["AUC_per_second"])}
    for q in py:
        rows.append([f"{s} {q}", oc[q], round(py[q], 4), round(abs(oc[q] - py[q]), 4)])

    # flood-volume reconciliation on a 1 s grid (linear interpolation keeps the counter monotone)
    tg = np.arange(0, np.floor(t[-1]) + 1)
    Cg = np.interp(tg, t, tot)
    rg, trg = np.diff(Cg), tg[1:]
    rec = read_csv(f"{s}_reconcile.csv")
    for i, (k1, k2) in enumerate(key):
        ia = np.flatnonzero(trg >= k1)[0]
        ib = np.flatnonzero(trg <= k2)[-1]
        ex = Cg[ib + 1] - Cg[ia + 1]
        vt = trapezoid(rg[ia:ib + 1], trg[ia:ib + 1])
        vs = simpson(trg[ia:ib + 1], rg[ia:ib + 1])
        o = rec[i]
        for name, ov, pv in (("exact volume (MB)", o["exact_MB"], ex / 1e6),
                             ("trapezoid volume (MB)", o["trapz_MB"], vt / 1e6),
                             ("Simpson volume (MB)", o["simpson_MB"], vs / 1e6)):
            rows.append([f"{s} flood {i + 1} {name}", float(ov), round(pv, 2), round(abs(float(ov) - pv), 2)])

out = os.path.join(ROOT, "results", "octave_vs_python.csv")
with open(out, "w", newline="") as fh:
    csv.writer(fh).writerows(rows)
for r in rows:
    print(*r, sep="\t")
print("Wrote", out)
