# Checks of the new pieces before the lock: a tilted house, the drive forces and the digging force against separately written equations, and a fit
# that must find the true sizes when the data are perfect.     python code_check.py
import numpy as np
import separate_check as sc
rc = sc.rc; cm = rc.cm; worst = np.zeros(3); r = np.random.default_rng(7)
for i in range(20):
    P = rc.rs.shovel(r); D = dict(P, tilt=np.radians(3)*r.normal()); z = cm.forces(rc.rs.check_motion(r), cm.add_mass(D, 20e3, D['datum'] + .3, D['hb'] - .2)); h, c = sc.drive_forces(z, D, 20e3, (.3, -.2)); worst[0] = max(worst[0], np.abs(h - z['Fh']).max(), np.abs(c - z['Fm']).max())
    o, peak, on = rc.rs.digging(r, D); f = sc.digging_force(o, o['Fh'], o['Fm'], D); t = cm.digging_load(o['q'], o['qd'], o['d'], o['dd'], peak, np.abs(o['qd']).max()); worst[1] = max(worst[1], np.abs(f - np.array(t)).max())
    flat = dict(P); worst[2] = max(worst[2], np.abs(np.array(cm.g.handle_forces(*(z[k] for k in ('q', 'qd', 'qdd', 'd', 'dd', 'ddd')), dict(P, tilt=0.))) - np.array(cm.g.handle_forces(*(z[k] for k in ('q', 'qd', 'qdd', 'd', 'dd', 'ddd')), flat))).max())
ok = [worst[0] < 5, worst[1] < 5, worst[2] == 0]
print(f"{'PASS' if ok[0] else 'FAIL'}  drive forces, 20 tilted shovels with 20 t in the dipper: largest difference {worst[0]:.3f} N\n{'PASS' if ok[1] else 'FAIL'}  digging force, 20 tilted shovels: largest difference {worst[1]:.3f} N\n{'PASS' if ok[2] else 'FAIL'}  tilt 0 gives the audited equations: difference {worst[2]:g}")
# perfect readings, no daily change: the calibrated model must read the digging force almost exactly, from rough data
from calibration import calibrate, join, known_sizes, load_error          # noqa: E402
big = []
for i in range(5):
    s = rc.draw(99, i, 'normal'); P = s['P']; E = known_sizes(P, s['e'], 'rough'); runs = {}
    for m, n in ((0., 3), (30000., 3)):
        L = [cm.forces(rc.rs.check_motion(r), cm.add_mass(P, m, P['datum'], P['hb']) if m else P) for _ in range(n)]; runs[m] = join(L, [dict(hoist=o['Fh']*1.2, crowd=o['Fm']*.8) for o in L])
    Q = calibrate('5. full dipper', E, 'rough', runs); o, peak, on = rc.rs.digging(r, P); big.append(load_error(o, dict(hoist=o['Fh']*1.2, crowd=o['Fm']*.8), Q, cm.digging_load(o['q'], o['qd'], o['d'], o['dd'], peak, np.abs(o['qd']).max()), on, peak))
ok.append(max(big) < 2); print(f"{'PASS' if ok[3] else 'FAIL'}  perfect signals, rough machine data, gear factors 20 % wrong, full dipper: error of the digging force {', '.join(f'{x:.2f}' for x in big)} %")
raise SystemExit(0 if all(ok) else 1)
