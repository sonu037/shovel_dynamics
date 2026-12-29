# Audit, part 4, DIAGNOSTIC: the 69 saved MATLAB runs are read again, one assumption about the motor signals changed at a time. No shovel digs here: the motion, the
# digging force and the true torque of the motors are the saved ones. Only signals, calibration readings and the reading of the force are calculated, with the locked code.
#   python read_saved_runs_again.py <matlab_shovels_60_per_second.mat> <output .npz> [number of shovels]
# Hard spots only. Made after the run, not planned, not quotable: it shows on which assumptions the answers hang.
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); T = os.path.join(HERE, '..', '..', 'experiments', '03_motors_drive_the_shovel'); sys.path.insert(0, os.path.join(T, 'design'))
import shovels_and_readings as R                                       # noqa: E402  locked, not edited; single functions are replaced in memory below
import numpy as np                                                     # noqa: E402
from numba import njit                                                 # noqa: E402
from multiprocessing import Pool                                       # noqa: E402
from scipy.io import loadmat                                           # noqa: E402
ms, D = R.ms, R.D; START = 202612281626; KEEP = dict(dig=R.dig, recorded=R.recorded, follow=ms.follow, force_error=D.force_error, work_out_heat=R.work_out_heat, power=R.torque_from_power)
TRIES = np.load(os.path.join(T, 'results', 'shovels_hard.npz'))['shovels'][:, -1].astype(int); WARM = {}


@njit(cache=False)
def rates(r, F, tn, w, m, believed, out):
    """As follow_rate() of the test, but the drive may believe in another field curve than the true one (m[7])."""
    im, iq0, a, hot = m[2], m[3], m[4], m[5]; want = im*min(1., 1/max(abs(w), 1e-9)); id_ = min(max(im*ms.curve(want/im, believed) + 2*(want - F), .02), 1.2)
    iq = (tn*im*iq0 + r.imag*id_)/r.real; ws = iq/F; size = abs(r); k = ms.curve(size/im, m[7])*im/max(size, 1e-9); out[:] = (F*iq/im/iq0, id_, iq, a/ms.WB*ws)
    return a*(hot*(id_ + 1j*iq - r*k) - 1j*ws*r), a*(id_ - im*ms.curve(F/im, believed))


@njit(cache=False)
def follow_believed(need, speed, m, believed, dt, sub=5, before=10.0):
    n = len(need); k = int(round(before/dt)); h = dt/sub; r, F = complex(m[2], 0.), m[2]; Y = np.empty((n, 4)); Q = np.empty(n, np.complex128); y, z = np.empty(4), np.empty(4)
    for i in range(-k, n):
        a, b = i % n, (i + 1) % n
        for j in range(sub):
            s0, s1, s2 = j/sub, (j + .5)/sub, (j + 1)/sub; N0, N1, N2 = need[a] + (need[b] - need[a])*s0, need[a] + (need[b] - need[a])*s1, need[a] + (need[b] - need[a])*s2; W0, W1, W2 = speed[a] + (speed[b] - speed[a])*s0, speed[a] + (speed[b] - speed[a])*s1, speed[a] + (speed[b] - speed[a])*s2
            r1, F1 = rates(r, F, N0, W0, m, believed, y)
            if j == 0 and i >= 0:
                Y[i] = y; Q[i] = r
            r2, F2 = rates(r + h/2*r1, F + h/2*F1, N1, W1, m, believed, z); r3, F3 = rates(r + h/2*r2, F + h/2*F2, N1, W1, m, believed, z); r4, F4 = rates(r + h*r3, F + h*F3, N2, W2, m, believed, z)
            r, F = r + h/6*(r1 + 2*r2 + 2*r3 + r4), F + h/6*(F1 + 2*F2 + 2*F3 + F4)
    return Y, Q


def saved_run(S, names, P, mm):
    """One saved MATLAB run in the form of a Python run."""
    n = int(round(R.END*R.FINE)); o = {k: S[:n, names.index(k)].astype(float) for k in names if k != 't'}; return dict(o, t=np.arange(n)/R.FINE, setup=R.setup(P, mm))


def build(i, plain, corrected, names):
    """Shovel i with its calibration, as in the test; the digging runs are the saved ones. Rejected motions are skipped as often as in the test."""
    done = [0]

    def dig(P, mm, tables, motors, **_):
        if done[0] < TRIES[i] - 1: done[0] += 1; return dict(d=np.array([7.]), T=np.array([0.]))
        c = motors['hoist'][5] != plain_heat[0]; return saved_run(corrected if c and corrected is not None else plain, names, P, mm)
    r = R.rc.draw(START, i, 'normal'); q = np.random.default_rng([START, i, 2]); [(q.normal(size=7), (h := [q.uniform(.8, 1.2) for _ in range(2)])) for _ in range(2)]; plain_heat = [h[0]]
    R.dig = dig
    try: return R.shovel(START, i, 'hard spots')
    finally: R.dig = KEEP['dig']


def followed(s, share=1., believed=1.):
    """Signals of drives that correct for heat, on the motion and the true torque of the saved plain run."""
    o = dict(s['o'][False]); N = R.motor_numbers(s, s['hot'], True, share)
    for k, h, f, v in (('hoist', 'h', 'Fh', 'vh'), ('crowd', 'c', 'Fm', 'vc')):
        M = s['M'][k]; Y, Q = follow_believed(o[f]/M['FN'], o[v]/M['vN'], N[k], believed, 1/R.FINE); o.update({'u' + h: Y[:, 0], 'id' + h: Y[:, 1], 'iq' + h: Y[:, 2], 'slip_' + h: Y[:, 3], 'rr' + h: Q.real, 'ri' + h: Q.imag})
    return o


# ------------------------------------------------------------------ what is changed
def power_reading(iron=0., stator=None, delay=0.):
    """iron: loss in the iron at rated speed and field, share of the rated power, not known to us. stator: function of the rotor heat. delay: power, current and frequency reach us later than the torque value [s]."""
    def recorded(M, K, hot, i, r, slip, speed, slope):
        P, A, f = KEEP['recorded'](M, K, hot, i, r, slip, speed, slope); flux = np.abs(M['leak']*i + M['Lm']**2/M['Ls']*r); fs = R.FINE if len(P) == int(round(R.END*R.FINE)) else R.rc.rs.FS
        P = P + K['volt']*K['clamp']*(iron*M['TN']*flux**2*(.5*np.abs(f) + .5*f*f) + (0. if stator is None else (stator(hot) - hot)*M['rs']*np.abs(i)**2)); n = int(round(delay*fs)); return (np.roll(P, n), np.roll(A, n), np.roll(f, n)) if n else (P, A, f)
    return recorded


def lag(x, tau, fs):
    y = np.empty_like(x); a = 1 - np.exp(-1/fs/tau); y[0] = x[0]
    for j in range(1, len(x)): y[j] = y[j - 1] + a*(x[j] - y[j - 1])
    return y


# Which ways are touched by a change: 2 corrects for heat, 3 together, 0 electric power, 1 plain torque value. The others are not printed.
TOUCHED = {'iron': (3, 0), 'stator': (3, 0), 'meter': (3, 0), 'delay': (3, 0), 'field': (3,), 'ours': (3,), 'temp': (2,), 'share': (2,)}
VARIANTS = {'as in the test': {}, 'iron loss 1 % of the rated power': dict(iron=.01), 'iron loss 2 %': dict(iron=.02), 'stator cold when the rotor is hot, and the other way round': dict(stator=lambda h: 2 - h), 'voltage and current three times as wrong (1.5 and 3 %)': dict(meter=3.),
            'power 0.033 s later than the torque value (one reading)': dict(delay=1/30), 'power 0.1 s later': dict(delay=.1), 'power 0.25 s later': dict(delay=.25), 'field current 5 % wrong': dict(field=.05), 'field current 10 % wrong': dict(field=.1),
            'magnetising current of the settings 5 % wrong in our calculation': dict(ours=.05), 'heat correction 6 % wrong instead of 3 %': dict(temp=2.), 'heat correction 10 % wrong': dict(temp=10/3), 'heat correction 15 % wrong': dict(temp=5.),
            'true field curve as in October, the drive knows it': dict(share=.2, knows=.2), 'true field curve as in October, the drive does not know it': dict(share=.2, knows=1.)}


def read_again(s, a):
    """Errors [way, quiet and rough, (RMS, largest at one moment, largest force read too low)] with one assumption changed."""
    s = dict(s, K={k: dict(v) for k, v in s['K'].items()}); sign = np.sign(s['K']['hoist']['temp'] - 1); share, knows = a.get('share', 1.), a.get('knows', 1.)
    for k in R.DRIVES:
        K = s['K'][k]; K['temp'] = 1 + (K['temp'] - 1)*a.get('temp', 1.); K['volt'] = 1 + (K['volt'] - 1)*a.get('meter', 1.); K['clamp'] = 1 + (K['clamp'] - 1)*a.get('meter', 1.)
        if 'ours' in a: im = K['settings'][0]*(1 + sign*a['ours']); K['settings'] = (im, np.sqrt(1 - im*im), K['settings'][2])
    R.recorded = power_reading(a.get('iron', 0.), a.get('stator'), a.get('delay', 0.)); peaks = []
    if share != 1.: ms.follow = lambda need, sp, m, dt: follow_believed(need, sp, m, knows, dt)
    heat, tog = R.work_out_heat, R.together
    if 'field' in a:                                                   # the recorded field current is wrong by a factor, on both days
        w = 1 + sign*a['field']; R.work_out_heat = lambda rec, *x: heat([(u, i*w, p, f) for u, i, p, f in rec], *x); R.together = lambda u, i, *x: tog(u, i*w, *x)

    def force_error(S, z, both, name, band):
        e = KEEP['force_error'](S, z, both, name, band); o = S['o']; x, y = D.g.joint_to_load(*(D.smoothed(name, band, *b) for b in both), z['d'] + 1.5 + D.cm.TIP[0], D.cm.TIP[1], z['q']); j = (o['t'] >= R.FROM - 1e-9) & (o['t'] < R.TO - 1e-9); on = j & (np.hypot(o['Fx'], o['Fy']) > .1*S['largest'])
        peaks.append((e[0], 100*np.hypot(x[:, 0] - o['Fx'], y[:, 0] - o['Fy'])[on].max()/S['largest'], -e[2])); return e
    try:
        s['Q'] = R.calibrated(s, R.known_sizes(s['P0'], s['e'], D.DATA), share, np.random.default_rng([*s['seed'], 5])) if a else s['Q']
        s['o'] = {False: s['o'][False], True: followed(s, share, knows)} if a else s['o']; D.force_error = force_error; e, h = R.errors(s)
    finally:
        R.recorded, ms.follow, D.force_error, R.work_out_heat, R.together = KEEP['recorded'], KEEP['follow'], KEEP['force_error'], heat, tog
    ways = [w for w in R.ROWS if w != R.WAYS[2]]; p = np.array(peaks).reshape(-1, 3); out = np.full((6, 3, 3), np.nan)
    for j in range(3): out[[R.ROWS.index(w) for w in ways], j] = p[5*j:5*j + 5]
    out[2] = p[15:18]; assert np.abs(out[..., 0] - e[..., 0]).max() < 1e-9; return out[:, 1:], h


def job(a):
    i, plain, corrected, names, which = a; s = build(i, plain, corrected, names); s['P0'] = R.rc.draw(START, i, 'normal')['P']
    own = read_again(s, {})[0][2] if corrected is not None and 'as in the test' in which else np.full((2, 3), np.nan)      # ten shovels have a saved run of their own with drives that correct for heat
    s['o'] = {False: s['o'][False], True: followed(s)}; out = [read_again(s, VARIANTS[v]) for v in which]; return i, np.array([x[0] for x in out]), np.array([x[1] for x in out]), own


if __name__ == '__main__':
    t0 = time.time(); M = loadmat(sys.argv[1], simplify_cells=True); names = [str(x) for x in M['names']]; n = int(sys.argv[3]) if len(sys.argv) > 3 else 59; which = list(VARIANTS); at = {(int(a), int(b)): k for k, (a, b) in enumerate(zip(M['number'], M['corrected']))}
    with Pool(4) as p:
        A = p.map(job, [(i, M['signals'][:, :, at[i, 0]], M['signals'][:, :, at[i, 1]] if (i, 1) in at else None, names, which) for i in range(n)], chunksize=1)
    N, E, H, OWN = (np.array([a[k] for a in A]) for k in range(4)); X = np.load(os.path.join(T, 'results', 'matlab_against_python.npz')); old = np.full((n, 6, 2), np.nan)
    for k, (i, c) in enumerate(zip(X['number'], X['corrected'])):
        if i < n: w = [2] if c else [0, 1, 3, 4, 5]; old[i, w] = X['matlab'][k][w][:, 1:, 0]
    k = np.isfinite(old); mine = E[:, 0, :, :, 0].copy(); mine[:, 2] = OWN[:, :, 0]; print(f'{n} shovels. As in the test: largest difference to the saved errors of the MATLAB runs {np.abs(mine - old)[k].max():.1e} % ({k.sum()} errors); torque value of a heat-correcting drive worked out on the plain run instead of its own run: at most {np.nanmax(np.abs(E[:, 0, 2, :, 0] - old[:, 2])):.3f} % away (10 shovels)')
    np.savez_compressed(sys.argv[2], number=N, errors=E, heat=H, variants=list(VARIANTS), ways=R.ROWS, quantities=['RMS', 'largest at one moment', 'largest force read too low'])
    print('\nShovels that pass, quiet / rough (middle error with rough signals)\n' + f"{'':68s}" + ''.join(f'{t:>24s}' for t in ('corrects for heat*', 'together', 'electric power', 'plain torque value')))
    for v, name in enumerate(VARIANTS): print(f'{name:68s}' + ''.join(f"{f'{(E[:, v, w, 0, 0] <= 10).sum()} / {(E[:, v, w, 1, 0] <= 10).sum()} ({np.median(E[:, v, w, 1, 0]):.1f} %)':>24s}" if VARIANTS[name] == {} or w in TOUCHED[next(iter(VARIANTS[name]))] else f"{'.':>24s}" for w in (2, 3, 0, 1)) + ('' if VARIANTS[name] and 3 not in TOUCHED[next(iter(VARIANTS[name]))] else f'   heat, hoist and crowd, worked out / true, middle {np.median(H[:, v, 1, 0]):.2f} {np.median(H[:, v, 1, 1]):.2f}'))
    print('* on the motion of the plain run; ".": not touched by the change')
    print('\nError at the worst moment while digging, rough signals, % of the largest digging force (middle shovel; 9 of 10 stay below), and how much too low the largest force is read')
    for w in (2, 3, 0, 1, 4): x = E[:, 0, w, 1]; print(f'   {R.ROWS[w]:40s}{np.median(x[:, 1]):5.0f} %, {np.quantile(x[:, 1], .9):4.0f} %   largest force too low by {np.median(x[:, 2]):4.1f} % (9 of 10 below {np.quantile(x[:, 2], .9):.1f} %)')
    print(f'{time.time() - t0:.0f} s')
