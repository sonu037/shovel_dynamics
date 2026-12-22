"""MS04-EIV: model, noise, simulated instrument and the six calibration methods. Used by run_MS04_EIV.py and the tests.

Calibration = linear regression tau = Y theta, theta = [Md, Md c, Md c^2 + Izz, fv3, fc3, fv4, fc4], both channels, 30 Hz.
Errors in variables: the measured speeds enter Y, so noise in Y is multiplied by theta and biases least squares.
All arrays are (samples, records) or (samples, 1).
"""
import sys
from pathlib import Path

import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "M2/experiments/08_held_out/hload"))
import hload_predict as H  # noqa: E402  plant values, motions and controller rule of MS02P08B

T, GR, TS, EPS = H.T, H.g, 1 / 30, H.T["eps"]
NAMES = ("Md", "c", "Izz", "fv3", "fc3", "fv4", "fc4")
TRUE = np.array([T[k] for k in NAMES])
ARMS = ("LS", "LSF", "LSP", "IV", "IVX", "IVO")
KEEP = slice(150, None)                                             # t >= 5 s, as in Test2
STEP = (2 * np.pi / (4096 * 240), 2 * np.pi / (4096 * 109.3))       # encoder on the motor, rad and m (MS04-IND1, N4)
FCUT = 1.5                                                          # Hz, from MS04P03
START = TRUE * [1.05, 1, 1.10, 1, 1, 1, 1] + [0, 0.05, 0, 0, 0, 0, 0]       # IV: the wrong set of MS02P08B
START_X = TRUE * [0.80, 1, 1.50, 2, 2, 2, 2] + [0, 0.20, 0, 0, 0, 0, 0]     # IVX: a much worse start ...
WC_X = 3.0                                                                  # ... and a five times slower simulated controller


def theta(p):
    return np.array([p[0], p[0] * p[1], p[0] * p[1] ** 2 + p[2], *p[3:]])


def phys(th):
    return np.array([th[0], th[1] / th[0], th[2] - th[1] ** 2 / th[0], *th[3:]])


def diff4(x):
    """Test2's acceleration: fourth-order central difference; np.gradient on the first and last two samples."""
    y = np.empty_like(x)
    y[2:-2] = (-x[4:] + 8 * x[3:-1] - 8 * x[1:-3] + x[:-4]) / (12 * TS)
    y[:2], y[-2:] = np.gradient(x[:4], TS, axis=0)[:2], np.gradient(x[-4:], TS, axis=0)[2:]
    return y


def lowpass(x, fc=FCUT):
    """Zero-phase 4th-order Butterworth, run forward and backward along the samples (offline use only)."""
    return signal.sosfiltfilt(signal.butter(4, fc * 2 * TS, output="sos"), x, axis=0)


def regressor(q, qd, qdd, d, dd, ddd):
    """Rows of the saddle and the crowd channel: two lists of 7 columns (None = zero column)."""
    c, s = np.cos(q), np.sin(q)
    return ([d * d * qdd + 2 * d * dd * qd + GR * d * c, 2 * d * qdd + 2 * dd * qd + GR * c, qdd, qd, np.tanh(qd / EPS), None, None],
            [ddd - d * qd ** 2 + GR * s, -qd ** 2, None, None, None, dd, np.tanh(dd / EPS)])


def simulate(p, case, wc=15.0, gains=None, load=1e5, t_end=65.0):
    """Closed loop of MS02P08B with parameters p: RK4 at 300 Hz, returned at 30 Hz as (q, qd, qdd, d, dd, ddd).

    wc and gains (parameters the PID gains are computed from; default: the true ones, as in P08B) describe the simulated controller.
    The reference motion and the 1/9 Hz load of P08B are known to the simulation; it never sees a measured signal."""
    Md, c, Izz, fv3, fc3, fv4, fc4 = p
    k = TRUE if gains is None else gains
    a = H.CASES[case]; qB, qA, dB, dA, w = np.deg2rad(a[0]), np.deg2rad(a[1]), *a[2:]
    J, M = k[2] + k[0] * (dB + k[1]) ** 2, k[0]
    x = np.array([qB, qA * w, dB, dA * w, Md * GR * (dB + c) * np.cos(qB) / (J * wc ** 3 / 4), Md * GR * np.sin(qB) / (M * wc ** 3 / 4)])

    def f(t, x):
        q, v, d, u, i3, i4 = x.tolist(); s, co = np.sin(w * t), np.cos(w * t); r = d + c; F = load * np.sin(2 * np.pi / 9 * t)
        e3, e4 = qB + qA * s - q, dB + dA * s - d
        u3 = J * (wc ** 2 * e3 + wc ** 3 / 4 * i3 + 2 * wc * (qA * w * co - v)); u4 = M * (wc ** 2 * e4 + wc ** 3 / 4 * i4 + 2 * wc * (dA * w * co - u))
        qdd = (u3 + (d + 1.5) * F * np.cos(q) - (2 * Md * r * u * v + Md * GR * r * np.cos(q) + fv3 * v + fc3 * np.tanh(v / EPS))) / (Izz + Md * r * r)
        ddd = (u4 + F * np.sin(q) - (-Md * r * v * v + Md * GR * np.sin(q) + fv4 * u + fc4 * np.tanh(u / EPS))) / Md
        return np.array([v, qdd, u, ddd, e3, e4])

    h, out = 1 / 300, []
    for n in range(round(t_end * 300) + 1):
        k1 = f(n * h, x)
        if n % 10 == 0:
            out.append([x[0], x[1], k1[1], x[2], x[3], k1[3]])
        k2 = f((n + 0.5) * h, x + h / 2 * k1); k3 = f((n + 0.5) * h, x + h / 2 * k2); k4 = f((n + 1) * h, x + h * k3)
        x = x + h / 6 * (k1 + 2 * k2 + 2 * k3 + k4)
    return tuple(np.array(out).T[:, :, None])


def measure(s, noise=(0, 0, 0), rng=None, n=1, encoder=True):
    """Measured signals. noise: rms of speed (rad/s and m/s), torque (N m), force (N). The known load is added back, as in Test2."""
    add = lambda x, sd: x[:, None] + (sd * rng.standard_normal((len(x), n)) if sd else 0.0)
    q, d = (np.round(s[k] / e) * e if encoder else s[k] for k, e in zip("qd", STEP))
    q, d, F = q[:, None], d[:, None], s["F"][:, None]
    return dict(q=q, d=d, qd=add(s["qd"], noise[0]), dd=add(s["dd"], noise[0]),
                t3=add(s["u3"], noise[1]) + (d + 1.5) * F * np.cos(q), t4=add(s["u4"], noise[2]) + F * np.sin(q))


def equations(m, instruments, arms=ARMS, fc=FCUT):
    """For each arm: (Y, Z, tau) per channel, samples t >= 5 s. Z = Y for the least-squares arms."""
    flt = lambda R: [[None if y is None else lowpass(y, fc) for y in ch] for ch in R]
    q, d, qd, dd, tau = m["q"], m["d"], m["qd"], m["dd"], (m["t3"], m["t4"])
    out = {}
    if "LS" in arms:
        Y = regressor(q, qd, diff4(qd), d, dd, diff4(dd)); out["LS"] = (Y, Y, tau)
    ft = tuple(lowpass(x, fc) for x in tau)
    if set(arms) - {"LS", "LSP"}:
        a, b = lowpass(qd, fc), lowpass(dd, fc); Y = flt(regressor(q, a, diff4(a), d, b, diff4(b)))
        for arm in arms:
            if arm not in ("LS", "LSP"):
                out[arm] = (Y, Y if arm == "LSF" else flt(regressor(*instruments[arm])), ft)
    if "LSP" in arms:
        a, b = lowpass(q, fc), lowpass(d, fc); va, vb = diff4(a), diff4(b)
        Y = flt(regressor(q, va, diff4(va), d, vb, diff4(vb))); out["LSP"] = (Y, Y, ft)
    return out


def moments(Y, Z, tau):
    """Per channel: Z'Y (R,7,7), Z'tau (R,7), Y'Y, Y'tau and tau'tau, from the samples t >= 5 s."""
    out = []
    for y, z, t in zip(Y, Z, tau):
        R = max(np.shape(x)[1] for x in (*y, *z, t) if x is not None)
        A, B, b, e = np.zeros((R, 7, 7)), np.zeros((R, 7, 7)), np.zeros((R, 7)), np.zeros((R, 7))
        dot = lambda u, v: np.einsum("ij,ij->j", *np.broadcast_arrays(u[KEEP], v[KEEP]))
        for i in range(7):
            if z[i] is not None:
                b[:, i], e[:, i] = dot(z[i], t), dot(y[i], t)
                for j in range(7):
                    if y[j] is not None:
                        A[:, i, j], B[:, i, j] = dot(z[i], y[j]), dot(y[i], y[j])
        out.append((A, b, B, e, dot(t, t), t[KEEP].shape[0]))
    return out


def solve(sets, weights=True):
    """theta (7, R) from the moments of one or more data sets. One re-weighting step: each channel divided by its residual rms."""
    ch = [[sum(m[j][k] for m in sets) for k in range(6)] for j in (0, 1)]

    def fit(w):
        A, b = ch[0][0] + w[:, None, None] * ch[1][0], ch[0][1] + w[:, None] * ch[1][1]
        s = np.sqrt(np.abs(np.einsum("rii->ri", ch[0][2] + w[:, None, None] * ch[1][2])))        # column scaling, for round-off only
        return np.linalg.solve(A / s[:, :, None] / s[:, None, :], (b / s)[..., None])[..., 0] / s
    th = fit(np.ones(ch[0][0].shape[0]))
    if weights:
        v = [(c[4] - 2 * np.einsum("ri,ri->r", th, c[3]) + np.einsum("ri,rij,rj->r", th, c[2], th)) / c[5] for c in ch]
        th = fit(v[0] / v[1])
    return th.T


def load_error(th, s):
    """rms of the Fy error [kN] that the parameter error alone causes on the noise-free loaded motion s, t >= 5 s (saddle channel)."""
    x = lambda k: s[k][:, None]
    Y = regressor(x("q"), x("qd"), diff4(x("qd")), x("d"), x("dd"), diff4(x("dd")))[0]
    G = np.hstack([np.zeros_like(x("q")) if y is None else y for y in Y])[KEEP] / ((x("d") + 1.5) * np.cos(x("q")))[KEEP]
    D = np.asarray(th).reshape(7, -1) - theta(TRUE)[:, None]
    return np.sqrt(np.mean((G @ D) ** 2, 0)) / 1e3
