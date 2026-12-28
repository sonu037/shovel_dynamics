# Checks of the code before the lock, on trial shovels (start number 90). No result of the test. Output: code_check_output.txt.
#   python code_check.py
import os, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, 'design'))
import shovels_and_readings as R                                       # noqa: E402
import motor_driven_shovel as ms                                       # noqa: E402
import motor_and_drive as audited                                      # noqa: E402
import numpy as np                                                     # noqa: E402
from multiprocessing import Pool                                       # noqa: E402
START, GROUNDS = 90, list(R.GROUNDS)


def job(a):
    i, g = a; ground = GROUNDS[g]; s = R.shovel(START, i, ground); out = {}
    # 1. three times shorter time steps
    o = s['o'][False]; f = R.dig(s['P'], s['motion'], s['tables'], s['motors'][False], sub=3*R.SUB); k = (o['t'] >= R.FROM) & (o['t'] < R.TO); big = np.hypot(o['Fx'], o['Fy'])[k].max()
    out['step'] = 100*np.sqrt(np.mean((o['Fx'] - f['Fx'])[k]**2 + (o['Fy'] - f['Fy'])[k]**2))/big
    # 2. the motor with a given torque (day of the calibration) against the audited motor function
    it = s['items'][('calibration', R.rc.LIGHT)][0]['o']; M = s['M']['hoist']; need, speed, hot, dt = it['Fh']/M['FN'], it['vh']/M['vN'], s['hot']['hoist'], 1/R.rc.rs.FS
    Y, r = ms.follow(need, speed, R.motor_numbers(s, s['hot'], False, 1.)['hoist'], dt); one = {a: np.array([[b]]) for a, b in M.items() if a in ('im', 'iq', 'Rr', 'Ls', 'rs', 'leak', 'Lm')}
    A = audited.follow(need[None], speed[None], one, np.array([[hot]]), np.array([[1.]]), dt); out['motor'] = max(np.abs(Y[:, 0] - A['inside'][0]).max(), np.abs(Y[:, 1] + 1j*Y[:, 2] - A['i'][0]).max(), np.abs(speed + Y[:, 3] - A['frame'][0]).max())
    # 3. torque value and true heat give the true torque; also with the field curve of the October recordings
    for name, share in (('heat', 1.), ('heat, October curve', R.OCTOBER)):
        x = s if share == 1 else R.shovel(START, i, ground, share); o = x['o'][False]; t = o['t'][::2]; on = t > 12; worst = 0.
        for d, h, F in (('hoist', 'h', 'Fh'), ('crowd', 'c', 'Fm')):
            m = x['motors'][False][d]; T = ms.torque_with_heat(o['u' + h][::2].copy(), o['id' + h][::2].copy(), m[2], m[3], m[4], m[5], share, 1/30, False); worst = max(worst, np.sqrt(np.mean((T - o[F][::2]/m[0])[on]**2)))
        out[name] = 100*worst
    # 4. exact motor forces, exact motion, exact model: what 30 readings per second and the smoothing cost
    out['exact'] = R.errors(s)[0][R.ROWS.index('exact motor forces'), 0, 0]
    # 5. the shovel does what the plan says: the ground never pushes, the torque limit holds, the rope pulls, the handle stays inside
    x = o['d'] + s['P']['datum']; tooth = np.stack([o['dd'] - o['qd']*s['P']['ht'], o['qd']*(x + s['P']['tip_ahead'])]); c, sn = np.cos(o['q']), np.sin(o['q']); F = np.stack([o['Fx']*c + o['Fy']*sn, -o['Fx']*sn + o['Fy']*c])
    out['sane'] = float((F*tooth).sum(0).max() <= 1e-6 and all(np.abs(o['u' + h]).max() <= s['limit'][d]*(1 + 1e-9) for d, h in (('hoist', 'h'), ('crowd', 'c'))) and o['T'].min() > 0 and x.min() > 5.89 and x.max() < 10.79)
    return g, out


if __name__ == '__main__':
    t0 = time.time(); good = True
    with Pool(4) as p: A = p.map(job, [(i, g) for g in range(3) for i in range(8)], chunksize=1)
    limits = {'step': (.05, 'three times shorter time steps change the digging force by [% of the largest, RMS]'), 'motor': (2e-3, 'motor with a given torque, against the audited function [share of the rated values]'), 'heat': (.5, 'torque value and true heat against the true torque [% of the rated one, RMS]'),
              'heat, October curve': (.5, 'the same with the field curve of the October recordings'), 'exact': (4., 'exact motor forces and exact model, error of the digging force [%]')}
    for k, (limit, text) in limits.items():
        w = [max(o[k] for g, o in A if g == j) for j in range(3)]; ok = max(w) <= limit; good &= ok; print(f"{'PASS' if ok else 'FAIL'}  {text}: " + ', '.join(f'{n} {v:.2g}' for n, v in zip(GROUNDS, w)) + f'   (allowed {limit:g})')
    ok = all(o['sane'] for _, o in A); good &= ok; print(f"{'PASS' if ok else 'FAIL'}  the ground never pushes the tooth forward, the torque limit holds, the rope pulls, the handle stays inside its travel: {sum(int(o['sane']) for _, o in A)} of {len(A)} shovels")
    a, b = R.shovel(START, 3, GROUNDS[1]), R.shovel(START, 3, GROUNDS[1]); ok = np.array_equal(R.errors(a)[0], R.errors(b)[0]); good &= ok; print(f"{'PASS' if ok else 'FAIL'}  the same start number gives the same numbers again")
    print('CODE CHECK:', 'PASS' if good else 'FAIL', f'  {time.time() - t0:.0f} s'); sys.exit(0 if good else 1)
