"""Independent implementation of the M3/M4 momentum observers, for the audit of 22 Dec 2026.

Written from the equations, not copied from the project scripts:
  * Branch A (RK4 with 67 sub-steps) is reduced to its exact one-step gains.
  * Branch B (first-order hold) is run as an IIR filter with scipy.signal.lfilter.
  * The 3-state Kalman filter runs on many noise records at once (time on axis 0).
Conventions (M3): tau_drive = tau_model - tau_L, so an observer estimate is tau_L = Q = J'F.
Units: rad, m, N m, N, s.
"""
import hashlib
import numpy as np
import scipy.io as sio
from scipy.signal import lfilter

KO, TS = 20.0, 1.0 / 30.0
A_MACH = dict(g=9.80665, Md=54300.0, c=-1.32, Izz=287900.0, fv3=3800.0, fv4=1473.0, fc3=340.0, fc4=480.0)
Q3_M3, Q4_M3 = (10.0, 1000.0, 1.5e6), (1.0, 200.0, 1.5e5)   # process noise used in M3 and MS04P01
Q3_M4, Q4_M4 = (10.0, 1000.0, 5.0e4), (1.0, 200.0, 5.0e3)   # process noise used in Test9, MS04P02, P05, P06


def rms(x, axis=0):
    return np.sqrt(np.mean(np.square(x), axis=axis))


def md5(path):
    return hashlib.md5(open(path, "rb").read()).hexdigest()


def grid(t_end):
    return np.arange(int(round(t_end * 30)) + 1) * TS


def standard_motion(t):
    """Commanded M2 sine (45 +/- 15 deg, 8.75 +/- 2 m, pi/10 rad/s) after the 0.05 s input filter."""
    w = np.pi / 10
    g, ph = 1 / (1 + (0.05 * w) ** 2), w * t - 0.1 * w
    s, c = np.sin(ph), np.cos(ph)
    aq, ad = np.radians(15) * g, 2.0 * g
    return dict(q=np.radians(45) + aq * s, qd=aq * w * c, qdd=-aq * w * w * s,
                d=8.75 + ad * s, dd=ad * w * c, ddd=-ad * w * w * s)


def drive(m, P, eps, load=(0.0, 0.0)):
    """Drive torque and force that produce motion m against the load (inverse dynamics)."""
    r = m["d"] + P["c"]
    D = P["Izz"] + P["Md"] * r**2
    dpdt = D * m["qdd"] + (2 * P["Md"] * r * m["dd"]) * m["qd"]          # d/dt of (D qd)
    t3 = dpdt + P["Md"] * P["g"] * r * np.cos(m["q"]) + P["fv3"] * m["qd"] + P["fc3"] * np.tanh(m["qd"] / eps)
    f4 = P["Md"] * (m["ddd"] - r * m["qd"] ** 2 + P["g"] * np.sin(m["q"])) + P["fv4"] * m["dd"] \
        + P["fc4"] * np.tanh(m["dd"] / eps)
    return t3 - load[0], f4 - load[1]


def momentum_terms(q, qd, d, dd, t3, f4, P, eps):
    """p, h without Coulomb friction, Coulomb friction; each a pair (saddle, crowd)."""
    r = d + P["c"]
    r = r.reshape(r.shape + (1,) * (np.ndim(qd) - r.ndim)) if np.ndim(qd) > np.ndim(r) else r
    qq = q.reshape(r.shape) if np.ndim(q) != np.ndim(r) else q
    D = P["Izz"] + P["Md"] * r**2
    p = (D * qd, P["Md"] * dd)
    h = (t3 - P["Md"] * P["g"] * r * np.cos(qq) - P["fv3"] * qd,
         f4 - P["Md"] * P["g"] * np.sin(qq) - P["fv4"] * dd + P["Md"] * r * qd**2)
    fc = (P["fc3"] * np.tanh(qd / eps), P["fc4"] * np.tanh(dd / eps))
    return p, h, fc, D


def foh_gains(k=KO, ts=TS):
    phi = np.exp(-k * ts)
    b_new = (1 - (1 - phi) / (k * ts)) / k
    return phi, (1 - phi) / k - b_new, b_new


def rk4_gains(n=67, k=KO, ts=TS):
    """One-step gains of n RK4 sub-steps of z' = -k z + u with u linear over the step."""
    def step(z, u0, u1):
        h = ts / n
        for i in range(n):
            a, b, c = ((1 - s) * u0 + s * u1 for s in (i / n, (i + 0.5) / n, (i + 1) / n))
            k1 = a - k * z
            k2 = b - k * (z + h / 2 * k1)
            k3 = b - k * (z + h / 2 * k2)
            k4 = c - k * (z + h * k3)
            z = z + h / 6 * (k1 + 2 * k2 + 2 * k3 + k4)
        return z
    return step(1.0, 0, 0), step(0.0, 1.0, 0.0), step(0.0, 0.0, 1.0)


def linear_gmo(p, h, gains, k=KO):
    """tau_hat = k (p - z), z' = -k z + (h + k p), z(0) = p(0)."""
    phi, b_old, b_new = gains
    u = h + k * p
    z, _ = lfilter([b_new, b_old], [1, -phi], u, axis=0, zi=(p[0] - b_new * u[0])[None])
    return k * (p - z)


def kf_gmo(p, u, R, q, P0, gate=None, first_u=None):
    """3-state [p, tau, dtau/dt] Kalman filter. p, u: (N,) or (N, m). R: (N,). u: input to step k.
    gate=(gamma, thr): if innovation^2/S > thr^2, multiply Q by gamma for that step (MS04P06)."""
    one = p.ndim == 1
    if one:
        p, u = p[:, None], u[:, None]
    p, u = np.broadcast_arrays(p, u)
    N, m = p.shape
    F = np.array([[1, TS, TS**2 / 2], [0, 1, TS], [0, 0, 1]])
    Q = np.diag([q[0], (q[1] * TS) ** 2, (q[2] * TS) ** 2])
    x = np.zeros((3, m)); x[0] = p[0]
    C = np.broadcast_to(np.diag(P0), (m, 3, 3)).copy() if gate else np.diag(P0)[None].copy()
    tau, sig, fired = np.zeros((N, m)), np.zeros((N, C.shape[0])), np.zeros(N)
    sig[0] = np.sqrt(C[:, 1, 1])
    for k in range(1, N):
        x = F @ x
        x[0] += TS * u[k]
        base = F @ C @ F.T
        C1 = base + Q
        e = p[k] - x[0]
        if gate:
            hit = e**2 / (C1[:, 0, 0] + R[k]) > gate[1] ** 2
            C1[hit] = base[hit] + gate[0] * Q
            fired[k] = hit.mean()
        K = C1[:, :, 0] / (C1[:, 0, 0] + R[k])[:, None]
        x = x + K.T * e
        C = C1 - K[:, :, None] * C1[:, 0, :][:, None, :]
        tau[k], sig[k] = x[1], np.sqrt(C[:, 1, 1])
    if one:
        tau = tau[:, 0]
    return (tau, sig[:, 0], fired) if gate or sig.shape[1] == 1 else (tau, sig, fired)


def mean_input(h):
    """Average of old and new sample, as in the M3 prediction step (index 0 unused)."""
    u = np.array(h, float)
    u[1:] = 0.5 * (h[1:] + h[:-1])
    return u


def park_miller(n, seed):
    """The 'minimal standard' generator and Box-Muller pair used by the M3 builder."""
    s, u = seed % 2147483647, np.empty(2 * n)
    for i in range(2 * n):
        s = s * 16807 % 2147483647
        u[i] = s / 2147483647
    a, th = np.sqrt(-2 * np.log(np.maximum(u[0::2], 1e-15))), 2 * np.pi * u[1::2]
    return a * np.cos(th), a * np.sin(th)


def struct(path, *names):
    """Walk a MATLAB v5 file by field names."""
    x = sio.loadmat(path, squeeze_me=True, struct_as_record=False)
    for n in names:
        x = x[n] if isinstance(x, dict) else getattr(x, n)
    return x
