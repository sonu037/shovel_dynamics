# Check with separate code: the calibrations and the errors of the digging force, calculated a second time in another way.
#   python separate_check.py <random_shovels_start....npz> <start number> [shovels] [folder with the eight saved runs]      the last one: also the Simscape shovel
# The same shovels, motions and motor signals are drawn again (that part has to be the same; the motor code was checked and audited in the motor
# signals test). Written again here, from the drawing of the shovel instead of the project's equations: the drive forces that a motion needs, the
# calibration (a standard solver of scipy, another start), and the way from drive force to digging force.
import json, os, sys, time
os.environ.setdefault('OMP_NUM_THREADS', '1')
from multiprocessing import Pool                                       # noqa: E402
import numpy as np                                                     # noqa: E402
from scipy.optimize import least_squares                               # noqa: E402
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, 'design'))
import random_shovels_calibrated as rc                                 # noqa: E402  only for the draws and the motor signals
GRAVITY, CASES = 9.80665, ('good', 'rough')
# one standard deviation of what we know, typed from the plan
LENGTHS = dict(Rs=.02, Rp=.01, hb=.05, hM=.05, LBS=.05, boom=.005, datum=.03, c=.05)
PARTS = {'good': dict(Md=.03, Izz=.1, Mh=.1, Mc=.1, muh=.2, muc=.2, drive=.02), 'rough': dict(Md=.15, Izz=.3, Mh=.5, Mc=.5, muh=.5, muc=.5, drive=.3)}
LOADS = {'steel': (8420., .01, .2), 'full': (30000., .03, .5)}


def rope_length(q, d, S):
    """Rope from the bail to the top of the wheel, less the part that lies on the wheel (up to a constant), from the drawing. Complex numbers: x + iy."""
    bail = (d + S['datum'] + 1j*S['hb'])*np.exp(1j*q) - S['LBS']*np.exp(1j*S['boom']); D = np.abs(bail); return np.sqrt(D*D - S['Rs']**2) - S['Rs']*(np.angle(bail) + np.arccos(S['Rs']/D))


def levers(q, d, S, h=1e-4):
    """How much rope a small turn and a small slide take in (positive when hoisting)."""
    return -(rope_length(q + h, d, S) - rope_length(q - h, d, S))/2/h, -(rope_length(q, d + h, S) - rope_length(q, d - h, S))/2/h


def bodies(z, S, load=None, place=(0., 0.)):
    """Turning moment about the shaft and force along the handle for the motion z: Newton for each body, the handle with its dipper and a mass in the dipper."""
    turn = np.exp(1j*z['q']); up = 1j*np.exp(-1j*S.get('tilt', 0.)); fq = S['Izz']*z['qdd'] + S['fv3']*z['qd'] + S['fc3']*np.tanh(z['qd']/S['eps']); fd = S['fv4']*z['dd'] + S['fc4']*np.tanh(z['dd']/S['eps'])
    for m, x, y in [(S['Md'], S['c'], S['hM'])] + ([(load, S['datum'] + place[0], S['hb'] + place[1])] if load else []):
        p = z['d'] + x + 1j*y; a = (z['ddd'] + 2j*z['dd']*z['qd'] + p*(1j*z['qdd'] - z['qd']**2))*turn; F = m*(a + GRAVITY*up); fq = fq + (np.conj(p*turn)*F).imag; fd = fd + (np.conj(turn)*F).real
    return fq, fd


def drive_forces(z, S, load=None, place=(0., 0.), dt=1e-3):
    """Hoist and crowd drive force for the motion z. The speeds of the drives change with the geometry: measured a short time before and after."""
    fq, fd = bodies(z, S, load, place); a, b = levers(z['q'], z['d'], S); T = (fq + S['Rp']*fd)/(a + S['Rp']*b); rack = fd - b*T
    at = lambda s: (levers(z['q'] + s*z['qd'], z['d'] + s*z['dd'], S)); (a2, b2), (a1, b1) = at(dt), at(-dt); wind = a*z['qd'] + b*z['dd']; wind_change = a*z['qdd'] + b*z['ddd'] + (a2 - a1)/2/dt*z['qd'] + (b2 - b1)/2/dt*z['dd']
    H = T + S['Mh']*wind_change; C = rack + S['Mc']*(z['ddd'] - S['Rp']*z['qdd']); loss = lambda F, v, mu: F/(1 - mu*np.sign(F)*np.tanh(v/S['eps']))
    return loss(H, wind, S['muh']), loss(C, z['dd'] - S['Rp']*z['qd'], S['muc'])


def digging_force(z, hoist, crowd, S):
    """The force at the tooth tip that closes the balance: what the drives give at the handle less what the bodies need, by virtual work."""
    a, b = levers(z['q'], z['d'], S); wind = z['vh']; v = z['vc']; after = lambda F, v, mu: F - mu*np.abs(F)*np.tanh(v/S['eps'])
    T = after(hoist, wind, S['muh']) - S['Mh']*z['ah']; rack = after(crowd, v, S['muc']) - S['Mc']*z['ac']; fq, fd = bodies(z, S); fq, fd = fq - a*T + S['Rp']*rack, fd - b*T - rack
    turn = np.exp(1j*z['q']); tip = (z['d'] + 1.5 + 2.318 - .55j)*turn                          # the tooth tip in the frame of the house
    # unknown force X + iY: moment = Im(conj(tip)(X + iY)) = fq, along the handle = Re(conj(turn)(X + iY)) = fd
    A = np.stack([np.stack([-tip.imag, tip.real], -1), np.stack([turn.real, turn.imag], -1)], -2); return np.linalg.solve(A, np.stack([fq, fd], -1)[..., None])[..., 0].T


def fit(parts, S, move):
    """parts: list of (motion, hoist, crowd, load, place where we believe it is); move: size -> its standard deviation. Sizes that cannot be negative move as a factor."""
    names = list(move); factor = ('Rs', 'Rp', 'Md', 'Izz', 'Mh', 'Mc', 'muh', 'muc', 'gh', 'gc'); base = dict(S, gh=S.get('gh', 1.), gc=S.get('gc', 1.), along=0., above=0., scale=0.)

    def put(x):
        return dict(base, **{k: (base[k]*np.exp(v*move[k]/base[k]) if base[k] else 0.) if k in factor else base[k] + v*move[k] for k, v in zip(names, x)})

    def rest(x):
        Q = put(x); out = [x]
        for z, hoist, crowd, load, place in parts:
            h, c = drive_forces(z, Q, load*(1 + Q['scale']) if load else None, (place[0] + Q['along'], place[1] + Q['above'])); out += [(hoist - h/Q['gh'])/40e3, (crowd - c/Q['gc'])/24e3]
        return np.concatenate(out)
    return put(least_squares(rest, np.full(len(names), .1), method='trf', diff_step=1e-3, max_nfev=200).x)


def textbook(S):
    """No pinion radius, no offsets, the rope runs to the centre of the wheel."""
    return dict(S, Rs=0., Rp=0., hb=0., hM=0.)


def six_calibrations(S, data, empty3, empty6, steel, full, day):
    """The calibrated models in the order of the plan. Inputs: lists as in fit()."""
    p = PARTS[data]; every = {**LENGTHS, **{k: v*S[k] for k, v in p.items() if k != 'drive'}, 'gh': p['drive'], 'gc': p['drive']}; weight = lambda k: dict(every, scale=LOADS[k][1], along=LOADS[k][2], above=LOADS[k][2])
    five = fit(empty3 + full, S, weight('full')); t = textbook(S); keep = {k: v for k, v in weight('full').items() if k not in ('Rs', 'Rp', 'hb', 'hM')}; keep.update(Md=p['Md']*t['Md'])
    return [dict(S, gh=1., gc=1.), fit(empty6, S, {'gh': p['drive'], 'gc': p['drive']}), fit(empty6, S, {k: v for k, v in every.items() if k != 'Md'}), fit(empty3 + steel, S, weight('steel')), five, fit(day, five, dict(muh=.03, muc=.03)), fit(empty3 + full, t, keep)]


def one_shovel(a):
    start, i = a; s = rc.draw(start, i, 'normal'); rc.read_motors([s]); out = np.empty((2, 2, 7))
    for c, data in enumerate(CASES):
        S = dict(s['P'])
        for k, v in LENGTHS.items(): S[k] += v*s['e'][k]
        for k, v in PARTS[data].items():
            if k != 'drive': S[k] *= 1 + v*s['e'][k] if v < .25 else np.exp(v*s['e'][k])
        off = {k: np.exp((.36 if data == 'rough' else 0)*s['gear'][k]) for k in ('hoist', 'crowd')}
        for j, signal in enumerate(rc.SIGNALS):
            L = lambda key, load, n=None: [(it['o'], it['F'][signal]['hoist']*off['hoist'], it['F'][signal]['crowd']*off['crowd'], load, (0., 0.)) for it in s['items'][key][:n]]
            models = six_calibrations(S, data, L(('calibration', 0.), None, 3), L(('calibration', 0.), None), L(('calibration', 8420.), 8420.), L(('calibration', 30000.), 30000.), L('daily check', None)); (z, h, r, *_), = L('digging', None)
            for m, Q in enumerate(models):
                f = digging_force(z, h*Q['gh'], r*Q['gc'], Q); e = np.hypot(f[0] - s['true'][0], f[1] - s['true'][1])[s['on']]; out[c, j, m] = 100*np.sqrt(np.mean(e**2))/s['peak']
    return out


def simscape(folder):
    """The judged Simscape cases again: every known size one standard deviation too high. Same recorded signals, everything else from this file."""
    import simscape_shovel as ss
    saved = ss.python_runs() if folder == 'python' else ss.saved_runs(folder); R = ss.readings(saved, ss.motor_signals(saved), np.ones(6)); out = {}
    for data in CASES:
        S = dict(ss.cm.g.L2, tilt=np.radians(.1)); [S.__setitem__(k, S[k] + v) for k, v in LENGTHS.items()]; [S.__setitem__(k, S[k]*(1 + v if v < .25 else np.exp(v))) for k, v in PARTS[data].items() if k != 'drive']; off = np.exp(.36/np.sqrt(3)) if data == 'rough' else 1.
        for signal in rc.SIGNALS:
            for one in ('cold', 'hot'):
                for two in ('cold', 'hot'):
                    L = lambda run, heat, load=None, place=0.: (R[run, heat][0], R[run, heat][1][signal]['hoist']*off, R[run, heat][1][signal]['crowd']*off, load, (place, place)); empty = [L(f'empty {k}', one) for k in (1, 2, 3)]
                    models = six_calibrations(S, data, empty, empty, [L(f'weight {k}', one, 8420.*1.01, .2) for k in (1, 2)], [L('full 1', one, 35000.*1.03, .5)], [L('daily check', two)]); z, h, r, *_ = L('digging', two); size = np.hypot(z['Fx'], z['Fy']); on = size > .1*size.max()
                    for m, Q in zip(rc.CALIBRATIONS, models):
                        f = digging_force(z, h*Q['gh'], r*Q['gc'], Q); out[data, signal, m, f'{one}, then {two}'] = float(100*np.sqrt(np.mean(((f[0] - z['Fx'])**2 + (f[1] - z['Fy'])**2)[on]))/size.max())
    return out


def main(file, start, n, folder=None, simscape_file=os.path.join(HERE, 'results', 'simscape_shovel.json')):
    t0 = time.time(); A = np.load(file)['results']; names = list(rc.CALIBRATIONS); good = True
    with Pool(4) as p:
        B = np.array(p.map(one_shovel, [(start, i) for i in range(n)], chunksize=1))
    print(f'{n} shovels: error of the digging force, this file against the main calculation')
    for c, data in enumerate(CASES):
        for j, signal in enumerate(rc.SIGNALS):
            for m, name in enumerate(names):
                a, b = A[:n, c, j, m, 0], B[:, c, j, m]; diff = np.abs(a - b); ok = abs(int((a <= 10).sum()) - int((b <= 10).sum())) <= 2 and np.median(diff) < .2; good &= ok
                print(f"  {'PASS' if ok else 'FAIL'}  {data:6s}{signal:42s}{name:42s} pass {int((a <= 10).sum()):3d}, here {int((b <= 10).sum()):3d}; single shovels differ by {np.median(diff):.3f} (middle), {np.quantile(diff, .95):.3f} (95 % below)")
    if folder:
        J = json.load(open(simscape_file))['judged']; E = simscape(folder); d = max(abs(e - J[data][signal][c][heat]) for (data, signal, c, heat), e in E.items()); good &= d < .2
        print(f"  {'PASS' if d < .2 else 'FAIL'}  Simscape shovel, {len(E)} cases: largest difference {d:.3f} % of the largest digging force")
    print(f'{time.time() - t0:.0f} s'); return good


if __name__ == '__main__':
    n = int(sys.argv[3]) if len(sys.argv) > 3 else 100; sys.exit(0 if main(sys.argv[1], int(sys.argv[2]), n, *sys.argv[4:6]) else 1)
