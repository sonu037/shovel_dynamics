# Which calibration does the shovel model need? The calibrations, the fit, and what we know wrongly. Used by random_shovels_calibrated.py and
# simscape_shovel.py in this folder. DESIGN CALCULATION in Python, not an experiment and not a result. Plan: ../test_plan.md.
# The shovel (M2/experiments/09 and 11) and the motors (M5/experiments/01) are the audited ones and are not edited. New here: a house that is
# tilted, and the calibration. Units: metre, kilogram, newton, radian. Set OMP_NUM_THREADS=1 before starting.
import os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); TOP = os.path.join(HERE, '..', '..', '..', '..')
sys.path[:0] = [HERE, os.path.join(TOP, 'M5', 'experiments', '01_which_motor_signals', 'design'), os.path.join(TOP, 'M2', 'experiments', '11_load_or_machine_condition', 'design')]
import condition_model as cm                                           # noqa: E402
from motor_and_drive import WAYS                                       # noqa: E402
g = cm.g
SIGNALS = {'electric power': WAYS[4], 'torque value, drive corrects for heat': WAYS[5]}      # the two motor signals that were enough in the motor test


# ---------------------------------------------------------------- a house that is not level
_level = g.handle_forces


def handle_forces_tilted(q, qd, qdd, d, dd, ddd, P):
    """The audited equations; gravity turned by P['tilt'] [rad] against the house (positive: the boom side is up). No entry or 0: the audited values."""
    fq, fd = _level(q, qd, qdd, d, dd, ddd, P); t = P.get('tilt', 0.0)
    if t:
        W, h, r = P['Md']*g.G, P['hM'], d + P['c']
        fq = fq + W*((r*np.cos(q + t) - h*np.sin(q + t)) - (r*np.cos(q) - h*np.sin(q))); fd = fd + W*(np.sin(q + t) - np.sin(q))
    return fq, fd


g.handle_forces = handle_forces_tilted


# ---------------------------------------------------------------- what we know wrongly: one standard deviation
DISTANCES = dict(Rs=.02, Rp=.01, hb=.05, hM=.05, LBS=.05, boom=.005, datum=.03, c=.05)                         # metre; boom angle in rad. The same for good and rough data
SHARES = {'good': dict(Md=.03, Izz=.1, Mh=.1, Mc=.1, muh=.2, muc=.2), 'rough': dict(Md=.15, Izz=.3, Mh=.5, Mc=.5, muh=.5, muc=.5)}
GEAR = {'good': 0.0, 'rough': .36}                                     # the gear factor of each drive is wrong by up to exp(0.36), i.e. 43 %, evenly spread
DRIVE_START = {'good': .02, 'rough': .30}                              # how far the fit may move the factor of each drive (1 % is in the motor data already)
LIGHT, HEAVY, SECOND = 8420., 30000., 15000.                           # steel weight, full dipper, second weight that is only looked at [kg]
WEIGHT_ERROR = {LIGHT: (.01, .2), HEAVY: (.03, .5), SECOND: (.03, .5)}   # of the weighed mass (share) and of its place in the dipper [m]
FORCE_NOISE = 40e3                                                     # what the fit expects as an error of a hoist force [N]; crowd force 0.6 of it
SIZES = [*DISTANCES, *SHARES['good'], 'kh', 'kc']                      # kh, kc: factor of the hoist and of the crowd force reading
POSITIVE = ('Rs', 'Rp', 'Md', 'Izz', 'Mh', 'Mc', 'muh', 'muc', 'kh', 'kc')
DAILY = dict(muh=.03, muc=.03)                                         # the two gear losses, corrected on the day of digging in number 6, and how far they may move

# name: (known mass in the dipper [kg] or None, sizes that are corrected, model). Least work first: the order of the answer.
CALIBRATIONS = {
    '1. none': (None, [], 'full'),
    '2. empty dipper, simple': (0., ['kh', 'kc'], 'full'),
    '3. empty dipper, full': (0., [k for k in SIZES if k != 'Md'], 'full'),
    '4. steel weight': (LIGHT, SIZES, 'full'),
    '5. full dipper': (HEAVY, SIZES, 'full'),
    '6. full dipper and a daily check': (HEAVY, SIZES, 'full'),
    'number 5 with the simple textbook model': (HEAVY, [k for k in SIZES if k not in ('Rs', 'Rp', 'hb', 'hM')], 'simple')}
ORDER = list(CALIBRATIONS)[:6]


def spread(E, data, distances=1.0):
    """How far each size may be wrong, as the start of the fit: one standard deviation around the size we know."""
    s = {k: v*distances for k, v in DISTANCES.items()}; s.update({k: v*E[k] for k, v in SHARES[data].items()}); s['kh'] = s['kc'] = DRIVE_START[data]; return s


def known_sizes(P, e, data, distances=1.0):
    """The sizes we know of the shovel P. e: one normal number per size (or 1 for one standard deviation upwards)."""
    E = dict(P)
    for k, s in DISTANCES.items():
        E[k] = P[k] + e[k]*s*distances
    for k, s in SHARES[data].items():
        E[k] = P[k]*(1 + e[k]*s) if s < .25 else P[k]*float(np.exp(e[k]*s))       # large errors as a factor, so that no size gets negative
    return E


# ---------------------------------------------------------------- the fit
def fit(groups, E, free, s, mass_error=None, place=(0., 0.), noise=FORCE_NOISE):
    """Damped least squares. groups: list of (signals, known mass in the dipper). The measured drive forces are compared with the calculated ones,
    and every size is held at the value we know with its spread s, so it moves only as far as the data ask for it. With a known mass its place and
    its weighing error are fitted too (mass_error = share, metre), from the place where we believe it is. Returns the corrected sizes."""
    free, s = list(free), dict(s)
    if mass_error:
        free += ['along', 'height', 'weighing']; s.update(along=mass_error[1], height=mass_error[1], weighing=mass_error[0])
    Z = dict(E, kh=E.get('kh', 1.), kc=E.get('kc', 1.), along=0., height=0., weighing=0.); step = np.array([s[k] for k in free]); x = np.zeros(len(free))

    def sizes(x):
        Q = dict(Z)
        for k, v, c in zip(free, x, step):
            Q[k] = (Z[k]*np.exp(v*c/Z[k]) if Z[k] else 0.) if k in POSITIVE else Z[k] + v*c
        return Q

    def rest(x):
        Q = sizes(x); out = []
        for o, m in groups:
            f = cm.forces(o, with_mass(Q, m, place)); out += [o['Fh'] - f['Fh']/Q['kh'], (o['Fm'] - f['Fm']/Q['kc'])/.6]
        return np.concatenate(out)/noise
    lam, r = 0., rest(x); cost = r @ r + x @ x
    for _ in range(40):
        J = np.array([(rest(x + 1e-3*u) - r)/1e-3 for u in np.eye(len(x))]).T; H = J.T @ J + np.eye(len(x)); b = J.T @ r + x
        for _ in range(6):
            dx = -np.linalg.solve(H + lam*np.diag(np.diag(H)), b); r1 = rest(x + dx); c1 = r1 @ r1 + (x + dx) @ (x + dx)
            if np.isfinite(c1) and c1 <= cost*(1 + 1e-12):
                break
            lam = max(10*lam, 1e-3)
        else:
            break
        gain, x, r, cost = cost - c1, x + dx, r1, c1; lam = lam/10 if lam > 1e-6 else 0.
        if gain < 1e-5*cost and lam < 1e-2:
            break
    return sizes(x)


def with_mass(Q, m, place):
    """The shovel Q with a known mass m in the dipper. place: ahead of and above the bail, where we believe it is [m]; the fit may move it."""
    return cm.add_mass(Q, m*(1 + Q['weighing']), Q['datum'] + place[0] + Q['along'], Q['hb'] + place[1] + Q['height']) if m else Q


def join(items, readings):
    """Several motions as one, with the drive forces that were read from the motors."""
    o = {k: np.concatenate([it[k] for it in items]) for k in ('q', 'qd', 'qdd', 'd', 'dd', 'ddd')}
    o['Fh'], o['Fm'] = (np.concatenate([F[k] for F in readings]) for k in ('hoist', 'crowd')); return o


def calibrate(name, E, data, runs, day=None, distances=1.0, believed=None):
    """One calibration. runs: known mass -> joined signals (0: empty dipper); day: signals of the empty dipper on the day of digging.
    believed: what we think is in the dipper (mass, place ahead of and above the bail), if not the mass of the plan at the bail."""
    mass, free, model = CALIBRATIONS[name]
    if model == 'simple':
        E = cm.standard_model(E, 'centre')
    if mass is None:
        return dict(E, kh=1., kc=1.)
    s = spread(E, data, distances); kg, *place = believed or (mass, 0., 0.); groups = [(runs[0.], 0.)] + ([(runs[mass], kg)] if mass else [])
    Q = fit(groups, E, free, s, WEIGHT_ERROR[mass] if mass else None, place)
    if name.startswith('6'):
        Q = fit([(day, 0.)], Q, DAILY, DAILY)
    return Q


# ---------------------------------------------------------------- what the calibrated model reads
def as_read(o, F, Q):
    """The signals with the drive forces F = (hoist, crowd) after the calibration."""
    return dict(o, Fh=F['hoist']*Q['kh'], Fm=F['crowd']*Q['kc'])


def load_error(o, F, Q, true, on, peak):
    """RMS error of the digging force while it digs, in % of the largest digging force. true: force at the tooth tip (Fx, Fy)."""
    x, y = cm.as_load(as_read(o, F, Q), Q); return float(100*np.sqrt(np.mean(((x - true[0])**2 + (y - true[1])**2)[on]))/peak)


def force_left_over(o, F, Q):
    """Force that the model reads at the tooth tip although nothing touches the empty dipper, RMS [kN]."""
    return cm.length(*cm.as_load(as_read(o, F, Q), Q))


def weigh(o, F, Q, guess=SECOND):
    """Mass in the dipper [kg] that explains the measured drive forces best."""
    a, b = cm.forces(o, Q), cm.forces(o, cm.add_mass(Q, guess, Q['datum'], Q['hb'])); m = as_read(o, F, Q); w = np.r_[np.ones(len(o['q'])), np.ones(len(o['q']))/.6]
    r, u = np.r_[m['Fh'] - a['Fh'], m['Fm'] - a['Fm']]*w, np.r_[b['Fh'] - a['Fh'], b['Fm'] - a['Fm']]*w; return float(guess*(r @ u)/(u @ u))
