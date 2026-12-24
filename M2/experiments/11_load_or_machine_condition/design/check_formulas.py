# Checks of the design formulas. Prints PASS or FAIL. DESIGN CALCULATION.
import random_shovels as rs
from condition_model import *
r = np.random.default_rng(5); results = []


def check(text, value, limit):
    results.append(value <= limit); print(f"{'PASS' if value <= limit else 'FAIL'}  {text}: {value:.2e} (limit {limit:g})")


# 1 forces without time stepping against the solver, away from the moments in which a drive or the handle turns round
g.MOTIONS['check 2'] = (-17.0, 15.0, 3, 7.85, 0.65, 2); o = solve(g.L2, 'check 2', fs=10.0); z = motion((-17., 15., 3, 0., 7.85, .65, 2, 0.)); f = forces(z, g.L2)
k = np.argsort(o['t'] % 48.0); away = (np.abs(f['vh']) > .1) & (np.abs(f['vc']) > .05) & (np.abs(z['qd']) > .02) & (np.abs(z['dd']) > .03)
check('hoist force, quick calculation against the solver [share of its size]', float(np.sqrt(np.mean((o['Fh'][k] - f['Fh'])[away]**2))/f['Fh'].mean()), 0.01)
check('crowd force, the same [share of its largest value]', float(np.sqrt(np.mean((o['Fm'][k] - f['Fm'])[away]**2))/np.abs(f['Fm']).max()), 0.03)
# 2 the model with the true values leaves the true load, and nothing without a load
w1 = w2 = 0.0
for _ in range(20):
    P = rs.shovel(r); z = rs.check_motion(r); Fx, Fy = digging_load(z['q'], z['qd'], z['d'], z['dd'], 4e5, np.abs(z['qd']).max())
    e = as_load(forces(z, P, Fx, Fy, z['d'] + 1.5 + TIP[0], TIP[1]), P); w1 = max(w1, np.abs(e[0] - Fx).max(), np.abs(e[1] - Fy).max()); w2 = max(w2, *[np.abs(v).max() for v in left_over(forces(z, P), P)])
check('true model reads the true load, 20 shovels [N]', w1, 1e-3); check('true model leaves nothing without a load [N, N m]', w2, 1e-3)
# 3 each term is read back exactly from one check motion without noise
for i, name in enumerate(TERMS):
    w = 0.0
    for _ in range(10):
        P = rs.shovel(r); x = np.zeros(7); x[i] = r.uniform(1, 4); o = forces(rs.check_motion(r), changed(P, x))
        if i in (4, 5):
            n = 'Fh' if i == 4 else 'Fm'; o[n] = o[n]*(1 + x[i]*UNIT[i])
        w = max(w, np.abs(read_terms([o], P, 1) - x).max()/x[i])
    check(f'{name} read back, 10 shovels [share of its size]', w, 0.15 if i in (4, 5) else 1e-6)
# 4 another load copies every change exactly while digging
w = 0.0
for name in CHANGES:
    P = rs.shovel(r); o, _, _ = rs.digging(r, P); z = {k: o[k] for k in ('t', 'q', 'qd', 'qdd', 'd', 'dd', 'ddd')}; sp = z['d'] + 1.5 + TIP[0]
    Fx, Fy = as_load(o, P); worn = forces(z, changed(P, vector(name)), Fx, Fy, sp, TIP[1]); L = as_load(worn, P); twin = forces(z, P, L[0], L[1], sp, TIP[1])
    w = max(w, np.abs(worn['Fh'] - twin['Fh']).max(), np.abs(worn['Fm'] - twin['Fm']).max())
check('changed shovel and healthy shovel with another load, same drive forces, 5 changes [N]', w, 1e-3)
# 5 the digging load never pushes the tip along, and stays below its peak
z = rs.check_motion(r); Fx, Fy = digging_load(z['q'], z['qd'], z['d'], z['dd'], 4e5, np.abs(z['qd']).max()); sp = z['d'] + 1.5 + TIP[0]
vx = z['dd']*np.cos(z['q']) - z['qd']*(sp*np.sin(z['q']) + TIP[1]*np.cos(z['q'])); vy = z['dd']*np.sin(z['q']) + z['qd']*(sp*np.cos(z['q']) - TIP[1]*np.sin(z['q']))
check('power of the digging load on the dipper, largest value [W]', float((Fx*vx + Fy*vy).max()), 1e-6); check('largest load over its peak', float(np.hypot(Fx, Fy).max()/4e5), 1.0 + 1e-9)
# 6 the wheel point at the outer edge is the one of the audited model
E, F = standard_model(g.L2, 'outer edge'), {**g.L2, **g.rim_point(g.L2)}; check('wheel point at the outer edge against the audited code [m, rad]', max(abs(E['LBS'] - F['LBS']), abs(E['boom'] - F['boom'])), 1e-12)
# 7 false alarms and shares: the interval formula at a known value
check('95 % interval of 360 of 400 (Wilson: 0.8668 to 0.9258)', max(abs(rs.interval(360, 400)[0] - 0.8668), abs(rs.interval(360, 400)[1] - 0.9258)), 1e-3)
print(f'{sum(results)} of {len(results)} checks pass')
