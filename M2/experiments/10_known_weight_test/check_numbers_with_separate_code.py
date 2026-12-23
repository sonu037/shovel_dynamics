# Known-weight test: the numbers of the results, computed a second time with separate code.
# Nothing of the design model is used. The handle equations come from the Lagrangian and the rope from geometry with
# numerical derivatives, both written for the audit of the rope and rack shovel (recompute_from_signals.py, not edited).
# Part 1 reads the 16 Simscape runs. Part 2 takes only the drawn sizes and motions of the random shovels and works out
# their drive forces backwards, for a shovel that follows its commanded motion exactly on a rope that does not stretch.
# It simulates nothing, so small differences from the simulated shovels are expected in Part 2 and are printed.
# Part 3 separates the two causes of such differences: every 20th shovel is simulated again with the design model, and
# only its signals are handed to the separate calibration and force code. Here the numbers of the table must come back.
# Usage, from the repository root:  python check_numbers_with_separate_code.py [FOLDER WITH RUNS] [TABLE OF RANDOM SHOVELS]
import ast
import csv
import os
import sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from scipy.stats import binomtest, spearmanr
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, '..', '..', 'audit', 'rope_rack_shovel_audit_2026-12-23'), os.path.join(HERE, 'design')]
import recompute_from_signals as audit   # noqa: E402
G, KNOWN, FULL = 9.80665, 8420.0, 35000.0
WEIGHT = KNOWN*G/1e3                      # kN
TIP = (2.318, -0.550)
MACHINE = {'geometry_only': audit.par('A'), 'with_drives': audit.par('B')}
FORMS = ("Rasuli's own form", 'better sheave point', 'balanced equations')


def simple_model(E, form):
    """What the simple model knows of the geometry: no offsets, no rack, no drives, the sheave as one point."""
    S = {**E, **audit.STANDARD}
    return {**S, 'sx': E['sx'] + E['Rs']} if form == FORMS[1] else S


def handle(o, M, c, I, h):
    return np.array(audit.EOM(o['q'], o['w'], o['a'], o['d'], o['v'], o['b'], M, c, I, h, G))


def one_kilogram(o):
    """Moment and force that a point mass of 1 kg at the bail asks for (it sits on the line through the shaft here)."""
    return handle(o, 1.0, 1.5, 0.0, 0.0)


def calibrate(empty, loaded, E, form):
    A, y = [], []
    for o, m in ((empty, 0.0), (loaded, KNOWN)):
        X, base, w = audit.columns(o, E, form == FORMS[2]); A.append(X); y.append((-m*one_kilogram(o)*w - base).ravel())
    A, y = np.vstack(A), np.concatenate(y); sc = np.linalg.norm(A, axis=0); p, *_ = np.linalg.lstsq(A/sc, y, rcond=None)
    v = dict(zip(audit.NAMES, p/sc)); c = v['Mc_']/v['M']; r = y - (A/sc) @ p
    return {**E, **{n: v[n] for n in ('M', 'bv', 'bc', 'dv', 'dc', 'kh', 'kc')}, 'c': c, 'I': v['J'] - v['M']*c*c}, (r @ r)/(y @ y)


def weight(o, E):
    a, y = one_kilogram(o).ravel(), np.array(audit.left_over(o, E)).ravel()
    return -(a @ y)/(a @ a)


def force(o, E, ahead=0.0, up=0.0):
    x, y = audit.to_xy(*audit.left_over(o, E), ahead, up, o['q'], o['d'])
    return np.sqrt(np.mean((x - o['Fx'])**2 + (y - o['Fy'])**2))/1e3


def part_1(folder):
    audit.DATA = folder; print(f'PART 1. Simscape runs in {os.path.basename(folder)}')
    for s, E in MACHINE.items():
        O = {}
        for n in '12345678':
            o = audit.load_run(f'{s}_{n}'); O[n] = audit.window(o)
        for n, m in (('1', 0), ('2', KNOWN), ('3', 0), ('4', KNOWN), ('5', FULL), ('6', 0), ('7', 0), ('8', 0)):
            # everything known: the left-over must be the test force, plus the payload as a point mass at the true bail
            o = O[n]; Mo, Fu = np.array(audit.left_over(o, E)) + m*handle(o, 1.0, 1.5, 0.0, E['hb'])
            x, y = audit.to_xy(Mo, Fu, *(TIP if n == '8' else (0.0, E['hb'])), o['q'], o['d'])
            miss = np.sqrt(np.mean((x - o['Fx'])**2 + (y - o['Fy'])**2))/1e3
            print(f'  {s} {n}: a model that knows every true value is wrong by {miss:.4f} kN' + ('' if miss < 0.05 else '   TOO LARGE'))
        for form in FORMS:
            C, rho2 = calibrate(O['1'], O['2'], simple_model(E, form), form)
            print(f'  {s}, {form}\n     weight, runs 3, 4, 5: ' + ', '.join(f'{weight(O[n], C):.1f}' for n in '345') + ' kg;  force error, run 6, run 7, run 8 told the bail, run 8 told the tip: '
                  + ', '.join(f'{x:.2f}' for x in (force(O['6'], C), force(O['7'], C), force(O['8'], C), force(O['8'], C, *TIP))) + f" kN\n     force left over with the empty dipper, run 3: {force(O['3'], C):.2f} kN"
                  + ('' if form == FORMS[2] else f';  exact rule: known weight low by {KNOWN - weight(O["2"], C):.3f} kg in run 2, rule says {KNOWN*rho2:.3f} kg'))


# ------------------------------------------------------------------ random shovels, worked out backwards
def backwards(E, motion, payload, pushed):
    """Drive forces of a shovel that follows the commanded motion exactly. payload: (kg, ahead, height) or None."""
    qm, qa, kq, dm, da, kd = motion; w0 = 2*np.pi/48; t = 24 + np.arange(2400)/50
    def move(t):
        q, d = np.radians(qm + qa*np.sin(kq*w0*t)), dm + da*np.sin(kd*w0*t)
        w, v = np.radians(qa)*kq*w0*np.cos(kq*w0*t), da*kd*w0*np.cos(kd*w0*t)
        return dict(q=q, d=d, w=w, v=v, a=-(kq*w0)**2*(q - np.radians(qm)), b=-(kd*w0)**2*(d - dm))
    def speed(t):
        m = move(t); aq, ad = audit.rope_arms(m['q'], m['d'], E); return aq*m['w'] + ad*m['v']
    o = move(t); aq, ad = audit.rope_arms(o['q'], o['d'], E); q = o['q']
    o['vh'], o['ah'] = speed(t), (speed(t + 1e-3) - speed(t - 1e-3))/2e-3
    o['vc'], o['ac'] = o['v'] - E['Rp']*o['w'], o['b'] - E['Rp']*o['a']
    o['Fx'], o['Fy'] = (1e5*np.cos(7*w0*t), 1e5*np.sin(5*w0*t)) if pushed else (0*t, 0*t)
    need = handle(o, E['M'], E['c'], E['I'], E['h'])
    if payload:
        need = need + payload[0]*handle(o, 1.0, 1.5 + payload[1], 0.0, payload[2])
    need[0] += E['bv']*o['w'] + E['bc']*np.tanh(o['w']/1e-3); need[1] += E['dv']*o['v'] + E['dc']*np.tanh(o['v']/1e-3)
    Fu, Fn = o['Fx']*np.cos(q) + o['Fy']*np.sin(q), -o['Fx']*np.sin(q) + o['Fy']*np.cos(q)
    need[0] -= (o['d'] + 1.5)*Fn - E['hb']*Fu; need[1] -= Fu
    T = (need[0] + E['Rp']*need[1])/(aq + E['Rp']*ad); R = need[1] - ad*T       # aq T - Rp R and ad T + R carry it all
    X = T + E['Mh']*o['ah']; o['Fh'] = X/(1 - E['lh']*np.sign(X)*np.tanh(o['vh']/1e-3))
    X = R + E['Mc']*o['ac']; o['Fc'] = X/(1 - E['lc']*np.sign(X)*np.tanh(o['vc']/1e-3))
    return o


def shovel(r):
    n = {k: float(r[k]) for k in ('Rs', 'Rp', 'hb', 'hM', 'Md', 'c', 'Izz', 'Mh', 'Mc', 'muh', 'muc', 'ahead', 'below')}
    E = {**audit.TRUE, 'Rs': n['Rs'], 'Rp': n['Rp'], 'hb': n['hb'], 'h': n['hM'], 'M': n['Md'], 'c': n['c'], 'I': n['Izz'], 'Mh': n['Mh'], 'Mc': n['Mc'], 'lh': n['muh'], 'lc': n['muc']}
    a, b, c = ast.literal_eval(r['motions']); load = (KNOWN, n['ahead'], n['hb'] - n['below'])
    O = {'1': backwards(E, a, None, 0), '2': backwards(E, a, load, 0), '3': backwards(E, b, None, 0), '4': backwards(E, b, load, 0), '7': backwards(E, c, None, 1)}
    out = []
    for form in FORMS:
        C, _ = calibrate(O['1'], O['2'], simple_model(E, form), form)
        out.append((weight(O['3'], C), weight(O['4'], C), force(O['3'], C), force(O['7'], C)))
    return out


def shares(kg3, kg4, F3, F7, name):
    right = (abs(kg4 - KNOWN) <= 0.02*KNOWN) & (abs(kg3) <= 0.02*KNOWN); wrong = F7 > 0.1*WEIGHT; flag = F3 > 0.1*WEIGHT
    n, m = int(right.sum()), int((right & wrong).sum()); ci = binomtest(m, n).proportion_ci(0.95, 'exact') if n else (0, 1)
    print(f'     {name:22s} weight right {n} of {len(kg3)}, of these force wrong {m} ({100*ci[0]:.1f} to {100*ci[1]:.1f} %), middle force error {np.median(F7[right]) if n else np.nan:.1f} kN;  '
          f'rank correlation: weight {spearmanr(abs(kg4 - KNOWN), F7)[0]:+.2f}, empty-dipper force {spearmanr(F3, F7)[0]:+.2f};  force check finds {int((flag & wrong).sum())} of {int(wrong.sum())}')


def part_2(table):
    R = [r for r in csv.DictReader(open(table)) if r['usable'] == '1']
    with ProcessPoolExecutor(4) as pool:
        mine = np.array(list(pool.map(shovel, R, chunksize=8)))                  # shovel, form, (kg run 3, kg run 4, kN run 3, kN run 7)
    print(f'PART 2. Random shovels in {os.path.basename(table)}: simulated, and worked out backwards with separate code')
    for drives, name in (('0', 'geometry only'), ('1', 'with drives')):
        k = np.array([r['drives'] == drives for r in R])
        if not k.any():
            continue
        for j, (form, tag) in enumerate(zip(FORMS, ('rasuli', 'point', 'balanced'))):
            theirs = np.array([[float(r[f'{tag}_{x}']) for x in ('kg_3', 'kg_4', 'force_3', 'force_7')] for r in R])[k]; own = mine[k, j]; gap = abs(own - theirs)
            print(f'  {name}, {form}: difference, middle and largest: weight {np.median(gap[:, :2]):.2f} and {gap[:, :2].max():.2f} kg, force {np.median(gap[:, 2:]):.3f} and {gap[:, 2:].max():.3f} kN')
            shares(*theirs.T, 'simulated'); shares(*own.T, 'worked out backwards')


def signals_again(r):
    """The design model's own simulation of one shovel, as in random_shovels.py, read with the separate code."""
    import known_weight_model as k                                               # used for nothing but the signals
    P = {**k.g.P0, **{n: float(r[n]) for n in ('Rs', 'Rp', 'hb', 'hM', 'Md', 'c', 'Izz', 'Mh', 'Mc', 'muh', 'muc', 'EA')}}
    k.g.MOTIONS.update(zip(('calibration', 'check', 'work'), ast.literal_eval(r['motions'])))
    L = k.with_payload(P, KNOWN, float(r['ahead']), P['hb'] - float(r['below'])); O = {}
    for n, Q, motion, load in (('1', P, 'calibration', 'none'), ('2', L, 'calibration', 'none'), ('3', P, 'check', 'none'), ('4', L, 'check', 'none'), ('7', P, 'work', 'XY')):
        z = k.simulate_quickly(Q, motion, load)
        O[n] = dict(q=z['q'], w=z['qd'], a=z['qdd'], d=z['d'], v=z['dd'], b=z['ddd'], vh=z['vh'], ah=z['ah'], vc=z['dd'] - P['Rp']*z['qd'], ac=z['ddd'] - P['Rp']*z['qdd'],
                    Fh=z['Fh'], Fc=z['Fm'], Fx=z['Fx'], Fy=z['Fy'])
    E = {**audit.TRUE, 'Rs': P['Rs']}; out = []
    for form in FORMS:
        C, _ = calibrate(O['1'], O['2'], simple_model(E, form), form)
        out.append((weight(O['3'], C), weight(O['4'], C), force(O['3'], C), force(O['7'], C)))
    return out


def part_3(table):
    R = [r for r in csv.DictReader(open(table)) if r['usable'] == '1' and int(r['shovel']) % 20 == 0]
    with ProcessPoolExecutor(4) as pool:
        mine = np.array(list(pool.map(signals_again, R)))
    theirs = np.array([[[float(r[f'{tag}_{x}']) for x in ('kg_3', 'kg_4', 'force_3', 'force_7')] for tag in ('rasuli', 'point', 'balanced')] for r in R]); gap = abs(mine - theirs)
    print(f'PART 3. {len(R)} shovels, same signals, separate calibration and force code: largest difference {gap[..., :2].max():.1e} kg and {gap[..., 2:].max():.1e} kN')


if __name__ == '__main__':
    runs = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, 'results'); table = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, 'results', 'random_shovels.csv')
    if os.path.isdir(runs) and any(f.endswith('.mat') for f in os.listdir(runs)):
        part_1(runs)
    if os.path.exists(table):
        part_2(table); part_3(table)
