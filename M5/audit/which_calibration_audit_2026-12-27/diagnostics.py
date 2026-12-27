# Audit, part 3: DIAGNOSTIC, not planned, not quotable, changes no answer. What happens to the same 400 shovels if one assumption of the test is changed?
#   python diagnostics.py          about nine minutes with four processes, diagnostics_output.txt
#   python diagnostics.py more     questions that came up after reading the first output, two minutes, diagnostics_more_output.txt
# No new shovel is drawn: the locked code draws the 400 shovels of the test again (same start number, same random numbers), and the first rows must give the
# saved counts. An error that needs a direction is taken upwards for even and downwards for odd shovel numbers, so no new random number is needed.
import os, sys, time
os.environ.setdefault('OMP_NUM_THREADS', '1')
from multiprocessing import Pool                                       # noqa: E402
import numpy as np                                                     # noqa: E402
HERE = os.path.dirname(os.path.abspath(__file__)); T = os.path.join(HERE, '..', '..', 'experiments', '02_which_calibration'); sys.path.insert(0, os.path.join(T, 'design'))
import calibration as ca                                               # noqa: E402
import random_shovels_calibrated as rc                                 # noqa: E402
cm, START = ca.cm, 202612271441
rc.WORLDS.update({'tilt 0.25': (.25, .10), 'tilt 0.5': (.5, .10), 'friction 15': (.1, .15)})
C3, C4, C5, C6 = ('3. empty dipper, full', '4. steel weight', '5. full dipper', '6. full dipper and a daily check'); C4D = '4. steel weight and a daily check'

# name: (world, data, calibration, what is different)
V = {'as in the test: rough, number 4': ('normal', 'rough', C4, {}), 'as in the test: good, number 3': ('normal', 'good', C3, {}), 'as in the test: rough, number 6': ('normal', 'rough', C6, {}),
     'steel weight and a daily check': ('normal', 'rough', C4D, {}), 'steel weight and a daily check, friction 20 %': ('friction', 'rough', C4D, {}),
     'daily check with cold motors (number 6)': ('normal', 'rough', C6, dict(cold=1)), 'daily check with cold motors, friction 20 % (number 6)': ('friction', 'rough', C6, dict(cold=1)),
     'tilt 0.25 degrees, number 4': ('tilt 0.25', 'rough', C4, {}), 'tilt 0.5 degrees, number 4': ('tilt 0.5', 'rough', C4, {}), 'friction 15 %, number 4': ('friction 15', 'rough', C4, {}),
     'zero of the handle angle wrong by 0.25 degrees': ('normal', 'rough', C4, dict(angle=.25)), 'zero of the handle angle wrong by 0.5 degrees': ('normal', 'rough', C4, dict(angle=.5)),
     'zero of the handle angle wrong by 1 degree': ('normal', 'rough', C4, dict(angle=1.)), 'zero of the bail distance wrong by 5 cm': ('normal', 'rough', C4, dict(slide=.05)),
     'motor and handle clocks 0.1 s apart': ('normal', 'rough', C4, dict(late=1)), 'rope and rack speed from the calibrated geometry': ('normal', 'rough', C4, dict(speeds=1)),
     'fit is told half the true error sizes': ('normal', 'rough', C4, dict(spread=.5)), 'fit is told twice the true error sizes': ('normal', 'rough', C4, dict(spread=2.)),
     'hoist factor wrong by 2 or by 1/2 (rope parts)': ('normal', 'rough', C4, dict(rope=1)), 'the same, and the fit may move the hoist factor freely': ('normal', 'rough', C4, dict(rope=1, free=1)),
     'steel weight 20 % heavier than believed': ('normal', 'rough', C4, dict(heavier=1.2))}

MORE = {'as in the test: rough, number 4': ('normal', 'rough', C4, {}), 'steel weight 3 % heavier than believed': ('normal', 'rough', C4, dict(heavier=1.03)), 'steel weight 5 % heavier than believed': ('normal', 'rough', C4, dict(heavier=1.05)),
        'house tilted by about 1 degree, the same on both days': ('tilted', 'rough', C4, dict(same=1)),
        'steel weight and daily check, many errors at once': ('tilt 0.25', 'rough', C4D, dict(cold=1, late=1, angle=.5, speeds=1))}   # tilt 0.25 degrees, cold motors at the check, clocks 0.1 s apart, zero of the angle 0.5 degrees, own speeds
if 'more' in sys.argv:
    V = MORE


def same_tilt(s, i, world):
    """The day of digging gets the tilt of the day of the calibration; everything else stays."""
    r = np.random.default_rng([START, i, 2]); tilt, change = rc.WORLDS[world]; days = []
    for _ in range(2):
        D = dict(s['P'], tilt=np.radians(tilt)*r.normal())
        for k in rc.FRICTION:
            D[k] *= float(np.exp(change*r.normal()))
        days.append(D); [r.uniform(.8, 1.2) for _ in rc.rm.DRIVES]
    it = s['items']['digging'][0]; o = it['o']; load = (*s['true'], o['d'] + 1.5 + cm.TIP[0], cm.TIP[1])
    assert np.allclose(cm.forces(o, days[1], *load)['Fh'], o['Fh'], rtol=1e-9); it['o'] = cm.forces(o, dict(days[1], tilt=days[0]['tilt']), *load)


def moved(o, sign, how):
    """What the sensors say about a motion: zero errors of the handle angle and of the bail distance."""
    return dict(o, q=o['q'] + sign*np.radians(how.get('angle', 0.)), d=o['d'] + sign*how.get('slide', 0.))


def one(s, i, data, name, how):
    """Error of the digging force [% of the largest one]: RMS while digging, largest moment; for both motor signals."""
    E = rc.known_sizes(s['P'], s['e'], data, 1.); sign = 1 if i % 2 == 0 else -1; wrong = {k: float(np.exp(rc.GEAR[data]*s['gear'][k])) for k in rc.rm.DRIVES}; out = []
    if how.get('rope'):
        wrong['hoist'] *= 2.**sign
    for sig in rc.SIGNALS:
        F = lambda it: {k: np.roll(it['F'][sig][k], how.get('late', 0))*wrong[k] for k in rc.rm.DRIVES}
        part = lambda key, n=None: rc.join([moved(it['o'], sign, how) for it in s['items'][key][:n]], [F(it) for it in s['items'][key][:n]]); c = C4 if name == C4D else name
        mass, free, _ = ca.CALIBRATIONS[c]; runs = {0.: part(('calibration', 0.), 3 if mass else None)}
        if mass:
            runs[mass] = part(('calibration', mass))
        sp = ca.spread(E, data); sp = {k: v*how.get('spread', 1.) for k, v in sp.items()}
        if how.get('free'):
            sp['kh'] = .8
        Q = ca.fit([(runs[0.], 0.)] + ([(runs[mass], mass/how.get('heavier', 1.))] if mass else []), E, free, sp, ca.WEIGHT_ERROR[mass] if mass else None)
        if name in (C6, C4D):
            Q = ca.fit([(part('daily check'), 0.)], Q, ca.DAILY, ca.DAILY)
        d = s['items']['digging'][0]; o = moved(d['o'], sign, how); f = F(d)
        if how.get('speeds'):
            z = cm.forces(o, Q); o = dict(o, **{k: z[k] for k in ('vh', 'ah', 'vc', 'ac', 'sh', 'sc')})
        x, y = cm.as_load(ca.as_read(o, f, Q), Q); e = np.hypot(x - s['true'][0], y - s['true'][1])[s['on']]; load = np.hypot(*s['true'])[s['on']]
        out.append((100*np.sqrt(np.mean(e**2))/s['peak'], 100*e.max()/s['peak'], 100*np.sqrt(np.mean(e**2))/np.sqrt(np.mean(load**2))))
    return out


def motors(s):
    """What the hoist motor does while it digs: lowest and highest speed, share of the rated one; share of the time below 1 Hz."""
    d = s['items']['digging'][0]; v = np.abs(d['o']['vh'])/s['M']['hoist']['vN']; w = v[s['on']]; return w.min(), w.max(), np.mean(w < 1/25.4), s['K']['hoist']['im']/s['M']['hoist']['im'], s['M']['hoist']['im']


def job(a):
    first, n = a; out = np.full((n, len(V), 2, 3), np.inf); hoist = []
    for w in dict.fromkeys(v[0] for v in V.values()):
        for cold in (0, 1):
            todo = [(j, v) for j, v in enumerate(V.values()) if v[0] == w and v[3].get('cold', 0) == cold]
            if not todo:
                continue
            shovels = [rc.draw(START, i, w) for i in range(first, first + n)]
            if cold:
                for s in shovels:
                    for it in s['items']['daily check']:
                        it['hot'] = {k: .8 for k in rc.rm.DRIVES}
            if todo[0][1][3].get('same'):
                for i, s in enumerate(shovels):
                    same_tilt(s, first + i, w)
            rc.read_motors(shovels)
            for j, (_, data, name, how) in todo:
                for i, s in enumerate(shovels):
                    try:
                        out[i, j] = one(s, first + i, data, name, {k: x for k, x in how.items() if k not in ('cold', 'same')})
                    except (np.linalg.LinAlgError, FloatingPointError, ValueError):
                        pass
            if w == 'normal' and not cold:
                hoist = [motors(s) for s in shovels]
    return out, np.array(hoist)


if __name__ == '__main__':
    t0 = time.time(); N = 400
    with Pool(4) as p:
        A, H = (np.concatenate(x) for x in zip(*p.map(job, [(i, min(5, N - i)) for i in range(0, N, 5)], chunksize=1)))
    np.savez_compressed(os.path.join(HERE, 'diagnostics_more.npz' if V is MORE else 'diagnostics.npz'), errors=A, hoist=H, names=list(V)); S = np.load(os.path.join(T, 'results', f'random_shovels_start{START}.npz'))['results'][:N, :, :, :, 0]
    print('Same shovels as in the test: largest difference to the saved errors', ', '.join(f'{np.abs(A[:, j, :, 0] - S[:, a, :, c]).max():.1e}' for j, a, c in ((0, 1, 3), (1, 0, 2), (2, 1, 5))[:1 if V is MORE else 3]), '%')
    print(f"\nShovels that pass, of {N}: electric power / torque value; middle and 90 % value of the error with electric power [%]")
    for j, k in enumerate(V):
        n = (A[:, j, :, 0] <= 10).sum(0); print(f"  {k:60s}{n[0]:4d} / {n[1]:3d}   {np.median(A[:, j, 0, 0]):5.1f} {np.quantile(A[:, j, 0, 0], .9):5.1f}   {'at least 372' if n.min() >= 372 else 'below 372'}")
    if V is MORE:
        sys.exit()
    print('\nThe limit is an average while digging. Number 4, rough data, shovels that pass: largest error at one moment, and average error against the average force (not the largest force)')
    for b, s in enumerate(('electric power', 'torque value')):
        ok = A[:, 0, b, 0] <= 10; print(f'  {s}: largest moment: middle {np.median(A[ok, 0, b, 1]):.1f} %, 90 % below {np.quantile(A[ok, 0, b, 1], .9):.1f} %, worst {A[ok, 0, b, 1].max():.1f} %; against the average force: middle {np.median(A[ok, 0, b, 2]):.1f} %, 90 % below {np.quantile(A[ok, 0, b, 2], .9):.1f} %, worst {A[ok, 0, b, 2].max():.1f} %')
    bad = A[:, 0, 0, 0] > 10; print(f'\nHoist motor while digging, {int(bad.sum())} shovels that fail with number 4 and electric power against the others (middle values)')
    for i, k in enumerate(('lowest speed / rated speed', 'highest speed / rated speed', 'share of the time below 1 Hz')):
        print(f'  {k}: {np.median(H[bad, i]):.2f} against {np.median(H[~bad, i]):.2f}')
    print(f'  highest speed above the rated one: {int((H[bad, 1] > 1).sum())} of {int(bad.sum())} against {int((H[~bad, 1] > 1).sum())} of {int((~bad).sum())}\n{time.time() - t0:.0f} s')
