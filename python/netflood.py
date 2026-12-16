"""
netflood.py - functions for BSCS 3330 Mission B (Team 2), Python twin.
Member 1 owns: Lectures 4-5 (interpolation), Lecture 7 (differentiation),
the level alarm and the slope (rate-of-change) alarm.
The other functions recompute the team's results independently, so the
Octave and Python numbers can be compared in the report.

Only NumPy, SciPy and Matplotlib are needed.
"""
import csv
import datetime as dt

import numpy as np
from scipy.interpolate import CubicSpline, PchipInterpolator, interp1d
from scipy.integrate import simpson, trapezoid

COUNTERS = ["bytes_sent", "bytes_recv", "packets_sent", "packets_recv"]
WRAP32 = 2 ** 32


# ---------------------------------------------------------------- Lecture 1
def load_log(path):
    """Read a raw netlog.csv (never modified). Returns t (s from start),
    C (N x 4 matrix of cumulative counters) and the start time."""
    with open(path, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    t = np.array([float(r["elapsed_s"]) for r in rows])
    C = np.array([[float(r[c]) for c in COUNTERS] for r in rows])
    t0 = dt.datetime.fromisoformat(rows[0]["timestamp_iso"])
    return t, C, t0


def unit_matrix():
    """Matrix that converts a row [B/s sent, B/s recv, pkt/s sent, pkt/s recv]
    into [Mbit/s sent, Mbit/s recv, pkt/s sent, pkt/s recv]: R_out = R @ U.T"""
    return np.diag([8e-6, 8e-6, 1.0, 1.0])


# ------------------------------------------------------------ Lectures 4-5
def resample(t, C, h=1.0, method="pchip"):
    """Put every counter on a uniform grid tg = 0, h, 2h, ...
    method: 'linear', 'spline' (not-a-knot cubic) or 'pchip'."""
    tg = np.arange(0.0, t[-1] + 1e-9, h)
    G = np.empty((tg.size, C.shape[1]))
    for j in range(C.shape[1]):
        if method == "linear":
            G[:, j] = interp1d(t, C[:, j])(tg)
        elif method == "spline":
            G[:, j] = CubicSpline(t, C[:, j])(tg)
        elif method == "pchip":
            G[:, j] = PchipInterpolator(t, C[:, j])(tg)
        else:
            raise ValueError(method)
    return tg, G


def monotonicity_report(t, C):
    """For each method, how many 1-s steps go backwards (negative rate) and
    the most negative rate. A cumulative counter can never go backwards."""
    out = {}
    for m in ["linear", "spline", "pchip"]:
        tg, G = resample(t, C, 0.1, m)          # fine grid shows overshoot
        d = np.diff(G, axis=0)
        out[m] = {"negative_steps": int((d < 0).sum()),
                  "worst_rate_Bps": float((d.min(axis=0) / 0.1).min())}
    return out


def interp_leave_one_out(t, C, col=1, every=10):
    """Error check: drop every 10th sample, interpolate it from the others,
    compare with the true value (bytes). Gives the interpolation error."""
    keep = np.ones(t.size, bool)
    keep[every::every] = False
    keep[-1] = True
    tt, cc = t[keep], C[keep, col]
    truth, tq = C[~keep, col], t[~keep]
    res = {}
    for m, f in [("linear", interp1d(tt, cc)), ("spline", CubicSpline(tt, cc)),
                 ("pchip", PchipInterpolator(tt, cc))]:
        e = f(tq) - truth
        res[m] = {"rms_bytes": float(np.sqrt(np.mean(e ** 2))),
                  "max_abs_bytes": float(np.abs(e).max())}
    return res


# --------------------------------------------------------------- Lecture 7
def rate(G, h_samples=1, scheme="backward", dt_grid=1.0):
    """Rate from a uniformly sampled counter, step H = h_samples*dt_grid.
    forward : (c[i+k]-c[i])/H      error O(H)  (needs the future)
    backward: (c[i]-c[i-k])/H      error O(H)  (causal: a real monitor)
    centered: (c[i+k]-c[i-k])/(2H) error O(H^2)
    Ends that cannot be computed are NaN."""
    k, H = h_samples, h_samples * dt_grid
    R = np.full(G.shape, np.nan)
    if scheme == "forward":
        R[:-k] = (G[k:] - G[:-k]) / H
    elif scheme == "backward":
        R[k:] = (G[k:] - G[:-k]) / H
    elif scheme == "centered":
        R[k:-k] = (G[2 * k:] - G[:-2 * k]) / (2 * H)
    else:
        raise ValueError(scheme)
    return R


def wrap32(c):
    """What a 32-bit SNMP counter would show."""
    return np.mod(c, WRAP32)


def unwrap32(cw):
    """Repair wraps before differentiating: every negative jump means the
    counter passed 2^32, so add 2^32 from that point on."""
    d = np.diff(cw)
    fix = np.concatenate([[0], np.cumsum(d < 0)]) * WRAP32
    return cw + fix


def mbps_total(G, h_samples=1):
    """Total traffic (sent + received) in Mbit/s, backward difference."""
    R = rate(G[:, :2], h_samples, "backward")
    return (R[:, 0] + R[:, 1]) * 8e-6


def level_score(G, h_samples=1):
    """Level alarm score: total rate in Mbit/s."""
    return np.nan_to_num(mbps_total(G, h_samples))


def slope_score(G, smooth_s=5, latch_s=30):
    """Rate-of-change alarm score in Mbit/s per s.
    1) total rate with a 1 s backward difference,
    2) smoothed by a causal moving average of smooth_s seconds,
    3) its derivative (backward difference over smooth_s seconds),
    4) latched: the largest rise seen in the last latch_s seconds, so the
       alarm stays on for the flood that follows the rise."""
    r = level_score(G, 1)
    w = np.ones(smooth_s) / smooth_s
    rs = np.convolve(r, w)[: r.size]                 # causal average
    s = np.zeros_like(rs)
    s[smooth_s:] = (rs[smooth_s:] - rs[:-smooth_s]) / smooth_s
    s = np.maximum(s, 0)
    out = np.empty_like(s)
    for i in range(s.size):                          # trailing maximum
        out[i] = s[max(0, i - latch_s + 1): i + 1].max()
    return out


def alarm_to_events(alarm, tg, merge_gap_s=15, min_len_s=3):
    """Turn a 0/1 alarm per second into incidents [start, end]."""
    idx = np.flatnonzero(alarm)
    if idx.size == 0:
        return []
    ev, s, e = [], idx[0], idx[0]
    for i in idx[1:]:
        if tg[i] - tg[e] <= merge_gap_s:
            e = i
        else:
            ev.append((s, e)); s = e = i
    ev.append((s, e))
    return [(s, e) for s, e in ev if tg[e] - tg[s] + 1 >= min_len_s]


def hysteresis_events(score_on, level, t_on, t_off, tg, merge_gap_s=15,
                      min_len_s=3):
    """Alarm switches ON when score_on > t_on and stays on while the level
    stays above t_off (so the end of the flood is measured)."""
    on = np.zeros(level.size, bool)
    active = False
    for i in range(level.size):
        if not active and score_on[i] > t_on:
            active = True
        elif active and level[i] < t_off:
            active = False
        on[i] = active
    return alarm_to_events(on, tg, merge_gap_s, min_len_s), on


# --------------------------------------------------------------- Lecture 2
def pca_fit(X):
    """X: samples x 4 (log rates). Returns mean, std, eigenvalues (descending)
    and eigenvectors of the covariance matrix of the standardized data."""
    mu, sd = X.mean(0), X.std(0, ddof=1)
    Z = (X - mu) / sd
    S = np.cov(Z, rowvar=False)
    lam, V = np.linalg.eigh(S)
    o = np.argsort(lam)[::-1]
    return mu, sd, lam[o], V[:, o]


def pca_residual(X, mu, sd, V, k=1):
    """Squared distance of each sample from the top-k subspace."""
    Z = (X - mu) / sd
    P = V[:, :k]
    Res = Z - (Z @ P) @ P.T
    return (Res ** 2).sum(1)


def log_rates(G):
    """The four 1-s rates, as log10(1 + rate): the PCA input."""
    R = np.nan_to_num(rate(G, 1, "backward"))
    return np.log10(1 + np.maximum(R, 0))


# --------------------------------------------------------------- Lecture 3
def fit_line(x, y):
    """Least squares y = a + b x via the normal equations; returns a, b, R^2."""
    A = np.column_stack([np.ones_like(x), x])
    a, b = np.linalg.solve(A.T @ A, A.T @ y)
    yhat = a + b * x
    r2 = 1 - ((y - yhat) ** 2).sum() / ((y - y.mean()) ** 2).sum()
    return float(a), float(b), float(r2)


# --------------------------------------------------------------- Lecture 6
def volume_mb(tg, rate_Bps, i0, i1):
    """Volume between grid indices i0..i1 by trapezoid and Simpson, in MB.
    Simpson needs an even number of intervals: drop the last one if odd."""
    x, y = tg[i0:i1 + 1], np.nan_to_num(rate_Bps[i0:i1 + 1])
    trap = trapezoid(y, x) / 1e6
    n = x.size - 1
    if n % 2 == 1 and n > 1:
        x2, y2 = x[:-1], y[:-1]
    else:
        x2, y2 = x, y
    simp = simpson(y2, x=x2) / 1e6 if x2.size >= 3 else trap
    return float(trap), float(simp)


def roc_auc(score, label):
    """ROC curve by sweeping the threshold over every score value;
    AUC by the trapezoid rule."""
    o = np.argsort(-score, kind="mergesort")
    s, y = score[o], label[o].astype(float)
    P, N = y.sum(), (1 - y).sum()
    tps, fps = np.cumsum(y), np.cumsum(1 - y)
    last = np.r_[np.diff(s) != 0, True]        # one point per distinct score
    tpr = np.r_[0, tps[last] / P]
    fpr = np.r_[0, fps[last] / N]
    return fpr, tpr, float(trapezoid(tpr, fpr))


def read_key(path, t0):
    """Red Team key: CSV with columns start,end,type. start/end are either
    seconds from the start of the log or clock times HH:MM:SS (same day)."""
    floods = []
    with open(path, newline="", encoding="utf-8") as f:
        for r in csv.DictReader(f):
            se = []
            for k in ("start", "end"):
                v = r[k].strip()
                if ":" in v:
                    hh, mm, ss = [int(x) for x in v.split(":")]
                    tt = t0.replace(hour=hh, minute=mm, second=ss)
                    se.append((tt - t0).total_seconds())
                else:
                    se.append(float(v))
            floods.append((se[0], se[1], r.get("type", "").strip()))
    return floods
