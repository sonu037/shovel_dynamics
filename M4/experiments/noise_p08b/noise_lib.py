"""MS04-NOISE: the estimators and the fixed design rule. Used by the design, run and test scripts.

All estimators read the same two signals of the saddle channel (30 Hz samples, no acceleration):
    p = D11(d4) q3dot                      momentum
    h = tau3 - gravity - viscous friction  torque balance without the load   (dp/dt = h + tau_load)
and differ only in the filter that turns p and h into the load torque tau_load. Fy = tau_load / ((d4 + 1.5) cos q3).
    RAW  momentum balance over one sample, no filter (finite-difference inverse dynamics)
    B    M3 Branch B: momentum observer, gain kO, exact first-order hold (leaves Coulomb friction out)
    BW   RAW followed by a causal 2nd-order Butterworth low-pass
    KE   3-state Kalman filter [p, tau, dtau/dt], process noise set by the equal-bandwidth rule below
    K3   the Kalman filter of M3 with M3's numbers, unchanged
Equal-bandwidth rule: B, BW and KE pass a load of frequency w_b with the same -3 dB. w_b is one design number, 20 rad/s
(M3's kO), chosen before any data. No arm is told the noise level or the load.
The filters themselves are those of M3/audit/MS03_audit_2026-12-22/gmo_check.py, checked there against the M3 archive.
"""
import sys
from pathlib import Path

import numpy as np
from scipy import signal
from scipy.optimize import brentq

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "M3/audit/MS03_audit_2026-12-22"))
import gmo_check as G  # noqa: E402

TS, WB = G.TS, 20.0
TRUE = dict(G.A_MACH)
WRONG = dict(TRUE, Md=1.05 * TRUE["Md"], Izz=1.10 * TRUE["Izz"], c=TRUE["c"] + 0.05)   # the P08B wrong set
EPS, STATION = 3e-4, 1.5          # friction smoothing of M3 and MS03-IND1; bail point ahead of d4 [m]
ARMS = ("RAW", "B", "BW", "KE", "K3")
F = np.array([[1, TS, TS**2 / 2], [0, 1, TS], [0, 0, 1]])


def kf_steady(lam):
    """Steady gain of the 3-state filter with measurement variance 1 and third-state noise (lam Ts)^2."""
    from scipy.linalg import solve_discrete_are
    H, Q = np.array([[1.0, 0, 0]]), np.diag([0, 0, (lam * TS) ** 2])
    P = solve_discrete_are(F.T, H.T, Q, np.eye(1))
    return (P @ H.T / (P[0, 0] + 1)).ravel()


def kf_io(K):
    """State matrices of the steady filter; inputs p_k and u_k = (h_k + h_{k-1})/2; output tau."""
    M = np.eye(3) - np.outer(K, [1, 0, 0])
    return M @ F, np.c_[K, M @ [TS, 0, 0]]


def arm_filters(arm, wb=WB, lam=None):
    """Transfer functions (b, a) from p and from h to the load torque; constant-gain arms only."""
    if arm == "B":
        phi, b0, b1 = G.foh_gains(wb)
        return ([wb * (1 - b1 * wb), -wb * (phi + b0 * wb)], [1, -phi]), ([-wb * b1, -wb * b0], [1, -phi])
    if arm in ("RAW", "BW"):
        b, a = (np.array([1.0]), np.array([1.0])) if arm == "RAW" else signal.butter(2, wb / np.pi * TS)
        return (np.convolve(b, [1 / TS, -1 / TS]), a), (np.convolve(b, [-0.5, -0.5]), a)
    A, Bi = kf_io(kf_steady(lam))
    n, a = signal.ss2tf(A, Bi[:, :1], [[0, 1, 0]] @ A, [[0, 1, 0]] @ Bi[:, :1])
    m, _ = signal.ss2tf(A, Bi[:, 1:], [[0, 1, 0]] @ A, [[0, 1, 0]] @ Bi[:, 1:])
    return (n[0], a), (np.convolve(m[0], [0.5, 0.5]), a)


def load_response(arm, w, **k):
    """Complex gain from a sinusoidal load at w [rad/s] to the estimate: p = load/(jw), sampled."""
    (b, a), _ = arm_filters(arm, **k)
    return signal.freqz(b, a, worN=np.atleast_1d(w) * TS)[1] / (1j * np.atleast_1d(w))


def lam_for(wb):
    """Process-noise ratio lam = q/(D sigma_v) [1/s^3] that puts the filter's -3 dB point at wb."""
    f = lambda x: abs(load_response("KE", wb, lam=np.exp(x))[0]) - np.sqrt(0.5)
    return float(np.exp(brentq(f, np.log((wb / 10) ** 3), np.log((wb * 3) ** 3))))


def noise_gain(bf, white=True):
    """rms out per rms in of a filter for white input."""
    x = np.zeros(6000); x[0] = 1
    return float(np.sqrt(np.sum(signal.lfilter(*bf, x) ** 2)))


def estimate(arm, q, qd, d, t3, P, wb=WB, lam=None):
    """Load torque estimate [N m]. q, d: (N,). qd, t3: (N,) or (N, records)."""
    p, h, fc, D = G.momentum_terms(q, qd, d, np.zeros_like(qd), t3, np.zeros_like(t3), P, EPS)
    p, hB, hA = p[0], h[0], h[0] - fc[0]
    if arm == "B":
        return G.linear_gmo(p, hB, G.foh_gains(wb), wb)
    if arm in ("RAW", "BW"):
        r = np.zeros_like(p)
        r[1:] = np.diff(p, axis=0) / TS - 0.5 * (hA[1:] + hA[:-1])
        r[0] = r[1]
        if arm == "RAW":
            return r
        b, a = signal.butter(2, wb / np.pi * TS)
        zi = signal.lfilter_zi(b, a).reshape((-1,) + (1,) * (r.ndim - 1))
        return signal.lfilter(b, a, r, axis=0, zi=zi * r[:1])[0]
    Dk = np.ravel(D if np.ndim(D) == 1 else D[:, 0])
    P0 = (1e4, 1e10, 1e12)
    if arm == "K3":
        return G.kf_gmo(p, G.mean_input(hA), (Dk * 3e-3) ** 2, G.Q3_M3, P0)[0]
    # KE: dividing p, h and tau by D11 sigma_v would give the constant-gain filter; run it directly
    A, Bi = kf_io(kf_steady(lam))
    x = np.zeros((3,) + p.shape[1:]); x[0] = p[0]
    u, out = G.mean_input(hA), np.zeros_like(p)
    for k in range(1, len(p)):
        x = np.tensordot(A, x, 1) + np.multiply.outer(Bi[:, 0], p[k]) + np.multiply.outer(Bi[:, 1], u[k])
        out[k] = x[1]
    return out


def to_fy(tau, q, d):
    arm = (d + STATION) * np.cos(q)
    return tau / (arm if tau.ndim == 1 else arm[:, None])


def lag_ms(est, ref, t, w=2 * np.pi / 9):
    """Amplitude ratio and lag [ms] of est behind ref at frequency w. Positive lag = the estimate is late."""
    X = np.c_[np.sin(w * t), np.cos(w * t), np.ones_like(t)]
    a, b = (np.linalg.lstsq(X, y, rcond=None)[0] for y in (est, ref))
    r = (a[0] + 1j * a[1]) / (b[0] + 1j * b[1])
    return abs(r), -np.angle(r) / w * 1e3
