# Audit of the motor signals test: files, lock and every counted number, worked out again from the saved files.
# Imports nothing from the project. The rules are typed from test_plan.md, the printed numbers from results.md, the shovel numbers from the audited model.
# Usage, from the repository root:
#   python -I M5/audit/which_motor_signals_audit_2026-12-24/recompute_from_saved_files.py FOLDER_WITH_THE_FOUR_RUN_FILES FOLDER_WITH_THE_SAVED_SHOVEL_RUNS
import hashlib, json, os, subprocess, sys
import numpy as np
from scipy.io import loadmat
from scipy.stats import beta
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..')); TEST = os.path.join(ROOT, 'M5', 'experiments', '01_which_motor_signals')
RAW, SHOVEL = sys.argv[1:3]; bad = []


def md5(path): return hashlib.md5(open(path, 'rb').read()).hexdigest()


def check(text, ok):
    print(f"  {'equal    ' if ok else 'NOT EQUAL'}  {text}"); bad.extend([] if ok else [text])


def wilson(k, n, z=1.96):
    p = k/n; m = (p + z*z/2/n)/(1 + z*z/n); h = z*np.sqrt(p*(1 - p)/n + z*z/4/n/n)/(1 + z*z/n); return 100*(m - h), 100*(m + h)


# ------------------------------------------------------------------ 1. files and lock
print('1. FILES AND LOCK')
rows = [r.split(None, 1) for r in open(os.path.join(TEST, 'locked_files_md5.txt')).read().split('\n') if len(r) > 33]
wrong = [b for a, b in rows if md5(os.path.join(ROOT, b.strip())) != a]; check(f'{len(rows)} locked files (24), changed since: {wrong or "none"}', not wrong and len(rows) == 24)
git = subprocess.run(['git', '-C', ROOT, 'diff', '--stat', '701ceb3', 'HEAD', '--', *[b.strip() for _, b in rows]], capture_output=True, text=True); check('git: no locked file differs from commit 701ceb3', git.stdout == '' and git.returncode == 0)
rows = [r.split(None, 1) for r in open(os.path.join(TEST, 'results', 'raw_files_md5.txt')).read().split('\n') if len(r) > 33]
wrong = [b for a, b in rows if md5(os.path.join(RAW, b.strip())) != a]; check(f'{len(rows)} run files (4) against raw_files_md5.txt, different: {wrong or "none"}', not wrong and len(rows) == 4)

# ------------------------------------------------------------------ 2. random shovels, counted again
print('2. RANDOM SHOVELS, start 202612240848: counted again from the saved table'); z = np.load(os.path.join(TEST, 'results', 'random_shovels_start202612240848.npz')); A, B, W = z['ways'], z['missing'], z['shovels']
check(f'{len(W)} shovels, {len(np.unique(W, axis=0))} different ones, all numbers finite', len(np.unique(W, axis=0)) == 400 and all(np.isfinite(z[k]).all() for k in z.files))
least = min(k for k in range(401) if wilson(k, 400)[0] >= 90); check(f'fewest shovels that must pass, from the 95 % interval: {least} (372)', least == 372)
passes = lambda e: int((e <= 10).sum()); mid = lambda e: round(float(np.median(e)), 1); nine = lambda e: round(float(np.quantile(e, .9)), 1)
WAYS = {'one cable': (8, 1, 4, 25.0, 43.8), 'one cable, push or pull known': (19, 3, 7, 19.8, 35.1), 'torque value of the drive': (244, 56, 66, 8.1, 19.5),
        'torque value, corrected afterwards': (362, 87, 93, 3.7, 9.5), 'currents and voltages': (381, 93, 97, 3.7, 7.8), 'torque value, drive corrects for heat': (388, 95, 98, 3.5, 7.0)}
for i, (w, p) in enumerate(WAYS.items()):
    e = A[:, i, 0]; k = passes(e); lo, hi = wilson(k, 400); got = (k, round(lo), round(hi), mid(e), nine(e))
    check(f'{w}: {k} pass ({lo:.1f} to {hi:.1f} %), middle {np.median(e):.2f}, nine of ten below {np.quantile(e, .9):.2f}', all(abs(a - b) < .06 for a, b in zip(got, p)))
k = [passes(A[:, 2, 2]), passes(A[:, 2, 3])]; check(f'torque value, only hoist in error {k[0]}, only crowd {k[1]} (262, 397)', k == [262, 397])
k = [passes(A[:, 4, 1]), passes(A[:, 5, 1]), passes(A[:, 6, 1])]; i = [tuple(round(x) for x in wilson(n, 400)) for n in k]
check(f'with small errors of the shovel model: {k[0]} {i[0]}, {k[1]} {i[1]}, exact drive forces {k[2]} {i[2]}', k == [333, 349, 381] and i == [(79, 87), (84, 90), (93, 97)])
check(f'exact drive forces, exact shovel model: {passes(A[:, 6, 0])} (400), largest error {A[:, 6, 0].max():.1e} %', passes(A[:, 6, 0]) == 400)
check(f'best way with small errors of the shovel model: {max(passes(A[:, i, 1]) for i in range(6))} (349)', max(passes(A[:, i, 1]) for i in range(6)) == 349)
MISSING = {'nothing missing': (None, None), 'gear ratio, drum, rope parts, poles': (20, 400), 'temperature of the rotor': (250, 120), 'inertia': (375, 324), 'loss in the gears': (309, 343), 'clocks 0.1 s': (400, 400),
           'clocks 0.3 s': (196, 195), '1 per s, held': (51, 51), '1 per s, lines': (400, 400), 'sensor factor 18 % low': (0, 400)}
for i, (m, p) in enumerate(MISSING.items()):
    k = passes(B[:, i, 0]), passes(B[:, i, 1]); answer = 'not needed' if k[0] >= 372 else 'useful' if k[1] >= 372 else 'must'; check(f'missing: {m}: {k[0]}, after the empty dipper {k[1]} -> {answer}', p[0] is None or k == p)

# ------------------------------------------------------------------ 3. the four Simulink runs, read again with own code
print('3. THE FOUR SIMULINK RUNS: motor signals read, turned into forces and into a digging force with own code; range of twenty draws of the measuring noise (printed value)')
HZ, IM, SLIP, RS, LEAK = 25.4, .42, .01, .014, .2; IQ = np.sqrt(1 - IM**2)
DRIVE = {'hoist': (1432e3, .887), 'crowd': (650e3, .544)}                                                     # force at rated torque [N], speed at rated frequency [m/s]
LBS, BOOM, RS_, RP, HB, DATUM, TIP, MUH, MUC, EPS = 9.21, np.pi/4, 1.085, .34, .639, 1.5, (2.318, -.55), .07, .08, .001
x = RS*IM - LEAK*IQ; LS = (np.sqrt(1 - x*x) - RS*IQ)/IM; TN = LS*(LS - LEAK)/LS*IM*IQ
RUN = {'run_01_digging_cold': ('run_08_healthy_digging', .8), 'run_02_digging_hot': ('run_08_healthy_digging', 1.2), 'run_03_empty_cold': ('run_01_healthy_first_check', .8), 'run_04_empty_hot': ('run_01_healthy_first_check', 1.2)}
PRINTED = np.array([[39.9, 27.7, 34.3, 32.4], [36.7, 22.6, 23.4, 20.4], [24.2, 8.0, 8.5, 11.2], [6.2, 4.0, 1.9, 1.8], [4.6, 5.5, 3.6, 3.4], [3.1, 2.9, 3.8, 3.8]]); rng = np.random.default_rng(77)
weak = lambda w: 1/np.maximum(1, np.abs(w))


def tip_force(o, dh, dc):
    """Force at the teeth that errors dh, dc of the drive forces look like: balance of the handle along its axis and of moments about the shaft."""
    q, d = o['q'], o['d']; along = np.array([np.cos(q), np.sin(q)]); across = np.array([-np.sin(q), np.cos(q)]); eye = (d + DATUM)*along + HB*across; tip = (d + DATUM + TIP[0])*along + TIP[1]*across
    wheel = np.array([[LBS*np.cos(BOOM)], [LBS*np.sin(BOOM)]]); b = wheel - eye; D = np.hypot(*b); a = np.arctan2(b[1], b[0]) - np.arcsin(RS_/D); rope = np.array([np.cos(a), np.sin(a)])      # free rope, from the front side of the wheel
    T = dh - MUH*(np.abs(o['Fh'] + dh) - np.abs(o['Fh']))*np.tanh(o['vh']/EPS); R = dc - MUC*(np.abs(o['Fm'] + dc) - np.abs(o['Fm']))*np.tanh(o['vc']/EPS); cross = lambda u, v: u[0]*v[1] - u[1]*v[0]
    want = np.array([-(T*(rope*along).sum(0) + R), -(T*cross(eye, rope) - RP*R)]); M = np.array([[along[0], along[1]], [-tip[1], tip[0]]]); det = M[0, 0]*M[1, 1] - M[0, 1]*M[1, 0]
    return (want[0]*M[1, 1] - M[0, 1]*want[1])/det, (M[0, 0]*want[1] - M[1, 0]*want[0])/det


def readings(S, S2, hot, sign):
    """Six drive torques (shares of the rated one), ten per second, minus the true one. sign: which way each data sheet value is wrong (im, force factor, clamp, volt, drive, temperature)."""
    k = np.arange(0, 72000, 100); I, V = S[:, 0] + 1j*S[:, 1], S[:, 2] + 1j*S[:, 3]; inside, true, speed = S[k, 4], S[k, 5], S[k, 6]; im = IM*(1 + .03*sign[0]); iq = np.sqrt(1 - im*im)
    c = lambda u: np.concatenate([[0], np.cumsum(u)]); mean = lambda u, h: (c(u)[np.minimum(k + h + 1, len(u))] - c(u)[np.maximum(k - h, 0)])/(np.minimum(k + h + 1, len(u)) - np.maximum(k - h, 0))
    power, square = mean((V*I.conj()).real, 50)*(1 + .005*sign[3])*(1 + .01*sign[2]), mean(np.abs(I)**2, 50)*(1 + .01*sign[2])**2; hz = mean(np.gradient(np.unwrap(np.angle(I)))*1000/2/np.pi, 50)/HZ
    wire = 2*mean((I.real + rng.normal(0, .01*np.sqrt(2), len(I)))**2, 250)*(1 + .01*sign[2])**2; ph = weak(speed); size = np.sqrt(np.maximum(wire - (im*ph)**2, 0))*ph/iq
    # rotor field with the measured resistance, in the frame of the drive, small steps
    di, qi = IM*ph, inside*IQ/ph; a = 2*np.pi*HZ*SLIP*IM/IQ; heat = hot*(1 + .03*sign[5]); f, fld = di[0] + 1j*qi[0], []
    f = heat*f/(heat + 1j*qi[0]/di[0])
    for j in range(len(k)):
        fld.append(f); J = min(j + 1, len(k) - 1)
        for n in range(40):
            w = (n + .5)/40; D_, Q_ = di[j] + w*(di[J] - di[j]), qi[j] + w*(qi[J] - qi[j]); f = f + a*.1/40*(heat*(D_ + 1j*Q_ - f) - 1j*Q_/D_*f)
    fld = np.array(fld); after = (fld.real*qi - fld.imag*di)/IM/IQ
    ok = np.abs(hz) > 1/HZ; j = np.arange(len(k)); elec = np.interp(j, j[ok], ((power - RS*square)[ok]/hz[ok])/TN); n = lambda: rng.normal(0, .005, len(k)); g = 1 + .01*sign[4]
    way = [size, size*np.sign(true), inside*g + n(), after*g + n(), elec + n(), S2[k, 4]*g + n()]; return [w*(1 + .01*sign[1]) - (S2[k, 5] if i == 5 else true) for i, w in enumerate(way)]


def load_error(run, sign=np.ones((2, 6))):
    m = loadmat(os.path.join(RAW, run + '.mat'), simplify_cells=True)['signals']; which, hot = RUN[run]; L = loadmat(os.path.join(SHOVEL, which + '.mat'), simplify_cells=True)['signals']; s = slice(0, 21600, 30)
    o = dict(q=L['handle_motion'][s, 0], d=L['handle_motion'][s, 3], vh=L['hoist_drive'][s, 1], Fh=L['hoist_drive'][s, 3], vc=L['crowd_drive'][s, 1], Fm=L['crowd_drive'][s, 3]); load = np.hypot(*L['load'][s, :2].T)
    peak = np.hypot(*loadmat(os.path.join(SHOVEL, 'run_08_healthy_digging.mat'), simplify_cells=True)['signals']['load'][:, :2].T).max(); on = (L['t'][s] > 24 - 1e-6) & ((load > .1*peak) | ('empty' in run))
    e = [readings(m[c], m[c + '_heat_corrected'], hot, sign[i]) for i, c in enumerate(DRIVE)]
    return [100*np.sqrt(np.mean(sum(x*x for x in tip_force(o, e[0][w]*DRIVE['hoist'][0], e[1][w]*DRIVE['crowd'][0]))[on]))/peak for w in range(6)]


if __name__ == '__main__':
    E = np.array([[load_error(r) for r in RUN] for _ in range(20)]).transpose(0, 2, 1); lo, hi = E.min(0), E.max(0)      # twenty draws of the measuring noise
    for i, w in enumerate(WAYS):
        ok = np.all((PRINTED[i] > lo[i] - .1) & (PRINTED[i] < hi[i] + .1)); check(f"{w}: {', '.join(f'{a:.1f} to {b:.1f} ({c})' for a, b, c in zip(lo[i], hi[i], PRINTED[i]))}", ok)
    top = max(np.abs(loadmat(os.path.join(RAW, r + '.mat'), simplify_cells=True)['signals'][c][:, 6]).max() for r in RUN for c in DRIVE); check(f'largest speed in the four runs {top:.2f} of the rated one (0.96); random shovels, hoist {W[:, -2].max():.2f} (1.58)', round(top, 2) == .96 and round(W[:, -2].max(), 2) == 1.58)

    # ------------------------------------------------------------------ 4. predictions
    print('4. PREDICTIONS'); P = json.load(open(os.path.join(TEST, 'design', 'predictions.json'))); held = n = 0
    for i, w in enumerate(P['ways'].values()):
        p = w['motor part only']; held += p['low'] <= passes(A[:, i, 0]) <= p['high']; n += 1
    for i, w in enumerate(P['missing'].values()):
        for j, c in enumerate(('without it', 'after the empty dipper')):
            held += w[c]['low'] <= passes(B[:, i, j]) <= w[c]['high']; n += 1
    d = max(abs(PRINTED[i, j] - P['four runs'][r][w]) for j, r in enumerate(P['four runs']) for i, w in enumerate(P['four runs'][r])); check(f'{held} of {n} counts inside their ranges (26 of 26), four runs within {d:.2f} of the prediction (0.5): {held + 4*(d < .5)} of {n + 4} (30 of 30)', held == n == 26 and d < .5)
    # ------------------------------------------------------------------ 5. one more look at the same table, not in results.md
    print('5. MORE FROM THE SAME TABLE (not planned, so diagnostic): shovels that pass, split by the largest speed of their two drives')
    fast = W[:, -2:].max(1) > 1.05
    for i, w in enumerate(WAYS): print(f'  {w:42s} never above 1.05 of the rated speed {passes(A[~fast, i, 0]):3d} of {(~fast).sum()}, above it {passes(A[fast, i, 0]):2d} of {fast.sum()}')
    print('\nALL EQUAL' if not bad else f'\nNOT EQUAL: {bad}'); sys.exit(bool(bad))
