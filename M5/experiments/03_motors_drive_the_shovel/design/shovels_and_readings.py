# Random shovels that are calibrated with a known weight and then dig, driven by their motors. Which motor signals give the digging force?
# Shared by all scripts of this folder. DESIGN CALCULATION in Python, not an experiment and not a result. Plan: ../test_plan.md.
# Imported and not edited, all audited: shovels, errors and calibration (M5/experiments/02_which_calibration), motor data and the reading of the electric
# power (M5/experiments/01_which_motor_signals), sensors, noise and the average that waits (M4/experiments/sensor_and_filter_choice).
# New here: the motors drive the shovel (motor_driven_shovel.py), hard spots in the ground, and the torque value and the power read together.
import os, sys
os.environ.setdefault('OMP_NUM_THREADS', '1')
from pathlib import Path
import numpy as np
TOP = Path(__file__).resolve().parents[4]
sys.path[:0] = [str(Path(__file__).resolve().parent), str(TOP/'M4/experiments/sensor_and_filter_choice/design')]
import digging_shovels as D                                            # noqa: E402  the sensor and filter test
import motor_driven_shovel as ms                                       # noqa: E402
from calibration import calibrate, cm, join, known_sizes               # noqa: E402
from motor_and_drive import RATED_HZ, torque_from_power, with_heat_correction      # noqa: E402
rc, rm, g = D.rc, D.rm, D.g
DRIVES = ('hoist', 'crowd')
WAYS = ('electric power', 'plain torque value', 'torque value, drive corrects for heat', 'torque value and power together')
LOOKED_AT = ('exact motor forces', 'together, field curve not known')  # not judged
ROWS = WAYS + LOOKED_AT
NOISE = D.NOISE                                                        # quiet and rough, as in the sensor and filter test
FILTER, BAND = D.FILTERS[4], 5.0                                       # the average that waits half a second, at its setting
FINE, SUB = 60.0, 50                                                   # values per second that are kept, steps of 0.33 ms in between (1 ms is too long when the dipper is stuck)
EVERY = 2                                                              # one of two is read: 30 readings per second
FROM, TO, END = D.FROM, D.TO, D.END                                    # judged from 24 to 72 s, solved until 74 s
STALL = {'hoist': 1.54e6, 'crowd': 745e3}                              # largest forces of a WK-20 [N]
SET_TO = {'hoist': (.85, 1.), 'crowd': (.5, 1.)}                       # the torque limit that is set in the drive / the largest force; not known for a WK-20
OCTOBER = 0.2                                                          # field curve that would fit the October recordings; 1 is a straight line
# yield_speed: tooth speed at which the ground gives 71 % of its strength [m/s]. Hard spots: how many in 48 s, their strength [N], how long [s]; they may overlap.
# push: while digging the operator asks for this share of the way to the longest crowd travel. Chosen before the test so that the motors work at their limit for
# about as long as those of a real shovel (Chavez Peralta et al. 2026, Figures 12 and 14): hoist 14 %, crowd 27 % of the time.
CROWD_END = 9.1                                                        # longest crowd travel that is asked for [m]
STATION = (5.9, 10.78)                                                 # place of the bail along the handle [m]; the audited limits are 5.89 and 10.79
TIGHT = 5e3                                                            # the rope always pulls with more than this [N]; the shovel model has no slack rope
GROUNDS = {'smooth ground': dict(yield_speed=(.04, .04), spots=0), 'hard spots': dict(yield_speed=(.1, .4), spots=8, strength=(.8e6, 1.6e6), long=(3., 8.), push=(.8, 1.)),
           'stuck for 10 seconds': dict(yield_speed=(.04, .04), spots=1, strength=(3e6, 3e6), long=(10., 10.), push=(.8, 1.))}


# ------------------------------------------------------------------ the motors
def motor_numbers(s, hot, corrected, share):
    """The numbers of both motors for motor_driven_shovel.py. corrected: the drive measures the rotor temperature, with a small error, and corrects for it."""
    out = {}
    for k in DRIVES:
        M, h = with_heat_correction(s['M'][k], hot[k], s['K'][k]['temp']) if corrected else (s['M'][k], hot[k])
        out[k] = np.array([M['FN'], M['vN'], M['im'], M['iq'], ms.WB*M['Rr']/M['Ls'], h, s['limit'][k], share])
    return out


def recorded(M, K, hot, i, r, slip, speed, slope):
    """What is measured on a motor without noise: power as a torque, frequency. i: current, r: true field, both as complex numbers. slope: how to take a rate."""
    f = speed + slip; flux = M['leak']*i + M['Lm']**2/M['Ls']*r; v = hot*M['rs']*i + 1j*f*flux + slope(flux)/ms.WB
    f = f + (slope(i)/i).imag/ms.WB; return (v*np.conj(i)).real*K['volt']*K['clamp'], np.abs(i)*K['clamp'], f


def work_out_heat(records, K, share, dt, wrap):
    """Rotor resistance / the one the drive uses, from the torque value and the power of the same motor. records: (torque value, field current, power as a torque,
    frequency). The heat is the one with which both agree best while the motor turns faster than 5 Hz and carries load; without load it stays near 1."""
    im, iq0, slip = K['settings']; a = ms.WB*slip*im/iq0; grid = np.arange(.6, 1.45, .1); e = 4e-4*(grid - 1)**2; n = 0; total = 0*grid
    for u, id_, power, f in records:
        use = (np.abs(f) > 5/RATED_HZ) & (np.abs(u) > .1); use[:0 if wrap else int(10/dt)] = False; n += use.sum()
        total += [((ms.torque_with_heat(u, id_, im, iq0, a, h, share, dt, wrap) - power)[use]**2).sum() for h in grid]
    e = e + total/max(n, 1); j = int(np.clip(np.argmin(e), 1, len(grid) - 2)); x = (e[j - 1] - e[j + 1])/2/(e[j - 1] - 2*e[j] + e[j + 1]); return float(grid[j] + .1*np.clip(x, -1, 1))


def together(u, id_, K, heat, share, dt, wrap):
    im, iq0, slip = K['settings']; return ms.torque_with_heat(u, id_, im, iq0, ms.WB*slip*im/iq0, heat, share, dt, wrap)


# ------------------------------------------------------------------ the day of the calibration
def calibrated(s, E, share, r):
    """The sizes that we believe after the calibration with a steel weight, for every way. Every way is calibrated with its own readings."""
    parts = {0.: s['items'][('calibration', 0.)][:3], rc.LIGHT: s['items'][('calibration', rc.LIGHT)]}; items = [(m, it) for m, L in parts.items() for it in L]
    dt = 1/rc.rs.FS; slope = lambda x: (np.roll(x, -1) - np.roll(x, 1))/2/dt; F = [{w: {} for w in ROWS} for _ in items]
    for k in DRIVES:
        M, K = s['M'][k], s['K'][k]; force, speed = rm.DRIVES[k]; records = []
        for f, (_, it) in zip(F, items):
            o, hot = it['o'], it['hot']; need, sp = o[force]/M['FN'], o[speed]/M['vN']; n = r.normal(0, .005, (4, len(need)))
            for corrected in (True, False):
                Y, R = ms.follow(need, sp, motor_numbers(s, hot, corrected, share)[k], dt)
                if corrected:
                    f[WAYS[2]][k] = (Y[:, 0]*K['drive'] + n[0])*K['FN']
            P, A, fr = recorded(M, K, hot[k], Y[:, 1] + 1j*Y[:, 2], R, Y[:, 3], sp, slope); u, id_, power = Y[:, 0]*K['drive'] + n[1], Y[:, 1]*K['drive'] + n[2], torque_from_power(P, A, fr, K) + n[3]
            f[WAYS[1]][k], f[WAYS[0]][k], f[LOOKED_AT[0]][k] = u*K['FN'], power*K['FN'], o[force]; records.append((u, id_, power, fr))
        for w, sh in ((WAYS[3], share), (LOOKED_AT[1], 1.)):
            heat = work_out_heat(records, K, sh, dt, True)
            for f, (u, id_, _, _) in zip(F, records):
                f[w][k] = together(u, id_, K, heat, sh, dt, True)*K['FN']
    out = {}
    for w in ROWS:
        part = lambda m: join([it['o'] for x, it in items if x == m], [{k: f[w][k]*s['wrong'][k] for k in DRIVES} for f, (x, _) in zip(F, items) if x == m])
        out[w] = calibrate(D.CALIBRATION, E, D.DATA, {m: part(m) for m in parts})
    return out


# ------------------------------------------------------------------ the day of digging
def ground(r, z, spots, strength=(0., 0.), long=(0., 0.), push=(0., 0.)):
    """Strength of the ground over 48 s [N], 100 values per second: strokes with six hits, as in the sensor and filter test, and hard spots of a given strength.
    Second table: how far the crowd is asked to go into the bank during a stroke [m], never beyond the longest crowd travel."""
    table, _, _ = D.load_with_hits(r, z); size = np.hypot(*table); x = np.clip(z['qd']/np.abs(z['qd']).max(), 0, 1); stroke = x*x*(3 - 2*x); hard = 0*size
    for t0 in r.choice(z['t'][stroke > .3], spots) if spots else ():
        e, hold = r.uniform(.1, .5), r.uniform(*long); a = (z['t'] - t0) % ms.PERIOD; u, d = np.clip(a/e, 0, 1), np.clip((a - e - hold)/e, 0, 1)
        hard = np.maximum(hard, r.uniform(*strength)*.5*(np.cos(np.pi*d) - np.cos(np.pi*u)))
    return np.maximum(size, hard*np.minimum(1, 5*stroke)), r.uniform(*push)*(CROWD_END - z['d'])*stroke


def numbers(P):
    return np.array([P[k] for k in ms.SIZES], float)


def setup(P, mm):
    keep = g.reference; g.reference = D.reference
    try:
        return g.plant_setup(P, mm)
    finally:
        g.reference = keep


def from_states(X, Y, S, P, fine=FINE):
    """States and values of a run in the form that the sensor and filter test reads."""
    o = dict(zip(ms.OUT, Y.T)); o.update(zip(ms.START, X.T)); return D.with_crowd(dict(o, t=np.arange(len(X))/fine, setup=S), P)


def dig(P, mm, tables, motors, fine=FINE, sub=SUB):
    S = setup(P, mm); H, C = motors['hoist'], motors['crowd']; n = int(round(END*fine)); x0 = np.array([S['q0'], 0, S['d0'], 0, 0, 0, 0, 0, H[2], 0, H[2], C[2], 0, C[2]], float)
    X, Y = ms.run(x0, numbers(P), np.array([S[k] for k in ms.SETUP], float), np.array(mm, float), *tables, H, C, n, sub, 1/fine/sub); return from_states(X, Y, S, P, fine)


def shovel(start, i, ground_name, share=1.):
    """Shovel number i of a start number: drawn, calibrated, and one digging run with a plain drive and one with a drive that corrects for heat."""
    s = rc.draw(start, i, 'normal'); r = np.random.default_rng([start, i, 2]); tilt, change = rc.WORLDS['normal']
    for _ in range(2):                                                 # the same random numbers as in rc.draw; the second round is the day of digging
        P = dict(s['P'], tilt=np.radians(tilt)*r.normal())
        for k in rc.FRICTION:
            P[k] *= float(np.exp(change*r.normal()))
        hot = {k: r.uniform(.8, 1.2) for k in DRIVES}
    r = np.random.default_rng([start, i, 7]); P['EA'] = float(np.exp(r.uniform(np.log(1.4e8), np.log(5.4e8))));
    s['limit'] = {k: min(r.uniform(1.25, 1.5), r.uniform(*SET_TO[k])*STALL[k]/s['M'][k]['FN']) for k in DRIVES}; s['wrong'] = {k: float(np.exp(rc.GEAR[D.DATA]*s['gear'][k])) for k in DRIVES}
    E = known_sizes(s['P'], s['e'], D.DATA); Q = calibrated(s, E, share, np.random.default_rng([start, i, 5])); tilted = P['tilt']; P = {k: v for k, v in P.items() if k != 'tilt'}
    m = {c: motor_numbers(s, hot, c, share) for c in (False, True)}
    for tries in range(1, 101):                                        # motion and ground are drawn again if the rope would go slack or the handle would leave its travel
        mm, z = D.draw_motion(r); G = dict(GROUNDS[ground_name]); P['yield_speed'] = r.uniform(*G.pop('yield_speed')); tables = ground(r, z, **G); o = {}
        for c in m:
            o[c] = dig(P, mm, tables, m[c]); x = o[c]['d'] + P['datum']; good = o[c]['T'].min() > TIGHT and x.min() > STATION[0] and x.max() < STATION[1]
            if not good:
                break
        if good:
            break
    assert good, 'no motion was found'
    return dict(s, P=P, tilt=tilted, hot=hot, Q=Q, o=o, motors=m, motion=mm, tables=tables, share=share, tries=tries, seed=[start, i])


def digging_records(s, corrected):
    """Torque value, field current, power as a torque and frequency of both motors while digging, 30 readings per second, without noise."""
    o, out = s['o'][corrected], {}
    for k, h in zip(DRIVES, 'hc'):
        M, K = s['M'][k], s['K'][k]; slope = lambda x: np.gradient(x, 1/FINE); v = o['vh' if h == 'h' else 'vc']/M['vN']
        P, A, f = recorded(M, K, s['hot'][k], o['id' + h] + 1j*o['iq' + h], o['rr' + h] + 1j*o['ri' + h], o['slip_' + h], v, slope)
        P, A, f = P[::EVERY], A[::EVERY], f[::EVERY]; out[k] = o['u' + h][::EVERY]*K['drive'], o['id' + h][::EVERY]*K['drive'], torque_from_power(P, A, f, K), f
    return out


def thinned(o):
    return {k: (v[::EVERY] if isinstance(v, np.ndarray) else v) for k, v in o.items()}


def errors(s):
    """Error of the digging force for every way [% of the largest one, kN], motor part alone and with quiet and rough signals. Also the heat that was worked out."""
    out = np.full((len(ROWS), 1 + len(NOISE), 2), np.nan); heat = np.full((len(NOISE), 2), np.nan)
    records = {c: digging_records(s, c) for c in s['o']}
    for c, ways in ((False, [w for w in ROWS if w != WAYS[2]]), (True, [WAYS[2]])):
        o = thinned(s['o'][c]); t = o['t']; on = (t >= FROM - 1e-9) & (t < TO - 1e-9); largest = np.hypot(o['Fx'], o['Fy'])[on].max(); S = dict(o=o, largest=largest, edges=[])
        column = {a: (b[:, None] if isinstance(b, np.ndarray) else b) for a, b in o.items()}
        for j, noise in enumerate((None, *NOISE.values())):
            rn = np.random.default_rng([*s['seed'], 8, j]); draw = rn.standard_normal((2, 3, len(t))); seed = int(rn.integers(1 << 62)); F = {w: {} for w in ways}
            for (k, (u, id_, power, f)), n in zip(records[c].items(), draw):
                K = s['K'][k]; sd = 0. if noise is None else np.hypot(.005, noise['force']/K['FN'] if noise['force'] >= 1 else 0.); a, b, p = u + sd*n[0], id_ + sd*n[1], power + sd*n[2]
                if c:
                    F[WAYS[2]][k] = a*K['FN']; continue
                F[WAYS[0]][k], F[WAYS[1]][k], F[LOOKED_AT[0]][k] = p*K['FN'], a*K['FN'], o['Fh' if k == 'hoist' else 'Fm'] + sd*n[0]*K['FN']
                for w, sh in ((WAYS[3], s['share']), (LOOKED_AT[1], 1.)):
                    h = work_out_heat([(a, b, p, f)], K, sh, D.TS, False); F[w][k] = together(a, b, K, h, sh, D.TS, False)*K['FN']
                    if noise is not None and w == WAYS[3]:
                        heat[j - 1, DRIVES.index(k)] = h/s['hot'][k]
            for w in ways:
                Fh, Fm = (F[w][k][:, None]*s['wrong'][k] for k in DRIVES)
                if noise is None:                                      # true shovel, true motion: what the motor part costs by itself
                    E = s['P']; z = D.m.exact(column); both = D.balances(z, Fh/s['wrong']['hoist'], Fm/s['wrong']['crowd'], E); band = 20.
                else:
                    E = s['Q'][w]; Fh, Fm = Fh*E['kh'], Fm*E['kc']; z = D.motion_read(S, 'motors only', noise, np.random.default_rng(seed), E, Fh); both = D.balances(z, Fh, Fm, E, s['tilt']); band = BAND
                e = D.force_error(S, z, both, FILTER, band)[0]; out[ROWS.index(w), j] = e, e*largest/1e5
    return out, heat


# ------------------------------------------------------------------ how hard the motors work
def spells(m, dt):
    d = np.diff(np.r_[0, m.astype(int), 0]); return (np.where(d < 0)[0] - np.where(d > 0)[0])*dt if m.any() else np.zeros(1)


def work(s):
    """Hoist, crowd: share of all the time at the torque limit (96 % of it or more, as read from the published curves); longest time there [s]; share of the loaded
    time (more than half of the limit) below 1 Hz; largest speed / rated speed. Then largest digging force [kN], smallest rope force [kN], crowd travel [m]."""
    o = s['o'][False]; k = (o['t'] >= FROM) & (o['t'] < TO); a = []
    for n, h in zip(DRIVES, 'hc'):
        T = o['Fh' if h == 'h' else 'Fm'][k]/s['M'][n]['FN']/s['limit'][n]; v = o['vh' if h == 'h' else 'vc'][k]/s['M'][n]['vN']; f = v + o['slip_' + h][k]; top = T > .96; load = np.abs(T) > .5
        a.append((top.mean(), spells(top, 1/FINE).max(), (np.abs(f[load])*RATED_HZ < 1).mean() if load.any() else 0., np.abs(v).max()))
    a = np.array(a).T.ravel(); return np.r_[a, np.hypot(o['Fx'], o['Fy'])[k].max()/1e3, o['T'][o['t'] > 10].min()/1e3, o['d'][k].min(), o['d'][k].max()]


WORK = [f'{a}, {k}' for a in ('share of the time at the limit', 'longest time at the limit [s]', 'loaded and below 1 Hz', 'largest speed / rated') for k in DRIVES] + ['largest force [kN]', 'smallest rope force [kN]', 'crowd from [m]', 'crowd to [m]']
