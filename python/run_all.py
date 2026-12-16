"""
run_all.py - Python twin for BSCS 3330 Mission B (Team 2).
Rebuilds every Python number and figure from the raw logs, with one command:

    python python/run_all.py          (run it from the project folder)

Reads   : session1/netlog.csv, session2/netlog.csv (if present),
          sessionN/key.csv (Red Team key, only after the blind test),
          python/thresholds.json (frozen after Session 1),
          results/octave_results.csv (if Member 2 has exported it).
Writes  : results/*.csv, results/python_results.json, figures/*.png
"""
import json
import os
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import netflood as nf  # noqa: E402

ROOT = os.path.dirname(HERE)
RES = os.path.join(ROOT, "results")
FIG = os.path.join(ROOT, "figures")
os.makedirs(RES, exist_ok=True)
os.makedirs(FIG, exist_ok=True)
THR_FILE = os.path.join(HERE, "thresholds.json")

summary = {}


def save_csv(name, header, rows):
    with open(os.path.join(RES, name), "w", encoding="utf-8") as f:
        f.write(",".join(header) + "\n")
        for r in rows:
            f.write(",".join(str(x) for x in r) + "\n")


def fig_save(name):
    plt.tight_layout()
    plt.savefig(os.path.join(FIG, name), dpi=150)
    plt.close()


# ------------------------------------------------------------------ thresholds
def make_thresholds(G1):
    """Tuned on Session 1 ONLY. After Session 1 this file is committed and
    never changed again: Session 2 is a blind test with frozen settings."""
    X = nf.log_rates(G1)
    mu, sd, lam, V = nf.pca_fit(X)
    r = nf.pca_residual(X, mu, sd, V, 2)
    thr = {
        "frozen_after": "session1",
        "grid_step_s": 1.0,
        "interp_method": "pchip",
        "level_on_mbps": 1.0,        # level alarm: total rate above this
        "level_off_mbps": 0.3,       # alarm ends when rate falls below this
        "slope_on_mbps_per_s": 1.0,  # slope alarm: rise faster than this
        "slope_smooth_s": 5,
        "slope_latch_s": 30,
        "merge_gap_s": 15,
        "min_len_s": 3,
        "pca_k": 2,
        "pca_mu": mu.tolist(), "pca_sd": sd.tolist(), "pca_V": V.tolist(),
        "pca_on": float(np.percentile(r, 99)),
    }
    with open(THR_FILE, "w") as f:
        json.dump(thr, f, indent=2)
    return thr


# ------------------------------------------------------------ one session
def run_session(name, thr):
    path = os.path.join(ROOT, name, "netlog.csv")
    t, C, t0 = nf.load_log(path)
    S = {"rows": int(t.size), "duration_s": float(t[-1]),
         "dt_min_s": float(np.diff(t).min()), "dt_max_s": float(np.diff(t).max())}

    # Lecture 1: units by a matrix-vector product (rates of the whole log)
    avg = (C[-1] - C[0]) / t[-1]                     # B/s, B/s, pkt/s, pkt/s
    S["avg_rates_Mbps_Mbps_pps_pps"] = (nf.unit_matrix() @ avg).tolist()

    # Lectures 4-5: resampling and monotonicity
    S["monotonicity"] = nf.monotonicity_report(t, C)
    S["leave_one_out_recv"] = nf.interp_leave_one_out(t, C, col=1)
    tg, G = nf.resample(t, C, thr["grid_step_s"], thr["interp_method"])

    # Lecture 7: step and scheme study on the received counter
    busy = nf.level_score(G) >= thr["level_off_mbps"]
    busy = np.convolve(busy, np.ones(21), "same") > 0   # +-10 s around traffic
    quiet = ~busy
    step = []
    for h in (1, 5, 10):
        for sch in ("forward", "backward", "centered"):
            R = nf.rate(G[:, 1:2], h, sch)[:, 0] * 8e-6
            ok = ~np.isnan(R)
            step.append([sch, h,
                         round(float(np.nanstd(R[ok & quiet])), 5),
                         round(float(np.nanmax(R)), 3)])
    save_csv(f"{name}_rate_steps.csv",
             ["scheme", "step_s", "quiet_noise_std_Mbps", "peak_Mbps"], step)
    S["rate_steps"] = step

    # Lecture 7: 32-bit wrap. Our counters never reach 2^32 (4.29 GB), so we
    # start the simulated counter 50 MB below the wrap point to force one.
    c = (G[:, 1] - G[0, 1]) + (nf.WRAP32 - 50e6)
    cw = nf.wrap32(c)
    cu = nf.unwrap32(cw)
    S["wrap"] = {"wraps_found": int((np.diff(cw) < 0).sum()),
                 "worst_rate_before_repair_Mbps": float(np.diff(cw).min() * 8e-6),
                 "max_rate_error_after_repair_Bps": float(np.abs(np.diff(cu) - np.diff(c)).max())}

    # Detectors
    L = nf.level_score(G)
    Sl = nf.slope_score(G, thr["slope_smooth_s"], thr["slope_latch_s"])
    X = nf.log_rates(G)
    P = nf.pca_residual(X, np.array(thr["pca_mu"]), np.array(thr["pca_sd"]),
                        np.array(thr["pca_V"]), thr["pca_k"])
    mg, ml = thr["merge_gap_s"], thr["min_len_s"]
    ev = {
        "level": nf.hysteresis_events(L, L, thr["level_on_mbps"],
                                      thr["level_off_mbps"], tg, mg, ml)[0],
        "slope": nf.hysteresis_events(Sl, L, thr["slope_on_mbps_per_s"],
                                      thr["level_off_mbps"], tg, mg, ml)[0],
        "pca": nf.alarm_to_events(P > thr["pca_on"], tg, mg, ml),
    }
    S["events_found"] = {k: len(v) for k, v in ev.items()}

    # Lectures 1, 3, 6: the incident table of the level detector
    Rb = nf.rate(G, 1, "backward")                   # B/s and pkt/s
    rows, feats = [], []
    for n, (a, b) in enumerate(ev["level"], 1):
        vol_t, vol_s = nf.volume_mb(tg, Rb[:, 0] + Rb[:, 1], a, b)
        up = np.nansum(Rb[a:b + 1, 0]); down = np.nansum(Rb[a:b + 1, 1])
        ratio = up / max(down, 1)
        kind = "upload" if ratio > 1 else "download"
        dB, dP = np.diff(G[a:b + 2, 1]), np.diff(G[a:b + 2, 3])
        good = dP > 0
        pkt = nf.fit_line(dP[good], dB[good])[1] if good.sum() > 2 else np.nan
        dur = tg[b] - tg[a] + 1
        peak = float(L[a:b + 1].max())
        rows.append([n, int(tg[a]), int(tg[b]), (t0 + __import__("datetime")
                     .timedelta(seconds=float(tg[a]))).strftime("%H:%M:%S"),
                     int(dur), round(vol_t, 3), round(vol_s, 3), round(peak, 2),
                     round(ratio, 3), kind, round(pkt, 1)])
        feats.append([vol_t, dur, peak, ratio])
    save_csv(f"{name}_incidents_level.csv",
             ["id", "start_s", "end_s", "start_clock", "duration_s",
              "volume_MB_trap", "volume_MB_simpson", "peak_Mbps",
              "up_down_ratio", "type_guess", "bytes_per_packet_recv"], rows)
    for det in ("slope", "pca"):
        save_csv(f"{name}_incidents_{det}.csv", ["id", "start_s", "end_s"],
                 [[i + 1, int(tg[a]), int(tg[b])] for i, (a, b) in enumerate(ev[det])])

    # Lecture 1: angles between flood feature vectors (each feature / its max)
    if len(feats) >= 2:
        F = np.array(feats); F = F / np.abs(F).max(0)
        Fn = F / np.linalg.norm(F, axis=1, keepdims=True)
        ang = np.degrees(np.arccos(np.clip(Fn @ Fn.T, -1, 1)))
        np.savetxt(os.path.join(RES, f"{name}_flood_angles_deg.csv"), ang,
                   fmt="%.1f", delimiter=",")

    # Lecture 6: reconciliation, integrated rate vs exact counter difference
    rec = []
    for j, cname in enumerate(nf.COUNTERS):
        exact = G[-1, j] - G[0, j]
        r = Rb[:, j]
        tr, si = nf.volume_mb(tg, r, 1, tg.size - 1)
        # rates are NaN at index 0, so integrate from index 1 and add the
        # first interval exactly
        tr_tot = tr * 1e6 + (G[1, j] - G[0, j])
        si_tot = si * 1e6 + (G[1, j] - G[0, j])
        rec.append([cname, int(exact), int(round(tr_tot)), int(round(si_tot)),
                    round(100 * (tr_tot - exact) / exact, 4),
                    round(100 * (si_tot - exact) / exact, 4)])
    save_csv(f"{name}_reconciliation.csv",
             ["counter", "exact", "trapezoid", "simpson", "err_trap_pct",
              "err_simpson_pct"], rec)
    S["reconciliation"] = rec

    # Scoring against the Red Team key (only once the key is shared)
    key_path = os.path.join(ROOT, name, "key.csv")
    if os.path.exists(key_path):
        floods = nf.read_key(key_path, t0)
        label = np.zeros(tg.size, bool)
        for s0, s1, _ in floods:
            label |= (tg >= s0) & (tg <= s1)
        plt.figure(figsize=(5, 5))
        S["auc"] = {}
        for det, score in (("level", L), ("slope", Sl), ("pca", P)):
            fpr, tpr, auc = nf.roc_auc(score, label)
            S["auc"][det] = auc
            plt.plot(fpr, tpr, label=f"{det} (AUC {auc:.3f})")
        plt.plot([0, 1], [0, 1], "k:", lw=0.8)
        plt.xlabel("False positive rate"); plt.ylabel("True positive rate")
        plt.title(f"ROC, {name}"); plt.legend()
        fig_save(f"{name}_roc.png")
        # detection delay and false alarms per hour, per detector
        dl = []
        for det in ("level", "slope", "pca"):
            hits = 0
            for k, (s0, s1, typ) in enumerate(floods, 1):
                d = [tg[a] - s0 for a, b in ev[det] if tg[b] >= s0 and tg[a] <= s1]
                if d:
                    hits += 1
                dl.append([det, k, typ, round(min(d), 1) if d else "missed"])
            fa = sum(1 for a, b in ev[det]
                     if not any(tg[b] >= s0 and tg[a] <= s1 for s0, s1, _ in floods))
            S.setdefault("false_alarms_per_hour", {})[det] = round(fa / (tg[-1] / 3600), 2)
            S.setdefault("floods_detected", {})[det] = f"{hits}/{len(floods)}"
        save_csv(f"{name}_detection_delay.csv",
                 ["detector", "flood", "type", "delay_s"], dl)
    else:
        S["auc"] = "no key.csv yet (blind phase)"

    # Figures
    i = int(np.argmax(L)); a, b = max(0, i - 15), min(tg.size - 1, i + 15)
    m = (t >= tg[a]) & (t <= tg[b])
    tf = np.linspace(tg[a], tg[b], 600)
    plt.figure(figsize=(8, 4))
    plt.plot(t[m], C[m, 1] / 1e6, "ko", ms=3, label="raw samples")
    for meth in ("linear", "spline", "pchip"):
        _, Gf = nf.resample(t, C[:, 1:2], 0.05, meth)
        tt = np.arange(0, t[-1] + 1e-9, 0.05)
        k = (tt >= tg[a]) & (tt <= tg[b])
        plt.plot(tt[k], Gf[k, 0] / 1e6, label=meth)
    plt.xlabel("time (s)"); plt.ylabel("bytes received (MB, cumulative)")
    plt.title("Resampling the counter around the biggest flood"); plt.legend()
    fig_save(f"{name}_interp.png")

    plt.figure(figsize=(9, 4))
    for h in (1, 5, 10):
        plt.plot(tg, nf.rate(G[:, 1:2], h, "backward")[:, 0] * 8e-6, lw=0.8,
                 label=f"backward, h = {h} s")
    plt.xlabel("time (s)"); plt.ylabel("download rate (Mbit/s)")
    plt.title("Rate from the counter: effect of the step h"); plt.legend()
    fig_save(f"{name}_rate_steps.png")

    fig, ax = plt.subplots(3, 1, figsize=(10, 7), sharex=True)
    for axi, (det, score, thv) in zip(ax, (
            ("level (Mbit/s)", L, thr["level_on_mbps"]),
            ("slope (Mbit/s per s)", Sl, thr["slope_on_mbps_per_s"]),
            ("PCA residual", P, thr["pca_on"]))):
        axi.plot(tg, score, lw=0.7); axi.axhline(thv, color="r", ls="--")
        for a2, b2 in ev[det.split()[0].lower()]:
            axi.axvspan(tg[a2], tg[b2], color="orange", alpha=0.3)
        axi.set_ylabel(det)
    ax[-1].set_xlabel("time (s)")
    ax[0].set_title(f"{name}: the three detectors (orange = alarm)")
    fig_save(f"{name}_detectors.png")
    return S


# ---------------------------------------------------------------------- main
def main():
    t1, C1, _ = nf.load_log(os.path.join(ROOT, "session1", "netlog.csv"))
    if os.path.exists(THR_FILE):
        with open(THR_FILE) as f:
            thr = json.load(f)
        print("Using FROZEN thresholds from python/thresholds.json")
    else:
        thr = make_thresholds(nf.resample(t1, C1, 1.0, "pchip")[1])
        print("Thresholds tuned on Session 1 and saved to python/thresholds.json")
    summary["thresholds"] = {k: v for k, v in thr.items() if not k.startswith("pca_") or k == "pca_on"}
    lam = None
    for name in ("session1", "session2"):
        if os.path.exists(os.path.join(ROOT, name, "netlog.csv")):
            print(f"--- {name}")
            summary[name] = run_session(name, thr)
            if lam is None:
                X = nf.log_rates(nf.resample(t1, C1, 1.0, "pchip")[1])
                lam = nf.pca_fit(X)[2]
                summary["pca_eigenvalues_session1"] = lam.tolist()
                summary["pca_variance_explained_pc1"] = float(lam[0] / lam.sum())
    with open(os.path.join(RES, "python_results.json"), "w") as f:
        json.dump(summary, f, indent=2, default=str)

    # Octave vs Python table (needs results/octave_results.csv: name,value)
    oc = os.path.join(RES, "octave_results.csv")
    if os.path.exists(oc):
        flat = {}
        def walk(p, v):
            if isinstance(v, dict):
                for k, w in v.items():
                    walk(f"{p}.{k}" if p else k, w)
            elif isinstance(v, (int, float)):
                flat[p] = v
        walk("", summary)
        rows = []
        for line in open(oc, encoding="utf-8").read().splitlines()[1:]:
            k, v = line.split(",")[:2]
            pv = flat.get(k)
            diff = "" if pv is None else f"{abs(float(v) - pv):.3g}"
            rows.append([k, v, pv if pv is not None else "missing", diff])
        save_csv("octave_vs_python.csv", ["quantity", "octave", "python", "abs_diff"], rows)
        print("Wrote results/octave_vs_python.csv")

    for name in ("session1", "session2"):
        if name in summary:
            s = summary[name]
            print(f"{name}: {s['rows']} rows, events found {s['events_found']}, AUC {s['auc']}")
    print("Done. Numbers in results/, figures in figures/")


if __name__ == "__main__":
    main()
