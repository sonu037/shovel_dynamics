# Audit of the sensor comparison test: what does the answer depend on? Own code (own_shovel.py) and own random numbers.
# DIAGNOSTIC: worked out after the run and not planned. These numbers explain and limit the result; they may not be quoted.
# Usage: python diagnostics.py > diagnostics_output.txt        (about 6 minutes on 4 cores)
# All errors are RMS lengths of the force error in kN, middle of the noise records; shovels simulated in Python with sudden changes.
import csv
import math
import re
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy.signal import butter, filtfilt
import own_shovel as o
from recompute_from_signals import read_table

NAMES = tuple(o.SHOVEL); RS = o.BASE['Rs']
POINTS = {'centre': (0, 0), 'half way out, 60 deg up': (.5, 60), 'top of the rim': (1, 90), 'rim, 60 deg up (thesis Fig. 43)': (1, 60), 'rim, 30 deg up': (1, 30), 'rim, outer edge': (1, 0)}
STANDARD = dict(Rp=0.0, hb=0.0, h=0.0)
BANDS = (5, 7.5, 9, 10, 12.5, 15, 17.5, 20, 25, 30, 35, 40, 50, 60)
med = lambda x: float(np.median(x))


def rng(*k):
    return np.random.default_rng([20261223, *k])


def handle(s, r, n, gyro=5.5e-3, crowd_encoder=False, motor_speeds=False, E=None):
    """Handle sensors; motor_speeds: the drive inertia is worked out from the motor encoders and not from the gyro."""
    z = o.on_handle(s, r, n, gyro=gyro, crowd_encoder=crowd_encoder, E=E)
    if motor_speeds:
        z = {**z, 'V': o.rate(o.quantise(s['X'], o.STEP_HOIST, r, n)), 'U': o.rate(o.quantise(s['Y'], o.STEP_CROWD, r, n))}
    return z


def shifted(S, radii, deg, sign):
    a = math.radians(deg); return {**S, 'sx': S['sx'] + sign*radii*RS*math.cos(a), 'sy': S['sy'] + sign*radii*RS*math.sin(a)}


def both(s, name, E=None, wrong_position=True, n=100):
    """Handle and motors with the filters of the plan; E: the shovel model used in the force calculation."""
    H, M = o.OWN[name]['handle'], o.OWN[name]['motors']
    return med(o.error(s, o.on_handle(s, rng(1), n, E=E), H, E=E)), med(o.error(s, o.on_motors(s, rng(2), 20, E=E if wrong_position else None), M, E=E))


def chosen(name, make, load={}, n=60, filters=('observer', 'low-pass', 'Kalman'), S=None):
    """Filter chosen on the calibration motion, as in the plan; error on the check motion."""
    S = S or o.SHOVEL[name]; sc, st = o.simulate(S, o.CALIBRATION_MOTION, **load), o.simulate(S, **load); zc, zt = make(sc, rng(3), n), make(st, rng(4), n)
    how = min(((f, float(b)) for f in filters for b in BANDS), key=lambda h: med(o.error(sc, zc, h))); return how, med(o.error(st, zt, how))


# ------------------------------------------------------------------------------------------------ A, B: point of the rope wheel
def wheel_point(name):
    S = o.SHOVEL[name]; out = [f'  {name}']; plain = o.simulate(S)
    for t, p in POINTS.items():
        a = both(o.simulate(shifted(S, *p, -1)), name); E = {**shifted(S, *p, 1), 'Rs': 0.0}; b = both(plain, name, E); c = both(plain, name, {**E, **STANDARD}); c2 = both(plain, name, {**E, **STANDARD}, False)
        out.append(f'    {t:34s}' + ''.join(f'{x:8.1f}{y:7.1f}{x/y:7.2f} |' for x, y in (a, b, c, c2)))
    return out


# ------------------------------------------------------------------------------------------------ C: model calibrated with the own sensors
def unknowns(z, s, E, full):
    """Momentum and known force that belong to each unknown value, for both balances (moment about the shaft, force along the handle)."""
    q, w, d, v, V, U = (z[k] for k in 'qwdvVU'); g = o.G; sg = lambda x: np.tanh(x/1e-3); _, Jq, Jd = o.rope(q, d, E); c, si, O = np.cos(q), np.sin(q), 0*w; Fh, Fm = s['Fh'] + O, s['Fm'] + O
    L = [(w, O, O, O), (2*d*w, -g*c, O, w*w), (d*d*w, -g*d*c, v, -g*si + d*w*w), (O, -w, O, O), (O, -sg(w), O, O), (O, O, O, -v), (O, O, O, -sg(v)), (O, Jq*Fh, O, Jd*Fh), (O, -E['Rp']*Fm, O, Fm)]
    if full:
        L += [(-v, g*si, -w, O)]
        if s['S']['lh']:
            L += [(Jq*V, o.rate(Jq)*V, Jd*V, o.rate(Jd)*V), (-E['Rp']*U, O, U, O), (O, -Jq*np.abs(Fh)*sg(V), O, -Jd*np.abs(Fh)*sg(V)), (O, E['Rp']*np.abs(Fm)*sg(U), O, -np.abs(Fm)*sg(U))]
    return L


def calibrate(ss, zs, E, full):
    """Least squares over an empty run and a run with 8,420 kg on the bail: masses, friction and two force scales (undivided rows)."""
    b, a = butter(1, 5*o.DT/math.pi); f = lambda x: filtfilt(b, a, x, axis=0); A, y = [], []
    for s, z in zip(ss, zs):
        k = o.window(s); c, si = np.cos(z['q']), np.sin(z['q']); T = unknowns(z, s, E, full)
        A += [np.stack([f(o.raw(t[i], t[i+1]))[k] for t in T], -1) for i in (0, 2)]; y += [f(((z['d'] + 1.5)*c - E['hb']*si)*s['Fy'])[k], f(si*s['Fy'])[k]]
    A, y, out = np.concatenate(A), np.concatenate(y), []
    for j in range(A.shape[1]):
        size = np.abs(A[:, j]).max(0) + 1e-30; x = np.linalg.lstsq(A[:, j]/size, y[:, j], rcond=None)[0]/size; M = x[2]
        P = {**E, 'M': M, 'c': x[1]/M, 'I': x[0] - x[1]**2/M, 'fvq': x[3], 'fcq': x[4], 'fvd': x[5], 'fcd': x[6], 'h': 0.0, 'Mh': 0.0, 'Mc': 0.0, 'lh': 0.0, 'lc': 0.0}
        if full:
            P['h'] = x[9]/M; P['I'] -= M*P['h']**2
            if len(x) > 10:
                P.update(Mh=x[10], Mc=x[11], lh=x[12]/x[7], lc=x[13]/x[8])
        out.append((P, x[7], x[8]))
    return out


def calibrated(name):
    S = o.SHOVEL[name]; out = [f'  {name}']; runs = [o.simulate(S, o.CALIBRATION_MOTION, sine=x, pulse=0, kind=2) for x in (0, 8420*o.G)]; st = o.simulate(S); H, M = o.OWN[name]['handle'], o.OWN[name]['motors']
    cases = {'right structure, values fitted': (S, True)} | {'standard model, ' + t: ({**shifted(S, *POINTS[t], 1), 'Rs': 0.0, **STANDARD}, False) for t in POINTS if t in ('centre', 'rim, 60 deg up (thesis Fig. 43)', 'rim, outer edge')}
    for t, (E, full) in cases.items():
        e = []
        for k, (make, how) in enumerate(((o.on_handle, H), (o.on_motors, M))):
            r = rng(5, k); z = make(st, r, 20)
            e.append(np.array([med(o.error({**st, 'Fh': a*st['Fh'], 'Fm': b*st['Fm']}, z, how, E=P)) for P, a, b in calibrate(runs, [make(s, r, 40) for s in runs], E, full)]))
        out.append(f'    {t:50s} handle {med(e[0]):5.1f} ({np.percentile(e[0], 2.5):.1f} to {np.percentile(e[0], 97.5):.1f})   motors {med(e[1]):5.1f} ({np.percentile(e[1], 2.5):.1f} to {np.percentile(e[1], 97.5):.1f})   handle/motors {med(e[0])/med(e[1]):.2f}')
    return out


# ------------------------------------------------------------------------------------------------ D: the best filter
def best_linear(name, make, delay=0, taps=20, n=40):
    """Lower limit for any linear filter: 20 weights per balance learnt on the calibration motion, used on the check motion."""
    S = o.SHOVEL[name]; sc, st = o.simulate(S, o.CALIBRATION_MOTION), o.simulate(S)

    def rows(s, z):
        L = [o.raw(p, k + 0*p) for p, k in ((np.broadcast_arrays(p, k)[0].copy(), k) for p, k in o.balances(z, s['Fh'], s['Fm'], S))]; k = o.window(s); A = []
        for i in (0, 1):
            for j in range(-delay, taps):
                x = np.zeros_like(L[i]); x[max(j, 0):len(x) + min(j, 0)] = L[i][max(-j, 0):len(x) - max(j, 0)]; A.append(np.stack(o.to_force(*((x, 0*x) if i == 0 else (0*x, x)), z))[:, k])
        F = np.stack([s['Fx'] + 0*L[0], s['Fy'] + 0*L[0]])[:, k]; return np.stack(A, -1), F
    A, F = rows(sc, make(sc, rng(6), n)); ax = ((0, 1, 2), (0, 1, 2)); Q = np.tensordot(A, A, ax); h = np.linalg.solve(Q + 1e-6*np.trace(Q)/len(Q)*np.eye(len(Q)), np.tensordot(A, F, ax))
    A, F = rows(st, make(st, rng(7), n)); return med(np.sqrt(((A@h - F)**2).sum(0).mean(0))/1e3)


def filters(name):
    out = [f'  {name}']; show = lambda t, x: out.append(f'    {t:66s}{x[0][0]:9s}{x[0][1]:5.1f} rad/s {x[1]:6.1f}'); H, M = o.on_handle, o.on_motors
    show('sensors on the handle', chosen(name, H)); show('encoders on the motors', chosen(name, M))
    for d in (0, 3, 6):
        out.append(f'    best linear filter with {d/30:.1f} s of delay allowed: handle {best_linear(name, H, d):5.1f}   motors {best_linear(name, M, d):5.1f}')
    out.append('    the same speed noise in both sensor cases (mrad/s of the handle), filters chosen again:')
    for g in (1.0, 2.2, 5.5):
        a, b = chosen(name, lambda s, r, n: H(s, r, n, gyro=g*1e-3)), chosen(name, lambda s, r, n: M(s, r, n, speed_noise=g*1e-3)); out.append(f'      {g:3.1f}: handle {a[1]:5.1f} ({a[0][0]} {a[0][1]:g})   motors {b[1]:5.1f} ({b[0][0]} {b[0][1]:g})   handle/motors {a[1]/b[1]:.2f}')
    return out


# ------------------------------------------------------------------------------------------------ E: quieter gyro
def gyro(name):
    out = [f'  {name}; plan: encoders on the motors {both(o.simulate(o.SHOVEL[name]), name)[1]:.1f} kN, with their filter chosen freely {chosen(name, o.on_motors)[1]:.1f} kN']; levels = (0, .3, .5, .77, 1, 1.5, 2.2, 3.4, 5.5)
    out.append('    gyro noise [mrad/s]' + ' '*47 + ''.join(f'{g:7.2f}' for g in levels)); ref = (both(o.simulate(o.SHOVEL[name]), name)[1], chosen(name, o.on_motors)[1])
    for t, k in {'gyro and laser (the handle case of the plan)': {}, 'gyro and laser, drive inertia from the motor encoders': dict(motor_speeds=True), 'gyro and crowd motor encoder': dict(crowd_encoder=True), 'gyro and crowd motor encoder, drive inertia from the motor encoders': dict(crowd_encoder=True, motor_speeds=True)}.items():
        e = np.array([chosen(name, lambda s, r, n: handle(s, r, n, gyro=g*1e-3, **k), filters=('Kalman', 'low-pass'))[1] for g in levels]); lim = [f'{np.interp(x, e, levels):.1f}' if e[0] < x else 'never' for x in ref]
        out.append(f'    {t:66s}' + ''.join(f'{x:7.1f}' for x in e) + f'   as good as the encoders below {lim[0]} and {lim[1]} mrad/s')
    return out


# ------------------------------------------------------------------------------------------------ F: larger loads
def loads(name):
    out = [f'  {name}']; H, M = o.OWN[name]['handle'], o.OWN[name]['motors']; S = o.SHOVEL[name]
    for t, kind, a, p in (('load of the plan', 0, 100, 50), ('digging, 100 kN and changes of 50 kN', 1, 100, 50), ('digging, 300 kN and changes of 150 kN', 1, 300, 150), ('digging, 600 kN and changes of 300 kN', 1, 600, 300)):
        k = dict(sine=a*1e3, pulse=p*1e3, kind=kind); s = o.simulate(S, **k); x, y = both(s, name); u, v = chosen(name, o.on_handle, k, 40), chosen(name, o.on_motors, k, 20); w = o.window(s); F = math.sqrt(np.mean(s['Fx'][w]**2 + s['Fy'][w]**2))/1e3
        c = [med(o.error(s, o.on_motors(s, rng(8), 40, correct=lambda s, X, V: simple(s, X, V)/f), M)) for f in (1, .7, 1.3)]
        out.append(f"    {t:40s} load {F:4.0f} kN RMS, rope {s['T'][w].min()/1e3:4.0f} to {s['T'][w].max()/1e3:4.0f} kN | plan filters {x:5.1f} {y:5.1f}  ratio {x/y:.2f} | chosen again {u[1]:5.1f} ({u[0][0]} {u[0][1]:g}) {v[1]:5.1f} ({v[0][0]} {v[0][1]:g})  ratio {u[1]/v[1]:.2f} | stretch corrected {c[0]:5.1f} ({100*(1 - c[0]/y):.0f} % lower; stiffness 30 % wrong {100*(1 - c[1]/y):.0f} and {100*(1 - c[2]/y):.0f} %)")
    return out


# ------------------------------------------------------------------------------------------------ G: correction of the rope stretch
def pull(s, V):
    S = s['S']; return s['Fh'] - S['lh']*np.abs(s['Fh'])*np.tanh(V/S['eps'])


def simple(s, X, V):
    return pull(s, V)/s['C']['K']


def stretch(name):
    s = o.simulate(o.SHOVEL[name]); S, K = s['S'], s['C']['K']; out = [f'  {name:58s}' + ''.join(f'{t:>18s}' for t in ('observer 20', 'observer 40', 'Kalman 20'))]
    for t, c in {'no correction': None, 'plan: hoist force less its losses': simple, 'also less the force that accelerates the motor': lambda s, X, V: (pull(s, V) - S['Mh']*o.rate(V))/K, 'true stretch (limit for any correction)': lambda s, X, V: s['T']/K + 0*X}.items():
        z = o.on_motors(s, rng(9), 100, correct=c); out.append(f'    {t:56s}' + ''.join(f'{med(o.error(s, z, h)):18.1f}' for h in (('observer', 20.), ('observer', 40.), ('Kalman', 20.))))
    return out


# ------------------------------------------------------------------------------------------------ H: the random shovels under other choices
def one_shovel(row):
    S = {**o.BASE, **{a: float(row[b]) for a, b in dict(Rs='Rs', Rp='Rp', hb='hb', h='hM', M='Md', c='c', I='Izz', Mh='Mh', Mc='Mc', lh='muh', lc='muc', EA='EA').items()}}
    d = int(row['drives']); name = NAMES[d]; H, M = o.OWN[name]['handle'], o.OWN[name]['motors']; mo = [float(x) for x in re.findall(r'-?[\d.]+(?:e-?\d+)?', row['motion'])]; g, p = float(row['gyro']), float(row['pulse'])
    k = dict(counts=int(row['counts']), zero=float(row['zero_error'])); r = lambda i: rng(10, int(row['shovel']), d, i); s = o.simulate(S, mo, pulse=p); n = 40
    a = lambda s, E=None, how=H, **q: med(o.error(s, handle(s, r(1), n, E=E, **{'gyro': g, **q}), how, E=E)); b = lambda s, E=None, how=M: med(o.error(s, o.on_motors(s, r(2), 10, E=E, **k), how, E=E))
    E0 = {**S, 'Rs': 0.0}; c, si = math.cos(math.pi/3), math.sin(math.pi/3); E6 = {**E0, 'sx': S['sx'] + S['Rs']*c, 'sy': S['sy'] + S['Rs']*si}; m = b(s)
    out = {'as in the plan': (a(s), m), 'drive inertia from the motor encoders, Kalman 15': (a(s, how=('Kalman', 15.0), motor_speeds=True), m), 'the same, crowd encoder, gyro 0.77 mrad/s, Kalman 30': (a(s, how=('Kalman', 30.0), motor_speeds=True, crowd_encoder=True, gyro=.77e-3), m),
           'the same against encoders with a faster filter (observer 40)': (a(s, how=('Kalman', 30.0), motor_speeds=True, crowd_encoder=True, gyro=.77e-3), b(s, how=('observer', 40.0))),
           'force calculation with the wheel as a point at its centre': (a(s, E0), b(s, E0)), 'force calculation with the point 60 deg up on the rim': (a(s, E6), b(s, E6))}
    big = o.simulate(S, mo, sine=600e3, pulse=6*p, kind=1); out['digging loads six times larger'] = (a(big), b(big)) if big['T'].min() > 0 else (np.nan, np.nan); return d, out


def random_shovels():
    from scipy.stats import beta
    T = read_table()
    with ProcessPoolExecutor(4) as pool:
        R = list(pool.map(one_shovel, T, chunksize=4))
    for d, name in enumerate(NAMES):
        print(f'  {name}: 200 shovels')
        for t in R[0][1]:
            x = np.array([o_[t] for e, o_ in R if e == d]); x = x[np.isfinite(x[:, 0])]; q = x[:, 0]/x[:, 1]; w = int((q > 1).sum()); n = len(q); lo, hi = (beta.ppf(.025, w, n - w + 1) if w else 0), (beta.ppf(.975, w + 1, n - w) if w < n else 1)
            print(f'    {t:62s} motors lower on {w:3d} of {n} ({100*lo:.0f} to {100*hi:.0f} %), errors {med(x[:, 0]):5.1f} {med(x[:, 1]):5.1f}, handle/motors middle {med(q):.2f}, from {q.min():.2f} to {q.max():.2f}')


if __name__ == '__main__':
    parts = (('A, B. Point of the rope wheel. Handle, motors, handle/motors:\n'
              '    ' + ' '*34 + ' A shovel and calculation  | B only calculation:     | B2 standard model:      | B3 the same, handle\n    ' + ' '*34 + '   both have this point    |   point, rest right     |   no rack, no offsets   |   position still right', wheel_point),
             ('C. Force calculation calibrated with the sensors themselves (40 calibrations; middle and central 95 %)', calibrated), ('D. Best filter, chosen on the calibration motion', filters), ('E. Quieter gyro, filter chosen again for every case', gyro),
             ('F. Larger loads (handle, motors)', loads), ('G. Correction of the rope stretch, encoders on the motors', stretch))
    with ProcessPoolExecutor(4) as pool:
        jobs = [(t, [pool.submit(f, n) for n in NAMES]) for t, f in parts]
        for t, J in jobs:
            print('\n' + t, *('\n'.join(j.result()) for j in J), sep='\n', flush=True)
    print('\nH. Random shovels under other choices, filters of the plan unless stated'); random_shovels()
