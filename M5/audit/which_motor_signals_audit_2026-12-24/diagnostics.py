# Audit of the motor signals test: what the answers depend on. DIAGNOSTIC, made after the run and not planned: no number from here may be quoted.
# New random shovels with another start number; the locked random shovels are not drawn again and no locked file is changed.
# Drives, shovels and readings are those of the locked design code; every variant changes one thing, on the same shovels. Motor part only, as in the rule.
# Usage, from the repository root (OMP_NUM_THREADS=1):  python M5/audit/which_motor_signals_audit_2026-12-24/diagnostics.py [shovels]
import os, sys, time
from multiprocessing import Pool
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'experiments', '01_which_motor_signals', 'design'))
import motor_and_drive as md                                           # noqa: E402
import random_shovels_with_motors as rm                                # noqa: E402
rs, HZ, DRIVES, START, DT = rm.rs, md.RATED_HZ, rm.DRIVES, 20261224, .1
WAYS = {'torque value': 2, 'torque value, corrected afterwards': 3, 'currents and voltages': 4, 'drive corrects for heat': 5}
SAME_FIELD = md.field


def strong_field(speed):
    """Field that falls faster above the rated speed, as the October recording shows it: 0.45 at 1.28 times the rated frequency (the test: 0.78)."""
    return np.minimum(1.0, np.maximum(np.abs(speed), 1e-9)**-3.2)


def draw(seed, n):
    r = np.random.default_rng(seed); out = []
    for _ in range(n):
        P = rs.shovel(r); o, peak, on = rs.digging(r, P); m = len(o['t'])
        out.append(dict(P=P, digging=o, peak=peak, on=on, M={k: rm.random_motor(r, k) for k in DRIVES}, u={k: r.uniform(-1, 1) for k in DRIVES}, e={k: r.normal(size=6) for k in DRIVES},
                        noise={k: r.normal(0, .005, (4, m)) for k in DRIVES}, phase={k: r.choice([-1, 1]) for k in DRIVES}, true=rm.digging_load(o['q'], o['qd'], o['d'], o['dd'], peak, np.abs(o['qd']).max())))
    return out


def signals(S, heat=.2):
    """Motor signals of all shovels for a rotor and stator resistance of 1 - heat to 1 + heat of the value the drive uses."""
    for s in S:
        s['hot'] = {k: 1 + heat*s['u'][k] for k in DRIVES}; s['K'] = {k: md.knowledge(s['M'][k], s['e'][k]) for k in DRIVES}
        for w in ('digging signals', 'digging corrected'): s.pop(w, None)
    rm.all_drives(S, 'digging'); rm.all_drives(S, 'digging', corrected=True)


def judged(s, F):
    return rm.error(s['digging'], F, s['P'], s['true'], s['on'], s['peak'])


def standard(S, change=lambda K: K):
    """The four ways that need no single cable, read exactly as in the test. change: other errors of the known values."""
    out = []
    for s in S:
        F = {k: md.read(s['digging signals'][k], s['digging corrected'][k]['inside'], np.zeros(len(s['on'])), change(dict(s['K'][k])), s['hot'][k], s['noise'][k], DT) for k in DRIVES}
        out.append([judged(s, {k: F[k][md.WAYS[i]] for k in DRIVES}) for i in WAYS.values()])
    return np.array(out)


def power_way(S, gap=1.0, angle=0.0, clamp=1.0, volt=1.0):
    """Way "currents and voltages" with a gap below another frequency, an error of the angle between current and voltage [degrees], larger sensor errors."""
    out = []; md.GAP_HZ = gap
    for s in S:
        F = {}
        for k in DRIVES:
            X, K, e = s['digging signals'][k], s['K'][k], s['e'][k]; c, v = 1 + .01*clamp*e[2], 1 + .005*volt*e[3]
            P = (X['v']*np.conj(X['i'])*np.exp(1j*np.radians(angle*s['phase'][k]))).real*c*v; F[k] = (md.torque_from_power(P, np.abs(X['i'])*c, X['f'], K) + s['noise'][k][2])*K['FN']
        out.append(judged(s, F))
    md.GAP_HZ = 1.0; return np.array(out)


def sizes_only(S, knows_stator_heat=False):
    """Only the sizes of current and voltage and the frequency are recorded, no power and no angle between them. The settings file gives Ls, leakage and
    stator resistance exactly. The rotor field is found from the size of the voltage as if the motor ran steadily. Push or pull is given for free."""
    out = []; x = np.linspace(0, 12, 2401)[:, None]
    for s in S:
        F = {}
        for k in DRIVES:
            X, K, M, e = s['digging signals'][k], s['K'][k], s['M'][k], s['e'][k]; A, V, f = np.abs(X['i'])*K['clamp'], np.abs(X['v'])*K['volt'], np.abs(X['f']); R = M['rs']*(s['hot'][k] if knows_stator_heat else 1); T = np.zeros(len(f))
            sign = np.sign(X['true'])*np.sign(X['f']); Z = np.abs(R + 1j*f*(M['leak'] + (M['Ls'] - M['leak'])/(1 + 1j*x*sign))); best = np.abs(Z*A - V).argmin(0); y = x[best, 0]
            T = (M['Ls'] - M['leak'])*A*A*y/(1 + y*y)/M['TN']*np.sign(X['true']); ok = f*HZ > 1; j = np.arange(len(f)); F[k] = (np.interp(j, j[ok], T[ok]) + s['noise'][k][2])*K['FN']
        out.append(judged(s, F))
    return np.array(out)


def corrected_with_currents(S):
    """Way "torque value, corrected afterwards", but the drive also records the two parts of its current (along and across its field), so the field
    current above the rated speed has not to be guessed. Same errors: drive value 1 %, temperature 3 %, noise."""
    out = []
    for s in S:
        F = {}
        for k in DRIVES:
            X, K, M, h = s['digging signals'][k], s['K'][k], s['M'][k], s['hot'][k]*s['K'][k]['temp']; a = md.WB*M['Rr']/M['Ls']; i = X['i']; f = X['inside']*M['im']*M['iq']/np.where(np.abs(i.imag) < 1e-6, 1e-6, i.imag)
            slip = np.where(np.abs(i.imag) < 1e-3, 0, i.imag/f); c, b = a*(h + 1j*slip), a*h*i; c, b = (c + np.roll(c, -1))/2, (b + np.roll(b, -1))/2; e = np.exp(-c*DT); r = M['im'] + 0j; track = []
            for _ in range(2):
                for j in range(len(i)):
                    track.append(r); r = b[j]/c[j]*(1 - e[j]) + r*e[j]
            T = (np.conj(np.array(track[len(i):]))*i).imag/M['im']/M['iq']; F[k] = (T*K['drive'] + s['noise'][k][1])*K['FN']
        out.append(judged(s, F))
    return np.array(out)


def smoothed(S, tau):
    """Right torque value, but smoothed by the drive with a time constant tau [s], as display values are."""
    out = []; e = np.exp(-DT/tau)
    for s in S:
        F = {}
        for k, (f, _) in DRIVES.items():
            u = np.tile(s['digging'][f], 2); y = np.empty(len(u)); y[0] = u[0]
            for j in range(1, len(u)): y[j] = e*y[j - 1] + (1 - e)*(u[j] + u[j - 1])/2
            F[k] = y[len(u)//2:]
        out.append(judged(s, F))
    return np.array(out)


def job(a):
    k, n = a; S = draw([START, k], n); out = {}; signals(S); out['as in the test'] = standard(S)
    slow = np.array([[np.mean(np.abs(s['digging signals'][k]['f'][s['on']])*HZ < g) for k in DRIVES for g in (1, 2, 3)] for s in S])
    longest = np.array([[max([0] + [len(p) for p in ''.join('x' if v else ' ' for v in np.abs(s['digging signals'][k]['f'])*HZ < 1).split()])*DT for k in DRIVES] for s in S])
    out['corrected afterwards, with recorded current parts'] = corrected_with_currents(S)
    for q in (.1, .3): out[f'right torque value, smoothed with {q:g} s'] = smoothed(S, q)
    for g in (2, 3, 5): out[f'power way, nothing usable below {g} Hz'] = power_way(S, gap=g)
    for q in (.5, 1, 2): out[f'power way, angle wrong by {q:g} degrees'] = power_way(S, angle=q)
    out['power way, current sensor 2 % instead of 1 %'] = power_way(S, clamp=2); out['power way, voltage 1 % instead of 0.5 %'] = power_way(S, volt=2); out['power way, both'] = power_way(S, clamp=2, volt=2)
    out['only sizes of current and voltage'] = sizes_only(S); out['only sizes, heat of the stator known'] = sizes_only(S, True)
    out['drive value 2 % wrong instead of 1 %'] = standard(S, lambda K: dict(K, drive=1 + 2*(K['drive'] - 1)))
    out['temperature 6 % wrong instead of 3 %'] = standard(S, lambda K: dict(K, temp=1 + 2*(K['temp'] - 1)))
    for h in (.05, .075, .1, .125, .15, .3): signals(S, h); out[f'heat: resistance within {100*h:g} %'] = standard(S)
    md.field = strong_field; signals(S); out['field falls faster, known'] = standard(S); md.field = SAME_FIELD; out['field falls faster, not known'] = standard(S)
    fast = np.array([max(np.abs(s['digging signals'][k]['speed']).max() for k in DRIVES) for s in S]); return out, slow, longest, fast


def line(e):
    k, n = int((e <= 10).sum()), len(e); lo, hi = rs.interval(k, n); return f'{100*k/n:5.1f} % ({100*lo:.1f} to {100*hi:.1f}), middle {np.median(e):4.1f}, nine of ten below {np.quantile(e, .9):4.1f}'


if __name__ == '__main__':
    N = int(sys.argv[1]) if len(sys.argv) > 1 else 2000; t0 = time.time(); per = 50
    with Pool(4) as p:
        R = p.map(job, [(k, per) for k in range(N//per)], chunksize=1)
    out = {q: np.concatenate([x[0][q] for x in R]) for q in R[0][0]}; slow, longest, fast = (np.concatenate([x[i] for x in R]) for i in (1, 2, 3))
    print(f'DIAGNOSTIC. {N} new random shovels, start {START}. Share of the shovels with a motor part of the load error of at most 10 % of the largest digging force\n(the rule of the test asks for 372 of 400, which is 93.0 %)')
    for q, e in out.items():
        if e.ndim == 1: print(f'  {q:54s} {line(e)}')
        else:
            print(f'  {q}'); [print(f'      {w:42s} {line(e[:, i])}') for i, w in enumerate(WAYS)]
    print('Share of the digging time in which the motor turns slower than 1, 2, 3 Hz, mean of the shovels: hoist ' + ', '.join(f'{100*v:.0f} %' for v in slow[:, :3].mean(0)) + '; crowd ' + ', '.join(f'{100*v:.0f} %' for v in slow[:, 3:].mean(0)))
    print(f'Longest time without a break below 1 Hz: hoist {np.median(longest[:, 0]):.1f} s (nine of ten below {np.quantile(longest[:, 0], .9):.1f}), crowd {np.median(longest[:, 1]):.1f} s (nine of ten below {np.quantile(longest[:, 1], .9):.1f})')
    k = fast > 1.05; e, f = out['as in the test'], out['field falls faster, not known']; print(f'Shovels in which a drive passes 1.05 times its rated speed: {100*k.mean():.0f} %')
    for i, w in enumerate(WAYS): print(f'      {w:42s} pass, field as in the test {100*np.mean(e[k, i] <= 10):.0f} % (all slower shovels {100*np.mean(e[~k, i] <= 10):.1f} %); field falls faster, not known {100*np.mean(f[k, i] <= 10):.0f} %')
    print(f'{time.time() - t0:.0f} s')
