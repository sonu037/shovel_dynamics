# Audit of the known-weight test: calculations that go beyond a recomputation. DIAGNOSTIC: made after the run, not planned.
# They explain a saved number or show how far it can be trusted. None of them may be quoted.
# Uses the separate code of the experiment (check_numbers_with_separate_code.py), not the design model.
# Shovels are worked out backwards: exactly the commanded motion, no rope stretch, geometry only (no drive inertia, no losses).
# Usage, from the repository root:  python M2/audit/known_weight_test_audit_2026-12-23/diagnostics.py
import ast
import csv
import os
import sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy.stats import binomtest, spearmanr
HERE = os.path.dirname(os.path.abspath(__file__))
TEST = os.path.join(HERE, '..', '..', 'experiments', '10_known_weight_test')
sys.path.insert(0, TEST)
import check_numbers_with_separate_code as s   # noqa: E402
audit, KNOWN, WEIGHT = s.audit, s.KNOWN, s.WEIGHT
A_MOTIONS = ((-20.0, 20.0, 1, 7.75, 0.75, 3), (-17.0, 15.0, 3, 7.85, 0.65, 2), (-22.0, 17.0, 2, 7.65, 0.60, 5))
W0 = 2*np.pi/48


def sines(t, size=100.0):
    return size*1e3*np.cos(7*W0*t), size*1e3*np.sin(5*W0*t)


def digging(t, size):
    """A load that resists digging: always back towards the machine and down, between 0 and `size` kN in each direction."""
    return -size*1e3*(1 - np.cos(7*W0*t))/2, -size*1e3*(1 - np.cos(5*W0*t))/2


def add_load(o, E, Fx, Fy):
    """The run o with a force at the bail added. Without losses the drive forces are linear in the load."""
    q = o['q']; aq, ad = audit.rope_arms(q, o['d'], E); Fu, Fn = Fx*np.cos(q) + Fy*np.sin(q), -Fx*np.sin(q) + Fy*np.cos(q)
    Q3, Q4 = -((o['d'] + 1.5)*Fn - E['hb']*Fu), -Fu
    T = (Q3 + E['Rp']*Q4)/(aq + E['Rp']*ad)
    return dict(o, Fh=o['Fh'] + T, Fc=o['Fc'] + Q4 - ad*T, Fx=Fx, Fy=Fy)


def standard(E, share=0.0, angle=0.0):
    """The simple model; its sheave point lies share*radius away from the centre, in the direction `angle` [deg]."""
    p = share*E['Rs']*np.exp(1j*np.radians(angle))
    return {**E, **audit.STANDARD, 'sx': E['sx'] + p.real, 'sy': E['sy'] + p.imag}


def runs(E, motions, load):
    a, b, c = motions; T = 24 + np.arange(2400)/50; f = lambda m, p: dict(s.backwards(E, m, p, 0), t=T)
    O = {'1': f(a, None), '2': f(a, load), '3': f(b, None), '4': f(b, load), '6': f(c, None)}
    O['7'] = add_load(O['6'], E, *sines(T))
    return O


def read(O, S, form=s.FORMS[0]):
    C, rho2 = s.calibrate(O['1'], O['2'], S, form)
    return C, rho2, np.array([s.weight(O['2'], C), s.weight(O['3'], C), s.weight(O['4'], C), s.force(O['3'], C), s.force(O['6'], C), s.force(O['7'], C)])


def table_row(r):
    n = {k: float(r[k]) for k in ('Rs', 'Rp', 'hb', 'hM', 'Md', 'c', 'Izz', 'ahead', 'below')}
    E = {**audit.TRUE, 'Rs': n['Rs'], 'Rp': n['Rp'], 'hb': n['hb'], 'h': n['hM'], 'M': n['Md'], 'c': n['c'], 'I': n['Izz'], 'Mh': 1000.0, 'Mc': 1000.0, 'lh': 0.0, 'lc': 0.0}
    return E, ast.literal_eval(r['motions']), (KNOWN, n['ahead'], n['hb'] - n['below'])


POINTS = [(0, 0), (.5, 60), (1, 90), (1, 75), (1, 60), (1, 45), (1, 30), (1, 0)]
SIZES = (100, 300, 600)


def one_shovel(r):
    E, motions, load = table_row(r); O = runs(E, motions, load); out = [read(O, standard(E, *p))[2] for p in POINTS]
    C, _, _ = read(O, standard(E)); big = []
    for size in SIZES:
        z = add_load(O['6'], E, *digging(O['6']['t'], size)); x, y = audit.to_xy(*audit.left_over(z, C), 0.0, 0.0, z['q'], z['d'])
        x0, y0 = audit.to_xy(*audit.left_over(O['6'], C), 0.0, 0.0, z['q'], z['d'])
        rms = lambda a, b: np.sqrt(np.mean(a*a + b*b))/1e3
        big += [rms(x - z['Fx'], y - z['Fy']), rms(x - x0 - z['Fx'], y - y0 - z['Fy']), rms(z['Fx'], z['Fy'])]
    # the known weight read at every instant, and over each lift of the check motion
    o = O['4']; a, L = s.one_kilogram(o), np.array(audit.left_over(o, C)); now = -(a*L).sum(0)/(a*a).sum(0); up = o['w'] > 0
    cut = np.flatnonzero(np.diff(up.astype(int))) + 1; lifts = [x for x in np.split(np.arange(len(up)), cut) if up[x[0]] and len(x) > 100]
    lift = [-(a[:, x]*L[:, x]).sum()/(a[:, x]**2).sum() for x in lifts]
    return np.concatenate([np.ravel(out), big, [now.std(), np.max(np.abs(np.array(lift) - KNOWN)), np.mean(lift)]])


def auc(x, y):
    a, b = x[y], x[~y]
    return ((a[:, None] > b[None]) + .5*(a[:, None] == b[None])).mean() if len(a) and len(b) else np.nan


def main():
    E = s.MACHINE['geometry_only']; O = runs(E, A_MOTIONS, (KNOWN, 0.0, E['hb']))
    head = '   known weight, calibration / check motion [kg]; empty; force left over empty (check, work); force error [kN]'
    show = lambda v: f'{v[0]:7.0f} {v[2]:7.0f} {v[1]:6.0f}   {v[3]:6.1f} {v[4]:6.1f} {v[5]:6.1f}'
    audit.DATA = os.path.join(TEST, 'results'); X = {n: audit.window(audit.load_run(f'geometry_only_{n}')) for n in '123467'}
    print('1. The saved Simscape signals, geometry only, read by the simple model with the sheave as a point at different places.' + head)
    for p in POINTS:
        v = read(X, standard(E, *p))[2]; print(f'  {p[0]:3.1f} radius from the centre, {p[1]:3.0f} deg above horizontal: {show(v)} = {100*v[5]/WEIGHT:4.1f} % of the known weight')
    print('   the same worked out backwards, point at the centre:         ' + show(read(O, standard(E))[2]))
    print('\n2. Which missing piece makes the force wrong? The shovel keeps only the pieces named, the simple model has its point at the centre.' + head)
    for name, keep in (('all', 'Rs Rp hb h'), ('sheave only', 'Rs'), ('rack only', 'Rp'), ('offset of the bail only', 'hb'), ('height of the centre of mass only', 'h'), ('none', '')):
        F = {**E, **{k: 0.0 for k in ('Rs', 'Rp', 'hb', 'h') if k not in keep.split()}}; Q = runs(F, A_MOTIONS, (KNOWN, 0.0, F['hb'])); print(f'  {name:35s} {show(read(Q, standard(F))[2])}')
    print('\n3. How do the errors shrink when all four missing pieces shrink together?  size; known weight off: calibration, check [kg]; force error [kN]')
    for e in (1, .5, .25, .125):
        F = {**E, **{k: E[k]*e for k in ('Rs', 'Rp', 'hb', 'h')}}; v = read(runs(F, A_MOTIONS, (KNOWN, 0.0, F['hb'])), standard(F))[2]; print(f'  {e:5.3f}   {v[0]-KNOWN:8.2f} {v[2]-KNOWN:8.2f}   {v[5]:6.2f}')
    a = s.one_kilogram(O['4']); print(f'\n4. Share of the weighing information in the moment rows (check motion): {(a[0]**2).sum()/(a**2).sum():.4f};  ratio of the rows {np.sqrt((a[0]**2).mean()/(a[1]**2).mean()):.1f}')
    C = read(X, standard(E))[0]; r = lambda z: np.sqrt(np.mean(z*z))/1e3
    print('   error of the force read from the Simscape signals, point at the centre [kN]: along the handle, across it; in x, in y; mean in x, in y')
    for n in '3467':
        o = X[n]; m = KNOWN if n == '4' else 0.0; Mo, Fu = np.array(audit.left_over(o, C)) + m*s.one_kilogram(o); x, y = audit.to_xy(Mo, Fu, 0.0, 0.0, o['q'], o['d'])
        ex, ey = x - o['Fx'], y - o['Fy']; q = o['q']; print(f'     run {n}: {r(ex*np.cos(q) + ey*np.sin(q)):5.1f} {r(-ex*np.sin(q) + ey*np.cos(q)):5.1f}   {r(ex):5.1f} {r(ey):5.1f}   {ex.mean()/1e3:5.1f} {ey.mean()/1e3:5.1f}')
    o = X['7']; print(f'   applied force in run 7: {np.sqrt(np.mean(o["Fx"]**2 + o["Fy"]**2))/1e3:.1f} kN')
    C = read(O, standard(E))[0]; q = O['6']['q']
    print('\n5. Digging-like load on the Simscape shovel, sheave point at the centre: peak in x and in y [kN]; RMS of the load; force error; part that grows with the load')
    for size in SIZES:
        z = add_load(O['6'], E, *digging(O['6']['t'], size)); x, y = audit.to_xy(*audit.left_over(z, C), 0, 0, q, z['d']); x0, y0 = audit.to_xy(*audit.left_over(O['6'], C), 0, 0, q, z['d'])
        n = lambda a, b: np.sqrt(np.mean(a*a + b*b))/1e3
        print(f'  {size:4d}  {n(z["Fx"], z["Fy"]):6.1f}  {n(x - z["Fx"], y - z["Fy"]):6.1f}  {n(x - x0 - z["Fx"], y - y0 - z["Fy"]):6.1f}')
    r = np.random.default_rng(20261223); sys.path.insert(0, os.path.join(TEST, 'design')); from random_shovels import draw_motion
    got = []
    while len(got) < 300:
        m = [draw_motion(r) for _ in range(3)]
        if len({(x[2], x[5]) for x in m}) == 3:
            got.append(read(runs(E, m, (KNOWN, 0.0, E['hb'])), standard(E))[2])
    g = np.array(got); ok = (abs(g[:, 2] - KNOWN) <= .02*KNOWN) & (abs(g[:, 1]) <= .02*KNOWN); tare = abs(g[:, 2] - g[:, 1] - KNOWN) <= .02*KNOWN
    print(f'\n6. The Simscape shovel with 300 random sets of motions, point at the centre: weight right in {ok.sum()}, weight minus empty reading right in {tare.sum()}; force error 5/50/95 %: ' + ' / '.join(f'{x:.1f}' for x in np.percentile(g[:, 5], (5, 50, 95))) + ' kN')
    R = [x for x in csv.DictReader(open(os.path.join(TEST, 'results', 'random_shovels.csv'))) if x['drives'] == '0']
    with ProcessPoolExecutor(4) as pool:
        Z = np.array(list(pool.map(one_shovel, R, chunksize=8)))
    print('\n7. The 400 random shovels, simple model with the sheave as a point at different places')
    for j, p in enumerate(POINTS):
        v = Z[:, 6*j:6*j + 6]; right = (abs(v[:, 2] - KNOWN) <= .02*KNOWN) & (abs(v[:, 1]) <= .02*KNOWN); wrong = v[:, 5] > .1*WEIGHT; tare = abs(v[:, 2] - v[:, 1] - KNOWN) <= .02*KNOWN; flag = v[:, 3] > .1*WEIGHT
        ci = binomtest(int((right & wrong).sum()), int(right.sum())).proportion_ci(.95, 'exact'); worst = np.maximum(abs(v[:, 2] - KNOWN), abs(v[:, 1]))
        print(f'  {p[0]:3.1f} radius, {p[1]:3.0f} deg: weight right {right.sum():3d}, of these force wrong {(right & wrong).sum():3d} ({100*wrong[right].mean():5.1f} %, {100*ci[0]:.0f} to {100*ci[1]:.0f} %), force wrong among all {100*wrong.mean():5.1f} %, middle error {np.median(v[:, 5]):5.1f} kN;'
              f'  weight minus empty right {tare.sum():3d}, of these wrong {(tare & wrong).sum():3d};  empty-dipper check finds {(flag & wrong).sum()} of {wrong.sum()}, false alarms {(flag & ~wrong).sum()} of {(~wrong).sum()}, rank correlation {spearmanr(v[:, 3], v[:, 5])[0]:.2f};'
              f'  chance of ranking a wrong shovel above a right one: weight {auc(worst, wrong):.2f}, empty dipper {auc(v[:, 3], wrong):.2f}')
    k = 6*len(POINTS); empty = Z[:, 3]
    print('\n8. The 400 shovels with a digging-like load, point at the centre: peak [kN]; middle force error [kN]; the same in % of the load; middle part that grows with the load; rank correlation of the empty-dipper force with the whole error and with that part')
    for j, size in enumerate(SIZES):
        e, grow, load = Z[:, k + 3*j:k + 3*j + 3].T; print(f'  {size:4d}  {np.median(e):6.1f}  {100*np.median(e/load):5.1f} %  {np.median(grow):6.1f}   {spearmanr(empty, e)[0]:+.2f}  {spearmanr(empty, grow)[0]:+.2f}')
    sd, lift, mean = Z[:, -3:].T; F7 = Z[:, 5]
    print(f'\n9. The known weight read moment by moment on the check motion, point at the centre: middle standard deviation {np.median(sd):.0f} kg (5 to 95 %: {np.percentile(sd, 5):.0f} to {np.percentile(sd, 95):.0f}); rank correlation with the force error {spearmanr(sd, F7)[0]:+.2f};'
          f' every single lift within 2 % in {(lift <= .02*KNOWN).sum()} of 400')


if __name__ == '__main__':
    main()
