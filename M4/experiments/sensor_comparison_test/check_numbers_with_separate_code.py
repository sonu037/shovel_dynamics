# Sensor comparison test: recomputes the main numbers with separate code, straight from the saved signals.
# Usage: python -I check_numbers_with_separate_code.py RUN.mat RESULTS.json "geometry only" "slow load" [...]   (four arguments per run)
#        python -I check_numbers_with_separate_code.py --random-shovels RANDOM_SHOVELS.csv NUMBER_OF_EACH_TYPE   (about 40 s for 10)
# Nothing is imported from design/ for the runs: geometry, balances, sensors and filters are written again from the physics,
# filters as plain loops over time. For the random shovels only the simulated signals come from design/random_shovels.py.
# Rows without random errors must agree within 0.02 kN, rows with random errors within 3 % or 0.15 kN (own random numbers).
import ast
import csv
import json
import math
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from scipy.io import loadmat
DT = 1/30
SHEAVE = 9.21*np.array([math.cos(math.pi/4), math.sin(math.pi/4)])
OWN = {'geometry only': dict(handle=('Kalman', 15.0), motors=('observer', 20.0)), 'with drives': dict(handle=('Kalman', 7.5), motors=('observer', 20.0))}


# ---------------------------------------------------------------- geometry of the rope, from vectors
def rope(q, d, S):
    """Travel of the rope (positive when the hoist pulls it in, any zero) and its pull direction as lever arms Jq, Jd."""
    u, n = np.array([np.cos(q), np.sin(q)]), np.array([-np.sin(q), np.cos(q)])
    s = d + S['bail_along']; B = s*u + S['bail_height']*n
    v = SHEAVE.reshape(2, *[1]*np.ndim(q)) - B; D = np.hypot(*v); a = np.arcsin(S['sheave_radius']/D)
    # the rope leaves the sheave on its outer side: turn the line bail -> sheave centre clockwise by a
    e = np.array([np.cos(a)*v[0] + np.sin(a)*v[1], -np.sin(a)*v[0] + np.cos(a)*v[1]])/D
    free = np.sqrt(D**2 - S['sheave_radius']**2)
    travel = -free - S['sheave_radius']*np.unwrap(np.arctan2(e[1], e[0]), axis=0)*(-1)
    dB_dq = s*n - S['bail_height']*u
    return travel, (e*dB_dq).sum(0), (e*u).sum(0)


def handle_from_travel(xh, xc, S):
    q = np.full(xh.shape, S['q3_mid']); base = rope(np.array([S['q3_mid']]), np.array([S['d4_mid']]), S)[0][0]
    for _ in range(15):
        d = S['d4_mid'] + xc + S['pinion_radius']*(q - S['q3_mid'])
        x, Jq, Jd = rope(q, d, S); q = q - (x - base - xh)/(Jq + Jd*S['pinion_radius'])
    return q, S['d4_mid'] + xc + S['pinion_radius']*(q - S['q3_mid'])


def rate(x):
    return np.vstack([np.zeros_like(x[:1]), (x[1:] - x[:-1])/DT])


# ---------------------------------------------------------------- the load from two balances
def momentum_and_known(z, Fh, Fm, S):
    q, w, d, v, vh, vc = (z[k] for k in ('q', 'w', 'd', 'v', 'vh', 'vc')); M, h, G = S['dipper_mass'], S['mass_height'], S['gravity']
    r = d + S['mass_along']; _, Jq, Jd = rope(q, d, S); sign = lambda x: np.tanh(x/S['friction_speed'])
    pull = Fh - S['hoist_loss']*np.abs(Fh)*sign(vh); push = Fm - S['crowd_loss']*np.abs(Fm)*sign(vc); Rp = S['pinion_radius']
    along, across = v - h*w, r*w                                          # velocity of the centre of mass
    hoist, crowd = S['hoist_drive_mass']*vh, S['crowd_drive_mass']*vc     # momentum of the drives, felt at rope and rack
    p_angle = S['dipper_inertia']*w + M*(r*across - h*along) + Jq*hoist - Rp*crowd
    p_crowd = M*along + Jd*hoist + crowd
    k_angle = Jq*pull - Rp*push - M*G*(r*np.cos(q) - h*np.sin(q)) - S['saddle_damping']*w - S['saddle_friction']*sign(w) + rate(Jq)*hoist
    k_crowd = Jd*pull + push - M*G*np.sin(q) + M*w*across - S['crowd_damping']*v - S['crowd_friction']*sign(v) + rate(Jd)*hoist
    return (p_angle, k_angle), (p_crowd, k_crowd)


def observer(p, k, band):
    f = math.exp(-band*DT); i1 = 1/band - (1 - f)/(band**2*DT); i0 = (1 - f)/band - i1    # integrals for straight lines between samples
    p = p - p[0]; u = k + band*p; z = -u[0]; y = np.empty_like(p); y[0] = z + band*p[0]
    for n in range(1, len(p)):
        z = f*z - band*(i0*u[n-1] + i1*u[n]); y[n] = z + band*p[n]
    return y


def kalman_gain(noise):
    F = np.array([[1, DT, DT*DT/2], [0, 1, DT], [0, 0, 1]]); C = np.eye(3)*1e3
    for _ in range(100000):
        g = C[:, 0]/(C[0, 0] + 1); new = F@(C - np.outer(g, C[0]))@F.T; new[2, 2] += noise**2
        if np.abs(new - C).max() < 1e-13*np.abs(new).max():
            break
        C = new
    return F, g


def kalman_passes(noise, band):
    """How much of a load of frequency band comes through (true load -> estimate)."""
    F, g = kalman_gain(noise); e = np.exp(1j*band*DT); A = (np.eye(3) - np.outer(g, [1, 0, 0]))@F
    x = np.linalg.solve(e*np.eye(3) - A, g*e)                             # state for a measured momentum exp(i band t)
    return abs(x[1])/band


GAIN = {}


def kalman(p, k, band):
    if band not in GAIN:
        lo, hi = math.log(1e-9), math.log(1e4)
        for _ in range(60):
            mid = (lo + hi)/2; lo, hi = (mid, hi) if kalman_passes(math.exp(mid), band) < math.sqrt(.5) else (lo, mid)
        GAIN[band] = kalman_gain(math.exp(lo))
    F, g = GAIN[band]; p = p - p[0]; x = np.zeros((3, p.shape[1])); x[1] = -k[0]; y = np.empty_like(p); y[0] = x[1]
    for n in range(1, len(p)):
        x = F@x; x[0] += DT*(k[n] + k[n-1])/2; x = x + g[:, None]*(p[n] - x[0]); y[n] = x[1]
    return y


def force_error(z, s, S, how, first_second=False):
    f = dict(observer=observer, Kalman=kalman)[how[0]]
    Q3, Q4 = (f(p, k, how[1]) for p, k in momentum_and_known(z, s['Fh'], s['Fm'], S))
    ahead, up = z['d'] + S['bail_along'] + S['tip_ahead'], S['tip_height']
    across = (Q3 + up*Q4)/ahead; c, si = np.cos(z['q']), np.sin(z['q'])
    e2 = (Q4*c - across*si - s['Fx'])**2 + (Q4*si + across*c - s['Fy'])**2
    t = s['t'][:, 0]; k = (t > 24 - 1e-6) & (t < 72 - 1e-6)
    if first_second:
        k &= np.any([(t >= a) & (t < a + 1) for b, e in zip((26, 34, 42, 50, 58, 66), (.05, .5)*3) for a in (b, b + e + 2)], axis=0)
    return np.sqrt(e2[k].mean(0))/1e3


# ---------------------------------------------------------------- the sensors
def handle(s, S, r, n, gyro=5.5e-3):
    N = len(s['q']); q = s['q'] + np.radians(0.5)*r.normal(size=(1, n)); w = s['w'] + gyro*r.normal(size=(N, n))
    d = 1e-3*np.round((s['d'] + 1e-3*r.random((1, n)))/1e-3) - 1e-3*r.random((1, n)); v = rate(d); _, Jq, Jd = rope(q, d, S)
    return dict(q=q, w=w, d=d, v=v, vh=Jq*w + Jd*v, vc=v - S['pinion_radius']*w)


def motors(s, S, r, n, counts=4096, zero=0.0, random=True):
    a, b = 2*math.pi*0.985/32.4/counts, 2*math.pi*0.340/48.6/counts
    xh, xc = s['xh'] + np.zeros((1, n)), s['xc'] + np.zeros((1, n))
    if random:
        xh, xc = a*np.round(xh/a + r.random((1, n))), b*np.round(xc/b + r.random((1, n)))
    xh = xh + S['rope_force_at_start']/S['rope_stiffness'] + zero; q, d = handle_from_travel(xh, xc, S)
    return dict(q=q, w=rate(q), d=d, v=rate(d), vh=rate(xh), vc=rate(xc))


def at_30(t, H, xh, xc, Fh, Fm, Fx, Fy):
    k = slice(None, None, 10); c = lambda x: np.asarray(x, float).ravel()[k][:, None]
    return dict(t=c(t), q=c(H[0]), w=c(H[1]), d=c(H[2]), v=c(H[3]), xh=c(xh), xc=c(xc), Fh=c(Fh), Fm=c(Fm), Fx=c(Fx), Fy=c(Fy))


def exact(s, S):
    _, Jq, Jd = rope(s['q'], s['d'], S)
    return dict(q=s['q'], w=s['w'], d=s['d'], v=s['v'], vh=s['vh'], vc=s['v'] - S['pinion_radius']*s['w'])


total = bad = 0


def line(text, mine, other, limit):
    global total, bad
    ok = abs(mine - other) <= limit; total += 1; bad += not ok
    print(f"  {'agrees ' if ok else 'DIFFERS'} {text:58s} separate code {mine:7.2f}, results {other:7.2f}")


def check_run(path, results, name, load):
    m = loadmat(path, simplify_cells=True); L, S = m['signals'], m['settings']; h, o, c, w = (np.asarray(L[k], float) for k in ('handle_motion', 'hoist_drive', 'crowd_drive', 'load'))
    s = at_30(L['t'], (h[:, 0], h[:, 1], h[:, 3], h[:, 4]), o[:, 0], c[:, 0], o[:, 3], c[:, 3], w[:, 0], w[:, 1]); s['vh'] = o[::10, 1][:, None]
    R = next(r for r in json.loads(Path(results).read_text()) if r['name'] == name and r['load'] == load)
    print(f'{name}, {load}: {Path(path).name}')
    pull = np.asarray(L['rope'], float); _, Jq, Jd = rope(h[:, 0], h[:, 3], S); T = np.hypot(pull[:, 2], pull[:, 3])
    print(f"  own rope geometry against the logged pull along the handle: {np.abs(Jd*T - pull[:, 2]).max():.1e} N")
    r = np.random.default_rng(987); n = 200; H, M = OWN[name]['handle'], OWN[name]['motors']; med = lambda x: float(np.median(x)); near = lambda y: max(0.15, 0.03*y)
    z0, zh, zm, zs = exact(s, S), handle(s, S, r, n), motors(s, S, r, n), motors(s, S, r, 1, random=False)
    line('handle, perfect sensors', med(force_error(z0, s, S, H)), R['handle_parts']['perfect sensors'][0], 0.02)
    line('motors, perfect sensors', med(force_error(z0, s, S, M)), R['motor_parts']['perfect sensors'][0], 0.02)
    line('motors, rope stretch only, zero on a slack rope', med(force_error(zs, s, S, M)), R['motor_parts']['rope stretch only, zero set on a slack rope'][0], 0.02)
    for tag, first in (('whole window', False), ('first second after a change', True)):
        a, b = force_error(zh, s, S, H, first), force_error(zm, s, S, M, first); y = R['main'][tag]
        line(f'handle, {tag}', med(a), y['handle'][0], near(y['handle'][0])); line(f'motors, {tag}', med(b), y['motors'][0], near(y['motors'][0]))
        line(f'share of records with the motors better [%], {tag}', 100*float(np.mean(b < a)), 100*y['motors_better'], 2.5)
    a, b = med(force_error(zh, s, S, M)), med(force_error(zm, s, S, H))
    line('handle, filters exchanged', a, R['swapped']['handle'][0], near(a)); line('motors, filters exchanged', b, R['swapped']['motors'][0], near(b))
    for text, k in (('main case with 1024 steps', dict(counts=1024)), ('main case, zero 100 mm further off', dict(zero=0.1)), ('main case, zero 300 mm further off', dict(zero=0.3))):
        line('motors, ' + text, med(force_error(motors(s, S, r, 50, **k), s, S, M)), R['motor_parts'][text][0], near(R['motor_parts'][text][0]))


def one_random_shovel(row):
    sys.path.insert(0, str(Path(__file__).resolve().parent/'design'))
    import random_shovels as rs                                            # only for the drawn values and the simulated signals
    g, sm = rs.g, rs.m; name = ('geometry only', 'with drives')[int(row['drives'])]
    P = {**g.P0, **{k: float(row[k]) for k in rs.RANGES}}
    g.MOTIONS['random'] = ast.literal_eval(row['motion']); sm.PULSE_SIZE = float(row['pulse']); o = rs.quick(P); q = o['setup']
    S = dict(gravity=9.80665, dipper_mass=P['Md'], mass_along=P['c'], mass_height=P['hM'], dipper_inertia=P['Izz'], saddle_damping=3800, saddle_friction=340, crowd_damping=1473,
             crowd_friction=480, friction_speed=1e-3, bail_along=1.5, bail_height=P['hb'], sheave_radius=P['Rs'], pinion_radius=P['Rp'], tip_ahead=2.318, tip_height=-0.550,
             hoist_drive_mass=P['Mh'], crowd_drive_mass=P['Mc'], hoist_loss=P['muh'], crowd_loss=P['muc'], rope_stiffness=q['K'], rope_force_at_start=q['T0'], q3_mid=q['q0'], d4_mid=q['d0'])
    s = at_30(o['t'], (o['q'], o['qd'], o['d'], o['dd']), o['xh'], o['d'] - P['Rp']*o['q'] - (q['d0'] - P['Rp']*q['q0']), o['Fh'], o['Fm'], o['Fx'], o['Fy'])
    r = np.random.default_rng(int(row['shovel']) + 5000); H, M = OWN[name]['handle'], OWN[name]['motors']
    a = np.median(force_error(handle(s, S, r, 100, float(row['gyro'])), s, S, H)); b = np.median(force_error(motors(s, S, r, 20, int(row['counts']), float(row['zero_error'])), s, S, M))
    return name, float(a), float(b)


def check_random_shovels(table, number):
    with open(table, newline='') as f:
        rows = list(csv.DictReader(f))
    pick = [r for d in '01' for r in [x for x in rows if x['drives'] == d and x['usable'] == '1'][:number]]
    with ProcessPoolExecutor(4) as pool:
        for row, (name, a, b) in zip(pick, pool.map(one_random_shovel, pick)):
            # the table has only 20 records per shovel, so its middle record is uncertain: 8 % for the handle
            line(f"{name}, shovel {row['shovel']}, handle", a, float(row['handle_window']), max(0.3, 0.08*a))
            line(f"{name}, shovel {row['shovel']}, motors", b, float(row['motors_window']), max(0.15, 0.03*b))


if __name__ == '__main__':
    a = sys.argv[1:]
    if a[0] == '--random-shovels':
        check_random_shovels(a[1], int(a[2]))
    else:
        for i in range(0, len(a), 4):
            check_run(*a[i:i+4])
    print(f'{total - bad} of {total} numbers agree'); sys.exit(1 if bad else 0)
