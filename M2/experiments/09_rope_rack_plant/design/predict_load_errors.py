# G1 design: predicted numbers for the runs of ../rev1/SPEC.md (22 Dec 2026)
# Usage, from the repository root:
#   python -I M2/experiments/09_rope_rack_plant/design/predict_load_errors.py > .../design/predict_load_errors_output.txt
# Writes nothing. DESIGN CALCULATION: the same physics as the planned Simscape plant, written by hand and
# integrated in Python. The Simscape run (own geometry engine: belt-cable, rack and pinion) is the experiment.
import os
import sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import rope_rack_shovel_model as g   # noqa: E402

CASES = {'1': ('C', 'none', 'bail'), '2': ('C', 'known', 'bail'), '3': ('D', 'none', 'bail'),
         '4': ('D', 'XY', 'bail'), '5': ('D', 'XY', 'tip'), '6': ('D', 'XY', 'moving')}
RUNS = {f'A{k}': (*v, g.L1) for k, v in CASES.items()}                      # layer 1: rope, rack, offsets
RUNS.update({f'B{k}': (*v, g.L2) for k, v in CASES.items()})                # layer 2: drives added
RUNS['Z'] = ('D', 'XY', 'bail', {**g.L1, 'hb': 0.0, 'hM': 0.0})             # bridge to M1
W_KNOWN = 8420.0*g.G


def run(k, rtol=1e-9):
    m, ln, where, P = RUNS[k]
    return g.simulate(P, m, ln, where, rtol=rtol, atol=rtol)


def fmt(e, u=1.0):
    b, r, mx = g.stats(e)
    return f"{b/u:+9.3f} /{r/u:9.3f} /{mx/u:9.3f}"


def rows(o, E, W, extended):
    """Linear rows of the two force balances for one run with a known vertical weight W at the bail.
    Unknowns: Md, Md c, Izz + Md (c^2 + hM^2), fv3, fc3, fv4, fc4, hoist scale, crowd scale
    and, extended: Md hM, drum mass Mh, crowd mass Mc, hoist loss, crowd loss (loss times scale).
    Geometry (LBS, boom, Rs, Rp, hb) is taken from E, as from drawings. Torque rows are divided by s."""
    P = o['P']; eps = P['eps']
    q, qd, qdd, d, dd, ddd = (o[k] for k in ('q', 'qd', 'qdd', 'd', 'dd', 'ddd'))
    s = d + P['datum']; z = np.zeros_like(q)
    vc, ac = dd - P['Rp']*qd, ddd - P['Rp']*qdd            # crowd encoder
    _, _, _, _, Jq, Jd = g.rope(q, d, E)
    lh = np.abs(o['Fh'])*np.tanh(o['vh']/eps); lc = np.abs(o['Fm'])*np.tanh(vc/eps)
    A1 = [d*d*qdd + 2*d*dd*qd + g.G*d*np.cos(q), 2*d*qdd + 2*dd*qd + g.G*np.cos(q), qdd,
          qd, np.tanh(qd/eps), z, z, -o['Fh']*Jq, E['Rp']*o['Fm']]
    A2 = [ddd - d*qd*qd + g.G*np.sin(q), -qd*qd, z, z, z, dd, np.tanh(dd/eps), -o['Fh']*Jd, -o['Fm']]
    if extended:
        A1 += [-ddd - g.G*np.sin(q), o['ah']*Jq, -E['Rp']*ac, lh*Jq, -E['Rp']*lc]
        A2 += [-qdd, o['ah']*Jd, ac, lh*Jd, lc]
    Qq, Qd = g.load_to_joint(0.0, -W, s, E['hb'], q)
    return np.vstack([np.column_stack(A1)/s[:, None], np.column_stack(A2)]), np.concatenate([Qq/s, Qd])


def calibrate(empty, loaded, E, extended):
    """Least squares on an empty and a known-load run (Rasuli's method). Returns fitted estimator + facts."""
    A, b = map(np.concatenate, zip(rows(empty, E, 0.0, extended), rows(loaded, E, W_KNOWN, extended)))
    sc = np.linalg.norm(A, axis=0)
    th, *_ = np.linalg.lstsq(A/sc, b, rcond=None); th = th/sc
    F = dict(E, Md=th[0], c=th[1]/th[0], fv3=th[3], fc3=th[4], fv4=th[5], fc4=th[6])
    h = 0.0
    if extended:
        h = th[9]/th[0]
        F.update(hM=h, Mh=th[10]/th[7], Mc=th[11]/th[8], muh=th[12]/th[7], muc=th[13]/th[8])
    F['Izz'] = th[2] - th[0]*(F['c']**2 + h*h)
    return dict(E=F, kh=th[7], kc=th[8], cond=np.linalg.cond(A/sc), res=np.sqrt(np.mean((A @ th - b)**2)))


def scaled(o, c):
    """Measured drive forces as the calibrated estimator reads them."""
    return {**o, 'Fh': c['kh']*o['Fh'], 'Fm': c['kc']*o['Fm']}


def unscale(c):
    """residuals() subtracts Mh, Mc from the scaled forces, so they go back to true mass units."""
    return {**c['E'], 'Mh': c['E']['Mh']*c['kh'], 'Mc': c['E']['Mc']*c['kc']}


def show(c):
    E = c['E']
    print(f"    Md {E['Md']:.1f} kg, c {E['c']:+.4f} m, Izz {E['Izz']:.0f} kg m2, fv3 {E['fv3']:.0f}, fc3 {E['fc3']:.0f}, fv4 {E['fv4']:.0f}, fc4 {E['fc4']:.0f}, "
          f"scales {c['kh']:.5f} hoist, {c['kc']:.5f} crowd")
    print(f"    hM {E['hM']:.4f} m, Mh {E['Mh']*c['kh']:.0f} kg, Mc {E['Mc']*c['kc']:.0f} kg, losses {E['muh']:.4f}, {E['muc']:.4f} | scaled condition number {c['cond']:.1f}, fit residual {c['res']/1e3:.3f} kN")


def hoisting(o):
    """Only the samples in which the rope is being wound in faster than 0.05 m/s."""
    k = o['vh'] > 0.05
    return {a: (v[k] if isinstance(v, np.ndarray) and v.shape == k.shape else v) for a, v in o.items()}


def sweep(job):
    n, layer, run_id, f, ch = job
    Q = {**layer, **ch}
    o = g.simulate(Q, 'D', 'XY', 'tip')
    e = g.estimate(o, {**Q, **g.TERMS[n]}, 'tip')
    return n, f, (g.stats(e[0])[1], g.stats(e[1])[1])


def line(e):
    return ' | '.join(fmt(x) for x in e)


if __name__ == '__main__':
    pool = ProcessPoolExecutor(4)
    O = dict(zip(RUNS, pool.map(run, RUNS)))
    print("Values: bias / RMS / largest, kN (moment about O3 in kN m), over one 48 s period, 14,400 samples at 300 Hz")
    print("\nA. What the plant does")
    for k, o in O.items():
        P = o['P']; vc = o['dd'] - P['Rp']*o['qd']
        zc = np.sum(np.diff(np.sign(o['Fr'] - P['Mc']*(o['ddd'] - P['Rp']*o['qdd']))) != 0)
        print(f"  {k:2s} {RUNS[k][0]} {RUNS[k][1]:5s} {RUNS[k][2]:6s} q3 {np.degrees(o['q'].min()):+7.3f} to {np.degrees(o['q'].max()):+6.3f} deg, "
              f"s {o['d'].min()+1.5:.4f} to {o['d'].max()+1.5:.4f} m, rope {o['T'].min()/1e3:6.1f} to {o['T'].max()/1e3:6.1f} kN, "
              f"crowd at the rack {(o['Fr']-P['Mc']*(o['ddd']-P['Rp']*o['qdd'])).min()/1e3:+7.1f} to {(o['Fr']-P['Mc']*(o['ddd']-P['Rp']*o['qdd'])).max()/1e3:+7.1f} kN ({zc} sign changes), "
              f"rope speed to {np.abs(o['vh']).max():.3f}, crowd speed to {np.abs(vc).max():.3f} m/s")
    print("\nB. Full-structure estimator with true values, told the true contact point: largest error")
    for k, o in O.items():
        e = g.estimate(o, o['P'], RUNS[k][2])
        print(f"  {k:2s} F_x {np.abs(e[0]).max():.1e} N, F_y {np.abs(e[1]).max():.1e} N, F_along {np.abs(e[2]).max():.1e} N, M_O {np.abs(e[3]).max():.1e} N m")
    print("\nC. Where the load acts (full structure, true values, layer 1). F_x error | F_y error | F_along error | M_O error")
    for k, pt, dp, txt in (
            ('A5', 'tip', (0, 0), 'at the tip, told the tip'), ('A5', 'bail', (0, 0), 'at the tip, told the bail'),
            ('A5', 'tip', (0.3, 0), 'at the tip, told 0.3 m too far out'), ('A5', 'tip', (0, 0.3), 'at the tip, told 0.3 m too high'),
            ('A6', 'moving', (0, 0), 'moving, told where it is'), ('A6', 'tip', (0, 0), 'moving, told the tip'),
            ('A6', 'bail', (0, 0), 'moving, told the bail'),
            ('A4', 'bail', (0, 0), 'at the bail, told the bail'), ('A4', 'tip', (0, 0), 'at the bail, told the tip')):
        print(f"  {k} {txt:36s} {line(g.estimate(O[k], g.L1, pt, dpoint=dp))}")
    print("\nD. One structural term left out (true values, true contact point). F_x | F_y | F_along | M_O")
    geo = ('sheave radius', 'rack moment', 'normal offsets'); drv = ('hoist drive inertia', 'crowd drive inertia', 'drive losses')
    for k, names in (('A4', geo), ('A5', geo), ('B4', drv), ('B5', drv)):
        for n in names:
            print(f"  {k} without {n:20s} {line(g.estimate(O[k], {**O[k]['P'], **g.TERMS[n]}, RUNS[k][2]))}")
    print("\nE. Motor encoders only: q3, d4 and their rates from the drum and the pinion through a rigid rope (full structure otherwise)")
    for k in ('A3', 'A5', 'B3', 'B5'):
        o = O[k]; z = g.drive_state(o); e = g.estimate(o, o['P'], RUNS[k][2], sensors='drive')
        w = 1e3*(z['qd'] - o['qd'])
        print(f"  {k} F_x {fmt(e[0])} | F_y {fmt(e[1])} | q3 {np.degrees(np.abs(z['q']-o['q']).max()):.4f} deg, d4 {1e3*np.abs(z['d']-o['d']).max():.2f} mm, "
              f"q3 rate RMS {np.sqrt((w*w).mean()):.3f} largest {np.abs(w).max():.3f} mrad/s | rope stiffness {o['setup']['K']/1e6:.2f} MN/m")
    print("\nF. Calibration on run 1 (empty) and run 2 (8,420 kg at the bail), then use on the held-out runs 3 to 6")
    print("  true: Md 54300 kg, c -1.3200 m, Izz 287900, fv3 3800, fc3 340, fv4 1473, fc4 480, scales 1, 1, hM 0.304")
    for L, P in (('A', g.L1), ('B', g.L2)):
        STD = {**P, **g.STANDARD}; RIM = {**STD, **g.rim_point(P)}
        for txt, E, ext, sel in (('standard, sheave centre', STD, False, None), ('standard, sheave rim', RIM, False, None),
                                 ('standard, rim, hoisting only', RIM, False, hoisting), ('rope and rack', P, True, None)):
            f = sel or (lambda o: o)
            c = calibrate(f(O[L + '1']), f(O[L + '2']), E, ext)
            print(f"  layer {L}, {txt}:"); show(c)
            for n in '123456':
                k = L + n; o = f(O[k])
                for pt in dict.fromkeys(('bail', RUNS[k][2]) if not ext else (RUNS[k][2],)):
                    e = g.estimate(scaled(o, c), unscale(c), pt)
                    print(f"    {k} told {pt:7s}{line(e[:2])}")
    print("\nG. Parameter errors of MS02P08B (Md +5 %, Izz +10 %, c +0.05 m) in the full structure. F_x | F_y")
    for k in ('A4', 'A5'):
        P = O[k]['P']
        print(f"  {k} {line(g.estimate(O[k], {**P, 'Md': 1.05*P['Md'], 'Izz': 1.1*P['Izz'], 'c': P['c'] + 0.05}, RUNS[k][2])[:2])}")
    print("\nH. Placeholder sizes: RMS error in F_x, F_y (kN) of leaving the term out, with the plant value at 0.5, 1 and 1.5 times")
    todo = [(n, P, k, f, {a: f*P[a] for a in g.TERMS[n]}) for names, P, k in ((geo, g.L1, 'A5'), (drv, g.L2, 'B5'))
            for n in names for f in (0.5, 1.0, 1.5)]
    res = list(pool.map(sweep, todo))
    for n in geo + drv:
        print(f"  {n:20s} " + '   '.join(f"x{f}: {v[0]:7.3f}, {v[1]:7.3f}" for m, f, v in res if m == n))
    print("\nI. Numerical size")
    fine, later = pool.submit(run, 'B5', 1e-11), pool.submit(g.simulate, g.L2, 'D', 'XY', 'tip', 120.0, 72.0)
    for txt, o in (('tolerance 1e-11 instead of 1e-9', fine.result()), ('next period instead of this one', later.result())):
        print(f"  {txt}: " + ', '.join(f"{a} {np.abs(o[a]-O['B5'][a]).max():.1e} {u}" for a, u in (('q', 'rad'), ('d', 'm'), ('T', 'N'), ('Fr', 'N'))))
